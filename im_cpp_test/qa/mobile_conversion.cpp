#include "message_conversion.h"
#include <stdexcept>

// Exercise the real Desktop/Core conversion without initializing any network client.
using namespace emclient;
using namespace emclient::detail;

namespace {
Message convert(const Message& input) {
    easemob::EMMessagePtr native;
    if (to_core_message(input, "alice", native) || !native)
        throw std::runtime_error("unexpected message conversion failure");
    return from_core_message(native);
}
void check(bool ok, const char* what) {
    if (!ok) throw std::runtime_error(what);
}
} // namespace

int main() {
    auto text = Message::text_message("bob", "hello");
    text.from = "unexpected";
    check(convert(text).from == "alice", "ordinary sender must be the authenticated account");
    text.raw_sender_for_test = "other";
    check(convert(text).from == "other", "Core must see the raw input for validation");
    auto image = Message::image_message("bob", "sample.jpg");
    const auto normal = convert(image);
    check(normal.status == MessageStatus::created, "ordinary initial state");
    check(std::get<ImageBody>(normal.body).file.download_status == DownloadStatus::succeeded,
          "ordinary local upload initial download status");
    image.flutter_builder = true;
    const auto built = convert(image);
    check(built.status == MessageStatus::sending, "Dart sets progress before native send");
    const auto& payload = std::get<ImageBody>(built.body);
    check(payload.file.download_status == DownloadStatus::pending, "Dart local media starts pending");
    check(payload.thumbnail.download_status == DownloadStatus::pending, "Dart thumbnail starts pending");
    auto voice = Message::voice_message("bob", "sample.mp3", 1);
    voice.flutter_builder = true;
    check(std::get<VoiceBody>(convert(voice).body).file.download_status == DownloadStatus::pending,
          "Dart voice starts pending");
}
