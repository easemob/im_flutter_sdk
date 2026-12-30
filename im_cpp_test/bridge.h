#pragma once
#include <emclient/client.h>
#if __has_include(<emclient/test_support.h>)
#include <emclient/test_support.h>
#define IM_CPP_TEST_SUPPORT 1
#endif
#include <nlohmann/json.hpp>
#include <algorithm>
#include <filesystem>
#include <memory>
#include <type_traits>
#include <stdexcept>
#include <string>
#include <vector>

namespace bridge {
using namespace emclient;
using Json = nlohmann::json;
using Strings = std::vector<std::string>;

// Copy only correlation metadata into a callback. The request may contain a password.
void write_frame(const Json& frame);
void event(const std::string& name, Json data = Json::object());
Json error_json(const Error& error);

struct Reply {
    Json header;

    void result(Json value) const;
    void invalid(int code, const char* description) const {
        result({{"code", code}, {"description", description}});
    }
    void unsupported(const char* reason = "unsupported Desktop command or parameters") const;
    // The mobile leave method is void and the group download method only
    // acknowledges dispatch. Keep the actual completion separate for QA.
    Callback mobile_dispatch() const {
        return [r = *this](const Error& e) mutable {
            if (e && e.native_code <= 0) return r.result(error_json(e));
            r.header["nativeCompletionCode"] = e.native_code;
            r.result(true);
        };
    }
    Callback done(Json value = nullptr) const {
        return [r = *this, value = std::move(value)](const Error& e) {
            r.result(e ? error_json(e) : value);
        };
    }
    template<class F> auto convert(F convert_value) const {
        return [r = *this, convert_value](const Error& e, const auto& obj) {
            if (e) return r.result(error_json(e));
            try {
                r.result(convert_value(obj));
            } catch (const std::exception&) {
                r.unsupported("invalid SDK response");
            }
        };
    }
    auto as(Json value) const {
        return convert([value = std::move(value)](const auto&) { return value; });
    }
    auto value() const {
        return convert([](const auto& value) { return Json(value); });
    }
};

template<class Items, class F> Json array_of(const Items& items, F fn) {
    auto values = Json::array();
    for (const auto& item : items) values.push_back(fn(item));
    return values;
}

inline std::string str(const Json& obj, const char* field) {
    return obj.at(field).get<std::string>();
}

inline ChatType chat_type(int type) {
    if (type < 0 || type > 2) throw std::invalid_argument("unsupported chat type");
    return static_cast<ChatType>(type);
}

template<class Page, class Convert>
Json cursor_page(const Page& page, Convert convert) {
    return {{"cursor", page.cursor}, {"list", array_of(page.items, convert)}};
}

std::string unavailable_path(const std::string& device_path);
std::string asset_path(const std::filesystem::path& root, const std::string& name);
Message outgoing(const Json& info, bool typed, const std::filesystem::path& media);
// Native method replies retain all metadata. Flutter reserializes message
// callbacks and the sendMessageWithType builder with a different field set.
enum class MessageForm { native, callback, builder };
Json message_json(const Message&, MessageForm = MessageForm::native);
Json messages_json(const std::vector<Message>&);

std::unique_ptr<GroupListener> make_group_events();

std::unique_ptr<ChatroomListener> make_chatroom_events(Client&);

std::unique_ptr<ThreadListener> make_thread_events();

#ifdef IM_CPP_TEST_SUPPORT
std::unique_ptr<TestListener> make_test_events();
#endif

class Bridge : public ConnectionListener, public ChatListener, public ContactListener,
               public PresenceListener, public ReactionListener, public MultiDeviceListener,
               public UserInfoListener {
    Client& sdk;
    std::string role, device_id;
    std::filesystem::path media;

#ifdef IM_CPP_TEST_SUPPORT
    std::unique_ptr<TestListener> test_events;
    bool extended_request(const std::string&, const std::string&, const Json&, Reply);
    void extended_download(const std::string&, TestTransfer, Reply);
#endif
    void presence_request(const std::string&, const Json&, Reply);
    void push_request(const std::string&, const Json&, Reply);
    void on_user_info_updated(const UserInfoMap&) override;
    void profile_request(const std::string&, const Json&, Reply);
    void on_presence_updated(const std::vector<Presence>&) override;
    std::unique_ptr<GroupListener> group_events;
    void group_request(const std::string&, const Json&, Reply);
    std::unique_ptr<ChatroomListener> chatroom_events;
    void chatroom_request(const std::string&, const Json&, Reply);
    std::unique_ptr<ThreadListener> thread_events;
    void thread_request(const std::string&, const Json&, Reply);
    void client_request(const std::string&, const Json&, Reply);
    void conversation_request(const std::string&, const Json&, Reply);
    void message_request(const std::string&, const Json&, Reply);
    void on_reactions_changed(const std::vector<ReactionChange>&) override;
    void chat_query(const std::string&, const Json&, Reply);
    void on_conversation_read(const ConversationReadNotice&) override;
    void chat_request(const std::string&, const Json&, Reply);
    void contact_request(const std::string&, const Json&, Reply);
    void on_group_read_acks(const std::vector<GroupReadAck>&) override;
    void on_messages_recalled(const std::vector<RecallNotice>&) override;
    void on_message_edited(const Message&) override;
    void on_message_pin_changed(const MessagePinNotice&) override;
    void on_connection_changed(ConnectionState, const Error&) override;
    void on_login_from_other_device(const LoginExtensionInfo&) override;
    void on_forced_logout(const Error&) override;
    void on_contact_event(MultiDeviceOperation, const std::string&, const std::string&) override;
    void on_group_event(MultiDeviceOperation, const std::string&, const Strings&) override;
    void on_conversation_event(MultiDeviceOperation, const std::string&, ChatType) override;
    void on_roam_messages_removed(const std::string&, const std::string&, const Strings&, int64_t) override;
    void on_offline_message_sync_started() override { event("onOfflineMessageSyncStart"); }
    void on_offline_message_sync_finished() override { event("onOfflineMessageSyncFinish"); }
    void on_token_will_expire(const Error&) override { event("onTokenWillExpire"); }
    void on_token_did_expire(const Error&) override { event("onTokenDidExpire"); }
    void on_user_removed() override { event("onUserDidRemoveFromServer"); }
    void on_user_forbidden() override { event("onUserDidForbidByServer"); }
    void on_messages_received(const std::vector<Message>&) override;
    void on_commands_received(const std::vector<Message>&) override;
    void on_messages_delivered(const std::vector<Message>&) override;
    void on_messages_read(const std::vector<Message>&) override;
    void on_conversation_list_updated(const std::vector<Conversation>&) override {
        event("onConversationsUpdate");
    }
    void on_contact_added(const std::string& id) override;
    void on_contact_deleted(const std::string& id) override;
    void on_contact_invited(const std::string& id, const std::string& reason) override;
    void on_friend_request_accepted(const std::string& id) override;
    void on_friend_request_declined(const std::string& id) override;
public:
    explicit Bridge(Client& sdk) : sdk(sdk) {}
    ~Bridge();
    void start(const Json&);
    void request(const Json&);
};

} // namespace bridge
