#include "bridge.h"

namespace bridge {
namespace {
Json thread_message(const Message& item) {
    // Message has no isThread flag. Only thread-specific API results carry it.
    Json value = message_json(item);
    value["isThread"] = true;
    return value;
}

Json thread_json(const ChatThread& item) {
    Json value{{"threadId", item.id}, {"parentId", item.parent_id}, {"msgId", item.message_id},
               {"owner", item.owner}, {"memberCount", item.member_count}, {"messageCount", item.message_count},
               {"createAt", item.create_timestamp_ms}};
    if (!item.name.empty()) value["threadName"] = item.name;
    if (item.last_message) value["lastMessage"] = thread_message(*item.last_message);
    return value;
}

class ThreadEvents final : public ThreadListener {
    void on_thread_event(const ThreadEvent& item) override {
        const auto& op = item.operation;
        auto notify = [&](const char* name, int code) {
            event(name, {{"event", {{"type", code}, {"from", item.from}, {"thread", thread_json(item.thread)}}}});
        };
        if (item.leave_reason == ThreadLeaveReason::kicked || op == "user_removed")
            return notify("onUserKickOutOfChatThread", 0);
        if (item.leave_reason == ThreadLeaveReason::destroyed || op == "delete")
            return notify("onChatThreadDestroy", 3);
        if (op == "create") return notify("onChatThreadCreate", 1);
        if (op == "update_msg") return notify("onChatThreadUpdate", 4);
        if (op == "update" || item.kind == ThreadEvent::Kind::name_updated)
            return notify("onChatThreadUpdate", 2);
    }
};
} // namespace

std::unique_ptr<ThreadListener> make_thread_events() { return std::make_unique<ThreadEvents>(); }

void Bridge::thread_request(const std::string& cmd, const Json& in, Reply r) {
    auto& api = sdk.thread_manager();
    auto cursor = in.value("cursor", "");
    auto size = in.value("pageSize", 20);
    auto page = r.convert([](const ThreadPage& p) { return cursor_page(p, thread_json); });
    if (cmd == "createChatThread")
        return api.create_thread(str(in, "parentId"), str(in, "msgId"), str(in, "name"), r.convert(thread_json));
    if (cmd == "fetchJoinedChatThreads") return api.fetch_joined_threads(cursor, size, page);
    if (cmd == "fetchChatThreadsWithParentId" || cmd == "fetchJoinedChatThreadsWithParentId")
        return api.fetch_group_threads(str(in, "parentId"), cmd == "fetchJoinedChatThreadsWithParentId",
                                        cursor, size, page);
    if (cmd == "fetchLastMessageWithChatThreads")
        return api.fetch_last_messages(in.at("threadIds"), r.convert([](const ThreadLastMessages& msgs) {
            Json out = Json::object();
            for (const auto& [id, msg] : msgs) out[id] = thread_message(msg);
            return out;
        }));
    auto id = str(in, "threadId");
    if (cmd == "fetchChatThreadMember")
        return api.fetch_thread_members(id, cursor, size, r.convert([](const ThreadMemberPage& p) {
            return Json{{"list", p.items}, {"cursor", p.cursor}};
        }));
    if (cmd == "fetchChatThreadDetail") return api.fetch_thread_detail(id, r.convert(thread_json));
    if (cmd == "joinChatThread") return api.join_thread(id, r.convert(thread_json));
    if (cmd == "leaveChatThread") return api.leave_thread(id, r.done(true));
    if (cmd == "destroyChatThread") return api.destroy_thread(id, r.done(true));
    if (cmd == "updateChatThreadSubject") return api.update_thread_name(id, str(in, "name"), r.done(true));
    if (cmd == "removeMemberFromChatThread") return api.remove_thread_member(id, str(in, "memberId"), r.done(true));
    r.unsupported();
}
} // namespace bridge
