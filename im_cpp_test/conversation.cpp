#include "bridge.h"
#include "local_store.h"
#include <algorithm>
#include <set>

namespace bridge {
namespace {
using Conversations = std::vector<Conversation>;
HistoryDirection direction(const Json& input) {
    int value = input.value("direction", 0);
    if (value != 0 && value != 1) throw std::invalid_argument("direction");
    return value == 0 ? HistoryDirection::older : HistoryDirection::newer;
}

Json conversation(const Conversation& c) {
    Json marks = Json::array();
    for (int n = 0; n < 20; ++n) if (c.marks & (1u << n)) marks.push_back(n);
    Json out{{"convId", c.id}, {"type", c.type}, {"isPinned", c.pinned}, {"pinnedTime", c.pinned_time_ms},
             {"marks", marks}, {"isThread", false}};
    if (!c.extension_json.empty() && c.extension_json != "{}")
        out["ext"] = Json::parse(c.extension_json);
    return out;
}

Json latest_first(Conversations items) {
    auto time = [](const Conversation& c) { return c.latest_message ? c.latest_message->timestamp_ms : 0; };
    std::stable_sort(items.begin(), items.end(), [time](const auto& a, const auto& b) { return time(a) > time(b); });
    return array_of(items, conversation);
}

Json history(const MessagePage& page) {
    return {{"cursor", page.cursor}, {"list", messages_json(page.items)}};
}

HistoryOptions filters(const Json& input) {
    HistoryOptions options;
    options.direction = direction(input);
    options.save_to_database = input.value("needSave", false);
    options.sender_id = input.value("from", "");
    options.sender_ids = input.value("senders", Strings{});
    options.start_time_ms = input.value("startTs", int64_t{-1});
    options.end_time_ms = input.value("endTs", int64_t{-1});
    if (input.contains("msgTypes")) {
        for (int type : input.at("msgTypes")) {
            if (type < 0 || type > 8) throw std::invalid_argument("msgTypes");
            options.types.push_back(static_cast<MessageFilterType>(type));
        }
    }
    return options;
}

// Desktop exposes a cursor API. Don't silently truncate the unpaged Flutter call.
struct ServerList {
    Conversations items;
    std::set<std::string> cursors;
    int remaining_pages = 0;  // zero means the unpaged API
    int size = 20;
};
void list_server(ChatManager& api, Reply reply, std::shared_ptr<ServerList> state, std::string cursor = {}) {
    api.fetch_conversations(false, std::move(cursor), state->size,
        [&api, reply, state](const Error& e, const ConversationPage& page) {
            if (e) return reply.result(error_json(e));
            if (state->remaining_pages > 0) {
                if (--state->remaining_pages == 0) return reply.result(array_of(page.items, conversation));
            } else {
                state->items.insert(state->items.end(), page.items.begin(), page.items.end());
            }
            if (page.cursor.empty()) return reply.result(latest_first(std::move(state->items)));
            if (!state->cursors.insert(page.cursor).second)
                return reply.unsupported("repeated Desktop cursor");
            list_server(api, reply, state, page.cursor);
        });
}

void load_ids(ChatManager& api, Reply reply, std::string id, std::shared_ptr<Strings> ids,
              size_t index = 0, Json values = Json::array()) {
    if (index == ids->size()) return reply.result(std::move(values));
    api.get_message(ids->at(index), [&api, reply, id, ids, index, values = std::move(values)]
                    (const Error& e, const Message& message) mutable {
        if (e && e.code != ErrorCode::not_found) return reply.result(error_json(e));
        if (!e && message.conversation_id == id) values.push_back(message_json(message));
        load_ids(api, reply, id, ids, index + 1, std::move(values));
    });
}
} // namespace

void Bridge::chat_query(const std::string& cmd, const Json& in, Reply r) {
    auto& api = sdk.chat_manager();
    auto id = in.value("convId", in.value("conversationId", ""));
    auto type = chat_type(in.value("type", 0));
    if (cmd == "getConversation") {
        if (id.empty()) return r.result(nullptr);
        const auto create = in.value("createIfNeed", true);
#ifdef IM_CPP_TEST_SUPPORT
        if (create) {
            TestRequest req{TestOp::conversation, id};
            req.number = static_cast<int>(type);
            return TestSupport::request(sdk, std::move(req), r.convert([](const TestResult& v) {
                return conversation(v.conversations.at(0));
            }));
        }
#endif
        return api.get_conversation(id, [r, create, type](const Error& e, const Conversation& c) {
            if (e.code == ErrorCode::not_found || (!e && c.type != type)) {
                if (create) return r.unsupported("Desktop cannot create an empty conversation");
                return r.result(nullptr);
            }
            r.result(e ? error_json(e) : conversation(c));
        });
    }
    if (cmd == "getUnreadMessageCount") return api.get_conversations(r.convert([](const Conversations& items) {
        int64_t count = 0;
        for (const auto& c : items) count += c.unread_count;
        return count;
    }));
    if (cmd == "loadAllConversations" || cmd == "getAllConversationsBySort")
        return api.get_conversations(r.convert(latest_first));
    if (cmd == "getConversationsFromServer") return list_server(api, r, std::make_shared<ServerList>());
    if (cmd == "fetchConversationsFromServerWithPage") {
#ifdef IM_CPP_TEST_SUPPORT
        TestRequest req{TestOp::conversations_page};
        req.number = in.at("pageNum");
        req.page_size = in.at("pageSize");
        return TestSupport::request(sdk, std::move(req), r.convert([](const TestResult& result) {
            return array_of(result.conversations, conversation);
        }));
#else
        auto state = std::make_shared<ServerList>();
        state->remaining_pages = in.at("pageNum");
        state->size = in.at("pageSize");
        if (state->remaining_pages < 1 || state->size < 1)
            return r.unsupported("Desktop cursor requires a positive page and limit");
        return list_server(api, r, state);
#endif
    }
    if (cmd == "getConversationsFromServerWithCursor" || cmd == "getPinnedConversationsFromServerWithCursor"
            || cmd == "fetchConversationsByOptions") {
        const auto cursor = in.value("cursor", "");
        const auto size = in.value("pageSize", 20);
        auto done = r.convert([](const ConversationPage& p) { return cursor_page(p, conversation); });
        if (cmd == "fetchConversationsByOptions" && in.contains("mark")) {
            if (size < 1) return r.invalid(NativeErrorCode::invalid_param, "Invalid parameter");
            return api.fetch_marked_conversations({in.at("mark"), size}, cursor, done);
        }
        const auto pin = cmd == "getPinnedConversationsFromServerWithCursor" || in.value("pinned", false);
        return api.fetch_conversations(pin, cursor, size, done);
    }
    if (cmd == "addRemoteAndLocalConversationsMark" || cmd == "deleteRemoteAndLocalConversationsMark") {
        auto ids = in.at("convIds").get<Strings>();
        if (ids.empty() || std::any_of(ids.begin(), ids.end(), [](const auto& id) { return id.empty(); }))
            return r.invalid(NativeErrorCode::invalid_conversation, "Invalid conversation");
        return api.set_conversation_mark(ids, in.at("mark"), cmd == "addRemoteAndLocalConversationsMark", r.done());
    }
    if (cmd == "pinConversation") {
        if (id.empty()) return r.invalid(NativeErrorCode::invalid_conversation, "Invalid conversation");
        const auto pinned = in.value("isPinned", Json(false));
        return api.pin_conversation(id, pinned == true || pinned == "true", r.done());
    }
    if (cmd == "deleteConversation")
        return api.remove_conversation(id, in.value("deleteMessages", true), r.done(true));
    if (cmd == "deleteRemoteConversation")
        return api.delete_conversation_from_server(id, chat_type(in.at("conversationType")),
                                                    in.at("isDeleteRemoteMessage"), r.done());
    if (cmd == "ackConversationRead") {
#ifdef IM_CPP_TEST_SUPPORT
        return TestSupport::request(sdk, {TestOp::conversation_ack, id}, r.as(true));
#else
        return api.get_conversation(id, [&api, id, r](const Error& e, const Conversation& c) {
            if (e) return r.result(error_json(e));
            api.mark_conversation_read(id, c.type, r.done(true));
        });
#endif
    }
    if (cmd == "fetchHistoryMessages" && id.empty())
        return r.invalid(NativeErrorCode::user_illegal_argument, "Invalid parameter");
    if (cmd == "fetchHistoryMessages")
        return api.fetch_message_history(id, type, in.value("startMsgId", ""), in.at("pageSize"),
                                         direction(in), r.convert(history));
    if (cmd == "fetchHistoryMessagesByOptions")
        return api.fetch_filtered_message_history(id, type, in.value("cursor", ""), in.at("pageSize"),
                                                  filters(in.value("options", Json::object())), r.convert(history));
    if (cmd == "removeMessagesFromServerWithMsgIds" && in.at("msgIds").empty())
        return r.invalid(NativeErrorCode::invalid_param, "Invalid parameter");
    if (cmd == "removeMessagesFromServerWithMsgIds")
        return api.remove_messages_from_server(id, type, in.at("msgIds"), r.done());
    if (cmd == "removeMessagesFromServerWithTs")
        return api.remove_messages_from_server_before(id, type, in.at("timestamp"), r.done());
    if (cmd == "loadMessagesWithIds" && in.at("messageIds").empty())
        return r.invalid(NativeErrorCode::invalid_param, "Invalid parameter");
    if (cmd == "loadMessagesWithIds")
        return load_ids(api, r, id, std::make_shared<Strings>(in.at("messageIds").get<Strings>()));
    local_chat(api, cmd, in, r);
}

void Bridge::conversation_request(const std::string& cmd, const Json& in, Reply r) {
    auto& api = sdk.chat_manager();
    if (in.value("isThread", false)) return r.unsupported();
    auto id = str(in, "convId");
    auto type = chat_type(in.value("type", 0));
    if (cmd == "getUnreadMsgCount" || cmd == "getLatestMessage" || cmd == "conversationRemindType")
        return api.get_conversation(id, r.convert([cmd, type](const Conversation& c) -> Json {
            if (c.type != type) return nullptr;
            if (cmd == "getUnreadMsgCount") return c.unread_count;
            if (cmd == "conversationRemindType") return c.remind_type;
            return c.latest_message ? message_json(*c.latest_message) : Json(nullptr);
        }));
    if (cmd == "messageCount") return api.get_message_count(id, type, r.value());
#ifdef IM_CPP_TEST_SUPPORT
    if (cmd == "clearAllMessages" || cmd == "markAllMessagesAsRead") {
        TestRequest req{cmd == "clearAllMessages" ? TestOp::clear_messages : TestOp::mark_all_read, id};
        req.number = static_cast<int>(type);
        return TestSupport::request(sdk, std::move(req), r.as(true));
    }
#endif
    if (cmd == "markMessageAsRead") return api.mark_message_read(id, type, str(in, "msgId"), r.done(true));
    if (cmd == "loadMsgWithId")
        return api.get_message(str(in, "msgId"), [r, id, type](const Error& e, const Message& m) {
            if (e.code == ErrorCode::not_found || (!e && (m.conversation_id != id || m.chat_type != type)))
                return r.result(nullptr);
            r.result(e ? error_json(e) : message_json(m));
        });
    if (cmd == "loadMsgWithStartId" || cmd == "loadMsgWithKeywords") {
        if (in.contains("sender") || in.contains("senders")) return r.unsupported();
        MessageQuery q;
        q.count = in.at("count");
        q.direction = direction(in);
        q.reference_message_id = in.value("startId", "");
        q.timestamp_ms = in.value("timestamp", int64_t{-1});
        q.keywords = in.value("keywords", "");
        auto scope = in.value("searchScope", 0);
        if (scope < 0 || scope > 2) return r.unsupported();
        q.scope = static_cast<SearchScope>(scope);
        return api.load_local_messages(id, type, q, r.convert(messages_json));
    }
    if (cmd == "syncConversationExt")
        return api.set_conversation_extension(id, in.at("ext").dump(), r.done(true));
    if (cmd == "removeMessage")
        return api.remove_local_message(id, type, str(in, "msgId"), r.done(true));
    if (cmd == "conversationDeleteServerMessageWithIds")
        return api.remove_messages_from_server(id, type, in.at("msgIds"), r.done());
    if (cmd == "conversationDeleteServerMessageWithTime")
        return api.remove_messages_from_server_before(id, type, in.at("beforeTs"), r.done());
    local_conversation(api, cmd, in, r);
}

void Bridge::on_conversation_read(const ConversationReadNotice& n) {
    event("onConversationRead", {{"from", n.from}, {"to", n.to}});
}
} // namespace bridge
