"""Exercise the compiled offline target via the same stdin/stdout protocol as production."""
import asyncio
from contextlib import asynccontextmanager
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory


class Peer:
    def __init__(self, proc, role):
        self.proc, self.role, self.seq = proc, role, 0
        self.pending = []

    async def receive(self, key, value):
        while True:
            for index, item in enumerate(self.pending):
                if item.get(key) == value:
                    return self.pending.pop(index)
            raw = await asyncio.wait_for(self.proc.stdout.readline(), timeout=10)
            assert raw, (self.role, key, value, self.proc.returncode)
            self.pending.append(json.loads(raw))

    async def call(self, cmd, info=None, manager="Client"):
        self.seq += 1
        msg = dict(manager=manager, cmd=cmd, info=info or {}, sequence=self.seq, device=self.role)
        self.proc.stdin.write((json.dumps(msg) + "\n").encode())
        await self.proc.stdin.drain()
        result = await self.receive("sequence", self.seq)
        assert all(result[k] == msg[k] for k in ("sequence", "manager", "cmd", "device"))
        assert "info" not in result
        return result

    async def event(self, name):
        evt = await self.receive("eventType", name)
        assert evt["type"] == "event"
        return evt["data"]


@asynccontextmanager
async def peer(target, folder, role, *, sync_contacts=False, dns_tls=False):
    proc = await asyncio.create_subprocess_exec(target, stdin=-1, stdout=-1)
    try:
        (folder / role).mkdir()
        conf = dict(role=role, dataDirectory=str(folder/role), appKey="offline#bridge",
                    deviceId="offline-device-" + role, syncContacts=sync_contacts,
                    endpoint=dict(transport="tcp", host="127.0.0.1", port=6717, tls=False,
                                  restUrl="http://127.0.0.1"))
        if dns_tls:
            del conf["endpoint"]
            conf.update(appKey="offline#dns", dnsTls=True)
        proc.stdin.write((json.dumps(conf) + "\n").encode())
        client = Peer(proc, role)
        ready = await client.receive("type", "ready")
        assert ready["pid"] == proc.pid and ready["role"] == role
        assert ready["sdkVersion"].endswith("-offline-wrapper")
        assert ready.get("syncContacts", False) is sync_contacts
        assert ready.get("dnsTls", False) is dns_tls
        yield client
        proc.stdin.close()
        assert await asyncio.wait_for(proc.wait(), timeout=10) == 0
    finally:
        if proc.returncode is None:
            proc.kill()
            await proc.wait()


async def exercise(exe, folder):
    # A standard SDK has no TLS setting on a DNS-discovered route.
    proc = await asyncio.create_subprocess_exec(exe, stdin=-1, stdout=-1)
    conf = dict(role="deviceA", appKey="offline#dns", dataDirectory=str(folder),
                deviceId="fixture", dnsTls=True)
    stdout, _ = await asyncio.wait_for(proc.communicate((json.dumps(conf) + "\n").encode()), 5)
    assert proc.returncode != 0 and json.loads(stdout) == {
        "type": "startupError", "code": -2000, "feature": "dnsTls",
    }
    async with peer(exe, folder, "deviceA") as a, peer(exe, folder, "deviceB") as b:
        assert a.proc.pid != b.proc.pid
        signed_out = await a.call("fetchReactionDetailBatch", dict(msgId="mid", limit=1), "ChatManager")
        assert signed_out.get("result") == dict(code=-1006, description="Login before using the session"), signed_out
        invalid = await a.call("login", {"userId": "tester", "pwdOrToken": "wrong", "isPassword": True})
        assert invalid["result"]["code"] == 202 and "wrong" not in str(invalid)
        for client, name in ((a, "test1"), (b, "test2")):
            login = await client.call("login", {"userId": name, "pwdOrToken": "1", "isPassword": True})
            assert login["result"] == name, login
            assert (await client.call("getCurrentUser"))["result"] == name
            assert (await client.call("isLoggedInBefore"))["result"] is True
            await client.event("onConnected")
        assert (await a.call("getAllContactsFromServer", manager="ContactManager"))["result"] == []
        invite = dict(userId="test2", reason="offline invite")
        assert (await a.call("addContact", invite, "ContactManager"))["result"] == "test2"
        assert await b.event("onContactInvited") == dict(userId="test1", reason=invite["reason"])
        assert (await b.call("acceptInvitation", {"userId": "test1"}, "ContactManager"))["result"] == "test1"
        assert await a.event("onFriendRequestAccepted") == {"userId": "test2"}
        assert await a.event("onContactAdded") == {"userId": "test2"}
        assert [u["userId"] for u in (await b.event("onFriendUserInfoDidUpdated"))["users"]] == ["test1"]
        assert (await a.call("getAllContactsFromServer", manager="ContactManager"))["result"] == ["test2"]
        profile = dict(nickName="甲", sign="签名", mail="hello@example.test", phone="130", gender=2)
        result = await a.call("updateOwnUserInfo", profile, "UserInfoManager")
        assert result["result"]["mail"] == profile["mail"], result
        fetched = await a.call("fetchUserInfoByIdWithType", {"userIds": ["test1"], "userInfoTypes": [3]},
                               "UserInfoManager")
        assert fetched["result"]["test1"]["mail"] == profile["mail"]
        assert fetched["result"]["test1"].get("phone", "") == ""
        assert (await a.call("publishPresenceWithDescription", {"desc": "忙"}, "PresenceManager"))["result"]
        sub = await b.call("presenceSubscribe", {"members": ["test1"], "expiry": 30}, "PresenceManager")
        assert sub["result"][0]["statusDescription"] == "忙"
        assert (await b.event("onPresenceStatusChanged"))["list"][0]["publisher"] == "test1"
        group = {"groupName": "本地群", "desc": "one", "inviteMembers": [], "inviteReason": "",
                 "options": {"maxCount": 50, "style": 1, "inviteNeedConfirm": False, "ext": "hello"}}
        created = (await a.call("createGroup", group, "GroupManager"))["result"]
        assert created["name"] == "本地群" and created["maxUserCount"] == 50
        assert created["owner"] == "test1" and created["isMemberAllowToInvite"]
        ref = {"groupId": created["groupId"]}
        assert created["blockList"] == []
        invitation = await a.call("inviterUser", dict(ref, members=["test2"], reason="加入 群聊"), "GroupManager")
        assert invitation.get("result") is True, invitation
        assert await b.event("onAutoAcceptInvitationFromGroup") == dict(
            ref, inviter="test1", inviteMessage="加入 群聊")
        assert await a.event("onMemberJoinedFromGroup") == dict(ref, member="test2")
        assert await a.event("onMembersJoinedFromGroup") == dict(ref, userIds=["test2"])
        detail = await a.call("getGroupSpecificationFromServer", dict(ref, fetchMembers=True), "GroupManager")
        assert detail["result"]["memberList"] == ["test2"] and detail["result"]["memberCount"] == 2
        invalid = await a.call("inviterUser", dict(ref, members=[], reason="empty"), "GroupManager")
        assert invalid["result"]["code"] < 0 and not invalid.get("bridgeError")
        # The Wrapper rejects empty lists. Do not turn the rejection into a mobile success.
        assert (await a.call("getGroupMemberListFromServer", ref, "GroupManager"))["result"]["list"] == ["test2"]
        assert (await a.call("blockMembers", dict(ref, members=["other"]), "GroupManager"))["result"] is True
        spec = (await a.call("getGroupSpecificationFromServer", ref, "GroupManager"))["result"]
        assert spec["blockList"] == ["other"]
        assert (await a.call("getGroupWithId", ref, "GroupManager"))["result"]["name"] == "本地群"
        assert (await a.call("updateGroupAnnouncement", dict(ref, announcement="消息"), "GroupManager"))["result"] is None
        assert (await a.event("onAnnouncementChangedFromGroup")) == dict(ref, announcement="消息")
        assert (await a.call("getGroupAnnouncementFromServer", ref, "GroupManager"))["result"] == "消息"
        assert (await a.call("destroyGroup", ref, "GroupManager"))["result"] is True
        assert (await a.call("getJoinedGroups", manager="GroupManager"))["result"] == []
        room = (await a.call("createChatRoom", {"subject": "验证房间", "maxUserCount": 42, "members": []},
                             "ChatRoomManager"))["result"]
        assert room["owner"] == "test1" and room["maxUsers"] == 42
        room_ref = {"roomId": room["roomId"]}
        attrs = {"status": "open"}
        req = dict(room_ref, forced=True, autoDelete=False, attributes=attrs)
        assert (await a.call("setChatRoomAttributes", req, "ChatRoomManager"))["result"] == {}
        update = await a.event("onAttributesUpdated")
        assert update["attributes"] == attrs and update["from"] == "test1"
        query = dict(room_ref, keys=["status"])
        assert (await a.call("fetchChatRoomAttributes", query, "ChatRoomManager"))["result"] == attrs
        assert (await a.call("setChatRoomAttributes", dict(req, autoDelete=True), "ChatRoomManager"))["bridgeError"]
        assert (await a.call("destroyChatRoom", room_ref, "ChatRoomManager"))["result"] is True
        quiet = dict(convId="test2", conversationType=0, param=dict(paramType=0, remindType=2))
        assert (await a.call("setConversationSilentMode", quiet, "PushManager"))["result"] is None
        read = await a.call("fetchConversationSilentMode", quiet, "PushManager")
        assert read["result"]["remindType"] == 2
        listing = await a.call("fetchSilentModeForConversations", {"test2": 0}, "PushManager")
        assert listing["result"]["test2"]["convId"] == "test2"
        invalid_thread = await a.call("fetchChatThreadMember", dict(threadId="1", cursor="", pageSize=0),
                                      "ChatThreadManager")
        assert invalid_thread["result"]["code"] < 0 and not invalid_thread.get("bridgeError")
        msg = {"from": "test1", "to": "test2", "chatType": 0, "direction": 0,
               "body": {"type": 0, "content": "A→B\n'双端'"}}
        ack = (await a.call("sendMessage", msg, "ChatManager"))["result"]
        success = await a.event("onMessageSuccess")
        received = (await b.event("onMessagesReceived"))["messages"][0]
        assert ack["status"] == 0 and ack["msgId"] == success["msgId"]
        assert received["msgId"] == success["msg"]["msgId"] != ack["msgId"]
        assert received["direction"] == 1 and received["body"]["content"] == msg["body"]["content"]
        assert (await a.event("onMessagesDelivered"))["messages"][0]["msgId"] == received["msgId"]
        conv = dict(convId="test1", type=0)
        assert (await b.call("getConversation", conv, "ChatManager"))["result"]["convId"] == "test1"
        latest = (await b.call("getLatestMessage", conv, "ConversationManager"))["result"]
        assert latest["msgId"] == received["msgId"] and latest["body"]["content"] == received["body"]["content"]
        assert latest["body"]["targetLanguages"] == [] and not latest["broadcast"]
        assert "onlineState" in latest and "onlineState" not in received
        assert (await b.call("getUnreadMsgCount", conv, "ConversationManager"))["result"] == 1
        assert (await b.call("getUnreadMessageCount", manager="ChatManager"))["result"] == 1
        assert (await b.call("messageCount", conv, "ConversationManager"))["result"] == 1
        row = dict(conv, msgId=received["msgId"])
        assert (await b.call("markMessageAsRead", row, "ConversationManager"))["result"] is True
        assert (await b.call("getUnreadMessageCount", manager="ChatManager"))["result"] == 0
        assert (await b.call("loadMsgWithId", row, "ConversationManager"))["result"]["hasRead"]
        assert (await b.call("loadMsgWithId", dict(row, convId="other"), "ConversationManager"))["result"] is None
        key = dict(msgId=received["msgId"])
        emoji = dict(key, reaction="👍")
        assert (await a.call("addReaction", emoji, "ChatManager"))["result"] is None
        change = (await a.event("onMessageReactionDidChange"))["events"][0]
        assert change["convId"] == "test2" and change["msgId"] == key["msgId"]
        assert change["operations"] == [dict(userId="test1", reaction="👍", operate=1)]
        reactions = [dict(reaction="👍", count=1, isAddedBySelf=True, userList=["test1"])]
        assert change["reactions"] == reactions
        ids = dict(msgIds=[key["msgId"]], chatType=0)
        assert (await a.call("fetchReactionList", ids, "ChatManager"))["result"] == {key["msgId"]: reactions}
        # Android's reaction API sends "chat" for every type except GroupChat.
        for chat_type in (-1, 2):
            query = dict(ids, chatType=chat_type)
            assert (await a.call("fetchReactionList", query, "ChatManager"))["result"] == {key["msgId"]: reactions}
        group_query = dict(ids, chatType=1, groupId="group1")
        assert (await a.call("fetchReactionList", group_query, "ChatManager"))["result"] == {key["msgId"]: reactions}
        detail = await a.call("fetchReactionDetail", dict(emoji, pageSize=2), "ChatManager")
        assert detail["result"] == dict(cursor="", list=reactions)
        batch = await a.call("fetchReactionDetailBatch", dict(key, limit=50), "ChatManager")
        assert batch["result"] == reactions
        invalid = await a.call("fetchReactionDetailBatch", dict(key, limit=-1), "ChatManager")
        assert invalid["result"] == dict(code=110, description="'limit' must be in [1, 50]")
        assert (await a.call("removeReaction", emoji, "ChatManager"))["result"] is None
        assert (await a.call("fetchReactionDetailBatch", dict(key, limit=1), "ChatManager"))["result"] == []
        assert (await a.event("onMessageReactionDidChange"))["events"][0]["operations"][0]["operate"] == 0
        update = dict(key, msgBody=dict(type=0, content="edited"), attributes={"count": 1})
        edited = (await a.call("modifyMessage", update, "ChatManager"))["result"]
        assert edited["body"]["content"] == "edited" and edited["attributes"] == {"count": 1}
        changed = await a.event("onMessageContentChanged")
        assert edited["body"]["operatorCount"] == 1 and edited["body"]["operatorId"] == "test1"
        assert changed["operatorId"] == "test1" and changed["operationTime"] > 0
        # Flutter EMMessageBody.toJson serializes content but not native edit metadata.
        assert changed["message"]["body"] == {"type": 0, "content": "edited", "translations": {}}
        invalid = await a.call("modifyMessage", dict(key, msgBody=dict(type=0, content="")), "ChatManager")
        assert invalid["result"]["code"] < 0 and not invalid.get("bridgeError")
        assert (await a.call("fetchSupportLanguages", manager="ChatManager"))["result"][0]["nativeName"] == "中文"
        trans = await a.call("translateMessage", dict(message=edited, languages=["zh"]), "ChatManager")
        assert trans["result"]["body"]["translations"] == {"zh": "offline:zh"}
        assert trans["result"]["body"]["content"] == "edited"
        # 103 rows force Desktop's 100-message page boundary. Keep another conversation intact.
        imported = [dict(received, msgId=f"item-{i}", serverTime=1000 + i, localTime=1000 + i,
                         convId="test3", body=dict(type=0, content=f"batch-{i}"),
                         hasRead=False, **{"from": "test3"}) for i in range(103)]
        other = dict(convId="test3", type=0)
        assert (await b.call("importMessages", dict(messages=imported), "ChatManager"))["result"]
        assert (await b.call("getMessageCount", manager="ChatManager"))["result"] == 104
        page = await b.call("fetchConversationsFromServerWithPage", dict(pageNum=2, pageSize=1), "ChatManager")
        assert [c["convId"] for c in page["result"]] == ["test3"]
        search = {"ts": -1, "from": "test3", "count": 2, "direction": 0, "types": [0]}
        found = (await b.call("searchMsgsByOptions", search, "ChatManager"))["result"]
        assert {m["msgId"] for m in found} == {"item-101", "item-102"}
        find = await b.call("conversationSearchMsgsByOptions", dict(search, **conv), "ConversationManager")
        assert find["result"] == []
        query = dict(other, timestamp=-1, direction=1, count=1, msgType=0)
        first = await b.call("loadMsgWithMsgType", query, "ConversationManager")
        assert [m["msgId"] for m in first["result"]] == ["item-0"]
        keywords = dict(keyword="双端", timestamp=-1, sender="test1", direction=1, scope=2)
        ids = (await b.call("loadConversationMessagesWithKeyword", keywords, "ChatManager"))["result"]
        assert ids == {"test1": [key["msgId"]]}
        assert (await b.call("markAllMessagesAsRead", other, "ConversationManager"))["result"] is True
        assert (await b.call("getUnreadMsgCount", other, "ConversationManager"))["result"] == 0
        query = dict(other, startTs=1000, endTs=1003)
        assert (await b.call("conversationGetLocalMessageCount", query, "ConversationManager"))["result"] == 4
        upd = dict(imported[0], body=dict(type=0, content="new"))
        assert (await b.call("updateConversationMessage", dict(conv, msg=upd), "ConversationManager"))["bridgeError"]
        assert (await b.call("updateConversationMessage", dict(other, msg=upd), "ConversationManager"))["result"]
        assert (await b.call("getMessage", {"msgId": upd["msgId"]}, "ChatManager"))["result"]["body"]["content"] == "new"
        assert (await b.call("deleteMessagesWithTs", query, "ConversationManager"))["result"] is True
        assert (await b.call("messageCount", other, "ConversationManager"))["result"] == 99
        assert (await b.call("clearAllMessages", other, "ConversationManager"))["result"] is True
        assert (await b.call("getMessageCount", manager="ChatManager"))["result"] == 1
        assert (await b.call("loadMsgWithId", row, "ConversationManager"))["result"]["msgId"] == received["msgId"]
        assert (await b.call("deleteAllMessageAndConversation", {"clearServerData": True}, "ChatManager"))["bridgeError"]
        failed = (await a.call("sendMessage", dict(msg, to="missing"), "ChatManager"))["result"]
        error = await a.event("onMessageError")
        assert error["msgId"] == failed["msgId"] and error["error"]["code"] == 204
        for cmd in ("downloadAttachment", "downloadThumbnail", "resendMessage"):
            data = key if cmd == "resendMessage" else dict(message=edited)
            result = await a.call(cmd, data, "ChatManager")
            assert result["result"]["msgId"] == key["msgId"]
            terminal = await a.event("onMessageError")
            assert terminal["msgId"] == key["msgId"] and terminal["error"]["code"] < 0
        assert (await a.call("unmapped"))["bridgeError"]
        assert (await a.call("sendMessage", dict(msg, isThread=True), "ChatManager"))["bridgeError"]
        assert (await a.call("sendMessage", dict(msg, webhookEnv="test"), "ChatManager"))["bridgeError"]
        assert (await a.call("logout", {"unbindToken": False}))["result"] is True
        assert (await a.call("isLoggedInBefore"))["result"] is False
        assert (await b.call("getCurrentUser"))["result"] == "test2"
        multi = await a.call("login", dict(userId="testmulti", pwdOrToken="1", isPassword=True))
        assert multi["result"] == "testmulti"
        # Session-scoped callbacks are accepted only after login has completed.
        assert (await a.call("getAllContactsFromServer", manager="ContactManager"))["result"] == []
        assert await a.event("onMembersJoinedFromGroup") == {"groupId": "123", "userIds": ["test3"]}
        assert await a.event("onMemberJoinedFromGroup") == {"groupId": "123", "member": "test3"}
        assert await a.event("onMembersExitedFromGroup") == {"groupId": "123", "userIds": ["test3"]}
        assert await a.event("onMemberExitedFromGroup") == {"groupId": "123", "member": "test3"}
        assert await a.event("onDisableChanged") == {"groupId": "123", "isDisable": True}
        assert (await a.event("onSpecificationDidUpdate"))["group"]["name"] == "changed"
        updated = (await a.event("onChatThreadUpdate"))["event"]
        assert updated["type"] == 4 and updated["thread"]["threadId"] == "sub1"
        assert updated["thread"]["lastMessage"]["isThread"] is True
        assert updated["thread"]["lastMessage"]["msgId"] == "last1"
        assert await a.event("onContactEvent") == dict(event="EMMultiDevicesEvent.CONTACT_ACCEPT",
                                                       userId="test3", ext="notice")
        assert await a.event("onGroupEvent") == dict(event="EMMultiDevicesEvent.GROUP_ADD_ADMIN",
                                                     groupId="123", userIds=["test3"])
        assert await a.event("onConversationEvent") == dict(event="EMMultiDevicesEvent.CONVERSATION_PINNED",
                                                            conversationId="123", type="EMConversationType.GroupChat")
        assert await a.event("onRemoteMessagesRemoved") == dict(conversationId="123", deviceId="remote")


if __name__ == "__main__":
    with TemporaryDirectory() as temp:
        asyncio.run(asyncio.wait_for(exercise(sys.argv[1], Path(temp)), timeout=60))
    print("Desktop wrapper protocol: OK (offline only)")
