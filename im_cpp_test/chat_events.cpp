#include "bridge.h"

namespace bridge {
void Bridge::on_group_read_acks(const std::vector<GroupReadAck>& acks) {
    event("onGroupMessageRead", {{"groupMessageAcks", array_of(acks, [](const GroupReadAck& a) {
        return Json{{"msgId", a.message_id}, {"from", a.username}, {"content", a.ack_content},
                    {"timestamp", a.timestamp_ms}};
    })}});
}

void Bridge::on_messages_recalled(const std::vector<RecallNotice>& items) {
    Json messages = Json::array(), notices = Json::array();
    for (const auto& n : items) {
        Json info{{"recallMsgId", n.message_id}, {"recallBy", n.recalled_by}, {"convId", n.conversation_id},
                  {"ext", n.extension_json == "{}" ? "" : n.extension_json}};
        if (!n.message.id.empty()) {
            info["msg"] = message_json(n.message, MessageForm::callback);
            messages.push_back(info.at("msg"));
        }
        notices.push_back(std::move(info));
    }
    if (notices.empty()) return;
    // A real recall can carry only the ID. Flutter publishes both callbacks in that case.
    event("onMessagesRecalled", {{"messages", std::move(messages)}});
    event("onMessagesRecalledInfo", {{"infos", std::move(notices)}});
}

void Bridge::on_message_edited(const Message& msg) {
    event("onMessageContentChanged", {{"message", message_json(msg, MessageForm::callback)}, {"operatorId", msg.body_operator_id},
                                      {"operationTime", msg.body_operation_time_ms}});
}
void Bridge::on_message_pin_changed(const MessagePinNotice& n) {
    event("onMessagePinChanged", {{"messageId", n.message_id}, {"conversationId", n.conversation_id},
          {"pinOperation", n.pinned ? "MessagePinOperation.Pin" : "MessagePinOperation.Unpin"},
          {"pinInfo", {{"operatorId", n.operator_id}, {"pinTime", n.timestamp_ms}}}});
}
} // namespace bridge
