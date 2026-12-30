"""4.27.0 HIM-24719 / HIM-24443：按添加时间取最近 N 人，保留正序。"""
from __future__ import annotations

from contextlib import contextmanager, ExitStack
from dataclasses import dataclass, replace
import os
import uuid

import pytest

from src import Cmd
from src.cpp_runner.accounts import additional_users
from src.test_flow.offline_test_flow import (
    login_preserving_offline_events, logout_for_offline, restore_user_login,
)
from src.test_flow.relationship_state import ExactItems
from src.tools.case_timing import pause
from src.tools.config import get_sdk_login_password, has_rest_credentials
from src.tools.response_match import _Matcher
from tests.chat.test_chat_reaction_fetch import _send_text_and_wait_received
from tests.group.group_helpers import create_group, destroy_group, new_group_name, wait_member_auto_joined
from tests.group.test_group_message_send import _payload_for, _send_group_message

THUMB = "👍"
HEART = "❤️"
GROUP = pytest.param("group", marks=pytest.mark.no_friend_setup)
DUPLICATE = {"code": 1301, "description": "the user is already operation this message"}


@dataclass(frozen=True)
class Participant:
    device: object
    name: str
    user: str | None
    checks: object

    def check(self, response, cmd, result):
        self.checks.assert_response_matches(
            response,
            expected={"manager": "ChatManager", "cmd": cmd.value, "device": self.name, "result": result},
            ignore_keys={"sequence"},
        )

    def change(self, mid, emoji=THUMB, *, remove=False, expected=None):
        cmd = Cmd.removeReaction if remove else Cmd.addReaction
        response = self.device.call("ChatManager", cmd.value, info={"msgId": mid, "reaction": emoji})
        self.check(response, cmd, expected)
        pause("settle.sort_spacing", module="chat")

    def row(self, emoji, all_users, visible):
        # EMMessageReaction.userCount 对应协议 count。自身标志依据完整成员，不依据截断结果。
        return {"reaction": emoji, "count": len(all_users), "userList": visible,
                "isAddedBySelf": self.user in all_users}

    def batch(self, mid, members, *, limit=50):
        cmd = Cmd.fetchReactionDetailBatch
        response = self.device.call("ChatManager", cmd.value, info={"msgId": mid, "limit": limit})
        # 外层表情没有顺序约束。只按表情对齐，不重排 userList，也不合并重复项。
        expected = [self.row(key, users, users[-limit:]) for key, users in sorted(members.items())]
        if isinstance(response.get("result"), list):
            response = dict(response, result=sorted(response["result"], key=lambda item: item["reaction"]))
        self.check(response, cmd, expected)
        return response["result"]

    def detail(self, mid, emoji, users, *, page_size=50):
        """逐页核对旧接口。最后一页恰好填满时，服务端可能还返回下一页游标。"""
        assert users, "旧接口对照需要至少一名已添加用户"
        cursor, complete, seen = "", [], set()

        def fetch(cursor):
            info = {"msgId": mid, "reaction": emoji, "cursor": cursor, "pageSize": page_size}
            return self.device.call("ChatManager", Cmd.fetchReactionDetail.value, info=info)

        for offset in range(0, len(users), page_size):
            response = fetch(cursor)
            page = users[offset:offset + page_size]
            next_cursor = ""
            if len(page) == page_size:
                more = offset + page_size < len(users)
                next_cursor = _Matcher(
                    "游标", lambda value, _: isinstance(value, str) and value not in seen
                    and (bool(value.strip()) or (not more and value == "")),
                    "必须为新游标" if more else "为空或为新游标",
                )
            self.check(response, Cmd.fetchReactionDetail, {
                "cursor": next_cursor, "list": [self.row(emoji, users, page)],
            })
            result = response["result"]
            cursor = result["cursor"]
            if cursor:
                seen.add(cursor)
            complete.extend(result["list"][0]["userList"])
        if cursor:
            # 已核对全部用户，只允许再读一次空页。多余用户或继续返回游标均失败。
            self.check(fetch(cursor), Cmd.fetchReactionDetail, {"cursor": "", "list": []})
        return dict(result["list"][0], userList=complete)

    def batch_error(self, mid, limit, code, description):
        cmd = Cmd.fetchReactionDetailBatch
        response = self.device.call("ChatManager", cmd.value, info={"msgId": mid, "limit": limit})
        self.check(response, cmd, {"code": code, "description": description})

    def switch(self, user):
        logout_for_offline(self.device, self.checks, device_name=self.name, module="chat")
        if user is not None:
            login_preserving_offline_events(self.device, self.checks, device_name=self.name,
                                            user_id=user, module="chat")
        return replace(self, user=user)

    @contextmanager
    def restore_session(self):
        try:
            yield
        finally:
            restore_user_login(self.device, user_id=self.user, module="chat")
            self.checks.assert_response_matches(
                self.device.call("Client", Cmd.getCurrentUser.value, info={}),
                expected={"manager": "Client", "cmd": Cmd.getCurrentUser.value,
                          "device": self.name, "result": self.user},
                ignore_keys={"sequence"},
            )


@pytest.fixture
def ab(device_a, device_b, assert_api, user_a, user_b):
    return (Participant(device_a, "deviceA", user_a, assert_api),
            Participant(device_b, "deviceB", user_b, assert_api))


@contextmanager
def group_message(a, b, others=()):
    invited = [b.user, *others]
    gid, _ = create_group(a.device, a.checks, owner=a.user, group_name=new_group_name("reaction"),
                          invite_members=invited)
    try:
        if len(invited) == 50:
            # SDK-15 的成员变更通知可能先于 B 的自动入群通知。服务端名单不含群主。
            cmd = Cmd.getGroupMemberListFromServer.value
            a.checks.assert_response_eventually(
                lambda: a.device.call("GroupManager", cmd, info={"groupId": gid, "cursor": "", "pageSize": 100}),
                key="timeout.member_state", interval="poll.member_state", module="group",
                expected={"manager": "GroupManager", "cmd": cmd, "device": a.name,
                          "result": {"cursor": "", "list": ExactItems(invited)}},
                ignore_keys={"sequence"},
            )
        else:
            wait_member_auto_joined(b.device, a.checks, group_id=gid, inviter=a.user)
        pause("step.interval", module="chat")
        mid = _send_group_message(a.device, b.device, a.checks, a.user, gid,
                                  type_key="txt", payload=_payload_for("txt", gid))
        pause("settle.parent_message", module="chat")
        yield mid
    finally:
        destroy_group(a.device, a.checks, gid)


@pytest.fixture(params=["single", GROUP])
def message(request, ab):
    a, b = ab
    if request.param == "group":
        with group_message(a, b) as mid:
            yield mid
    else:
        mid = _send_text_and_wait_received(a.device, b.device, a.checks, a.user, b.user,
                                           f"batch-{uuid.uuid4().hex[:8]}")
        pause("settle.parent_message", module="chat")
        yield mid


def test_batch_ascending(ab, message):
    """SDK-01/02 单聊、群聊两人依次添加，limit=50 返回 [A,B]。"""
    a, b = ab
    a.change(message)
    b.change(message)
    a.batch(message, {THUMB: [a.user, b.user]})


def test_batch_matches_full_detail(ab, message):
    """SDK-03/04/13 两端对比新旧接口四个字段，B 添加两种表情，A 仅添加一种。"""
    a, b = ab
    a.change(message)
    b.change(message)
    b.change(message, HEART)
    members = {THUMB: [a.user, b.user], HEART: [b.user]}
    for reader in (a, b):
        old = [reader.detail(message, key, users) for key, users in members.items()]
        batch = reader.batch(message, members)
        assert batch == sorted(old, key=lambda row: row["reaction"])


def test_batch_limit_one_vs_first_page(ab, message):
    """SDK-05 旧接口第一页 [A]，新接口 [B]，总数仍为 2，A 仍为已添加。"""
    a, b = ab
    a.change(message)
    b.change(message)
    users = [a.user, b.user]
    batch = a.batch(message, {THUMB: users}, limit=1)
    full = a.detail(message, THUMB, users, page_size=1)
    assert batch[0]["userList"] == full["userList"][-1:]


def test_batch_independent_reactions(ab, message):
    """SDK-09 两种表情的添加顺序相反，分别取最近 N 人。"""
    a, b = ab
    a.change(message)
    b.change(message, HEART)
    b.change(message)
    a.change(message, HEART)
    members = {THUMB: [a.user, b.user], HEART: [b.user, a.user]}
    for limit in (50, 1):
        a.batch(message, members, limit=limit)


def test_batch_readd_moves_to_end(ab, message):
    """SDK-10 A 删除后重新添加，应排在 B 后面。"""
    a, b = ab
    a.change(message)
    b.change(message)
    a.change(message, remove=True)
    a.batch(message, {THUMB: [b.user]})
    a.change(message)
    a.batch(message, {THUMB: [b.user, a.user]})


def test_batch_duplicate_keeps_order(ab, message):
    """SDK-12 重复添加被拒，原有顺序和数量不变。"""
    a, b = ab
    a.change(message)
    b.change(message)
    a.change(message, expected=DUPLICATE)
    a.batch(message, {THUMB: [a.user, b.user]})


def test_batch_repeatable(ab, message):
    """SDK-14 连续三次查询相同消息，每次都验证原始添加顺序。"""
    a, b = ab
    b.change(message)
    a.change(message)
    for _ in range(3):
        a.batch(message, {THUMB: [b.user, a.user]})


def test_batch_empty_and_removed(ab, message):
    """从无表情到两种表情，逐种删空，最后返回成功空列表。"""
    a, b = ab
    a.batch(message, {})
    a.change(message)
    b.change(message)
    b.change(message, HEART)
    a.batch(message, {THUMB: [a.user, b.user], HEART: [b.user]})
    a.change(message, remove=True)
    b.change(message, remove=True)
    a.batch(message, {HEART: [b.user]})
    b.change(message, HEART, remove=True)
    a.batch(message, {})


@contextmanager
def extra_members(count):
    if not has_rest_credentials():
        pytest.skip(f"本用例需要 REST 创建和清理 {count} 个额外群成员")
    with additional_users(count, get_sdk_login_password()) as users:
        pause("settle.normal", module="session")
        yield users


@pytest.mark.no_friend_setup
@pytest.mark.parametrize("size,limit", [
    pytest.param(4, 2, id="SDK-06-last-two"),
    pytest.param(4, 3, id="SDK-07-last-three"),
    pytest.param(4, 4, id="SDK-08-all-four"),
    pytest.param(51, 50, id="SDK-15-last-fifty"),
])
def test_batch_group_recent_members(ab, user_c, size, limit):
    """群内逐人添加，校验完整总数、截断后的身份顺序与旧接口完整列表末尾 N 人。"""
    a, b = ab
    with extra_members(size - 3) as extra:
        users = [a.user, b.user, user_c, *extra]
        with group_message(a, b, users[2:]) as mid:
            a.change(mid)
            b.change(mid)
            with b.restore_session():
                for member in users[2:]:
                    b.switch(member).change(mid)
            batch = a.batch(mid, {THUMB: users}, limit=limit)
            full = a.detail(mid, THUMB, users)
            assert batch[0]["userList"] == full["userList"][-limit:]


@pytest.mark.no_friend_setup
def test_batch_remove_middle_member(ab, user_c):
    """SDK-11 A、B、C 依次添加，B 删除后剩下 [A,C]。"""
    a, b = ab
    with group_message(a, b, [user_c]) as mid:
        a.change(mid)
        b.change(mid)
        with b.restore_session():
            b.switch(user_c).change(mid)
        a.batch(mid, {THUMB: [a.user, b.user, user_c]})
        b.change(mid, remove=True)
        b.batch(mid, {THUMB: [a.user, user_c]})


@pytest.mark.no_friend_setup
def test_batch_deleted_user_id(ab):
    """仅注销本用例刚创建的临时用户，注销后仍应保留原始 ID。"""
    if os.getenv("KEEP_TEST_USERS", "").lower() in ("true", "1"):
        pytest.skip("KEEP_TEST_USERS 禁止注销专项用户")
    a, b = ab
    # 群保持到注销后的查询结束，B 在注销前恢复，A/B/C 均不参与注销。
    with ExitStack() as resources:
        with extra_members(1) as (guest,):
            mid = resources.enter_context(group_message(a, b, [guest]))
            with b.restore_session():
                b.switch(guest).change(mid)
            a.batch(mid, {THUMB: [guest]})
        pause("settle.normal", module="chat")
        a.batch(mid, {THUMB: [guest]})


@pytest.mark.no_friend_setup
@pytest.mark.parametrize("limit", [-1, 0, 51])
def test_batch_invalid_limit(ab, limit):
    """非法 limit 交给 Core 校验，使用真实消息排除消息不存在的干扰。"""
    a, b = ab
    with group_message(a, b) as mid:
        a.batch_error(mid, limit, 110, "'limit' must be in [1, 50]")


@pytest.mark.no_friend_setup
def test_batch_empty_message_id(ab):
    """空消息 ID 返回 INVALID_PARAM。"""
    ab[0].batch_error("", 50, 110, "'messageId' can not be null")


@pytest.mark.no_friend_setup
def test_batch_missing_message(ab):
    """不存在的消息应返回错误，不得等同于有效消息没有表情。"""
    ab[0].batch_error("9223372036854775806", 50, 303, "msgbody is not_found")


@pytest.mark.parametrize("message,code,description", [
    pytest.param("single", 1302, "the user operation is illegal!", id="single"),
    pytest.param("group", 602, "The user not in this group!", id="group", marks=pytest.mark.no_friend_setup),
], indirect=["message"])
def test_batch_nonparticipant(ab, message, user_c, code, description):
    """C 未参与 A/B 单聊或未加入群，查询已有表情的消息应失败。"""
    a, b = ab
    a.change(message)
    a.batch(message, {THUMB: [a.user]})
    with b.restore_session():
        b.switch(user_c).batch_error(message, 50, code, description)


def test_batch_logged_out(ab, message):
    """退出登录后查询同一条有表情的消息，Desktop 会话层拒绝调用。"""
    a, b = ab
    a.change(message)
    b.batch(message, {THUMB: [a.user]})
    with b.restore_session():
        b.switch(None).batch_error(message, 50, -1006, "Login before using the session")
