// A single Desktop Client owns each process. Only the controller speaks to stdin.
#include "bridge.h"
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <future>
#include <iostream>
#include <mutex>
#include <unistd.h>

namespace bridge {
namespace {
FILE* protocol;
std::mutex output_lock;
}

void write_frame(const Json& frame) {
    const auto text = frame.dump() + '\n';
    std::lock_guard<std::mutex> lock(output_lock);
    if (std::fwrite(text.data(), 1, text.size(), protocol) != text.size() || std::fflush(protocol))
        std::_Exit(3);
}

void event(const std::string& name, Json data) {
    auto now = std::chrono::system_clock::now().time_since_epoch();
    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(now).count();
    write_frame({{"type", "event"}, {"eventType", name}, {"data", std::move(data)}, {"timestamp", ms}});
}

Json error_json(const Error& e) {
    // Preserve the native error. Wrapper-only errors get their own negative range.
    return {{"code", e.native_code ? e.native_code : -1000 - static_cast<int>(e.code)},
            {"description", e.message}};
}

void Reply::result(Json value) const {
    auto frame = header;
    frame["result"] = std::move(value);
    write_frame(frame);
}

void Reply::unsupported(const char* reason) const {
    auto frame = header;
    frame["bridgeError"] = true;
    frame["error"] = {{"code", -2000}, {"description", reason}};
    write_frame(frame);
}

void Bridge::start(const Json& input) {
    role = str(input, "role");
    if (role != "deviceA" && role != "deviceB") throw std::invalid_argument("role");
    media = input.value("mediaDirectory", "");
    Config config;
    config.app_key = str(input, "appKey");
    device_id = str(input, "deviceId");
    config.device_id = device_id;
    config.data_directory = str(input, "dataDirectory");
    config.log_directory = config.data_directory;
    config.enable_user_info = true;
    const bool sync_contacts = input.value("syncContacts", false);
    config.sync_contacts = sync_contacts;
    config.require_delivery_ack = true;
    config.require_read_ack = true;
    config.auto_accept_friend_requests = false;
    const bool dns_tls = input.value("dnsTls", false);
    if (dns_tls && input.contains("endpoint")) throw std::invalid_argument("conflicting routes");
    const std::string os_type = input.value("osType", "");
    const bool enable_lz4 = input.value("enableLz4", true);
    const bool request_deflate = input.value("requestDeflate", false);
#ifdef IM_CPP_TEST_SUPPORT
    config.dns_tls = dns_tls;
    if (!os_type.empty()) {
        if (os_type == "ios") config.os_type = 0;
        else if (os_type == "android") config.os_type = 1;
        else if (os_type == "linux") config.os_type = 2;
        else if (os_type == "macos" || os_type == "osx") config.os_type = 3;
        else if (os_type == "windows" || os_type == "mswin") config.os_type = 4;
        else if (os_type == "custom") config.os_type = 5;
        else if (os_type == "harmony") config.os_type = 6;
        else if (os_type == "other") config.os_type = 16;
        else throw std::invalid_argument("osType");
    }
    if (!enable_lz4) ::setenv("EMCLIENT_QA_DISABLE_LZ4", "1", 1);
    else ::unsetenv("EMCLIENT_QA_DISABLE_LZ4");
    if (request_deflate) ::setenv("EMCLIENT_QA_REQUEST_DEFLATE", "1", 1);
    else ::unsetenv("EMCLIENT_QA_REQUEST_DEFLATE");
#else
    if (dns_tls) {
        write_frame({{"type", "startupError"}, {"code", -2000}, {"feature", "dnsTls"}});
        throw std::invalid_argument("DNS TLS needs the QA SDK");
    }
    if (!os_type.empty() || !enable_lz4 || request_deflate) {
        write_frame({{"type", "startupError"}, {"code", -2000}, {"feature", "compressionQa"}});
        throw std::invalid_argument("Compression QA options need the QA SDK");
    }
#endif
    if (input.contains("endpoint")) {
        const auto& route = input.at("endpoint");
        auto transport = str(route, "transport");
        if (transport != "tcp" && transport != "websocket") throw std::invalid_argument("transport");
        config.endpoint = Endpoint{transport == "tcp" ? Transport::tcp : Transport::websocket,
                                   str(route, "host"), route.at("port").get<int>(),
                                   route.at("tls").get<bool>(), str(route, "restUrl")};
    }
    auto ready = std::make_shared<std::promise<Error>>();
    auto status = ready->get_future();
    sdk.initialize(std::move(config), [ready](Error e) { ready->set_value(std::move(e)); });
    if (status.wait_for(std::chrono::seconds(45)) != std::future_status::ready)
        throw std::runtime_error("SDK initialization timed out");
    if (auto e = status.get()) {
        write_frame({{"type", "startupError"}, {"code", error_json(e)["code"]}});
        throw std::runtime_error("SDK initialization failed");
    }
#ifdef IM_CPP_TEST_SUPPORT
    test_events = make_test_events();
    TestSupport::add_listener(sdk, test_events.get());
#endif
    sdk.reaction_manager().add_listener(this);
    sdk.presence_manager().add_listener(this);
    sdk.user_info_manager().add_listener(this);
    group_events = make_group_events();
    sdk.group_manager().add_listener(group_events.get());
    chatroom_events = make_chatroom_events(sdk);
    sdk.chatroom_manager().add_listener(chatroom_events.get());
    thread_events = make_thread_events();
    sdk.thread_manager().add_listener(thread_events.get());
    sdk.add_connection_listener(this);
    sdk.add_multi_device_listener(this);
    sdk.chat_manager().add_listener(this);
    sdk.contact_manager().add_listener(this);
    Json initialized{{"type", "ready"}, {"role", role}, {"pid", getpid()},
                     {"sdkVersion", Client::sdk_version()}, {"testSupport", false},
                     {"syncContacts", sync_contacts}, {"dnsTls", dns_tls}};
#ifdef IM_CPP_TEST_SUPPORT
    initialized["testSupport"] = true;
    initialized["osType"] = os_type.empty() ? "linux" : os_type;
    initialized["enableLz4"] = enable_lz4;
    initialized["requestDeflate"] = request_deflate;
#endif
    write_frame(initialized);
}

Bridge::~Bridge() {
#ifdef IM_CPP_TEST_SUPPORT
    if (test_events) TestSupport::remove_listener(sdk, test_events.get());
#endif
    sdk.reaction_manager().remove_listener(this);
    sdk.user_info_manager().remove_listener(this);
    sdk.presence_manager().remove_listener(this);
    if (group_events) sdk.group_manager().remove_listener(group_events.get());
    if (chatroom_events) sdk.chatroom_manager().remove_listener(chatroom_events.get());
    if (thread_events) sdk.thread_manager().remove_listener(thread_events.get());
    sdk.remove_multi_device_listener(this);
    sdk.remove_connection_listener(this);
    sdk.chat_manager().remove_listener(this);
    sdk.contact_manager().remove_listener(this);
    sdk.close();
}

void Bridge::request(const Json& request) {
    auto manager = str(request, "manager");
    auto cmd = str(request, "cmd");
    Reply reply{Json{{"manager", manager}, {"cmd", cmd}}};
    for (auto key : {"sequence", "id", "device", "type", "objId"})
        if (request.contains(key)) reply.header[key] = request.at(key);
    try {
        if (request.value("device", role) != role || request.value("type", "") == "event" ||
            request.contains("result") || request.contains("error") ||
            (!request.contains("sequence") && !request.contains("id")))
            return reply.unsupported("invalid request envelope");
        const auto info = request.contains("info") && !request.at("info").is_null()
                              ? request.at("info") : Json::object();
#ifdef IM_CPP_TEST_SUPPORT
        if (extended_request(manager, cmd, info, reply)) return;
#endif
        if (manager == "UserInfoManager") return profile_request(cmd, info, reply);
        if (manager == "PresenceManager") return presence_request(cmd, info, reply);
        if (manager == "GroupManager") return group_request(cmd, info, reply);
        if (manager == "ChatRoomManager") return chatroom_request(cmd, info, reply);
        if (manager == "ChatThreadManager") return thread_request(cmd, info, reply);
        if (manager == "PushManager") return push_request(cmd, info, reply);
        if (manager == "Client") return client_request(cmd, info, reply);
        if (manager == "ContactManager") return contact_request(cmd, info, reply);
        if (manager == "ConversationManager") return conversation_request(cmd, info, reply);
        if (manager == "MessageManager" && cmd == "groupAckCount")
            return sdk.chat_manager().get_message(str(info, "msgId"),
                                                  reply.convert([](const Message& m) { return m.group_ack_count; }));
        if (manager == "ChatManager") return chat_request(cmd, info, reply);
        reply.unsupported();
    } catch (const std::exception&) {
        reply.unsupported("invalid command arguments");
    }
}
} // namespace bridge

int main() {
    using namespace bridge;
    // Reserve a clean pipe before Core or its dependencies can print diagnostics.
    protocol = fdopen(dup(STDOUT_FILENO), "w");
    if (!protocol || dup2(STDERR_FILENO, STDOUT_FILENO) == -1) return 2;
    try {
        std::string line;
        if (!std::getline(std::cin, line)) return 2;
        Bridge bridge(Client::instance());
        bridge.start(Json::parse(line));
        while (std::getline(std::cin, line)) bridge.request(Json::parse(line));
    } catch (const std::exception&) {
        std::cerr << "Desktop host configuration, initialization or protocol failure\n";
        return 2;
    }
}
