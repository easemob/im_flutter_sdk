"""Offline contracts for the test-only SDK. Never contact REST or the IM service."""
import asyncio
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

from contract import peer


async def exercise(exe, folder):
    async with peer(exe, folder, "deviceB", dns_tls=True):
        pass
    async with peer(exe, folder, "deviceA", sync_contacts=True) as a:
        login = {"userId": "testmulti", "pwdOrToken": "1", "isPassword": True}
        assert (await a.call("login", login))["result"] == "testmulti"
        await a.event("onConnected")
        await a.call("getAllContactsFromServer", manager="ContactManager")
        assert await a.event("onFriendStartSync") == {}
        assert await a.event("onFriendSyncFinished") == {}
        assert await a.event("onReadAckForGroupMessageUpdated") == {}
        assert await a.event("onMessagesRecalledInfo") == {
            "infos": [{"recallMsgId": "gone", "convId": "room42", "recallBy": "owner", "ext": ""}],
        }
        assert await a.event("onMessagesRecalled") == {"messages": []}
        for op in ("CREATE", "DESTROY", "JOIN", "LEAVE", "UPDATE", "KICK"):
            assert await a.event("onChatThreadEvent") == {
                "event": f"EMMultiDevicesEvent.CHAT_THREAD_{op}",
                "chatThreadId": "thread01", "userIds": ["peer"],
            }
        assert await a.event("onInvitationAcceptedFromGroup") == {
            "groupId": "room42", "invitee": "peer", "reason": "",
        }
        assert await a.event("onGroupDestroyed") == {"groupId": "old", "groupName": "before deletion"}
        assert await a.event("onRequestToJoinAcceptedFromGroup") == {
            "groupId": "room42", "groupName": "new", "accepter": "owner",
        }
        group = (await a.event("onSpecificationDidUpdate"))["group"]
        assert group["name"] == "current" and group["adminList"] == ["helper"]
        assert {"memberList", "blockList", "muteList", "options", "ext", "maxUserCount",
                "isMemberOnly", "isMemberAllowToInvite"}.isdisjoint(group)
        room = (await a.event("onSpecificationChanged"))["room"]
        assert room["memberList"] == ["member"]
        assert {"adminList", "blockList", "muteList"}.isdisjoint(room)
        assert await a.event("onMemberExitedFromChatRoom") == {
            "roomId": "room", "roomName": "topic", "participant": "peer",
        }
        # The raw method channel reads name/desc and defaults omitted keys to empty.
        for command, field, legacy in (("updateGroupSubject", "name", "subject"),
                                       ("updateDescription", "desc", "description")):
            for value in ("", "changed"):
                info = {"groupId": "room42", legacy: "unused"}
                if value:
                    info[field] = value
                assert (await a.call(command, info, "GroupManager"))["result"] is None
                snapshot = (await a.call("getGroupWithId", {"groupId": "room42"}, "GroupManager"))["result"]
                assert snapshot[field] == value, snapshot
        members = await a.call("fetchGroupMembersInfo", {"groupId": "room42", "limit": 2}, "GroupManager")
        member = members["result"]["list"][0]
        assert all(v in member["string"] for v in ("peer", "nickname-value", "avatar-value"))
        assert member["joinTime"] == member["joinedTs"] == 777
        updated = await a.call("updateOwnUserInfo", {"nickName": "only-name"}, "UserInfoManager")
        assert updated["result"]["nickName"] == "only-name"
        assert updated["result"]["gender"] == 0 and updated["result"]["mail"] == ""
        failed = await a.call("updateOwnUserInfo", {"nickName": "rejected"}, "UserInfoManager")
        assert failed["result"]["code"] == 5678
        invalid = await a.call("fetchUserInfoById", {"userIds": []}, "UserInfoManager")
        assert invalid["result"] == {"code": 205, "description": "userIds is empty"}
        # Preserve a native error from the backend, even on the boundary.
        for manager, command, args in (
            ("GroupManager", "updateGroupOwner", {"groupId": "room42", "owner": ""}),
            ("ContactManager", "addContact", {"userId": ""}),
            ("ContactManager", "fetchContacts", {"pageSize": -1}),
        ):
            assert (await a.call(command, args, manager))["result"]["code"] == 5678, command
        for command, field in (("setChatRoomAttributes", {"attributes": {"k":"v"}}),
                               ("removeChatRoomAttributes", {"keys": ["k"]})):
            reply = await a.call(command, dict(field, roomId=""), "ChatRoomManager")
            assert reply["result"] == {"code": 5678, "description": ""}
        for manager, command, args in (
            ("ChatRoomManager", "leaveChatRoom", {"roomId": "missing"}),
            ("GroupManager", "downloadGroupSharedFile", {"groupId": "missing", "fileId": "abc"}),
        ):
            dispatched = await a.call(command, args, manager)
            assert dispatched["result"] is True and dispatched["nativeCompletionCode"] == 5678
        local_failure = await a.call("leaveChatRoom", {"roomId": "unavailable"}, "ChatRoomManager")
        assert local_failure["result"]["code"] < 0 and "nativeCompletionCode" not in local_failure
        # These are bridge validation errors. Unknown SDK failures must survive mapping.
        rejected = await a.call("fetchReactionList", {"chatType": 0, "msgIds": []}, "ChatManager")
        assert rejected["result"]["code"] == 110
        missing = await a.call("sendMessageWithType", {"type": "txt", "payload": {"targetId": "b"}}, "ChatManager")
        assert missing["error"]["code"] == -1 and not missing.get("bridgeError")
        fcm = await a.call("updateFCMPushToken", {"token": "no-notifier"}, "PushManager")
        assert fcm["result"]["code"] == 110
        denied = await a.call("updateHMSPushToken", {"token": "denied"}, "PushManager")
        assert denied["result"]["code"] == 5678
        accepted = await a.call("updateHMSPushToken", {"token": "accepted"}, "PushManager")
        assert accepted["result"] == "accepted"
        for manager, cmd in (("ChatManager", "ackMessageRead"), ("ChatManager", "ackGroupMessageRead"),
                             ("ConversationManager", "markMessageAsRead")):
            args = {"to": "test2", "convId": "test2", "group_id": "room42", "type": 0, "msgId": "absent"}
            noop = await a.call(cmd, args, manager)
            assert noop["result"] is True and noop["missingLocalMessage"] is True
            denied = await a.call(cmd, dict(args, msgId="denied"), manager)
            assert denied["result"]["code"] == 5678 and "missingLocalMessage" not in denied
        marked = await a.call("markAllMessagesAsRead", {"convId": "read-me", "type": 1}, "ConversationManager")
        assert marked["result"] is True
        # The native mobile translation method reads "languages". "targetLanguages"
        # belongs to EMTextMessageBody, not the raw translateMessage arguments.
        for key, expected in (("languages", {"fr": "offline:fr"}), ("targetLanguages", {})):
            info = {"message": {"msgId": "translate"}, key: ["fr"]}
            translated = await a.call("translateMessage", info, "ChatManager")
            assert translated["result"]["body"]["translations"] == expected
        report = await a.call("reportMessage", {"msgId": "m", "tag": "t", "reason": "r"}, "ChatManager")
        assert report["result"]["code"] == 5678
        assert (await a.call("logout"))["result"] is True
        stale = await a.call("reportMessage", {"msgId": "m", "tag": "t", "reason": "r"}, "ChatManager")
        assert stale["result"]["code"] < 0
        assert not any(e.get("eventType") in {"onFriendStartSync", "onChatThreadEvent"} for e in a.pending)


if __name__ == "__main__":
    with TemporaryDirectory() as temp:
        asyncio.run(asyncio.wait_for(exercise(sys.argv[1], Path(temp)), timeout=45))
    print("Linux test-extension contracts passed (offline)")
