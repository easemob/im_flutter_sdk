// Independent of Core and of the transport. Verify public SDK values in both directions.
#include "bridge.h"
#include <cassert>
#include <filesystem>
#include <fstream>

using namespace bridge;
int main() {
    namespace fs = std::filesystem;
    const auto media = fs::current_path() / "fixtures";
    fs::create_directories(media);
    for (auto name : {"video.mov", "imgHeic.HEIC", "bigPic.jpg", "voice.mp3", "normalGif.gif"})
        std::ofstream(media / name) << "test";
#ifdef IM_CPP_TEST_SUPPORT
    // Raw sends must exercise Core's invalid-sender path without changing
    // Desktop's authenticated sender for ordinary Message::from snapshots.
    const auto raw = outgoing({{"to", "bob"}, {"from", "unexpected"},
                               {"body", {{"type", 0}, {"content", "hello"}}}}, false, media);
    assert(raw.from.empty() && raw.raw_sender_for_test == "unexpected" && !raw.flutter_builder);
#endif
    const auto names = std::vector<std::string>{"txt", "image", "video", "location", "voice",
                                                "file", "cmd", "custom", "combine"};
    for (int i = 0; i < int(names.size()); ++i) {
        Json payload{{"targetId", "bob"}, {"content", "hello"}, {"action", "sign"},
                     {"event", "edit"}, {"params", {{"a", "1"}}}, {"duration", 3},
                     {"latitude", 12.5}, {"longitude", 50.3}, {"msgIds", {"1", "2"}}};
        auto msg = outgoing({{"type", names[i]}, {"payload", payload}, {"chatType", 1}}, true, media);
        auto mapped = message_json(msg);
        assert(msg.to == "bob" && msg.chat_type == ChatType::group);
#ifdef IM_CPP_TEST_SUPPORT
        assert(msg.flutter_builder);
#endif
        assert(mapped.at("body").at("type") == i);
        if (i == 1) assert(std::get<ImageBody>(msg.body).file.display_name == "bigPic.jpg");
        if (i == 3) assert(mapped.at("body").at("latitude") == 12.5);
        if (i == 7) assert(mapped.at("body").at("params").at("a") == "1");
        if (i == 8) {
            const auto builder = message_json(msg, MessageForm::builder).at("body");
            assert(builder.at("messageList") == payload.at("msgIds"));
            assert(!builder.contains("localPath"));
        }
    }
    auto text = outgoing({{"to", "bob"}, {"body", {{"type", 0}, {"content", "OK"}}},
                          {"attributes", {{"meta", {{"code", 17}}}}}}, false, media);
    assert(message_json(text).at("attributes").at("meta").at("code") == 17);
    auto heic = outgoing({{"type", "image"}, {"payload", {{"targetId", "b"}, {"displayName", "imgHeic.HEIC"}}}},
                         true, media);
    assert(fs::path(std::get<ImageBody>(heic.body).file.local_path).filename() == "imgHeic.HEIC");
    // Flutter returns the Dart builder before upload. Completion and native
    // reads then use the SDK's real attachment state.
    auto& image = std::get<ImageBody>(heic.body);
    image.file.download_status = DownloadStatus::succeeded;
    image.thumbnail.download_status = DownloadStatus::succeeded;
    const auto initial = message_json(heic, MessageForm::builder).at("body");
    assert(initial.at("fileStatus") == 3 && initial.at("thumbnailStatus") == 3);
    assert(!initial.contains("fileSize") && !initial.contains("secret"));
    assert(message_json(heic, MessageForm::callback).at("body").at("fileStatus") == 1);
    text.body_operator_id = "bob";
    text.body_operation_time_ms = 37;
    auto partial = message_json(text).at("body");
    assert(partial.at("operatorId") == "bob" && partial.at("operatorTime") == 37);
    assert(!partial.contains("operatorCount"));
    text.body_operation_count = 1;
    assert(message_json(text).at("body").at("operatorId") == "bob");
    assert(!message_json(text, MessageForm::callback).at("body").contains("operatorId"));
    const auto thumbnail = image.file.local_path;
    auto video = outgoing({{"type", "video"}, {"payload", {{"targetId", "b"},
                           {"thumbnailLocalPath", thumbnail}}}}, true, media);
    assert(std::get<VideoBody>(video.body).thumbnail.local_path == thumbnail);
    for (const auto* path : {"/etc/passwd", "../secret", "env.yaml"}) {
        try {
            outgoing({{"type", "file"}, {"payload", {{"targetId", "bob"}, {"filePath", path}}}}, true, media);
            assert(false && "must not upload arbitrary host files");
        } catch (const std::invalid_argument&) {}
    }
}
