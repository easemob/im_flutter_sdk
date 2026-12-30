// Fixture for emclient-linux #2491's private Backend seam. No external network or real accounts.
// Public Client, manager code, validation, state machine, work queue and callbacks come from the PR.
#include "backend.h"
#include "thread_backend.h"
#include <algorithm>
#include <atomic>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <mutex>
#include <thread>
#include <unistd.h>

namespace emclient {
std::string Client::sdk_version() { return "4.27.0-offline-wrapper"; }
namespace detail {
#include "defaults.inc"
namespace fs = std::filesystem;

Error write_log(const std::string&) { return {ErrorCode::internal_failure}; }

struct Offline final : Unsupported {
    fs::path lane;
    Callbacks events;
    std::string user;
    std::atomic<bool> stop{true};
    std::thread receiver;
    std::map<std::string, Message> local;
    std::mutex db;
    unsigned sequence = 0;
    Config settings;
    ~Offline() override { close(); }

    Error initialize(const Config& config, Callbacks cb) override {
#if __has_include(<emclient/test_support.h>)
        if (config.app_key == "offline#dns" && !config.endpoint && config.dns_tls && !config.device_id.empty())
            return {};
#endif
        if (config.app_key != "offline#bridge" || !config.endpoint ||
            config.endpoint->host != "127.0.0.1" || config.device_id.empty())
            return {ErrorCode::invalid_argument, 0, "offline fixture only"};
        lane = fs::path(config.data_directory).parent_path();
        settings = config;
        events = std::move(cb);
        return {};
    }
    Error login(const std::string& name, const std::string& password, bool) override {
        if (password != "1" || name.empty() || name.find_first_not_of(
                "abcdefghijklmnopqrstuvwxyz0123456789") != std::string::npos)
            return {ErrorCode::core_failure, 202, "offline rejected"};
        user = name;
        stop = false;
        fs::create_directories(lane / user);
        events.connection_changed(ConnectionState::connected, {}, {});
        receiver = std::thread([this] {
            while (!stop) {
                receive();
                std::this_thread::sleep_for(std::chrono::milliseconds(10));
            }
        });
        return {};
    }
    void receive() {
        for (const auto& entry : fs::directory_iterator(lane / user)) {
            if (entry.path().extension() == ".notice") {
                std::string peer, reason, op;
                std::ifstream in(entry.path());
                if (!(in >> op >> peer >> std::quoted(reason))) continue;
                fs::remove(entry.path());
                using Kind = ContactEvent::Kind;
                if (op == "group") {
                    GroupEvent invite;
                    if (!(in >> invite.group_id)) continue;
                    invite.username = peer;
                    invite.text = reason;
                    invite.kind = settings.auto_accept_group_invitations
                        ? GroupEvent::Kind::invite_auto_accepted : GroupEvent::Kind::invited;
                    events.group_event(invite);
                }
                if (op == "invite") events.contact_event({Kind::invited, peer, reason});
                if (op == "accept") {
                    events.contact_event({Kind::accepted, peer});
                    events.contact_event({Kind::added, peer});
                }
                if (op == "decline") events.contact_event({Kind::declined, peer});
                if (op == "delete") events.contact_event({Kind::deleted, peer});
                continue;
            }
            if (entry.path().extension() != ".msg") continue;
            std::string from, text, id;
            bool command = false, online = false;
            std::ifstream in(entry.path());
            if (!(in >> std::quoted(from) >> std::quoted(text) >> std::quoted(id) >> command >> online)) continue;
            fs::remove(entry.path());
            auto msg = command ? Message::command_message(user, text, {}, online) : Message::text_message(user, text);
            msg.from = from;
            msg.id = id;
            msg.conversation_id = from;
            msg.timestamp_ms = std::chrono::duration_cast<std::chrono::milliseconds>(
                std::chrono::system_clock::now().time_since_epoch()).count();
            msg.direction = MessageDirection::incoming;
            msg.status = MessageStatus::succeeded;
            msg.delivery_acknowledged = true;
            save(msg);
            if (command) events.commands_received({msg});
            else events.messages_received({msg});
        }
    }
    Error logout() override {
        stop = true;
        if (receiver.joinable()) receiver.join();
        user.clear();
        return {};
    }
    void close() noexcept override { logout(); }
    Error get_options(OptionsSnapshot& options) override {
        options.app_key = settings.app_key;
        options.require_delivery_ack = settings.require_delivery_ack;
        options.auto_accept_friend_requests = settings.auto_accept_friend_requests;
        options.auto_accept_group_invitations = settings.auto_accept_group_invitations;
        return {};
    }
    std::map<std::string, std::string> remarks;
    bool peer_exists(const std::string& peer) const {
        return !peer.empty() && peer != user && peer.find_first_not_of("abcdefghijklmnopqrstuvwxyz0123456789")
            == std::string::npos && fs::is_directory(lane / peer);
    }
    fs::path friendship(const std::string& peer) const {
        return lane / (std::min(user, peer) + "-" + std::max(user, peer) + ".friend");
    }
    void notice(const std::string& peer, const std::string& op, const std::string& reason = {},
                const std::string& group = {}) {
        auto key = std::to_string(getpid()) + "-" + std::to_string(++sequence);
        auto temp = lane / peer / (key + ".tmp");
        std::ofstream(temp) << op << ' ' << user << ' ' << std::quoted(reason) << ' ' << group;
        fs::rename(temp, lane / peer / (key + ".notice"));
    }
    Error invite_contact(const std::string& peer, const std::string& reason) override {
        if (peer.empty()) return {ErrorCode::core_failure, 5678, "empty contact"};
        if (!peer_exists(peer)) return {ErrorCode::not_found};
        std::ofstream(lane / peer / (user + ".invite")) << reason;
        notice(peer, "invite", reason);
        return {};
    }
    Error accept_invitation(const std::string& peer) override {
        if (!peer_exists(peer) || !fs::remove(lane / user / (peer + ".invite"))) return {ErrorCode::not_found};
        std::ofstream(friendship(peer)) << "accepted";
        notice(peer, "accept");
        events.contact_event({ContactEvent::Kind::added, peer});
        UserInfo other, stranger;
        other.user_id = peer;
        stranger.user_id = "teststranger";
        events.user_info_updated({{peer, other}, {stranger.user_id, stranger}});
        return {};
    }
    Error decline_invitation(const std::string& peer) override {
        if (!peer_exists(peer)) return {ErrorCode::not_found};
        if (fs::remove(lane / user / (peer + ".invite"))) notice(peer, "decline");
        return {};
    }
    Error delete_contact(const std::string& peer, bool keep) override {
        if (!peer_exists(peer)) return {ErrorCode::not_found};
        if (fs::remove(friendship(peer))) {
            notice(peer, "delete");
            events.contact_event({ContactEvent::Kind::deleted, peer});
        }
        if (!keep) return remove_conversation(peer, true);
        return {};
    }
    Error fetch_blacklist_from_server(std::vector<std::string>& out) override {
        out.clear();
        return {};
    }
    Error get_contact(const std::string& peer, Contact& out) override {
        if (!peer_exists(peer) || !fs::exists(friendship(peer))) return {ErrorCode::not_found};
        out.username = peer;
        out.remark = remarks[peer];
        return {};
    }
    Error set_contact_remark(const std::string& peer, const std::string& remark) override {
        if (!peer_exists(peer) || !fs::exists(friendship(peer))) return {ErrorCode::not_found};
        remarks[peer] = remark;
        return {};
    }
    Error get_contacts(std::vector<std::string>& ids) override { return fetch_contacts_from_server(ids); }
#if __has_include(<emclient/test_support.h>)
    Error test_request(const TestRequest& input, TestResult&) override {
        if (input.op == TestOp::mark_all_read && input.value == "read-me" && input.number == 1)
            return {};
        if (input.op == TestOp::acknowledge_if_present || input.op == TestOp::mark_read_if_present) {
            if (input.value == "absent") return {};
            return {ErrorCode::core_failure, 5678, "offline failure"};
        }
        if (input.op == TestOp::bind_token && input.second.empty()) {
            if (input.value == "accepted") return {};
            return {ErrorCode::core_failure, 5678, "offline token rejected by native backend"};
        }
        if (input.op == TestOp::report_message && input.value == "m" && input.second == "t" && input.third == "r")
            return {ErrorCode::core_failure, 5678, "deliberate offline native error"};
        return {ErrorCode::internal_failure, 0, "offline test operation not provided"};
    }
    void extension_events() {
        events.test_event({TestEvent::sync_started});
        events.test_event({TestEvent::sync_finished});
        events.test_event({TestEvent::group_acks});
        RecallNotice recall;
        recall.message_id = "gone";
        recall.conversation_id = "room42";
        recall.recalled_by = "owner";
        events.messages_recalled({recall});
        for (int op = 40; op <= 45; ++op)
            events.test_event({TestEvent::thread, op, "thread01", {"peer"}});
        events.test_event({TestEvent::thread, 99, "unknown", {}});
        GroupEvent invitation;
        invitation.kind = GroupEvent::Kind::invite_accepted;
        invitation.group_id = "room42";
        invitation.username = "peer";
        events.group_event(invitation);
        GroupEvent leave;
        leave.kind = GroupEvent::Kind::left;
        leave.group_id = "old";
        leave.group_name = "before deletion";
        leave.leave_reason = GroupLeaveReason::destroyed;
        events.group_event(leave);
        GroupEvent accepted;
        accepted.kind = GroupEvent::Kind::join_application_accepted;
        accepted.group_id = "room42";
        accepted.group_name = "new";
        accepted.actor = "owner";
        events.group_event(accepted);
        auto spec = std::make_shared<Group>();
        spec->id = "room42";
        spec->subject = "current";
        spec->admins = {"helper"};
        GroupEvent updated;
        updated.kind = GroupEvent::Kind::specification_changed;
        updated.specification = spec;
        events.group_event(updated);
        auto room = std::make_shared<Chatroom>();
        room->id = "room";
        room->members = {"member"};
        ChatroomEvent room_event;
        room_event.kind = ChatroomEvent::Kind::specification_changed;
        room_event.specification = room;
        events.chatroom_event(room_event);
        ChatroomEvent exit;
        exit.kind = ChatroomEvent::Kind::member_left;
        exit.chatroom_id = "room";
        exit.subject = "topic";
        exit.username = "peer";
        events.chatroom_event(exit);
    }
#endif
    Error fetch_contacts_from_server(std::vector<std::string>& ids) override {
        if (user == "testmulti") {
#if __has_include(<emclient/test_support.h>)
            if (settings.sync_contacts) extension_events();
#endif
            GroupEvent g;
            g.group_id = "123";
            g.usernames = {"test3"};
            g.kind = GroupEvent::Kind::members_joined;
            events.group_event(g);
            g.kind = GroupEvent::Kind::members_left;
            events.group_event(g);
            g.kind = GroupEvent::Kind::disabled_changed;
            g.flag = true;
            events.group_event(g);
            g.kind = GroupEvent::Kind::specification_changed;
            auto snapshot = std::make_shared<Group>();
            snapshot->id = g.group_id;
            snapshot->subject = "changed";
            g.specification = snapshot;
            events.group_event(g);
            ThreadEvent thread;
            thread.operation = "update_msg";
            thread.thread.id = "sub1";
            thread.thread.parent_id = "123";
            thread.thread.last_message = Message::text_message("sub1", "latest", ChatType::group);
            thread.thread.last_message->conversation_id = "sub1";
            thread.thread.last_message->id = "last1";
            events.thread_event(thread);
            using Kind = MultiDeviceEventKind;
            using Op = MultiDeviceOperation;
            events.multi_device_event({Kind::contact, Op::contact_accepted, "test3", "notice"});
            events.multi_device_event({Kind::group, Op::group_admin_added, "123", {}, {"test3"}});
            events.multi_device_event({Kind::conversation, Op::conversation_pinned, "123", {}, {}, ChatType::group});
            MultiDeviceEvent removed;
            removed.kind = Kind::roam_delete;
            removed.target = "123";
            removed.device_id = "remote";
            events.multi_device_event(removed);
        }
        for (const auto& entry : fs::directory_iterator(lane)) {
            std::string peer = entry.path().filename();
            if (peer_exists(peer) && fs::exists(friendship(peer)))
                ids.push_back(peer);
        }
        return {};
    }
    using Strings = std::vector<std::string>;
    std::map<std::string, Strings> bans;
    Error fetch_group_bans(const std::string& id, int page, int size, Strings& out) override {
        if (!groups.count(id)) return {ErrorCode::not_found};
        const auto& list = bans[id];
        int start = (page - 1) * size;
        for (int i = start; i < (int)list.size() && i < start + size; ++i) out.push_back(list[i]);
        return {};
    }
    Error block_group_members(const std::string& id, const Strings& names, const std::string&, Group& out) override {
        if (auto error = fetch_group(id, out)) return error;
        bans[id].insert(bans[id].end(), names.begin(), names.end());
        return {};
    }
    std::map<std::string, Group> groups;
    Error create_group(const GroupCreateOptions& options, Group& result) override {
        result.id = std::to_string(getpid()) + std::to_string(++sequence);
        result.subject = options.subject;
        result.description = options.description;
        result.settings = options.settings;
        result.members = options.members;
        result.owner = user;
        result.member_count = 1 + result.members.size();
        result.my_role = GroupMemberRole::owner;
        groups[result.id] = result;
        return {};
    }
    Error change_group_subject(const std::string& id, const std::string& subject, Group& out) override {
        groups[id].id = id;
        groups[id].subject = subject;
        out = groups[id];
        return {};
    }
    Error change_group_description(const std::string& id, const std::string& description, Group& out) override {
        groups[id].id = id;
        groups[id].description = description;
        out = groups[id];
        return {};
    }
    Error fetch_group_member_info(const std::string&, const std::string&, int, GroupMemberInfoPage& out) override {
        out.items.push_back({"peer", 777, GroupMemberRole::member, "alias", "nickname-value", "avatar-value"});
        return {};
    }
    Error transfer_group_owner(const std::string&, const std::string& target, Group&) override {
        return {ErrorCode::core_failure, target.empty() ? 5678 : 9000, "owner"};
    }
    Error fetch_contacts_page(int size, const std::string&, ContactPage&) override {
        return {ErrorCode::core_failure, size == -1 ? 5678 : 9000, "page"};
    }
    Error remove_chatroom_metadata(const std::string&, const Strings&, bool, std::map<std::string, Error>&) override {
        return {ErrorCode::core_failure, 5678, "native error"};
    }
    Error leave_chatroom(const std::string& id) override {
        if (id == "unavailable") return {ErrorCode::internal_failure};
        return {ErrorCode::core_failure, 5678, "native error"};
    }
    Error download_group_shared_file(const std::string&, const std::string&, const std::string&,
                                     const std::function<void(int)>&) override {
        return {ErrorCode::core_failure, 5678, "native error"};
    }
    Error get_groups(std::vector<Group>& out) override {
        for (const auto& [id, group] : groups) out.push_back(group);
        return {};
    }
    Error fetch_groups_from_server(std::vector<Group>& out) override { return get_groups(out); }
    Error fetch_group(const std::string& id, Group& out) override {
        if (!groups.count(id)) return {ErrorCode::not_found};
        out = groups.at(id);
        return {};
    }
    Error add_group_members(const std::string& id, const Strings& names, const std::string& reason, Group& out) override {
        if (auto error = fetch_group(id, out)) return error;
        for (const auto& name : names) if (!peer_exists(name)) return {ErrorCode::not_found};
        for (const auto& name : names) {
            if (std::find(out.members.begin(), out.members.end(), name) != out.members.end()) continue;
            out.members.push_back(name);
            notice(name, "group", reason, id);
            GroupEvent joined;
            joined.kind = GroupEvent::Kind::members_joined;
            joined.group_id = id;
            joined.usernames = {name};
            events.group_event(joined);
        }
        out.member_count = 1 + out.members.size();
        groups.at(id) = out;
        return {};
    }
    Error fetch_group_members(const std::string& id, const std::string& cursor, int size,
                              GroupMemberPage& out) override {
        if (!groups.count(id)) return {ErrorCode::not_found};
        const auto& members = groups.at(id).members;
        if (size <= 0 || cursor.find_first_not_of("0123456789") != std::string::npos || cursor.size() > 9)
            return {ErrorCode::invalid_argument};
        const auto first = cursor.empty() ? 0UL : std::stoul(cursor);
        if (first > members.size()) return {ErrorCode::invalid_argument};
        const auto last = std::min(members.size(), first + size);
        out.items.assign(members.begin() + first, members.begin() + last);
        out.cursor = last < members.size() ? std::to_string(last) : "";
        return {};
    }
    Error update_group_announcement(const std::string& id, const std::string& text, Group& out) override {
        if (!groups.count(id)) return {ErrorCode::not_found};
        groups.at(id).announcement = text;
        out = groups.at(id);
        GroupEvent notice;
        notice.kind = GroupEvent::Kind::announcement_changed;
        notice.group_id = id;
        notice.text = text;
        events.group_event(notice);
        return {};
    }
    Error fetch_group_announcement(const std::string& id, std::string& text) override {
        if (!groups.count(id)) return {ErrorCode::not_found};
        text = groups.at(id).announcement;
        return {};
    }
    Error destroy_group(const std::string& id) override {
        if (!groups.erase(id)) return {ErrorCode::not_found};
        return {};
    }
    using Fields = std::map<std::string, std::string>;
    std::map<std::string, Chatroom> rooms;
    std::map<std::string, Fields> attributes;
    Error create_chatroom(const ChatroomCreateOptions& options, Chatroom& out) override {
        out.id = std::to_string(getpid()) + std::to_string(++sequence);
        out.subject = options.subject;
        out.owner = user;
        out.my_role = ChatroomMemberRole::owner;
        out.max_members = options.max_members;
        out.member_count = 1;
        rooms[out.id] = out;
        return {};
    }
    Error destroy_chatroom(const std::string& id) override {
        if (!rooms.erase(id)) return {ErrorCode::not_found};
        return {};
    }
    Error is_in_chatroom_whitelist(const std::string& id, bool& out) override {
        if (!rooms.count(id)) return {ErrorCode::not_found};
        out = false;
        return {};
    }
    Error add_chatroom_metadata(const std::string& id, const Fields& data, bool,
                                std::map<std::string, Error>&) override {
        if (id.empty()) return {ErrorCode::core_failure, 5678, "native error"};
        if (!rooms.count(id)) return {ErrorCode::not_found};
        for (const auto& [k,v] : data) attributes[id][k] = v;
        ChatroomEvent notice;
        notice.kind = ChatroomEvent::Kind::attributes_changed;
        notice.chatroom_id = id;
        notice.actor = user;
        notice.username = user;
        notice.attributes = data;
        events.chatroom_event(notice);
        return {};
    }
    Error fetch_chatroom_metadata(const std::string& id, const Strings& keys, Fields& out) override {
        if (!rooms.count(id)) return {ErrorCode::not_found};
        for (const auto& k : keys) if (attributes[id].count(k)) out[k] = attributes[id].at(k);
        return {};
    }
    using Modes = std::map<std::string, SilentModeItem>;
    Modes modes;
    Error set_silent_mode_for_conversation(const std::string& id, ChatType type,
                                          const SilentModeParam& param, SilentModeItem& out) override {
        if (param.kind != SilentModeKind::remind_type) return {ErrorCode::internal_failure};
        out.conversation_id = id;
        out.conversation_type = type;
        out.remind_type = param.remind_type;
        modes[id] = out;
        return {};
    }
    Error set_silent_mode_for_all(const SilentModeParam& param, SilentModeItem& out) override {
        return set_silent_mode_for_conversation(user, ChatType::single, param, out);
    }
    Error get_silent_mode_for_conversation(const std::string& id, ChatType, SilentModeItem& out) override {
        if (!modes.count(id)) return {ErrorCode::not_found};
        out = modes.at(id);
        return {};
    }
    Error get_silent_mode_for_all(SilentModeItem& out) override {
        return get_silent_mode_for_conversation(user, ChatType::single, out);
    }
    Error get_silent_modes_for_conversations(const Strings& users, const Strings& group_ids, Modes& out) override {
        for (const auto& id : users) if (modes.count(id)) out[id] = modes.at(id);
        for (const auto& id : group_ids) if (modes.count(id)) out[id] = modes.at(id);
        return {};
    }
    UserInfo profile;
    Error update_own_user_info_typed(const UserInfo& input, UserInfo& out) override {
        if (input.nickname == "rejected") return {ErrorCode::core_failure, 5678, "profile rejected"};
        profile = input;
        profile.user_id = user;
        out = profile;
        if (input.nickname == "only-name") {
            // Some backends return merged values from the previous profile.
            out.gender = 1;
            out.mail = "old";
        }
        return {};
    }
    Error update_own_user_info_field(UserInfoField field, const std::string& value, UserInfo& out) override {
        if (field != UserInfoField::nickname) return {ErrorCode::internal_failure};
        profile.nickname = value;
        profile.user_id = user;
        out = profile;
        return {};
    }
    Error fetch_user_info(const std::vector<std::string>& ids, const std::vector<UserInfoField>& fields,
                          UserInfoMap& out) override {
        for (const auto& id : ids) {
            if (id != user) continue;
            auto& item = out[id];
            item.user_id = user;
            for (auto field : fields) {
                if (field == UserInfoField::nickname) item.nickname = profile.nickname;
                if (field == UserInfoField::mail) item.mail = profile.mail;
                if (field == UserInfoField::phone) item.phone = profile.phone;
                if (field == UserInfoField::sign) item.sign = profile.sign;
            }
        }
        return {};
    }
    std::map<std::string, int64_t> subscriptions;
    Error publish_presence(int, const std::string& description) override {
        std::ofstream(lane / user / "presence") << std::quoted(description);
        return {};
    }
    Error fetch_presence_status(const std::vector<std::string>& members, std::vector<Presence>& out) override {
        for (const auto& id : members) {
            if (id.empty() || id.find_first_not_of("abcdefghijklmnopqrstuvwxyz0123456789") != std::string::npos)
                return {ErrorCode::invalid_argument};
            Presence item;
            item.publisher = id;
            std::ifstream(lane / id / "presence") >> std::quoted(item.ext);
            if (subscriptions.count(id)) item.expiry_time = subscriptions.at(id);
            out.push_back(item);
        }
        return {};
    }
    Error subscribe_presences(const std::vector<std::string>& members, int64_t expiry,
                              std::vector<Presence>& out) override {
        for (const auto& id : members) subscriptions[id] = time(nullptr) + expiry;
        if (auto e = fetch_presence_status(members, out)) return e;
        events.presence_updated(out);
        return {};
    }
    Error unsubscribe_presences(const std::vector<std::string>& members) override {
        for (const auto& id : members) subscriptions.erase(id);
        return {};
    }
    Error fetch_subscribed_members(int page, int size, std::vector<std::string>& out) override {
        int index = 0;
        for (const auto& member : subscriptions) {
            if (index >= (page - 1) * size && index < page * size) out.push_back(member.first);
            ++index;
        }
        return {};
    }
    void save(const Message& m) {
        std::lock_guard<std::mutex> lock(db);
        local[m.id] = m;
    }
    Error insert_local_messages(const std::vector<Message>& messages) override {
        for (const auto& msg : messages) save(msg);
        return {};
    }
    Error update_message(const Message& msg, Message& out) override {
        if (auto e = get_message(msg.id, out)) return e;
        if (out.conversation_id != msg.conversation_id) return {ErrorCode::invalid_argument};
        save(msg);
        out = msg;
        return {};
    }
    Error remove_local_message(const std::string& id, ChatType type, const std::string& key) override {
        std::lock_guard<std::mutex> lock(db);
        if (!local.count(key) || local.at(key).conversation_id != id || local.at(key).chat_type != type)
            return {ErrorCode::not_found};
        local.erase(key);
        return {};
    }
    Error remove_conversation(const std::string& id, bool remove_messages) override {
        if (!remove_messages) return {ErrorCode::internal_failure};
        std::lock_guard<std::mutex> lock(db);
        for (auto it = local.begin(); it != local.end();) {
            if (it->second.conversation_id == id) it = local.erase(it);
            else ++it;
        }
        return {};
    }
    Error load_local_messages(const std::string& id, ChatType type, const MessageQuery& query,
                              std::vector<Message>& out) override {
        std::lock_guard<std::mutex> lock(db);
        for (const auto& [key, m] : local) {
            if (m.conversation_id != id || m.chat_type != type) continue;
            if (!query.keywords.empty() && m.text.find(query.keywords) == std::string::npos) continue;
            out.push_back(m);
        }
        std::stable_sort(out.begin(), out.end(), [](const auto& a, const auto& b) {
            return a.timestamp_ms > b.timestamp_ms;
        });
        if (query.direction == HistoryDirection::newer) std::reverse(out.begin(), out.end());
        if (!query.reference_message_id.empty()) {
            const auto it = std::find_if(out.begin(), out.end(), [&](const auto& m) {
                return m.id == query.reference_message_id;
            });
            if (it == out.end()) return {ErrorCode::not_found};
            out.erase(out.begin(), it + 1);
        }
        if (int(out.size()) > query.count) out.resize(query.count);
        if (query.direction == HistoryDirection::older) std::reverse(out.begin(), out.end());
        return {};
    }
    Error get_conversations(std::vector<Conversation>& out) override {
        std::lock_guard<std::mutex> lock(db);
        std::map<std::string, Conversation> index;
        for (const auto& [key, m] : local) {
            auto& c = index[m.conversation_id];
            c.id = m.conversation_id;
            c.type = m.chat_type;
            if (!m.is_read) ++c.unread_count;
            if (!c.latest_message || c.latest_message->timestamp_ms <= m.timestamp_ms)
                c.latest_message = m;
        }
        for (auto& row : index) out.push_back(row.second);
        return {};
    }
    Error fetch_conversations(bool pinned, const std::string& cursor, int limit, ConversationPage& out) override {
        std::vector<Conversation> items;
        get_conversations(items);
        size_t i = cursor.empty() ? 0 : size_t(std::stoul(cursor));
        for (; i < items.size() && int(out.items.size()) < limit; ++i)
            if (!pinned || items[i].pinned) out.items.push_back(items[i]);
        if (i < items.size()) out.cursor = std::to_string(i);
        return {};
    }
    Error get_conversation(const std::string& id, Conversation& out) override {
        std::vector<Conversation> conversations;
        get_conversations(conversations);
        for (const auto& c : conversations) {
            if (c.id == id) { out = c; return {}; }
        }
        return {ErrorCode::not_found};
    }
    Error get_message_count(const std::string& id, ChatType type, int& count) override {
        std::lock_guard<std::mutex> lock(db);
        count = 0;
        for (const auto& [key, m] : local)
            if (m.conversation_id == id && m.chat_type == type) ++count;
        return {};
    }
    Error mark_message_read(const std::string& id, ChatType type, const std::string& key) override {
        std::lock_guard<std::mutex> lock(db);
        if (!local.count(key) || local.at(key).conversation_id != id || local.at(key).chat_type != type)
            return {ErrorCode::not_found};
        local.at(key).is_read = true;
        return {};
    }
    Error mark_all_conversations_read() override {
        std::lock_guard<std::mutex> lock(db);
        for (auto& [key, m] : local) m.is_read = true;
        return {};
    }
    Error get_message(const std::string& id, Message& out) override {
        if (user == "testmulti" && id == "translate") {
            out = Message::text_message("other", "sample");
            out.id = id;
            return {};
        }
        std::lock_guard<std::mutex> lock(db);
        if (!local.count(id)) return {ErrorCode::not_found};
        out = local[id];
        return {};
    }
    // Both peers use the same lane. Replay the serial, acknowledged operations in arrival order.
    std::vector<Reaction> reactions_for(const std::string& id) const {
        std::map<std::string, Strings> members;
        std::ifstream log(lane / "reactions.log");
        std::string message, key, actor;
        bool add;
        while (log >> std::quoted(message) >> std::quoted(key) >> std::quoted(actor) >> add) {
            if (message != id) continue;
            auto& users = members[key];
            if (add) users.push_back(actor);
            else users.erase(std::remove(users.begin(), users.end(), actor), users.end());
        }
        std::vector<Reaction> result;
        for (const auto& [emoji, users] : members) {
            if (users.empty()) continue;
            const bool own = std::find(users.begin(), users.end(), user) != users.end();
            result.push_back({emoji, static_cast<std::uint32_t>(users.size()), users, own});
        }
        return result;
    }
    Error react(const std::string& id, const std::string& key, bool add) {
        Message m;
        if (auto e = get_message(id, m)) return e;
        if (add) {
            for (const auto& item : reactions_for(id))
                if (item.reaction == key && item.self_reacted)
                    return {ErrorCode::core_failure, 1301, "the user is already operation this message"};
        }
        std::ofstream log(lane / "reactions.log", std::ios::app);
        log << std::quoted(id) << ' ' << std::quoted(key) << ' ' << std::quoted(user) << ' ' << add << '\n';
        log.close();
        if (!log) return {ErrorCode::internal_failure, 0, "offline reaction write failed"};
        auto items = reactions_for(id);
        events.reactions_changed({ReactionChange{id, user, m.conversation_id, items,
            {{user, key, add ? ReactionOperate::add : ReactionOperate::remove}}}});
        return {};
    }
    Error add_reaction(const std::string& id, const std::string& key) override { return react(id, key, true); }
    Error remove_reaction(const std::string& id, const std::string& key) override { return react(id, key, false); }
    Error fetch_reactions(const std::vector<std::string>& ids, ChatType type, const std::string& group_id,
                          std::map<std::string, std::vector<Reaction>>& out) override {
        if (type != (group_id.empty() ? ChatType::single : ChatType::group))
            return {ErrorCode::invalid_argument, 0, "unexpected reaction conversation type"};
        for (const auto& id : ids) out[id] = reactions_for(id);
        return {};
    }
    Error fetch_reaction_detail_batch(const std::string& id, int limit, std::vector<Reaction>& out) override {
        if (id.empty()) return {ErrorCode::invalid_argument, 110, "'messageId' can not be null"};
        if (limit < 1 || limit > 50) return {ErrorCode::invalid_argument, 110, "'limit' must be in [1, 50]"};
        out = reactions_for(id);
        for (auto& item : out) {
            if (item.users.size() > static_cast<size_t>(limit))
                item.users.erase(item.users.begin(), item.users.end() - limit);
        }
        return {};
    }
    Error fetch_reaction_detail(const std::string& id, const std::string& key, const std::string& cursor,
                                int size, ReactionDetailPage& out) override {
        for (const auto& item : reactions_for(id)) {
            if (item.reaction != key) continue;
            const auto start = cursor.empty() ? 0 : std::stoul(cursor);
            if (start >= item.users.size() || size <= 0) return {ErrorCode::invalid_argument};
            const auto end = std::min(start + size, item.users.size());
            out.reaction = item;
            out.reaction.users.assign(item.users.begin() + start, item.users.begin() + end);
            if (end < item.users.size()) out.cursor = std::to_string(end);
        }
        return {};
    }
    Error edit_message(const std::string& id, const MessageBody& body, const std::string& ext,
                       Message& out) override {
        if (auto e = get_message(id, out)) return e;
        if (!std::holds_alternative<std::monostate>(body)) out.body = body;
        if (!ext.empty()) out.extension_json = ext;
        out.body_operator_id = user;
        out.body_operation_time_ms = out.timestamp_ms + 1;
        ++out.body_operation_count;
        save(out);
        events.message_edited(out);
        return {};
    }
    Error fetch_translation_languages(std::vector<TranslationLanguage>& items) override {
        items.push_back({"zh", "Chinese", "中文"});
        return {};
    }
    Error translate_message(const std::string& id, const std::vector<std::string>& languages,
                            std::map<std::string, std::string>& out) override {
        Message msg;
        if (auto e = get_message(id, msg)) return e;
        for (const auto& lang : languages) out[lang] = "offline:" + lang;
        return {};
    }
    void resend_message(const std::string&, const std::function<void(int)>&, SendCallback done) override {
        done({ErrorCode::internal_failure}, {});
    }
    void download_message_attachment(const std::string&, bool, const std::function<void(int)>&,
                                     SendCallback done) override {
        done({ErrorCode::internal_failure}, {});
    }
    void send_message(const Message& input, const std::function<void(int)>&, SendCallback done,
                      const std::function<void(Message)>& accepted) override {
        auto msg = input;
        auto text = std::get_if<TextBody>(&msg.body);
        auto command = std::get_if<CommandBody>(&msg.body);
        if ((!text && !command) || msg.to.empty() || msg.to.find_first_not_of(
                "abcdefghijklmnopqrstuvwxyz0123456789") != std::string::npos) {
            done({ErrorCode::invalid_argument, 110, "invalid offline input"}, {});
            return;
        }
        const auto key = std::to_string(getpid()) + "-" + std::to_string(++sequence);
        msg.id = "local-" + key;
        msg.is_read = true;
        msg.online = true;
        msg.from = user;
        msg.conversation_id = msg.to;
        msg.status = MessageStatus::created;
        if (accepted) accepted(msg);
        if (!fs::is_directory(lane / msg.to)) {
            msg.status = MessageStatus::failed;
            done({ErrorCode::core_failure, 204, "offline missing peer"}, msg);
            return;
        }
        msg.id = "server-" + key;
        msg.status = MessageStatus::succeeded;
        msg.timestamp_ms = std::chrono::duration_cast<std::chrono::milliseconds>(
            std::chrono::system_clock::now().time_since_epoch()).count();
        save(msg);
        done({}, msg);
        const auto tmp = lane / msg.to / (key + ".tmp");
        std::ofstream(tmp) << std::quoted(user) << ' ' << std::quoted(text ? text->text : command->action)
                           << ' ' << std::quoted(msg.id) << ' ' << bool(command) << ' ' << bool(command && command->online_only);
        fs::rename(tmp, lane / msg.to / (key + ".msg"));
        if (settings.require_delivery_ack) {
            msg.delivery_acknowledged = true;
            save(msg);
            events.delivery_receipts_received({msg});
        }
    }
};

std::unique_ptr<Backend> make_backend() { return std::make_unique<Offline>(); }
} // namespace detail
} // namespace emclient
