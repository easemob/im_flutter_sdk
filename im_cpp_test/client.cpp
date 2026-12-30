#include "bridge.h"

namespace bridge {
namespace {
Json contact(const Contact& c) {
    return {{"userId", c.username}, {"remark", c.remark}};
}
Json contacts(const std::vector<Contact>& items) { return array_of(items, contact); }

struct Setting {
    const char* command;
    const char* field;
    bool OptionsSnapshot::*member;
};
// The Desktop API exposes a snapshot, not runtime setters. Only an already
// effective setting can be acknowledged. Never report a change we didn't make.
constexpr Setting settings[] = {
    {"acceptInvitationAlways", "acceptInvitationAlways", &OptionsSnapshot::auto_accept_friend_requests},
    {"updateAutoAcceptGroupInvitationSetting", "autoAcceptGroupInvitation",
        &OptionsSnapshot::auto_accept_group_invitations},
    {"updateDeliveryAckSetting", "requireDeliveryAck", &OptionsSnapshot::require_delivery_ack},
    {"updateSortMessageByServerTimeSetting", "sortMessageByServerTime",
        &OptionsSnapshot::sort_messages_by_server_time},
    {"updateAutoDownloadAttachmentThumbnailSetting", "autoDownloadThumbnail",
        &OptionsSnapshot::auto_download_thumbnail},
    {"updateDeleteMessagesWhenLeaveGroupSetting", "deleteMessagesWhenLeaveGroup",
        &OptionsSnapshot::delete_messages_as_exit_group},
    {"updateDeleteMessageWhenLeaveRoomSetting", "deleteMessageWhenLeaveRoom",
        &OptionsSnapshot::delete_messages_as_exit_chat_room},
    {"updateUsingHttpsOnlySetting", "usingHttpsOnly", &OptionsSnapshot::using_https_only},
    {"updateRoomOwnerCanLeaveSetting", "roomOwnerCanLeave", &OptionsSnapshot::chat_room_owner_leave_allowed},
    {"updateMessagesReceiveCallbackIncludeSendSetting", "includeSend",
        &OptionsSnapshot::include_send_message_in_message_listener},
    {"updateRegradeMessagesSetting", "isRead", &OptionsSnapshot::regard_imported_messages_as_read},
};
} // namespace

void Bridge::client_request(const std::string& cmd, const Json& in, Reply r) {
    if (cmd == "startCallback") return r.result(nullptr); // registered before ready
    if (cmd == "getCurrentUser") return r.result(sdk.current_user());
    if (cmd == "isLoggedInBefore") return r.result(sdk.is_logged_in());
    if (cmd == "isConnected") return r.result(sdk.is_connected());
    if (cmd == "getCurrentDeviceId")
        return r.result({{"deviceUUID", device_id}, {"deviceName", ""}, {"resource", ""}});
    if (cmd == "init" && sdk.is_sdk_initialized()) {
        return sdk.get_options([key = str(in, "appKey"), r](const Error& e, const OptionsSnapshot& o) {
            if (e) return r.result(error_json(e));
            if (o.app_key != key) return r.unsupported("cannot change app key during the session");
            r.result(nullptr);
        });
    }
    if (cmd == "loginWithAgoraToken") {
        for (const auto* key : {"agora_token", "agoraToken", "token", "pwdOrToken"}) {
            if (!in.contains(key)) continue;
            auto name = str(in, "userId");
            auto token = str(in, key);
            if (name.empty() || token.empty())
                return r.invalid(NativeErrorCode::invalid_param, "username or token is null or empty!");
            return sdk.login_token(name, token, r.done(name));
        }
        return r.unsupported("missing token");
    }
    if (cmd == "login") {
        auto user = str(in, "userId");
        auto token = str(in, "pwdOrToken");
        auto finish = [this, r](const Error& e) {
            r.result(e ? error_json(e) : Json(sdk.current_user()));
        };
        if (in.value("isPassword", true)) return sdk.login_password(user, token, finish);
        return sdk.login_token(user, token, finish);
    }
    if (cmd == "logout" && !in.value("unbindToken", false)) return sdk.logout(r.done(true));
    if (cmd == "createAccount") {
        const auto name = str(in, "userId");
        if (name.empty()) return r.invalid(NativeErrorCode::user_illegal_argument, "illegal user name");
        return sdk.create_account(name, str(in, "password"), r.done(name));
    }
    if (cmd == "getToken") return sdk.get_token(in.value("fetchFromServer", false), r.value());
    if (cmd == "renewToken") {
        auto token = str(in, in.contains("agora_token") ? "agora_token" : "token");
        if (token.empty()) return r.invalid(NativeErrorCode::invalid_token, "New token is invalid");
        return sdk.renew_token(token, r.done());
    }
    if (cmd == "getLoggedInDevicesFromServer" || cmd == "kickAllDevices" || cmd == "kickDevice") {
        auto name = str(in, "userId");
        auto secret = str(in, in.contains("password") ? "password" : "token");
        auto password = in.value("isPwd", true);
        if (cmd == "getLoggedInDevicesFromServer") {
            auto devices = r.convert([](const std::vector<DeviceInfo>& devices) {
                return array_of(devices, [](const DeviceInfo& d) {
                    return Json{{"deviceUUID", d.device_uuid}, {"deviceName", d.device_name}, {"resource", d.resource}};
                });
            });
            if (password) return sdk.get_logged_in_devices(name, secret, devices);
            return sdk.get_logged_in_devices_with_token(name, secret, devices);
        }
        if (cmd == "kickDevice") {
            if (str(in, "resource").empty()) return r.invalid(NativeErrorCode::user_illegal_argument, "Invalid parameter");
            if (password) return sdk.kick_device(name, secret, str(in, "resource"), r.done());
            return sdk.kick_device_with_token(name, secret, str(in, "resource"), r.done());
        }
        if (password) return sdk.kick_all_devices(name, secret, r.done());
        return sdk.kick_all_devices_with_token(name, secret, r.done());
    }
    for (auto setting : settings) {
        if (cmd != setting.command) continue;
        auto enabled = in.at(setting.field).get<bool>();
        return sdk.get_options([r, setting, enabled](const Error& e, const OptionsSnapshot& o) {
            if (e) return r.result(error_json(e));
            if (o.*setting.member != enabled) return r.unsupported("Desktop option is read-only");
            r.result(nullptr);
        });
    }
    r.unsupported();
}

void Bridge::contact_request(const std::string& cmd, const Json& in, Reply r) {
    auto& contacts_api = sdk.contact_manager();
    if (cmd == "getAllContactsFromServer" || cmd == "fetchAllContactIds")
        return contacts_api.fetch_contacts_from_server(r.value());
    if (cmd == "getAllContactsFromDB" || cmd == "getAllContactIds")
        return contacts_api.get_contacts(r.value());
    if (cmd == "getBlockListFromServer") return contacts_api.fetch_blacklist_from_server(r.value());
    if (cmd == "getBlockListFromDB") return contacts_api.get_blacklist(r.value());
    if (cmd == "getSelfIdsOnOtherPlatform") return contacts_api.get_self_ids_on_other_platform(r.value());
    if (cmd == "getAllContacts") return contacts_api.get_all_contacts(r.convert(contacts));
    if (cmd == "fetchAllContacts") return contacts_api.fetch_all_contacts_from_server(r.convert(contacts));
    if (cmd == "fetchContacts")
        return contacts_api.fetch_contacts_page(in.at("pageSize"), in.value("cursor", ""),
            r.convert([](const ContactPage& p) { return Json{{"cursor", p.cursor}, {"list", contacts(p.items)}}; }));
    auto id = in.value("userId", "");
    if (cmd == "addContact") return contacts_api.invite_contact(id, in.value("reason", ""), r.done(id));
    if (cmd == "acceptInvitation") return contacts_api.accept_invitation(id, r.done(id));
    if (cmd == "declineInvitation") return contacts_api.decline_invitation(id, r.done(id));
    if (cmd == "deleteContact") return contacts_api.delete_contact(id, in.value("keepConversation", false), r.done(id));
    if (cmd == "setContactRemark") return contacts_api.set_contact_remark(id, str(in, "remark"), r.done());
    if (cmd == "getContact") return contacts_api.get_contact(id, [r](const Error& e, const Contact& c) {
        if (e.code == ErrorCode::not_found) return r.result(nullptr);
        r.result(e ? error_json(e) : contact(c));
    });
    if (cmd == "addUserToBlockList") return contacts_api.add_to_blacklist(id, r.done(id));
    if (cmd == "removeUserFromBlockList") return contacts_api.remove_from_blacklist(id, r.done(id));
    r.unsupported();
}

void Bridge::on_connection_changed(ConnectionState state, const Error&) {
    if (state == ConnectionState::connected) event("onConnected");
    if (state == ConnectionState::disconnected) event("onDisconnected");
}
void Bridge::on_contact_added(const std::string& id) { event("onContactAdded", {{"userId", id}}); }
void Bridge::on_contact_deleted(const std::string& id) { event("onContactDeleted", {{"userId", id}}); }
void Bridge::on_contact_invited(const std::string& id, const std::string& reason) {
    event("onContactInvited", {{"userId", id}, {"reason", reason}});
}
void Bridge::on_friend_request_accepted(const std::string& id) {
    event("onFriendRequestAccepted", {{"userId", id}});
}
void Bridge::on_friend_request_declined(const std::string& id) {
    event("onFriendRequestDeclined", {{"userId", id}});
}
} // namespace bridge
