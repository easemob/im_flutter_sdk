#include "local_store.h"
#include <functional>
#include <limits>
#include <set>

namespace bridge {
namespace {
using Messages = std::vector<Message>;
using Conversations = std::vector<Conversation>;

// Local imports are independent of the send path. A caller must never be able
// to choose a local file, move a message between peers or change its owner.
Message stored_text(const Json& in) {
    const auto& body = in.at("body");
    int dir = in.at("direction"), status = in.at("status");
    if (body.at("type") != 0 || in.value("isThread", false) || dir < 0 || dir > 1 || status < 0 || status > 3)
        throw std::invalid_argument("unsupported local message");
    auto m = Message::text_message(str(in, "to"), str(body, "content"), chat_type(in.at("chatType")));
    m.from = str(in, "from");
    m.direction = static_cast<MessageDirection>(dir);
    m.status = static_cast<MessageStatus>(status);
    m.id = str(in, "msgId");
    m.conversation_id = m.chat_type == ChatType::single && dir == 1 ? m.from : m.to;
    if (m.conversation_id.empty() || m.conversation_id != str(in, "convId"))
        throw std::invalid_argument("conversation mismatch");
    m.timestamp_ms = in.value("serverTime", int64_t{0});
    m.local_timestamp_ms = in.value("localTime", m.timestamp_ms);
    m.is_read = in.value("hasRead", false);
    m.delivery_acknowledged = in.value("hasDeliverAck", false);
    m.read_acknowledged = in.value("hasReadAck", false);
    m.needs_group_ack = in.value("needGroupAck", false);
    m.online = in.value("onlineState", true);
    m.online_only = in.value("deliverOnlineOnly", false);
    if (in.contains("attributes")) m.extension_json = in.at("attributes").dump();
    auto& text = std::get<TextBody>(m.body);
    text.target_languages = body.value("targetLanguages", Strings{});
    if (body.contains("translations")) text.translations = body.at("translations");
    return m;
}

void update(ChatManager& api, Message m, bool return_message, Reply r) {
    auto key = m.id;
    api.get_message(key, [&api, m = std::move(m), return_message, r](const Error& e, Message stored) {
        if (e) return r.result(error_json(e));
        if (stored.conversation_id != m.conversation_id || stored.chat_type != m.chat_type ||
            stored.from != m.from || stored.to != m.to || stored.direction != m.direction ||
            !std::holds_alternative<TextBody>(stored.body)) return r.unsupported("message identity mismatch");
        stored.text = m.text;
        stored.body = m.body;
        stored.status = m.status;
        stored.is_read = m.is_read;
        stored.extension_json = m.extension_json;
        api.update_message(stored, r.convert([return_message](const Message& row) {
            return return_message ? message_json(row) : Json(true);
        }));
    });
}

// The Desktop API pages by message ID (100 at a time). Verify membership,
// uniqueness and count before applying any multi-row local change.
struct Snapshot {
    std::string id;
    ChatType type;
    size_t expected;
    std::set<std::string> seen;
    Messages rows;
};
using Consumer = std::function<void(const Messages&)>;

void read_page(ChatManager& api, std::shared_ptr<Snapshot> state, Reply r, Consumer use) {
    MessageQuery query;
    query.timestamp_ms = std::numeric_limits<int64_t>::max();
    query.count = static_cast<int>(std::min<size_t>(100, state->expected - state->rows.size()));
    if (!state->rows.empty()) query.reference_message_id = state->rows.back().id;
    api.load_local_messages(state->id, state->type, query, [&api, state, r, use](const Error& e, Messages page) {
        if (e) return r.result(error_json(e));
        if (page.empty() || page.size() + state->rows.size() > state->expected)
            return r.unsupported("incomplete local message page");
        std::stable_sort(page.begin(), page.end(), [](const Message& a, const Message& b) {
            return a.timestamp_ms < b.timestamp_ms;
        });
        for (auto it = page.rbegin(); it != page.rend(); ++it) {
            if (it->conversation_id != state->id || it->chat_type != state->type ||
                it->id.empty() || !state->seen.insert(it->id).second)
                return r.unsupported("invalid local message page");
            state->rows.push_back(std::move(*it));
        }
        if (state->rows.size() < state->expected) return read_page(api, state, r, use);
        try { use(state->rows); }
        catch (const std::exception&) { r.unsupported("invalid local query"); }
    });
}

void snapshot(ChatManager& api, const std::string& id, ChatType type, Reply r, Consumer use) {
    api.get_message_count(id, type, [&api, id, type, r, use](const Error& e, int count) {
        if (e) return r.result(error_json(e));
        if (count < 0) return r.unsupported("invalid local message count");
        if (!count) return use({});
        auto state = std::make_shared<Snapshot>(Snapshot{id, type, size_t(count), {}, {}});
        read_page(api, state, r, use);
    });
}

using Next = std::function<void()>;
void apply_ids(ChatManager& api, const std::string& id, ChatType type, bool read, Reply r,
               std::shared_ptr<Strings> keys, Next finish) {
    if (keys->empty()) return finish();
    auto key = keys->back();
    keys->pop_back();
    auto next = [&api, id, type, read, r, keys, finish](const Error& e) {
        if (e) return r.result(error_json(e));
        apply_ids(api, id, type, read, r, keys, finish);
    };
    // mark_conversation_read also sends a server ack. This command is local only.
    if (read) api.mark_message_read(id, type, key, next);
    else api.remove_local_message(id, type, key, next);
}

void visit(ChatManager& api, std::shared_ptr<Conversations> list, const std::string& cmd,
           Reply r, int64_t timestamp, int64_t total = 0) {
    if (list->empty()) return r.result(cmd == "getMessageCount" ? Json(total) : Json(nullptr));
    auto conv = list->back();
    list->pop_back();
    auto next = [&api, list, cmd, r, timestamp, total](const Error& e, int count = 0) {
        if (e) return r.result(error_json(e));
        visit(api, list, cmd, r, timestamp, total + count);
    };
    if (cmd == "getMessageCount") return api.get_message_count(conv.id, conv.type, next);
    if (cmd == "deleteAllMessageAndConversation") return api.remove_conversation(conv.id, true, next);
    snapshot(api, conv.id, conv.type, r, [&api, conv, timestamp, next, r](const Messages& rows) {
        auto keys = std::make_shared<Strings>();
        for (const auto& row : rows) if (row.timestamp_ms < timestamp) keys->push_back(row.id);
        apply_ids(api, conv.id, conv.type, false, r, keys, [next] { next({}); });
    });
}
// Desktop has no global local search. Use only conversations returned by this
// SDK and filter typed messages locally. Keyword matching stays in Core.
struct Search {
    Conversations conversations;
    bool newer = false;
    std::string sender;
    std::set<int> types;
    int64_t timestamp = -1;
    int count = 0;
    Messages matches;
    MessageQuery keyword;
    Json ids = Json::object();
};

void find_next(ChatManager& api, Reply r, std::shared_ptr<Search> query) {
    auto& list = query->conversations;
    const bool by_word = !query->keyword.keywords.empty();
    if (list.empty() || (!by_word && !query->count))
        return r.result(by_word ? query->ids : messages_json(query->matches));
    auto conv = std::move(list.back());
    list.pop_back();
    if (by_word) {
        return api.load_local_messages(conv.id, conv.type, query->keyword,
            [&api, query, r, id = conv.id](const Error& e, const Messages& rows) {
                if (e) return r.result(error_json(e));
                // Reference-message paging can't be combined with a keyword.
                if (int(rows.size()) >= query->keyword.count)
                    return r.unsupported("keyword page may be truncated");
                for (const auto& m : rows) {
                    if (m.conversation_id != id) return r.unsupported("invalid search result");
                    if (query->sender.empty() || m.from == query->sender) query->ids[id].push_back(m.id);
                }
                find_next(api, r, query);
            });
    }
    snapshot(api, conv.id, conv.type, r, [&api, query, r](const Messages& rows) {
        auto& found = query->matches;
        for (const auto& m : rows) {
            if (!query->sender.empty() && query->sender != m.from) continue;
            if (query->timestamp > 0 && (query->newer ? m.timestamp_ms <= query->timestamp
                                                       : m.timestamp_ms >= query->timestamp)) continue;
            const auto value = message_json(m);
            if (!query->types.count(value.at("body").at("type").get<int>())) continue;
            found.push_back(m);
        }
        std::stable_sort(found.begin(), found.end(), [query](const auto& a, const auto& b) {
            return query->newer ? a.timestamp_ms < b.timestamp_ms : a.timestamp_ms > b.timestamp_ms;
        });
        if (int(found.size()) > query->count) found.resize(query->count);
        find_next(api, r, query);
    });
}

void search(ChatManager& api, const std::string& cmd, const Json& in, Reply r, bool single) {
    auto q = std::make_shared<Search>();
    int direction = in.at("direction");
    if (direction != 0 && direction != 1) return r.unsupported();
    q->newer = direction == 1;
    q->timestamp = in.value("ts", in.value("timestamp", int64_t{-1}));
    q->sender = in.value("from", in.value("sender", ""));
    if (cmd == "loadConversationMessagesWithKeyword") {
        const int scope = in.at("scope");
        q->keyword.keywords = str(in, "keyword");
        if (scope < 0 || scope > 2 || q->keyword.keywords.empty()) return r.unsupported();
        q->keyword.scope = static_cast<SearchScope>(scope);
        q->keyword.timestamp_ms = q->newer && q->timestamp <= 0 ? 1 : q->timestamp;
        q->keyword.direction = q->newer ? HistoryDirection::newer : HistoryDirection::older;
        q->keyword.count = 100;
    } else {
        q->count = in.at("count");
        if (cmd == "loadMsgWithMsgType") q->types.insert(in.at("msgType").get<int>());
        else q->types = in.at("types").get<std::set<int>>();
        if (q->count < 0 || q->types.empty() || *q->types.begin() < 0 || *q->types.rbegin() > 8)
            return r.unsupported();
    }
    const auto id = single ? str(in, "convId") : std::string{};
    const auto type = single ? chat_type(in.value("type", 0)) : ChatType::single;
    api.get_conversations([&api, q, r, id, type, single](const Error& e, const Conversations& list) {
        if (e) return r.result(error_json(e));
        for (const auto& c : list)
            if (!single || (c.id == id && c.type == type)) q->conversations.push_back(c);
        find_next(api, r, q);
    });
}
} // namespace

void local_chat(ChatManager& api, const std::string& cmd, const Json& in, Reply r) {
    if (cmd == "searchMsgsByOptions" || cmd == "loadConversationMessagesWithKeyword")
        return search(api, cmd, in, r, false);
    if (cmd == "importMessages") {
        Messages items;
        for (const auto& row : in.at("messages")) items.push_back(stored_text(row));
        return api.insert_local_messages(std::move(items), r.done(true));
    }
    if (cmd == "updateChatMessage") return update(api, stored_text(in.at("message")), true, r);
    if (cmd == "getMessageCount" || cmd == "deleteMessagesBeforeTimestamp" ||
        (cmd == "deleteAllMessageAndConversation" && in.at("clearServerData") == false)) {
        const int64_t ts = cmd == "deleteMessagesBeforeTimestamp" ? in.at("timestamp").get<int64_t>() : 0;
        return api.get_conversations([&api, r, cmd, ts](const Error& e, const Conversations& list) {
            if (e) return r.result(error_json(e));
            visit(api, std::make_shared<Conversations>(list), cmd, r, ts);
        });
    }
    r.unsupported();
}

void local_conversation(ChatManager& api, const std::string& cmd, const Json& in, Reply r) {
    auto id = str(in, "convId");
    auto type = chat_type(in.value("type", 0));
    if (cmd == "loadMsgWithMsgType" || cmd == "conversationSearchMsgsByOptions")
        return search(api, cmd, in, r, true);
    if (cmd == "insertMessage" || cmd == "appendMessage" || cmd == "updateConversationMessage") {
        auto m = stored_text(in.at("msg"));
        if (m.conversation_id != id || m.chat_type != type) return r.unsupported("conversation mismatch");
        if (cmd == "updateConversationMessage") return update(api, std::move(m), false, r);
        return api.insert_local_messages({m}, r.done(true));
    }
    if (cmd == "deleteMessageByIds" || cmd == "deleteMessagesWithTs" || cmd == "markAllMessagesAsRead" ||
        cmd == "clearAllMessages" || cmd == "conversationGetLocalMessageCount" ||
        cmd == "getLatestMessageFromOthers" || cmd == "pinnedMessages" || cmd == "loadMsgWithTime") {
        int64_t start = 0, end = 0;
        if (cmd == "deleteMessagesWithTs" || cmd == "conversationGetLocalMessageCount") {
            start = in.at("startTs");
            end = in.at("endTs");
        }
        if (cmd == "loadMsgWithTime") {
            start = in.at("startTime");
            end = in.at("endTime");
        }
        if (start < 0 || start > end) return r.unsupported("invalid timestamp range");
        const auto count = cmd == "loadMsgWithTime" ? in.at("count").get<int>() : 0;
        std::set<std::string> ids;
        if (cmd == "deleteMessageByIds") ids = in.at("messageIds").get<std::set<std::string>>();
        return snapshot(api, id, type, r, [&api, r, id, type, cmd, start, end, ids, count](const Messages& rows) {
            auto keys = std::make_shared<Strings>();
            Json values = Json::array();
            for (const auto& m : rows) {
                auto in_range = start <= m.timestamp_ms && m.timestamp_ms <= end;
                if (cmd == "getLatestMessageFromOthers" && m.direction == MessageDirection::incoming)
                    return r.result(message_json(m));
                if ((cmd == "pinnedMessages" && m.pinned) ||
                    (cmd == "loadMsgWithTime" && in_range && int(values.size()) < count))
                    values.push_back(message_json(m));
                if (cmd == "clearAllMessages" || (cmd == "markAllMessagesAsRead" && !m.is_read) ||
                    (cmd == "deleteMessageByIds" && ids.count(m.id)) ||
                    ((cmd == "deleteMessagesWithTs" || cmd == "conversationGetLocalMessageCount") && in_range))
                    keys->push_back(m.id);
            }
            if (cmd == "getLatestMessageFromOthers") return r.result(nullptr);
            if (cmd == "pinnedMessages" || cmd == "loadMsgWithTime") return r.result(std::move(values));
            if (cmd == "conversationGetLocalMessageCount") return r.result(keys->size());
            apply_ids(api, id, type, cmd == "markAllMessagesAsRead", r, keys, [r] { r.result(true); });
        });
    }
    r.unsupported();
}
} // namespace bridge
