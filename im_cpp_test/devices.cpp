#include "bridge.h"

namespace bridge {
namespace {
// The Dart bridge serializes enum names. The ordinals diverge between SDKs.
std::string operation(MultiDeviceOperation op) {
    using Op = MultiDeviceOperation;
    const char* name = "UnKnow";
    switch (op) {
    case Op::contact_removed: name = "CONTACT_REMOVE"; break;
    case Op::contact_accepted: name = "CONTACT_ACCEPT"; break;
    case Op::contact_declined: name = "CONTACT_DECLINE"; break;
    case Op::contact_banned: name = "CONTACT_BAN"; break;
    case Op::contact_allowed: name = "CONTACT_ALLOW"; break;
    case Op::group_created: name = "GROUP_CREATE"; break;
    case Op::group_destroyed: name = "GROUP_DESTROY"; break;
    case Op::group_joined: name = "GROUP_JOIN"; break;
    case Op::group_left: name = "GROUP_LEAVE"; break;
    case Op::group_applied: name = "GROUP_APPLY"; break;
    case Op::group_apply_accepted: name = "GROUP_APPLY_ACCEPT"; break;
    case Op::group_apply_declined: name = "GROUP_APPLY_DECLINE"; break;
    case Op::group_invited: name = "GROUP_INVITE"; break;
    case Op::group_invite_accepted: name = "GROUP_INVITE_ACCEPT"; break;
    case Op::group_invite_declined: name = "GROUP_INVITE_DECLINE"; break;
    case Op::group_kicked: name = "GROUP_KICK"; break;
    case Op::group_banned: name = "GROUP_BAN"; break;
    case Op::group_allowed: name = "GROUP_ALLOW"; break;
    case Op::group_blocked: name = "GROUP_BLOCK"; break;
    case Op::group_unblocked: name = "GROUP_UNBLOCK"; break;
    case Op::group_owner_assigned: name = "GROUP_ASSIGN_OWNER"; break;
    case Op::group_admin_added: name = "GROUP_ADD_ADMIN"; break;
    case Op::group_admin_removed: name = "GROUP_REMOVE_ADMIN"; break;
    case Op::group_muted: name = "GROUP_ADD_MUTE"; break;
    case Op::group_unmuted: name = "GROUP_REMOVE_MUTE"; break;
    case Op::group_whitelist_added: name = "GROUP_ADD_USER_ALLOW_LIST"; break;
    case Op::group_whitelist_removed: name = "GROUP_REMOVE_USER_ALLOW_LIST"; break;
    case Op::group_all_muted: name = "GROUP_ALL_BAN"; break;
    case Op::group_all_unmuted: name = "GROUP_REMOVE_ALL_BAN"; break;
    case Op::group_member_metadata_changed: name = "GROUP_MEMBER_ATTRIBUTES_CHANGED"; break;
    case Op::conversation_pinned: name = "CONVERSATION_PINNED"; break;
    case Op::conversation_unpinned: name = "CONVERSATION_UNPINNED"; break;
    case Op::conversation_deleted: name = "CONVERSATION_DELETE"; break;
    case Op::conversation_marked: name = "CONVERSATION_UPDATE_MARK"; break;
    case Op::conversation_mute_changed: name = "CONVERSATION_MUTE_INFO_CHANGED"; break;
    default: break;
    }
    return std::string("EMMultiDevicesEvent.") + name;
}
} // namespace

void Bridge::on_contact_event(MultiDeviceOperation op, const std::string& peer, const std::string& ext) {
    event("onContactEvent", {{"event", operation(op)}, {"userId", peer}, {"ext", ext}});
}
void Bridge::on_group_event(MultiDeviceOperation op, const std::string& group, const Strings& users) {
    event("onGroupEvent", {{"event", operation(op)}, {"groupId", group}, {"userIds", users}});
}
void Bridge::on_conversation_event(MultiDeviceOperation op, const std::string& id, ChatType type) {
    const auto* kind = type == ChatType::single ? "Chat" : type == ChatType::group ? "GroupChat" : "ChatRoom";
    event("onConversationEvent", {{"event", operation(op)}, {"conversationId", id},
                                  {"type", std::string("EMConversationType.") + kind}});
}
void Bridge::on_roam_messages_removed(const std::string& id, const std::string& device,
                                       const Strings&, int64_t) {
    event("onRemoteMessagesRemoved", {{"conversationId", id}, {"deviceId", device}});
}
void Bridge::on_login_from_other_device(const LoginExtensionInfo& info) {
    event("onUserDidLoginFromOtherDevice", {{"info", {{"deviceName", info.device_name}, {"ext", info.extension}}}});
}
void Bridge::on_forced_logout(const Error& e) {
    switch (e.native_code) {
    case NativeErrorCode::user_authentication_failed: return event("onUserAuthenticationFailed");
    case NativeErrorCode::app_active_number_reach_limitation: return event("onAppActiveNumberReachLimit");
    case NativeErrorCode::user_login_too_many_devices: return event("onUserDidLoginTooManyDevice");
    case NativeErrorCode::user_kicked_by_change_password: return event("onUserDidChangePassword");
    case NativeErrorCode::user_kicked_by_other_device: return event("onUserKickedByOtherDevice");
    default: break;
    }
}
} // namespace bridge
