#include "bridge.h"

namespace bridge {
namespace {
Json callback_messages(const std::vector<Message>& items) {
    return array_of(items, [](const Message& m) { return message_json(m, MessageForm::callback); });
}

// The typed command constructs an object before its native send. Keep
// construction errors separate from SDK errors and from protocol failures.
bool validate_builder(const Json& info, Reply r) {
    const auto& data = info.at("payload");
    auto type = str(info, "type");
    auto missing = [&data](const char* key) { return !data.contains(key) || data.at(key).is_null(); };
    const auto* expected = missing("targetId") ? "String" :
        type == "location" && (missing("latitude") || missing("longitude")) ? "num" :
        (type == "txt" && missing("content")) || (type == "cmd" && missing("action")) ||
        (type == "custom" && missing("event")) ? "String" : nullptr;
    if (!expected) return true;
    auto frame = r.header;
    frame["success"] = false;
    frame["error"] = {{"code", -1}, {"description", std::string("type 'Null' is not a subtype of type '") +
                                                   expected + "'"}};
    write_frame(frame);
    return false;
}

void send(ChatManager& api, Message msg, Reply reply, const Json* payload) {
    const bool typed = payload != nullptr;
    Json builder = Json::object();
    if (typed) {
        for (auto key : {"fileSize", "thumbnailLocalPath"})
            if (payload->contains(key) && !payload->at(key).is_null()) builder[key] = payload->at(key);
    }
    const auto requested = typed ? payload->value("filePath", "") : "";
    const auto unavailable = std::filesystem::path(requested).parent_path() == "/data/local/tmp" ? requested : "";
    const auto missing_error = unavailable.empty() ? std::string{} : unavailable_path(unavailable) + " not exist";

    // The SDK serializes these callbacks, including validation failures without acceptance.
    auto local_id = std::make_shared<std::string>();
    api.send_message_with_ack(std::move(msg), [reply, local_id, typed, builder, unavailable](const Message& m) {
        *local_id = m.id;
        if (local_id->empty()) return reply.unsupported("missing local message ID");
        auto accepted = message_json(m, typed ? MessageForm::builder : MessageForm::native);
        // sendMessageWithType returns the Dart builder's in-progress message.
        // The raw sendMessage endpoint returns the untouched Core creation snapshot.
        if (typed) {
            if (m.status == MessageStatus::created) accepted["status"] = MessageStatus::sending;
            accepted["deliverOnlineOnly"] = m.online_only;
            if (accepted["body"].contains("fileStatus")) {
                accepted["body"].update(builder);
                if (!unavailable.empty()) accepted["body"]["localPath"] = unavailable;
            }
        }
        reply.result(std::move(accepted));
    }, [reply, local_id, unavailable, missing_error](const Error& e, const Message& m) {
        if (local_id->empty()) {
            if (e) return reply.result(error_json(e));
            return reply.unsupported("missing SDK acceptance callback");
        }
        Json data{{"msgId", *local_id}};
        if (!m.id.empty()) data["msg"] = message_json(m, MessageForm::callback);
        if (e && !unavailable.empty() && data.contains("msg")) {
            auto& body = data["msg"]["body"];
            if (body.contains("fileStatus")) body["localPath"] = unavailable;
            if (body.value("type", -1) == 1) body["thumbnailLocalPath"] = unavailable;
        }
        if (e) {
            data["error"] = error_json(e);
            // Keep the native FILE_INVALID code, without returning the private
            // Linux working directory for an unavailable device-only path.
            if (!unavailable.empty() && e.native_code == NativeErrorCode::file_invalid &&
                e.message == missing_error) {
                const bool movable = std::holds_alternative<FileBody>(m.body) ||
                                     std::holds_alternative<VoiceBody>(m.body);
                data["error"]["description"] = movable ? "File movement error." : "File not exists or can not be read";
            }
        }
        event(e ? "onMessageError" : "onMessageSuccess", std::move(data));
    });
}
} // namespace

void Bridge::chat_request(const std::string& cmd, const Json& in, Reply r) {
    auto& api = sdk.chat_manager();
    if (cmd == "sendMessage" || cmd == "sendMessageWithType") {
        const bool typed = cmd == "sendMessageWithType";
        if (typed && !validate_builder(in, r)) return;
#ifndef IM_CPP_TEST_SUPPORT
        if (in.contains("webhookEnv") || (in.contains("payload") && in.at("payload").contains("webhookEnv")))
            return r.unsupported("Desktop Message does not expose webhookEnv");
#endif
        return send(api, outgoing(in, typed, media), r, typed ? &in.at("payload") : nullptr);
    }
    if (cmd == "getMessage") return api.get_message(str(in, "msgId"), [r](const Error& e, const Message& m) {
        if (e.code == ErrorCode::not_found) return r.result(nullptr);
        r.result(e ? error_json(e) : message_json(m));
    });
    if (cmd == "ackMessageRead") return api.send_read_ack(str(in, "msgId"), r.done(true));
    if (cmd == "ackGroupMessageRead")
        return api.send_group_read_ack(str(in, "msgId"), in.value("content", ""), r.done(true));
    if (cmd == "recallMessage") {
        auto id = str(in, "msgId");
        if (id.empty()) return r.invalid(NativeErrorCode::message_invalid, "The message was not found");
        return api.recall_message(id, in.value("ext", ""), [r](const Error& e) {
            if (!e.native_code && (e.code == ErrorCode::not_found ||
                (e.code == ErrorCode::invalid_argument && e.message == "Message not found")))
                return r.invalid(NativeErrorCode::message_invalid, "The message was not found");
            r.done(true)(e);
        });
    }
    if (cmd == "pinMessage" || cmd == "unpinMessage") {
        auto id = str(in, "msgId");
        if (id.empty()) return r.invalid(NativeErrorCode::invalid_param, "messageId is empty");
        return api.pin_message(id, cmd == "pinMessage", [r](const Error& e) {
            if (!e.native_code && e.code == ErrorCode::not_found)
                return r.invalid(NativeErrorCode::message_invalid, "Message is invalid");
            r.done()(e);
        });
    }
    if (cmd == "fetchPinnedMessages") {
        auto id = str(in, "convId");
        if (id.empty()) return r.invalid(NativeErrorCode::invalid_param, "conversationId is empty");
        return api.fetch_pinned_messages(id, r.convert(messages_json));
    }
    if (cmd == "markAllChatMsgAsRead") return api.mark_all_conversations_read(r.done(true));
    message_request(cmd, in, r);
}

void Bridge::on_messages_received(const std::vector<Message>& items) {
    event("onMessagesReceived", {{"messages", callback_messages(items)}});
}
void Bridge::on_commands_received(const std::vector<Message>& items) {
    event("onCmdMessagesReceived", {{"messages", callback_messages(items)}});
}
void Bridge::on_messages_delivered(const std::vector<Message>& items) {
    event("onMessagesDelivered", {{"messages", callback_messages(items)}});
}
void Bridge::on_messages_read(const std::vector<Message>& items) {
    event("onMessagesRead", {{"messages", callback_messages(items)}});
}
} // namespace bridge
