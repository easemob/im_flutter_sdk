#include "client_internal.h"

namespace emclient {

void TestSupport::request(Client& client, TestRequest request, std::function<void(Error, TestResult)> callback) {
    // Allow app changes in the logged-out state. While logged in Core returns
    // its actual error without switching the account's app underneath it.
    bool session = true;
    if (request.op == TestOp::change_app_id || request.op == TestOp::change_app_key ||
        request.op == TestOp::compress_logs)
        session = client.is_logged_in();
    auto result = std::make_shared<TestResult>();
    client.impl_->queued_operation(session, {},
        [result, request = std::move(request)](detail::Backend& b) {
            return b.test_request(request, *result);
        }, [result, callback = std::move(callback)](Error error) {
            if (callback) callback(std::move(error), std::move(*result));
        });
}

void TestSupport::download(Client& client, std::string id, TestTransfer kind, TransferProgress progress,
                           SendCallback callback) {
    auto sink = client.impl_->progress_sink(std::move(progress));
    client.impl_->message_operation(std::move(id), "Login before downloading an attachment",
        "Session ended before downloading",
        [kind, sink = std::move(sink)](detail::Backend& b, const std::string& id, SendCallback complete) {
            b.test_download(id, kind, sink, std::move(complete));
        }, std::move(callback));
}

// Match the SDK's session_notices registration generation and lifetime rules.
void TestSupport::add_listener(Client& client, TestListener* listener) {
    if (!listener) return;
    auto& impl = *client.impl_;
    std::lock_guard<std::mutex> lock(impl.mutex);
    auto& registered = impl.listeners.test;
    for (const auto& entry : registered)
        if (entry.second == listener) return;
    registered.emplace(++impl.last_test_registration, listener);
}

void TestSupport::remove_listener(Client& client, TestListener* listener) {
    if (!listener) return;
    auto& impl = *client.impl_;
    std::unique_lock<std::mutex> lock(impl.mutex);
    auto& registered = impl.listeners.test;
    auto it = std::find_if(registered.begin(), registered.end(),
                           [listener](const auto& entry) { return entry.second == listener; });
    if (it != registered.end()) registered.erase(it);
    if (callback_depth > 0) return;
    impl.callbacks_idle.wait(lock, [&] {
        const auto& active = impl.active_listeners;
        return std::find(active.begin(), active.end(), listener) == active.end();
    });
}

} // namespace emclient
