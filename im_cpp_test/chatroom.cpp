#include "bridge.h"

namespace bridge {
namespace {
using Text = const std::string&;
using Fields = std::map<std::string, std::string>;

Json room(const Chatroom& item) {
    return {{"roomId", item.id}, {"name", item.subject}, {"desc", item.description}, {"owner", item.owner},
#ifdef IM_CPP_TEST_SUPPORT
            {"memberList", item.members}, {"adminList", item.admins}, {"blockList", item.bans},
            {"muteList", item.mutes}, {"announcement", item.announcement}, {"isInWhitelist", item.in_whitelist},
#endif
            {"memberCount", item.member_count}, {"maxUsers", item.max_members},
            {"isAllMemberMuted", item.all_muted}, {"permissionType", int(item.my_role) - 1},
            {"createTimestamp", item.created_ms}, {"muteExpireTimestamp", item.mute_until_ms}};
}

#ifdef IM_CPP_TEST_SUPPORT
ChatroomCallback joined_room(ChatroomManager&, Reply reply) {
    // Core's list membership is distinct from permission to bypass a mute.
    return reply.convert(room);
}
#else
ChatroomCallback joined_room(ChatroomManager& api, Reply reply) {
    return [&api, reply](const Error& error, const Chatroom& item) {
        if (error) return reply.result(error_json(error));
        api.is_in_chatroom_whitelist(item.id, [reply, snapshot = room(item)](const Error& e, bool allowed) mutable {
            // Do not infer membership from the chatroom role. Absent if not readable.
            if (!e) snapshot["isInWhitelist"] = allowed;
            reply.result(std::move(snapshot));
        });
    };
}

#endif

ChatroomMetaFailuresCallback failures(Reply r) {
    return [r](const Error& e, const std::map<std::string, Error>& rejected) {
        // EMResultCallBack exposes the error code but no detail string.
        if (e && rejected.empty()) {
            if (e.native_code) return r.invalid(e.native_code, "");
            return r.result(error_json(e));
        }
        Json out = Json::object();
        for (const auto& [key, failure] : rejected) out[key] = error_json(failure).at("code");
        r.result(std::move(out));
    };
}

class ChatroomEvents final : public ChatroomListener {
    Client& client;
public:
    explicit ChatroomEvents(Client& value) : client(value) {}
#ifdef IM_CPP_TEST_SUPPORT
    void on_chatroom_left_with_name(Text id, Text name, ChatroomLeaveReason reason) override {
        Json data{{"roomId", id}, {"roomName", name}};
        if (reason == ChatroomLeaveReason::destroyed) return event("onChatRoomDestroyed", std::move(data));
        data["participant"] = client.current_user();
        data["reason"] = reason == ChatroomLeaveReason::kicked_offline ? "LeaveReason.Offline" : "LeaveReason.Kicked";
        event("onRemovedFromChatRoom", std::move(data));
    }
    void on_chatroom_member_left_with_name(Text id, Text name, Text user) override {
        event("onMemberExitedFromChatRoom", {{"roomId", id}, {"roomName", name}, {"participant", user}});
    }
#endif
    void on_chatroom_left(Text id, ChatroomLeaveReason reason) override {
        event(reason == ChatroomLeaveReason::destroyed ? "onChatRoomDestroyed" : "onRemovedFromChatRoom",
              {{"roomId", id}});
    }
    void on_chatroom_member_joined(Text id, Text user, Text ext) override {
        event("onMemberJoinedFromChatRoom", {{"roomId", id}, {"participant", user}, {"ext", ext}});
    }
    void on_chatroom_member_left(Text id, Text user) override {
        event("onMemberExitedFromChatRoom", {{"roomId", id}, {"participant", user}});
    }
    void on_chatroom_members_muted(Text id, const Strings& members, int64_t) override {
        event("onMuteListAddedFromChatRoom", {{"roomId", id}, {"mutes", members}});
    }
    void on_chatroom_members_unmuted(Text id, const Strings& members) override {
        event("onMuteListRemovedFromChatRoom", {{"roomId", id}, {"mutes", members}});
    }
    void on_chatroom_all_muted_changed(Text id, bool muted) override {
        event("onAllChatRoomMemberMuteStateChanged", {{"roomId", id}, {"isAllMuted", muted}});
    }
    void on_chatroom_admin_added(Text id, Text admin) override {
        event("onAdminAddedFromChatRoom", {{"roomId", id}, {"admin", admin}});
    }
    void on_chatroom_admin_removed(Text id, Text admin) override {
        event("onAdminRemovedFromChatRoom", {{"roomId", id}, {"admin", admin}});
    }
    void on_chatroom_owner_changed(Text id, Text next, Text previous) override {
        event("onOwnerChangedFromChatRoom", {{"roomId", id}, {"newOwner", next}, {"oldOwner", previous}});
    }
    void on_chatroom_announcement_changed(Text id, Text text) override {
        event("onAnnouncementChangedFromChatRoom", {{"roomId", id}, {"announcement", text}});
    }
    void on_chatroom_specification_snapshot(const Chatroom& item) override {
        auto data = room(item);
        // A Dart getList() call maps an empty array to null in model callbacks.
        for (auto key : {"memberList", "adminList", "blockList", "muteList"})
            if (data.contains(key) && data.at(key).empty()) data.erase(key);
        event("onSpecificationChanged", {{"room", std::move(data)}});
    }
    void on_chatroom_whitelist_added(Text id, const Strings& members) override {
        event("onAllowListAddedFromChatRoom", {{"roomId", id}, {"members", members}});
    }
    void on_chatroom_whitelist_removed(Text id, const Strings& members) override {
        event("onAllowListRemovedFromChatRoom", {{"roomId", id}, {"members", members}});
    }
    void on_chatroom_attributes_updated(Text id, const Fields& updates, Text author) override {
        event("onAttributesUpdated", {{"roomId", id}, {"attributes", updates}, {"from", author}});
    }
    void on_chatroom_attributes_removed(Text id, const Strings& keys, Text author) override {
        event("onAttributesRemoved", {{"roomId", id}, {"removedKeys", keys}, {"from", author}});
    }
};
} // namespace

std::unique_ptr<ChatroomListener> make_chatroom_events(Client& client) {
    return std::make_unique<ChatroomEvents>(client);
}

void Bridge::chatroom_request(Text cmd, const Json& in, Reply r) {
    auto& api = sdk.chatroom_manager();
    int page = in.value("pageNum", 1), size = in.value("pageSize", 20);
    if (cmd == "createChatRoom") {
        ChatroomCreateOptions opts;
        opts.subject = str(in, "subject");
        opts.description = in.value("desc", "");
        opts.welcome_message = in.value("welcomeMsg", "");
        opts.members = in.value("members", Strings{});
        opts.max_members = in.value("maxUserCount", 200);
        opts.extension = in.value("ext", "");
        return api.create_chatroom(opts, joined_room(api, r));
    }
    if (cmd == "getAllChatRooms")
        return api.get_chatrooms(r.convert([](const std::vector<Chatroom>& items) { return array_of(items, room); }));
    if (cmd == "fetchPublicChatRoomsFromServer")
        return api.fetch_chatrooms_by_number(page, size, r.convert([](const ChatroomPage& p) {
            Json result{{"list", array_of(p.items, room)}};
#ifdef IM_CPP_TEST_SUPPORT
            result["count"] = p.count;
#endif
            return result;
        }));
    auto id = str(in, "roomId");
    const bool metadata = cmd == "setChatRoomAttributes" || cmd == "fetchChatRoomAttributes" ||
                          cmd == "removeChatRoomAttributes";
    if (id.empty() && !metadata && cmd != "leaveChatRoom" && cmd != "getChatRoom")
        return r.invalid(NativeErrorCode::chatroom_invalid_id, "Chat room ID is invalid");
    if (cmd == "joinChatRoom")
        return api.join_chatroom(id, in.value("ext", ""), in.value("leaveOtherRooms", false), joined_room(api, r));
    if (cmd == "leaveChatRoom") return api.leave_chatroom(id, r.mobile_dispatch());
    if (cmd == "destroyChatRoom") return api.destroy_chatroom(id, r.done(true));
    if (cmd == "fetchChatRoomInfoFromServer")
        return api.fetch_chatroom(id, in.value("fetchMembers", false), joined_room(api, r));
    if (cmd == "getChatRoom") return api.get_joined_chatroom(id, [r](const Error& e, const Chatroom& item) {
        if (e.code == ErrorCode::not_found) return r.result(nullptr);
        r.result(e ? error_json(e) : room(item));
    });
    if (cmd == "fetchChatRoomMembers")
        return api.fetch_chatroom_members(id, in.value("cursor", ""), size, r.convert([](const ChatroomMemberPage& p) {
            return Json{{"cursor", p.cursor}, {"list", p.items}};
        }));
    if (cmd == "changeChatRoomSubject") return api.change_chatroom_subject(id, str(in, "subject"), r.convert(room));
    if (cmd == "changeChatRoomDescription")
        return api.change_chatroom_description(id, str(in, "description"), r.convert(room));
    if (cmd == "changeChatRoomOwner")
        return api.transfer_chatroom_owner(id, str(in, "newOwner"), r.convert(room));
    if (cmd == "addChatRoomAdmin") return api.add_chatroom_admin(id, str(in, "admin"), r.convert(room));
    if (cmd == "removeChatRoomAdmin") return api.remove_chatroom_admin(id, str(in, "admin"), r.convert(room));
    if (cmd == "fetchChatRoomAnnouncement") return api.fetch_chatroom_announcement(id, r.value());
    if (cmd == "updateChatRoomAnnouncement")
        return api.update_chatroom_announcement(id, str(in, "announcement"), r.as(true));
    if (cmd == "muteAllChatRoomMembers") return api.mute_all_chatroom_members(id, r.as(nullptr));
    if (cmd == "unMuteAllChatRoomMembers") return api.unmute_all_chatroom_members(id, r.as(nullptr));
    if (cmd == "muteChatRoomMembers")
        return api.mute_chatroom_members(id, in.at("muteMembers"), in.at("duration"), r.convert(room));
    if (cmd == "unMuteChatRoomMembers") return api.unmute_chatroom_members(id, in.at("unMuteMembers"), r.convert(room));
    if (cmd == "fetchChatRoomMuteList")
        return api.fetch_chatroom_mutes(id, page, size, r.convert([](const std::vector<ChatroomMute>& mutes) {
            return array_of(mutes, [](const ChatroomMute& m) { return m.username; });
        }));
    if (cmd == "isMemberInChatRoomMuteList") return api.is_in_chatroom_mute_list(id, r.value());
    if (cmd == "addMembersToChatRoomWhiteList")
        return api.add_chatroom_whitelist_members(id, in.at("members"), r.as(nullptr));
    if (cmd == "removeMembersFromChatRoomWhiteList")
        return api.remove_chatroom_whitelist_members(id, in.at("members"), r.as(nullptr));
    if (cmd == "fetchChatRoomWhiteListFromServer") return api.fetch_chatroom_whitelist(id, r.value());
    if (cmd == "isMemberInChatRoomWhiteListFromServer") return api.is_in_chatroom_whitelist(id, r.value());
    if (cmd == "blockChatRoomMembers") return api.block_chatroom_members(id, in.at("members"), r.convert(room));
    if (cmd == "unBlockChatRoomMembers") return api.unblock_chatroom_members(id, in.at("members"), r.convert(room));
    if (cmd == "removeChatRoomMembers") return api.remove_chatroom_members(id, in.at("members"), r.convert(room));
    if (cmd == "fetchChatRoomBlockList") return api.fetch_chatroom_bans(id, page, size, r.value());
    if (cmd == "setChatRoomAttributes") {
        if (in.at("attributes").empty()) return r.invalid(NativeErrorCode::invalid_param, "");
        if (in.value("autoDelete", false)) return r.unsupported("Desktop doesn't support autoDelete");
        return api.add_chatroom_metadata(id, in.at("attributes"), in.value("forced", false), failures(r));
    }
    if (cmd == "fetchChatRoomAttributes")
        return api.fetch_chatroom_metadata(id, in.value("keys", Strings{}), r.value());
    if (cmd == "removeChatRoomAttributes") {
        if (in.at("keys").empty()) return r.invalid(NativeErrorCode::invalid_param, "");
        return api.remove_chatroom_metadata(id, in.at("keys"), in.value("forced", false), failures(r));
    }
    r.unsupported();
}
} // namespace bridge
