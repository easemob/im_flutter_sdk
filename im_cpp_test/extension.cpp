#include "bridge.h"

#ifdef IM_CPP_TEST_SUPPORT
namespace bridge {
namespace {
using Op = TestOp;

class Events final : public TestListener {
    void on_test_event(const TestEvent& e) override {
        switch (e.kind) {
        case TestEvent::group_acks: return event("onReadAckForGroupMessageUpdated");
        case TestEvent::sync_started: return event("onFriendStartSync");
        case TestEvent::sync_finished: return event("onFriendSyncFinished");
        case TestEvent::thread:
            // The native operation numbers differ from the mobile enum order.
            static constexpr const char* names[] = {"CREATE", "DESTROY", "JOIN", "LEAVE", "UPDATE", "KICK"};
            if (e.operation < 40 || e.operation > 45) return;
            auto name = std::string("EMMultiDevicesEvent.CHAT_THREAD_") + names[e.operation - 40];
            return event("onChatThreadEvent", {{"event", name}, {"chatThreadId", e.target}, {"userIds", e.users}});
        }
    }
};

Json string_result(const TestResult& result) { return result.value; }
} // namespace

std::unique_ptr<TestListener> make_test_events() { return std::make_unique<Events>(); }

bool Bridge::extended_request(const std::string& manager, const std::string& cmd, const Json& in, Reply r) {
    auto call = [&](TestRequest req, auto done) {
        TestSupport::request(sdk, std::move(req), std::move(done));
        return true;
    };
    auto setting = [&](Op op, const char* key) {
        TestRequest req{op};
        req.number = in.at(key).get<bool>();
        return call(std::move(req), r.as(nullptr));
    };
    if (manager == "Client") {
        if (cmd == "compressLogs") return call({Op::compress_logs}, r.convert(string_result));
        if (cmd == "changeAppId" || cmd == "changeAppKey") {
            const bool is_key = cmd == "changeAppKey";
            auto value = str(in, is_key ? "appKey" : "appId");
            if (value.empty()) {
                r.result({{"code", 110}, {"description", is_key ? "appkey is null or empty" : "appId is null or empty"}});
                return true;
            }
            return call({is_key ? Op::change_app_key : Op::change_app_id, value}, r.as(true));
        }
        if (cmd == "updateLoginExtensionInfo")
            return call({Op::login_extension, str(in, "extension")}, r.as(nullptr));
        if (cmd == "updateRequireAckSetting") return setting(Op::read_ack, "requireAck");
        if (cmd == "updateDeliveryAckSetting") return setting(Op::delivery_ack, "requireDeliveryAck");
        if (cmd == "acceptInvitationAlways") return setting(Op::accept_friends, "acceptInvitationAlways");
        if (cmd == "updateAutoAcceptGroupInvitationSetting")
            return setting(Op::accept_groups, "autoAcceptGroupInvitation");
        if (cmd == "updateSortMessageByServerTimeSetting")
            return setting(Op::order_by_server_time, "sortMessageByServerTime");
        if (cmd == "updateAutoDownloadAttachmentThumbnailSetting")
            return setting(Op::download_thumbnail, "autoDownloadThumbnail");
        if (cmd == "updateDeleteMessagesWhenLeaveGroupSetting")
            return setting(Op::delete_on_group_exit, "deleteMessagesWhenLeaveGroup");
        if (cmd == "updateDeleteMessageWhenLeaveRoomSetting")
            return setting(Op::delete_on_room_exit, "deleteMessageWhenLeaveRoom");
        if (cmd == "updateUsingHttpsOnlySetting") return setting(Op::https_only, "usingHttpsOnly");
        if (cmd == "updateRoomOwnerCanLeaveSetting") return setting(Op::owner_may_leave, "roomOwnerCanLeave");
        if (cmd == "updateMessagesReceiveCallbackIncludeSendSetting") return setting(Op::include_sent, "includeSend");
        if (cmd == "updateRegradeMessagesSetting") return setting(Op::imports_read, "isRead");
    }
    const bool mark_read = manager == "ConversationManager" && cmd == "markMessageAsRead";
    const bool group_ack = manager == "ChatManager" && cmd == "ackGroupMessageRead";
    if (mark_read || group_ack || (manager == "ChatManager" && cmd == "ackMessageRead")) {
        if (mark_read && in.value("isThread", false)) return false;
        TestRequest req{mark_read ? Op::mark_read_if_present : Op::acknowledge_if_present, str(in, "msgId")};
        if (mark_read) {
            req.second = str(in, "convId");
            req.number = static_cast<int>(chat_type(in.value("type", 0)));
        } else if (group_ack) {
            req.number = static_cast<int>(ChatType::group);
            req.second = str(in, "group_id");
            req.third = in.value("content", "");
        }
        return call(std::move(req), [r](const Error& e, const TestResult& value) mutable {
            if (e) return r.result(error_json(e));
            if (!value.number) r.header["missingLocalMessage"] = true;
            r.result(true);
        });
    }
    if (manager == "GroupManager" && cmd == "clearAllGroupsFromDB")
        return call({Op::clear_groups}, r.as(nullptr));
    if (manager == "ChatManager") {
        if (cmd == "getThreadConversation")
            return call({Op::thread_conversation, str(in, "convId")}, r.convert([](const TestResult& v) {
                return Json{{"convId", v.value}, {"type", v.number}, {"isThread", true}};
            }));
        if (cmd == "reportMessage")
            return call({Op::report_message, str(in, "msgId"), str(in, "tag"), str(in, "reason")}, r.as(true));
        if (cmd == "downloadBigImage" || cmd == "downloadMessageAttachmentInCombine" ||
            cmd == "downloadMessageThumbnailInCombine") {
            auto kind = cmd == "downloadBigImage" ? TestTransfer::big_image :
                        cmd == "downloadMessageAttachmentInCombine" ? TestTransfer::inner_file :
                                                                    TestTransfer::inner_thumbnail;
            extended_download(str(in.at("message"), "msgId"), kind, r);
            return true;
        }
    }
    if (manager != "PushManager") return false;
    if (cmd == "getImPushConfigFromServer")
        return call({Op::push_config}, r.convert([](const TestResult& v) {
            return Json{{"displayName", v.value}, {"pushStyle", v.number}};
        }));
    if (cmd == "updatePushNickname") return call({Op::push_name, str(in, "nickname")}, r.as(true));
    if (cmd == "updateImPushStyle") {
        TestRequest req{Op::push_style};
        req.number = in.at("pushStyle").get<int>();
        return call(std::move(req), r.as(true));
    }
    if (cmd == "setPreferredNotificationLanguage") return call({Op::push_language, str(in, "code")}, r.as(nullptr));
    if (cmd == "fetchPreferredNotificationLanguage") return call({Op::get_language}, r.convert(string_result));
    if (cmd == "setPushTemplate") return call({Op::push_template, str(in, "pushTemplateName")}, r.as(nullptr));
    if (cmd == "getPushTemplate") return call({Op::get_template}, r.convert(string_result));
    if (cmd == "bindDeviceToken" || cmd == "updateFCMPushToken" || cmd == "updateHMSPushToken") {
        auto token = str(in, cmd == "bindDeviceToken" ? "deviceToken" : "token");
        auto name = in.value("notifierName", "");
        // The mobile FCM and explicit bind APIs require a notifier. HMS
        // accepts just a token. Let Core submit that request without inventing
        // a provider, and return the token only after the server accepts it.
        if (name.empty() && cmd != "updateHMSPushToken") {
            r.result({{"code", 110}, {"description", "Notifier name should not be empty!"}});
            return true;
        }
        return call({Op::bind_token, token, name}, r.as(cmd == "updateHMSPushToken" ? Json(token) : Json(nullptr)));
    }
    return false;
}
} // namespace bridge
#endif
