#include "bridge.h"

namespace bridge {
namespace fs = std::filesystem;
std::string asset_path(const fs::path& media, const std::string& name) {
    // Copy only repository test fixtures. The data directory also contains SDK logs
    // and account state; never resolve arbitrary strings relative to that directory.
    static const Strings allowed{"video.mov", "voice.mp3", "bigPic.jpg", "imgHeic.HEIC", "normalGif.gif"};
    const auto directory = fs::current_path() / "media";
    // A previous send can return this exact private copy as a thumbnail.
    // Never accept other absolute paths or arbitrary files in the data directory.
    const auto file = fs::path(name).filename().string();
    if (media.empty() || (name != file && name != (directory / file).string()) ||
        std::find(allowed.begin(), allowed.end(), file) == allowed.end() ||
        fs::is_symlink(media / file) || !fs::is_regular_file(media / file))
        throw std::invalid_argument("unknown media fixture");
    if (fs::is_symlink(directory)) throw std::invalid_argument("invalid media directory");
    fs::create_directories(directory);
    auto target = directory / file;
    if (fs::is_symlink(target)) throw std::invalid_argument("invalid fixture");
    fs::copy_file(media / file, target, fs::copy_options::skip_existing);
    return target.string();
}

std::string unavailable_path(const std::string& name) {
    const auto unavailable = fs::current_path() / "unavailable-media";
    const auto filename = fs::path(name).filename();
    if (fs::exists(unavailable) || fs::is_symlink(unavailable) || filename.empty() ||
        filename == "." || filename == ".." || name.find('\0') != std::string::npos)
        throw std::invalid_argument("invalid media path");
    return (unavailable / filename).string();
}

namespace {
Json attachment(const Attachment& file, int type) {
    return {{"type", type}, {"localPath", file.local_path}, {"displayName", file.display_name},
            {"fileSize", file.file_size}, {"fileStatus", file.download_status},
            {"remotePath", file.remote_url}, {"secret", file.secret}};
}
template<class ThumbnailType>
void thumbnail(Json& out, const ThumbnailType& thumb, Size size) {
    out["thumbnailLocalPath"] = thumb.local_path;
    out["thumbnailRemotePath"] = thumb.remote_url;
    out["thumbnailSecret"] = thumb.secret;
    out["thumbnailStatus"] = thumb.download_status;
    out["width"] = size.width;
    out["height"] = size.height;
}

Message media_message(const fs::path& media, const std::string& type, const Json& body,
                      const std::string& recipient, ChatType chat, bool typed) {
    auto display = body.value("displayName", "");
    auto name = body.value(typed ? "filePath" : "localPath", "");
    if (name.empty() && typed) {
        if (type == "voice") name = "voice.mp3";
        else if (type == "video") name = "video.mov";
        else if (type == "image" && body.value("isGif", false)) name = "normalGif.gif";
        else if (type == "image" && (fs::path(display).extension() == ".HEIC" ||
                                      fs::path(display).extension() == ".heic")) name = "imgHeic.HEIC";
        else name = "bigPic.jpg";
    }
    // Legacy device-only paths are unavailable on Linux. Hand Core an
    // absent private file, never an untrusted host path, so normal local-ID
    // allocation and attachment failure callbacks still run.
    const auto device_path = fs::path(name);
    const bool missing = typed && device_path.parent_path() == "/data/local/tmp" &&
                         device_path.has_filename() && device_path.filename() != "." &&
                         device_path.filename() != ".." && name.find('\0') == std::string::npos;
    auto path = missing ? unavailable_path(name) : asset_path(media, name);
    if (display.empty()) display = name;
    auto thumb = body.value("thumbnailLocalPath", "");
    if (!thumb.empty()) thumb = asset_path(media, thumb);
    Size size{body.value("width", 0.0), body.value("height", 0.0)};
    Message msg;
    if (type == "image" || type == "1") {
        msg = Message::image_message(recipient, path, chat, display, body.value("isGif", false));
        auto& image = std::get<ImageBody>(msg.body);
        image.size = size;
        image.thumbnail.local_path = thumb;
        if (body.value("sendOriginalImage", false)) image.image_type = ImageType::original;
    } else if (type == "video" || type == "2") {
        msg = Message::video_message(recipient, path, body.value("duration", 0), thumb, chat, display);
        std::get<VideoBody>(msg.body).size = size;
    } else if (type == "voice" || type == "4") {
        msg = Message::voice_message(recipient, path, body.value("duration", 0), chat, display);
    } else {
        msg = Message::file_message(recipient, path, chat, display);
    }
    std::visit([&](auto& item) {
        using T = std::decay_t<decltype(item)>;
        if constexpr (std::is_same_v<T, ImageBody> || std::is_same_v<T, VideoBody> ||
                      std::is_same_v<T, FileBody> || std::is_same_v<T, VoiceBody>)
            item.file.file_size = body.value("fileSize", missing ? int64_t{0} : static_cast<int64_t>(fs::file_size(path)));
    }, msg.body);
    return msg;
}
} // namespace

Message outgoing(const Json& info, bool typed, const fs::path& media) {
#ifdef IM_CPP_TEST_SUPPORT
    if (info.value("direction", 0) != 0)
        throw std::invalid_argument("unsupported message mode");
#else
    if (info.value("isThread", false) || info.value("direction", 0) != 0)
        throw std::invalid_argument("unsupported message mode");
#endif
    const auto& body = info.at(typed ? "payload" : "body");
    const auto recipient = typed ? str(body, "targetId") : str(info, "to");
    int kind = info.value("chatType", body.value("chatType", 0));
    if (kind < 0 || kind > 2) throw std::invalid_argument("chatType");
    const auto chat = static_cast<ChatType>(kind);
    auto type = typed ? str(info, "type") : std::to_string(body.at("type").get<int>());
    Message m;
    if (type == "0" || type == "txt") {
        m = Message::text_message(recipient, str(body, "content"), chat);
        auto& text = std::get<TextBody>(m.body);
        text.target_languages = body.value("targetLanguages", Strings{});
    } else if (type == "1" || type == "image" || type == "2" || type == "video" ||
               type == "4" || type == "voice" || type == "5" || type == "file") {
        m = media_message(media, type, body, recipient, chat, typed);
    } else if (type == "3" || type == "location") {
        m = Message::location_message(recipient, body.at("latitude"), body.at("longitude"),
                                      body.value("address", ""), body.value("buildingName", ""), chat);
    } else if (type == "7" || type == "custom") {
        std::vector<std::pair<std::string, std::string>> params;
        if (body.contains("params")) {
            for (auto& [key, value] : body.at("params").items())
                params.emplace_back(key, value.is_string() ? value.get<std::string>() :
                                          (value.is_null() ? "" : value.dump()));
        }
        m = Message::custom_message(recipient, str(body, "event"), params, chat);
    } else if (type == "8" || type == "combine") {
        m = Message::combined_message(recipient, body.value("title", ""), body.value("summary", ""),
                                      body.value("compatibleText", ""), body.at("msgIds"), chat);
    } else if (type == "6" || type == "cmd") {
        m = Message::command_message(recipient, str(body, "action"), {},
                                     body.value("deliverOnlineOnly", false), chat);
    } else {
        throw std::invalid_argument("unsupported message type");
    }
#ifdef IM_CPP_TEST_SUPPORT
    m.flutter_builder = typed;
    m.is_thread = info.value("isThread", false);
    if (!typed) m.raw_sender_for_test = info.value("from", "");
    if (info.contains("webhookEnv") && !info.at("webhookEnv").is_null())
        m.webhook_environment = str(info, "webhookEnv");
#endif
    if (info.contains("attributes")) m.extension_json = info.at("attributes").dump();
    m.receiver_list = info.value("receiverList", Strings{});
    m.needs_group_ack = info.value("needGroupAck", false);
    m.online_only = info.value("deliverOnlineOnly", false);
    m.priority = info.value("priority", 1);
    return m;
}

Json message_json(const Message& msg, MessageForm form) {
    const bool native = form == MessageForm::native;
    Json body;
    if (auto text = std::get_if<TextBody>(&msg.body)) {
        body = {{"type", 0}, {"content", text->text}};
        if (native || !text->target_languages.empty()) body["targetLanguages"] = text->target_languages;
        if (form != MessageForm::builder) body["translations"] = text->translations;
    } else if (auto image = std::get_if<ImageBody>(&msg.body)) {
        body = attachment(image->file, 1);
        thumbnail(body, image->thumbnail, image->size);
        body["sendOriginalImage"] = image->image_type == ImageType::original;
        body["isGif"] = image->is_gif;
    } else if (auto video = std::get_if<VideoBody>(&msg.body)) {
        body = attachment(video->file, 2);
        body["duration"] = video->duration_seconds;
        thumbnail(body, video->thumbnail, video->size);
    } else if (auto loc = std::get_if<LocationBody>(&msg.body)) {
        body = {{"type", 3}, {"latitude", loc->latitude}, {"longitude", loc->longitude},
                {"address", loc->address}, {"buildingName", loc->building_name}};
    } else if (auto voice = std::get_if<VoiceBody>(&msg.body)) {
        body = attachment(voice->file, 4);
        body["duration"] = voice->duration_seconds;
    } else if (auto file = std::get_if<FileBody>(&msg.body)) {
        body = attachment(file->file, 5);
    } else if (auto custom = std::get_if<CustomBody>(&msg.body)) {
        body = {{"type", 7}, {"event", custom->event}, {"params", Json::object()}};
        for (const auto& [k, v] : custom->extensions) body["params"][k] = v;
    } else if (auto combined = std::get_if<CombinedBody>(&msg.body)) {
        body = attachment(combined->file, 8);
        body.erase("displayName");
        body.erase("fileSize");
        body["title"] = combined->title;
        body["summary"] = combined->summary;
        body["compatibleText"] = combined->compatible_text;
        if (form == MessageForm::builder) {
            body["messageList"] = combined->message_ids;
            body.erase("localPath");
        }
    } else if (auto cmd = std::get_if<CommandBody>(&msg.body)) {
        body = {{"type", 6}, {"action", cmd->action}, {"deliverOnlineOnly", cmd->online_only}};
    } else if (std::holds_alternative<std::monostate>(msg.body) && !msg.text.empty()) {
        body = {{"type", 0}, {"content", msg.text}, {"translations", Json::object()}};
    } else {
        throw std::invalid_argument("unsupported body");
    }
    // Flutter serializes a newly constructed attachment before Core has
    // updated its file state. No remote metadata exists on that builder.
    if (form == MessageForm::builder && body.contains("fileStatus")) {
        body["fileStatus"] = DownloadStatus::pending;
        if (body.contains("thumbnailStatus")) body["thumbnailStatus"] = DownloadStatus::pending;
        for (auto field : {"fileSize", "secret", "remotePath", "thumbnailSecret", "thumbnailRemotePath",
                           "thumbnailLocalPath"}) body.erase(field);
    }
    // EMMessageBody.toJson() drops the edit metadata. It remains available
    // in native reads and on the outer onMessageContentChanged event.
    if (native) {
        if (!msg.body_operator_id.empty()) body["operatorId"] = msg.body_operator_id;
        if (msg.body_operation_count) body["operatorCount"] = msg.body_operation_count;
        if (msg.body_operation_time_ms) body["operatorTime"] = msg.body_operation_time_ms;
    }
    Json out = {{"msgId", msg.id}, {"from", msg.from}, {"to", msg.to}, {"convId", msg.conversation_id},
                {"body", std::move(body)}, {"chatType", msg.chat_type}, {"direction", msg.direction},
                {"status", msg.status}, {"hasRead", msg.is_read}, {"hasReadAck", msg.read_acknowledged},
                {"hasDeliverAck", msg.delivery_acknowledged}, {"needGroupAck", msg.needs_group_ack},
                {"isThread", false}, {"isContentReplaced", false},
                {"serverTime", msg.timestamp_ms}, {"localTime", msg.local_timestamp_ms}};
    if (native) {
        out["onlineState"] = msg.online;
        out["broadcast"] = msg.broadcast;
    }
    if (!native || msg.online_only) out["deliverOnlineOnly"] = msg.online_only;
#ifdef IM_CPP_TEST_SUPPORT
    out["isThread"] = msg.is_thread;
    if (msg.webhook_environment) out["webhookEnv"] = *msg.webhook_environment;
#endif
    if (!msg.receiver_list.empty()) out["receiverList"] = msg.receiver_list;
    if (!msg.extension_json.empty() && msg.extension_json != "{}")
        out["attributes"] = Json::parse(msg.extension_json);
    return out;
}

Json messages_json(const std::vector<Message>& items) {
    return array_of(items, [](const Message& m) { return message_json(m); });
}

} // namespace bridge
