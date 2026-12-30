#include "bridge.h"
#include <set>

namespace bridge {
namespace {
using Text = const std::string&;

Json group(const Group& g) {
    const auto style = g.settings.style;
    return {{"groupId", g.id},
#ifdef IM_CPP_TEST_SUPPORT
            {"blockList", g.bans},
#endif
            {"name", g.subject}, {"desc", g.description}, {"owner", g.owner},
            {"avatarUrl", g.avatar}, {"announcement", g.announcement}, {"memberCount", g.member_count},
            {"adminList", g.admins}, {"memberList", g.members}, {"maxUserCount", g.settings.max_members},
            {"muteList", array_of(g.mutes, [](const GroupMute& m) { return m.username; })},
            {"messageBlocked", g.message_blocked}, {"isDisabled", g.disabled},
            {"isAllMemberMuted", g.all_muted}, {"permissionType", static_cast<int>(g.my_role) - 1},
            {"isMemberOnly", style != GroupStyle::public_join_open && style != GroupStyle::public_anonymous},
            {"isMemberAllowToInvite", style == GroupStyle::private_member_invite}, {"ext", g.settings.extension}};
}

#ifdef IM_CPP_TEST_SUPPORT
GroupCallback full_group(GroupManager&, Reply r) {
    // The test SDK retains the actual bans from this Core snapshot.
    return r.convert(group);
}
#else
// Group doesn't contain a block list. Query it for owner/admin snapshots instead
// of claiming it is empty. Don't escalate a member-only read to an admin request.
void block_list(GroupManager& api, Reply r, const std::string& id, Json snapshot,
                int page = 1, Strings blocked = {}) {
    constexpr int limit = 50;
    api.fetch_group_bans(id, page, limit,
        [&api, r, id, page, snapshot = std::move(snapshot), blocked = std::move(blocked)]
        (const Error& e, const Strings& items) mutable {
            if (e) return r.result(std::move(snapshot)); // leave the unavailable field absent
            if (items.size() == limit && blocked.size() >= limit &&
                std::equal(items.begin(), items.end(), blocked.end() - limit))
                return r.unsupported("repeated group block-list page");
            blocked.insert(blocked.end(), items.begin(), items.end());
            if (items.size() == limit)
                return block_list(api, r, id, std::move(snapshot), page + 1, std::move(blocked));
            snapshot["blockList"] = std::move(blocked);
            r.result(std::move(snapshot));
        });
}
GroupCallback full_group(GroupManager& api, Reply r) {
    return [&api, r](const Error& e, const Group& g) {
        if (e) return r.result(error_json(e));
        if (g.my_role == GroupMemberRole::owner || g.my_role == GroupMemberRole::admin)
            return block_list(api, r, g.id, group(g));
        r.result(group(g));
    };
}

#endif

Json shared_file(const GroupSharedFile& f) {
    return {{"fileId", f.file_id}, {"name", f.file_name}, {"owner", f.owner},
            {"createTime", f.created_ms}, {"fileSize", f.size_bytes}};
}

GroupCreateOptions creation(const Json& in) {
    GroupCreateOptions params;
    params.subject = in.value("groupName", "");
    params.members = in.value("inviteMembers", Strings{});
    params.description = in.value("desc", "");
    params.welcome_message = in.value("inviteReason", "");
    params.avatar = in.value("avatarUrl", "");
    const auto& opts = in.at("options");
    auto style = opts.value("style", 0);
    if (style < 0 || style > 3) style = 0; // GroupOptionsHelper.styleFromInt
    params.settings.style = static_cast<GroupStyle>(style);
    params.settings.invite_needs_confirm = opts.value("inviteNeedConfirm", false);
    params.settings.max_members = opts.value("maxCount", 200);
    params.settings.extension = opts.value("ext", "");
    return params;
}

void members_of(GroupManager& api, Reply r, std::shared_ptr<Group> g,
                std::shared_ptr<std::set<std::string>> cursors, const std::string& cursor = {}) {
    api.fetch_group_members(g->id, cursor, 100, [&api, r, g, cursors](const Error& e, const GroupMemberPage& p) {
        if (e) return r.result(error_json(e));
        g->members.insert(g->members.end(), p.items.begin(), p.items.end());
        if (p.cursor.empty()) return full_group(api, r)({}, *g);
        if (!cursors->insert(p.cursor).second) return r.unsupported("repeated group member cursor");
        members_of(api, r, g, cursors, p.cursor);
    });
}

class GroupEvents final : public GroupListener {
    // The test build retains the Core callback's original group name.
    void on_group_invitation_received(Text id, Text name, Text inviter, Text message) override {
        event("onInvitationReceivedFromGroup", {{"groupId", id}, {"groupName", name},
                                                 {"inviter", inviter}, {"reason", message}});
    }
    void on_group_invitation_accepted(Text id, Text user) override {
        // The Core acceptance callback has no reason, unlike the mobile event schema.
        event("onInvitationAcceptedFromGroup", {{"groupId", id}, {"invitee", user}, {"reason", ""}});
    }
    void on_group_invitation_declined(Text id, Text user, Text reason) override {
        event("onInvitationDeclinedFromGroup", {{"groupId", id}, {"invitee", user}, {"reason", reason}});
    }
    void on_group_auto_accept_invitation(Text id, Text inviter, Text message) override {
        event("onAutoAcceptInvitationFromGroup", {{"groupId", id}, {"inviter", inviter}, {"inviteMessage", message}});
    }
#ifdef IM_CPP_TEST_SUPPORT
    void on_group_left_with_name(Text id, Text name, GroupLeaveReason reason) override {
        event(reason == GroupLeaveReason::destroyed ? "onGroupDestroyed" : "onUserRemovedFromGroup",
              {{"groupId", id}, {"groupName", name}});
    }
    void on_group_application_with_name(Text id, Text name, Text applicant, Text reason) override {
        event("onRequestToJoinReceivedFromGroup", {{"groupId", id}, {"groupName", name},
              {"applicant", applicant}, {"reason", reason}});
    }
    void on_group_acceptance_with_name(Text id, Text name, Text owner) override {
        // Flutter's iOS GroupManagerWrapper serializes group.owner as "accepter".
        // This callback identifies the owner, not necessarily the approving admin.
        event("onRequestToJoinAcceptedFromGroup", {{"groupId", id}, {"groupName", name}, {"accepter", owner}});
    }
#else
    void on_group_left(Text id, GroupLeaveReason reason) override {
        event(reason == GroupLeaveReason::destroyed ? "onGroupDestroyed" : "onUserRemovedFromGroup", {{"groupId", id}});
    }
    void on_group_join_application_received(Text id, Text applicant, Text reason) override {
        event("onRequestToJoinReceivedFromGroup", {{"groupId", id}, {"applicant", applicant}, {"reason", reason}});
    }
    void on_group_join_application_accepted(Text id) override {
        event("onRequestToJoinAcceptedFromGroup", {{"groupId", id}});
    }
#endif
    void on_group_join_application_declined(Text id, Text applicant, Text decliner, Text reason) override {
        event("onRequestToJoinDeclinedFromGroup", {{"groupId", id}, {"applicant", applicant},
                                                   {"groupName", nullptr}, {"decliner", decliner}, {"reason", reason}});
    }
    void on_group_members_joined(Text id, const Strings& members) override {
        for (const auto& user : members)
            event("onMemberJoinedFromGroup", {{"groupId", id}, {"member", user}});
        event("onMembersJoinedFromGroup", {{"groupId", id}, {"userIds", members}});
    }
    void on_group_members_left(Text id, const Strings& members) override {
        for (const auto& user : members)
            event("onMemberExitedFromGroup", {{"groupId", id}, {"member", user}});
        event("onMembersExitedFromGroup", {{"groupId", id}, {"userIds", members}});
    }
    void on_group_disabled_changed(Text id, bool disabled) override {
        event("onDisableChanged", {{"groupId", id}, {"isDisable", disabled}});
    }
    void on_group_specification_snapshot(const Group& snapshot) override {
        auto data = group(snapshot);
        // EMGroup.fromJson().toJson() omits the native-only option fields.
        for (auto key : {"ext", "maxUserCount", "isMemberOnly", "isMemberAllowToInvite"})
            data.erase(key);
        for (auto key : {"memberList", "adminList", "blockList", "muteList"})
            if (data.contains(key) && data.at(key).empty()) data.erase(key);
        event("onSpecificationDidUpdate", {{"group", std::move(data)}});
    }
    void on_group_admin_added(Text id, Text admin) override {
        event("onAdminAddedFromGroup", {{"groupId", id}, {"admin", admin}});
    }
    void on_group_admin_removed(Text id, Text admin) override {
        event("onAdminRemovedFromGroup", {{"groupId", id}, {"admin", admin}});
    }
    void on_group_owner_changed(Text id, Text next, Text previous) override {
        event("onOwnerChangedFromGroup", {{"groupId", id}, {"newOwner", next}, {"oldOwner", previous}});
    }
    void on_group_members_muted(Text id, const Strings& members, int64_t expires) override {
        event("onMuteListAddedFromGroup", {{"groupId", id}, {"mutes", members}, {"muteExpire", expires}});
    }
    void on_group_members_unmuted(Text id, const Strings& members) override {
        event("onMuteListRemovedFromGroup", {{"groupId", id}, {"mutes", members}});
    }
    void on_group_all_muted_changed(Text id, bool muted) override {
        event("onAllGroupMemberMuteStateChanged", {{"groupId", id}, {"isAllMuted", muted}});
    }
    void on_group_announcement_changed(Text id, Text text) override {
        event("onAnnouncementChangedFromGroup", {{"groupId", id}, {"announcement", text}});
    }
    void on_group_whitelist_added(Text id, const Strings& members) override {
        event("onAllowListAddedFromGroup", {{"groupId", id}, {"members", members}});
    }
    void on_group_whitelist_removed(Text id, const Strings& members) override {
        event("onAllowListRemovedFromGroup", {{"groupId", id}, {"members", members}});
    }
    void on_group_shared_file_uploaded(Text id, const GroupSharedFile& file) override {
        event("onSharedFileAddedFromGroup", {{"groupId", id}, {"sharedFile", shared_file(file)}});
    }
    void on_group_shared_file_deleted(Text id, Text file) override {
        event("onSharedFileDeletedFromGroup", {{"groupId", id}, {"fileId", file}});
    }
    void on_group_member_attributes_changed(Text id, Text user, const std::map<std::string, std::string>& values,
                                             Text author) override {
        event("onAttributesChangedOfGroupMember", {{"groupId", id}, {"userId", user},
                                                    {"attributes", values}, {"operatorId", author}});
    }
};
} // namespace

std::unique_ptr<GroupListener> make_group_events() { return std::make_unique<GroupEvents>(); }

void Bridge::group_request(Text cmd, const Json& in, Reply r) {
    auto& api = sdk.group_manager();
    auto groups = r.convert([](const std::vector<Group>& values) { return array_of(values, group); });
    if (cmd == "createGroup") return api.create_group(creation(in), full_group(api, r));
    if (cmd == "getJoinedGroups") return api.get_groups(groups);
    if (cmd == "getJoinedGroupsFromServer") {
        if (in.value("pageNum", 0) || in.value("pageSize", 0) || in.value("needRole", false) ||
            in.value("needMemberCount", false)) {
#ifdef IM_CPP_TEST_SUPPORT
            return api.fetch_groups_page(in.value("pageNum", 0), in.value("pageSize", 0),
                                         in.value("needMemberCount", false), in.value("needRole", false), groups);
#else
            return r.unsupported("joined group paging requires the test SDK");
#endif
        }
        return api.fetch_groups_from_server(groups);
    }
    if (cmd == "fetchJoinedGroupCount") return api.fetch_my_groups_count(r.value());
    int page = in.value("pageNum", 1), size = in.value("pageSize", 20);
    auto cursor = in.contains("cursor") && !in.at("cursor").is_null() ? str(in, "cursor") : "";
    if (cmd == "getPublicGroupsFromServer") {
        auto done = r.convert([](const GroupPage& p) {
            return cursor_page(p, [](const Group& g) { return Json{{"groupId", g.id}, {"name", g.subject}}; });
        });
        // The Flutter command uses cursor paging even if pageNum is also present.
        return api.fetch_public_groups_page(cursor, size, done);
    }
    auto id = str(in, "groupId");
    if (id.empty() && cmd != "getGroupWithId")
        return r.invalid(NativeErrorCode::group_invalid_id, "Group ID is invalid");
    if (cmd == "getGroupWithId") return api.get_groups(r.convert([id](const std::vector<Group>& items) -> Json {
        for (const auto& g : items) if (g.id == id) return group(g);
        return nullptr;
    }));
    if (cmd == "getGroupSpecificationFromServer") {
        if (!in.value("fetchMembers", false)) return api.fetch_group(id, full_group(api, r));
        return api.fetch_group(id, [&api, r](const Error& e, Group g) {
            if (e) return r.result(error_json(e));
            g.members.clear();
            members_of(api, r, std::make_shared<Group>(std::move(g)), std::make_shared<std::set<std::string>>());
        });
    }
    if (cmd == "getGroupMemberListFromServer")
        return api.fetch_group_members(id, cursor, size, r.convert([](const GroupMemberPage& p) {
            return Json{{"list", p.items}, {"cursor", p.cursor}};
        }));
    if (cmd == "fetchGroupMembersInfo")
        return api.fetch_group_member_info(id, cursor, in.value("limit", 20), r.convert([](const GroupMemberInfoPage& p) {
            return cursor_page(p, [](const GroupMemberInfo& m) {
                Json member{{"userId", m.username}, {"memberId", m.username}, {"joinedTs", m.join_time_ms},
                            {"joinTime", m.join_time_ms}, {"namecard", m.namecard}, {"nickname", m.nickname},
                            {"avatarUrl", m.avatar_url}, {"role", int(m.role) - 1}};
                // Desktop has no Java toString(). Serialize the same native snapshot.
                member["string"] = member.dump();
                return member;
            });
        }));
    if (cmd == "getGroupBlockListFromServer") return api.fetch_group_bans(id, page, size, r.value());
    if (cmd == "getGroupMuteListFromServer")
        return api.fetch_group_mutes(id, page, size, r.convert([](const std::vector<GroupMute>& items) {
            Json values = Json::object();
            for (const auto& item : items) values[item.username] = item.expire_ms;
            return values;
        }));
    if (cmd == "getGroupWhiteListFromServer") return api.fetch_group_whitelist(id, r.value());
    if (cmd == "isMemberInWhiteListFromServer") return api.is_in_group_whitelist(id, r.value());
    if (cmd == "isMemberInGroupMuteList") return api.is_in_group_mute_list(id, r.value());
    if (cmd == "getGroupAnnouncementFromServer") return api.fetch_group_announcement(id, r.value());
    if (cmd == "updateGroupAnnouncement") return api.update_group_announcement(id, str(in, "announcement"), r.as(nullptr));
    if (cmd == "getGroupFileListFromServer")
        return api.fetch_group_shared_files(id, page, size, r.convert([](const std::vector<GroupSharedFile>& files) {
            return array_of(files, shared_file);
        }));
    if (cmd == "removeGroupSharedFile") return api.delete_group_shared_file(id, str(in, "fileId"), r.done(true));
    if (cmd == "uploadGroupSharedFile") {
        auto name = in.value("filePath", "");
        const auto path = std::filesystem::path(name).is_absolute() ? unavailable_path(name) :
                          asset_path(media, name.empty() ? "bigPic.jpg" : name);
        return api.upload_group_shared_file(id, path, {}, r.as(true));
    }
    if (cmd == "downloadGroupSharedFile") {
        // Never write the caller's absolute mobile path. Isolate downloads in this role's directory.
        auto dest = std::filesystem::current_path() / "downloads";
        std::filesystem::create_directories(dest);
        auto file = str(in, "fileId");
        if (file.empty() || file == "." || file == ".." || std::filesystem::path(file).filename() != file ||
            std::filesystem::is_symlink(dest) || std::filesystem::is_symlink(dest / file)) return r.unsupported();
        return api.download_group_shared_file(id, file, (dest / file).string(), {}, r.mobile_dispatch());
    }
    if (cmd == "joinPublicGroup") return api.join_public_group(id, r.as(nullptr));
    if (cmd == "requestToJoinPublicGroup") return api.apply_join_public_group(id, "", in.value("reason", ""), r.as(nullptr));
    if (cmd == "leaveGroup") return api.leave_group(id, r.done(true));
    if (cmd == "destroyGroup") return api.destroy_group(id, r.done(true));
    // GroupManagerWrapper reads only name and desc from the raw method channel.
    if (cmd == "updateGroupSubject") return api.change_group_subject(id, in.value("name", ""), r.as(nullptr));
    if (cmd == "updateDescription") return api.change_group_description(id, in.value("desc", ""), r.as(nullptr));
    if (cmd == "updateGroupAvatar") return api.change_group_avatar(id, str(in, "avatarUrl"), full_group(api, r));
    if (cmd == "updateGroupExt") return api.change_group_extension(id, str(in, "ext"), full_group(api, r));
    if (cmd == "updateGroupOwner") return api.transfer_group_owner(id, str(in, "owner"), full_group(api, r));
    if (cmd == "blockGroup") return api.block_group_message(id, r.as(nullptr));
    if (cmd == "unblockGroup") return api.unblock_group_message(id, r.as(nullptr));
    if (cmd == "addAdmin") return api.add_group_admin(id, str(in, "admin"), full_group(api, r));
    if (cmd == "removeAdmin") return api.remove_group_admin(id, str(in, "admin"), full_group(api, r));
    if (cmd == "muteAllMembers") return api.mute_all_group_members(id, full_group(api, r));
    if (cmd == "unMuteAllMembers") return api.unmute_all_group_members(id, full_group(api, r));
    if (cmd == "muteMembers") return api.mute_group_members(id, in.at("members"), in.value("duration", 0), full_group(api, r));
    if (cmd == "unMuteMembers") return api.unmute_group_members(id, in.at("members"), full_group(api, r));
    // Core uses addGroupMembers for group invites. The two Flutter requests
    // carry their invitation text under different keys.
    if (cmd == "addMembers" || cmd == "inviterUser")
        return api.add_group_members(id, in.at("members"), in.value(cmd == "inviterUser" ? "reason" : "welcome", ""),
                                     r.as(true));
    if (cmd == "removeMembers") return api.remove_group_members(id, in.at("members"), r.as(true));
    if (cmd == "addWhiteList") return api.add_group_whitelist_members(id, in.at("members"), r.as(true));
    if (cmd == "removeWhiteList") return api.remove_group_whitelist_members(id, in.at("members"), r.as(true));
    if (cmd == "blockMembers") return api.block_group_members(id, in.at("members"), in.value("reason", ""), r.as(true));
    if (cmd == "unblockMembers") return api.unblock_group_members(id, in.at("members"), r.as(true));
    if (cmd == "acceptInvitationFromGroup") return api.accept_group_invitation(id, str(in, "inviter"), full_group(api, r));
    if (cmd == "declineInvitationFromGroup")
        return api.decline_group_invitation(id, str(in, "inviter"), in.value("reason", ""), r.done());
    if (cmd == "acceptJoinApplication") return api.accept_join_application(id, str(in, "userId"), r.as(nullptr));
    if (cmd == "declineJoinApplication")
        return api.decline_join_application(id, str(in, "userId"), in.value("reason", ""), r.as(nullptr));
    auto user = in.value("userId", "");
    if (user.empty()) user = sdk.current_user();
    if (cmd == "fetchMemberAttributesFromGroup") return api.fetch_member_attributes(id, user, r.value());
    if (cmd == "fetchMembersAttributesFromGroup")
        return api.fetch_member_attributes(id, in.at("userIds"), in.value("keys", Strings{}), r.value());
    if (cmd == "setMemberAttributesFromGroup")
        return api.set_member_attributes(id, user, in.at("attributes"), r.done());
    if (cmd == "removeMemberAttributesFromGroup") {
        std::map<std::string, std::string> empty;
        for (const auto& key : in.at("keys").get<Strings>()) empty[key] = "";
        return api.set_member_attributes(id, user, empty, r.done());
    }
    r.unsupported();
}
} // namespace bridge
