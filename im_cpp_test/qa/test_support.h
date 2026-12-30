#pragma once

// Installed only in the local Linux test build. This does not change the
// upstream checkout. Link the host only to the matching test SDK.
#include <emclient/client.h>

namespace emclient {

enum class TestOp {
    report_message, thread_conversation, clear_groups, change_app_id, change_app_key,
    conversation_ack, conversation, conversations_page, clear_messages, mark_all_read,
    compress_logs, login_extension, read_ack, delivery_ack, order_by_server_time,
    accept_friends, accept_groups, download_thumbnail, delete_on_group_exit,
    delete_on_room_exit, https_only, owner_may_leave, include_sent, imports_read,
    push_config, push_name, push_style, push_language, get_language, push_template,
    get_template, bind_token, inner_message, acknowledge_if_present, mark_read_if_present
};

struct TestRequest {
    TestOp op;
    std::string value{}, second{}, third{};
    int number = 0;
    int page_size = 0;
};

struct TestResult {
    std::string value;
    int number = 0;
    Message message;
    std::vector<Conversation> conversations;
};

enum class TestTransfer { big_image, inner_file, inner_thumbnail };

struct TestEvent {
    enum Kind { group_acks, sync_started, sync_finished, thread } kind;
    int operation = 0;
    std::string target{};
    std::vector<std::string> users{};
};

class TestListener {
public:
    virtual ~TestListener() = default;
    virtual void on_test_event(const TestEvent&) = 0;
};

class EMCLIENT_API TestSupport final {
public:
    static void request(Client&, TestRequest, std::function<void(Error, TestResult)>);
    static void download(Client&, std::string, TestTransfer, TransferProgress, SendCallback);
    static void add_listener(Client&, TestListener*);
    static void remove_listener(Client&, TestListener*);
};

} // namespace emclient
