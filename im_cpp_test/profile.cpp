#include "bridge.h"

namespace bridge {
namespace {
Json profile(const UserInfo& u) {
    return {{"userId", u.user_id}, {"nickName", u.nickname}, {"avatarUrl", u.avatar_url},
            {"phone", u.phone}, {"mail", u.mail}, {"gender", u.gender}, {"sign", u.sign},
            {"birth", u.birth}, {"ext", u.ext}};
}

Json profiles(const UserInfoMap& users) {
    Json out = Json::object();
    for (const auto& [id, info] : users) out[id] = profile(info);
    return out;
}

// Flutter's extension field has wire value 7. The Desktop enum uses 100.
struct Field { UserInfoField sdk; const char* json; const char* property; };
Field field(int type) {
    static constexpr Field fields[] = {
        {UserInfoField::nickname, "nickName", "nickname"}, {UserInfoField::avatar_url, "avatarUrl", "avatarurl"},
        {UserInfoField::phone, "phone", "phone"}, {UserInfoField::mail, "mail", "mail"},
        {UserInfoField::gender, "gender", "gender"}, {UserInfoField::sign, "sign", "sign"},
        {UserInfoField::birth, "birth", "birth"}, {UserInfoField::ext, "ext", "ext"},
    };
    if (type == 100) return fields[7];
    if (type < 0 || type > 7) throw std::invalid_argument("userInfoType");
    return fields[type];
}

Json presences(const std::vector<Presence>& items) {
    return array_of(items, [](const Presence& p) {
        auto devices = Json::object();
        for (const auto& d : p.devices) devices[d.device] = d.status;
        return Json{{"publisher", p.publisher}, {"lastTime", p.latest_time}, {"expiryTime", p.expiry_time},
                    {"statusDescription", p.ext}, {"statusDetails", devices}};
    });
}
} // namespace

void Bridge::on_user_info_updated(const UserInfoMap& profiles) {
    // Desktop also reports changes for people outside the contact list.
    sdk.contact_manager().get_contacts([profiles](const Error& e, const Strings& friends) {
        if (e) return;
        auto updates = Json::array();
        for (const auto& id : friends) {
            auto it = profiles.find(id);
            if (it != profiles.end()) updates.push_back(profile(it->second));
        }
        if (!updates.empty()) event("onFriendUserInfoDidUpdated", {{"users", updates}});
    });
}

void Bridge::profile_request(const std::string& cmd, const Json& in, Reply r) {
    auto& api = sdk.user_info_manager();
    if (cmd == "updateOwnUserInfo") {
        UserInfo info;
        info.user_id = sdk.current_user();
        info.nickname = in.value("nickName", "");
        info.avatar_url = in.value("avatarUrl", "");
        info.phone = in.value("phone", "");
        info.mail = in.value("mail", "");
        info.gender = in.value("gender", 0);
        info.sign = in.value("sign", "");
        info.birth = in.value("birth", "");
        info.ext = in.value("ext", "");
        // UserInfoManagerWrapper serializes the submitted model after the
        // backend confirms the update. A separate fetch returns merged fields.
        return api.update_own_user_info(info, r.as(profile(info)));
    }
    if (cmd == "updateOwnUserInfoWithType") {
        auto selected = field(in.at("userInfoType"));
        return api.update_own_user_info(selected.sdk, str(in, "userInfoValue"),
            r.convert([selected](const UserInfo& result) {
                return Json{{selected.property, profile(result).at(selected.json)}}.dump();
            }));
    }
    if (cmd == "fetchOwnInfo") {
        auto current = sdk.current_user();
        return api.fetch_user_info({current}, r.convert([current](const UserInfoMap& users) -> Json {
            return users.count(current) ? profile(users.at(current)) : Json(nullptr);
        }));
    }
    if (cmd == "fetchUserInfoById" || cmd == "fetchUserInfoByIdWithType") {
        if (in.at("userIds").is_array() && in.at("userIds").empty())
            return r.invalid(NativeErrorCode::user_illegal_argument, "userIds is empty");
    }
    if (cmd == "fetchUserInfoById") return api.fetch_user_info(in.at("userIds"), r.convert(profiles));
    if (cmd == "fetchUserInfoByIdWithType") {
        std::vector<UserInfoField> fields;
        for (int key : in.at("userInfoTypes")) fields.push_back(field(key).sdk);
        return api.fetch_user_info(in.at("userIds"), fields, r.convert(profiles));
    }
    r.unsupported();
}

void Bridge::presence_request(const std::string& cmd, const Json& in, Reply r) {
    auto& api = sdk.presence_manager();
    if (cmd == "publishPresenceWithDescription") return api.publish_presence(str(in, "desc"), r.done(true));
    if (cmd == "presenceSubscribe") return api.subscribe_presences(in.at("members"), in.at("expiry"),
                                                                    r.convert(presences));
    if (cmd == "presenceUnsubscribe") return api.unsubscribe_presences(in.at("members"), r.done());
    if (cmd == "fetchPresenceStatus") return api.fetch_presence_status(in.at("members"), r.convert(presences));
    if (cmd == "fetchSubscribedMembersWithPageNum")
        return api.fetch_subscribed_members(in.at("pageNum"), in.at("pageSize"), r.value());
    r.unsupported();
}

void Bridge::on_presence_updated(const std::vector<Presence>& items) {
    event("onPresenceStatusChanged", {{"list", presences(items)}});
}
} // namespace bridge
