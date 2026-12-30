#include "bridge.h"

namespace bridge {
namespace {
SilentModeTime time_of_day(const Json& obj) {
    return {obj.at("hour"), obj.at("minute")};
}

SilentModeParam param(const Json& obj) {
    switch (obj.at("paramType").get<int>()) {
    case 0: {
        // Desktop includes default_level before the three Flutter values.
        int type = obj.at("remindType");
        if (type >= 0 && type <= 2)
            return SilentModeParam::by_remind_type(static_cast<RemindType>(type + 1));
        break;
    }
    case 1: return SilentModeParam::by_duration(obj.at("duration"));
    case 2: return SilentModeParam::by_interval(time_of_day(obj.at("startTime")), time_of_day(obj.at("endTime")));
    }
    throw std::invalid_argument("invalid silent mode");
}

Json silent_mode(const SilentModeItem& value) {
    auto time = [](SilentModeTime t) { return Json{{"hour", t.hours}, {"minute", t.minutes}}; };
    Json item{{"convId", value.conversation_id}, {"conversationType", value.conversation_type},
              {"expireTs", value.expire_timestamp}, {"startTime", time(value.interval_start)},
              {"endTime", time(value.interval_end)}};
    if (value.remind_type != RemindType::default_level) item["remindType"] = int(value.remind_type) - 1;
    return item;
}
} // namespace

void Bridge::push_request(const std::string& cmd, const Json& in, Reply r) {
    auto& api = sdk.silent_mode_manager();
    if (cmd == "setSilentModeForAll") return api.set_silent_mode_for_all(param(in.at("param")), r.as(nullptr));
    if (cmd == "fetchSilentModeForAll") return api.get_silent_mode_for_all(r.convert(silent_mode));
    if (cmd == "syncSilentModels") return api.sync_silent_mode_conversations_from_server(r.done());
    if (cmd == "fetchSilentModeForConversations") {
        Strings users, groups;
        for (const auto& [id, kind] : in.items()) {
            if (kind == 0) users.push_back(id);
            else if (kind == 1) groups.push_back(id);
            else return r.unsupported();
        }
        return api.get_silent_modes_for_conversations(users, groups, r.convert([](const auto& result) {
            Json out = Json::object();
            for (const auto& [id, value] : result) out[id] = silent_mode(value);
            return out;
        }));
    }
    if (cmd == "setConversationSilentMode")
        return api.set_silent_mode_for_conversation(str(in, "convId"), chat_type(in.at("conversationType")),
                                                     param(in.at("param")), r.as(nullptr));
    if (cmd == "removeConversationSilentMode")
        return api.clear_remind_type_for_conversation(str(in, "convId"), chat_type(in.at("conversationType")), r.as(nullptr));
    if (cmd == "fetchConversationSilentMode")
        return api.get_silent_mode_for_conversation(str(in, "convId"), chat_type(in.at("conversationType")),
                                                     r.convert(silent_mode));
    r.unsupported();
}
} // namespace bridge
