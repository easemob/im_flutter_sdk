#include "bridge.h"

namespace bridge {
namespace {
Json reaction_json(const Reaction& item) {
    return {{"reaction", item.reaction}, {"count", item.count},
            {"isAddedBySelf", item.self_reacted}, {"userList", item.users}};
}

// The legacy commands return the local row at dispatch. Only the completion
// callback can confirm success. In particular, a text download may be rejected.
template<class Start>
auto transfer_callbacks(const std::string& id, bool resend, bool thumbnail, Reply r, Start start) {
    return [id, resend, thumbnail, r, start](const Error& e, const Message& original) {
        if (e) return r.result(error_json(e));
        auto progress = [id](int percent) {
            event("onMessageProgress", {{"msgId", id}, {"progress", percent}});
        };
        auto complete = [id, original](const Error& error, const Message& current) {
            const bool placeholder = std::holds_alternative<std::monostate>(current.body) && current.text.empty();
            Json data{{"msgId", id}, {"msg", message_json(placeholder ? original : current, MessageForm::callback)}};
            if (error) data["error"] = error_json(error);
            event(error ? "onMessageError" : "onMessageSuccess", std::move(data));
        };
        auto row = message_json(original);
        start(progress, complete);
        if (!resend) {
            auto& body = row["body"];
            const auto* field = thumbnail ? "thumbnailStatus" : "fileStatus";
            if (body.contains(field)) body[field] = DownloadStatus::downloading;
        }
        r.result(std::move(row));
    };
}

void transfer(ChatManager& api, const std::string& id, bool resend, bool thumbnail, Reply r) {
    api.get_message(id, transfer_callbacks(id, resend, thumbnail, r,
        [&api, id, resend, thumbnail](auto progress, auto complete) {
            if (resend) return api.resend_message(id, progress, complete);
            api.download_message_attachment(id, thumbnail, progress, complete);
        }));
}

void translate(Client& sdk, const Json& in, Reply r) {
    auto id = str(in.at("message"), "msgId");
    // Both native Flutter wrappers read "languages". "targetLanguages"
    // is a field of the outgoing text body only. Empty requests still go to Core.
    auto languages = in.value("languages", Strings{});
    sdk.translation_manager().translate_message(id, languages,
        [&sdk, id, languages, r](const Error& e, const auto& translations) {
            if (e) return r.result(error_json(e));
            // The translation API returns a map. Use the SDK's stored message for
            // metadata, not the untrusted request snapshot.
            sdk.chat_manager().get_message(id, r.convert([languages, translations](Message msg) {
                auto& text = std::get<TextBody>(msg.body);
                text.target_languages = languages;
                text.translations = translations;
                return message_json(msg);
            }));
        });
}
} // namespace

#ifdef IM_CPP_TEST_SUPPORT
void Bridge::extended_download(const std::string& id, TestTransfer kind, Reply r) {
    auto dispatch = transfer_callbacks(id, false, kind == TestTransfer::inner_thumbnail, r,
        [this, id, kind](auto progress, auto complete) {
            TestSupport::download(sdk, id, kind, progress, complete);
        });
    if (kind == TestTransfer::big_image) return sdk.chat_manager().get_message(id, dispatch);
    TestSupport::request(sdk, {TestOp::inner_message, id},
        [dispatch](const Error& e, const TestResult& original) { dispatch(e, original.message); });
}
#endif

void Bridge::message_request(const std::string& cmd, const Json& in, Reply r) {
    auto& api = sdk.reaction_manager();
    if ((cmd == "addReaction" || cmd == "removeReaction" || cmd == "fetchReactionDetail") &&
        str(in, "reaction").empty())
        return r.invalid(NativeErrorCode::invalid_param, "'reaction' can not be null");
    if (cmd == "addReaction") return api.add_reaction(str(in, "msgId"), str(in, "reaction"), r.done());
    if (cmd == "removeReaction") return api.remove_reaction(str(in, "msgId"), str(in, "reaction"), r.done());
    if (cmd == "fetchReactionList") {
        if (in.at("msgIds").empty())
            return r.invalid(NativeErrorCode::invalid_param, "'messageIdList' can not be null");
        // Android EMChatManager.getReactionList uses "chat" unless the type is
        // GroupChat, including when the Flutter plugin falls back to ChatRoom.
        const auto type = in.at("chatType").get<int>() == 1 ? ChatType::group : ChatType::single;
        return api.fetch_reactions(in.at("msgIds"), type,
            in.value("groupId", ""),
            r.convert([](const auto& items) {
                Json values = Json::object();
                for (const auto& [id, reactions] : items) values[id] = array_of(reactions, reaction_json);
                return values;
            }));
    }
    if (cmd == "fetchReactionDetailBatch") {
        return api.fetch_reaction_detail_batch(str(in, "msgId"), in.at("limit"),
            r.convert([](const std::vector<Reaction>& items) {
                return array_of(items, reaction_json);
            }));
    }
    if (cmd == "fetchReactionDetail") {
        return api.fetch_reaction_detail(str(in, "msgId"), str(in, "reaction"), in.value("cursor", ""),
            in.at("pageSize"), r.convert([](const ReactionDetailPage& page) {
                Json list = Json::array();
                if (!page.reaction.users.empty()) list.push_back(reaction_json(page.reaction));
                return Json{{"cursor", page.cursor}, {"list", list}};
            }));
    }
    if (cmd == "fetchSupportLanguages") {
        return sdk.translation_manager().fetch_translation_languages(r.convert([](const auto& list) {
            return array_of(list, [](const TranslationLanguage& lang) {
                return Json{{"name", lang.name}, {"code", lang.code}, {"nativeName", lang.native_name}};
            });
        }));
    }
    if (cmd == "translateMessage") return translate(sdk, in, r);
    auto& chat = sdk.chat_manager();
    if (cmd == "modifyMessage") {
        if (str(in, "msgId").empty()) return r.invalid(NativeErrorCode::general_error, "messageId is empty");
        MessageBody body;
        const auto* key = in.contains("msgBody") ? "msgBody" : "body";
        if (in.contains(key) && !in.at(key).is_null()) {
            int kind = in.at(key).at("type");
            if (kind != 0 && kind != 7)
                return r.invalid(NativeErrorCode::operation_unsupported, "Unsupported operation");
            body = outgoing({{"to", ""}, {"body", in.at(key)}}, false, media).body;
        }
        std::string ext;
        if (in.contains("attributes") && !in.at("attributes").is_null()) ext = in.at("attributes").dump();
        return chat.edit_message(str(in, "msgId"), std::move(body), ext,
            r.convert([](const Message& m) { return message_json(m); }));
    }
    if (cmd == "resendMessage") return transfer(chat, str(in, "msgId"), true, false, r);
    if (cmd == "downloadAttachment" || cmd == "downloadThumbnail")
        return transfer(chat, str(in.at("message"), "msgId"), false, cmd == "downloadThumbnail", r);
    if (cmd == "downloadAndParseCombineMessage")
        return chat.download_and_parse_combine_message(str(in.at("message"), "msgId"), r.convert(messages_json));
    if (cmd == "asyncFetchGroupAcks")
        return chat.fetch_group_read_acks(str(in, "group_id"), str(in, "msgId"), in.value("ack_id", ""),
            in.at("pageSize"), r.convert([](const GroupReadAckPage& page) {
                auto result = cursor_page(page, [](const GroupReadAck& ack) {
                    return Json{{"msgId", ack.message_id}, {"from", ack.username}, {"content", ack.ack_content},
                                {"timestamp", ack.timestamp_ms}};
                });
                result["count"] = page.total_count;
                return result;
            }));
    chat_query(cmd, in, r);
}

void Bridge::on_reactions_changed(const std::vector<ReactionChange>& changes) {
    const auto self = sdk.current_user();
    event("onMessageReactionDidChange", {{"events", array_of(changes, [&self](const ReactionChange& c) {
        return Json{{"msgId", c.message_id}, {"convId", c.to == self ? c.from : c.to},
                    {"reactions", array_of(c.reactions, reaction_json)},
                    {"operations", array_of(c.operations, [](const ReactionOperation& op) {
                        return Json{{"userId", op.user}, {"reaction", op.reaction}, {"operate", op.operate}};
                    })}};
    })}});
}
} // namespace bridge
