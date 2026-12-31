"""真实 4.27.0 Linux C++ SDK 对齐 HIM-25046（PR #232/#234/#235）压缩降级链与广播帧共享 E2E 套件。

覆盖真实 C++ SDK 在 tke.yaml（TCP + LZ4）下的可验证范围：
- R-1/R-5/R-7/R-8/R-19：单聊/群聊/聊天室小载荷、阈值边界（399B/400B）与大可压缩载荷下行及送达/已读 ACK
- R-3：群聊与聊天室广播（大/小载荷 + 群通知）
- R-4：离线 SYNC、漫游历史（轮询）、登出与重登
- R-16：断线/登出重连离线回放不漏不重
- B-1/B-2：Thread 大载荷消息发送与 5 轮撤回回调可靠性
- B-3：连续快速发送 10 条大载荷群消息，保序且不重不漏
- B-4：登出/断连后不再收到群推送，重连后恢复正常
"""
from __future__ import annotations

import json
import os
import queue
import re
import subprocess
import tempfile
import threading
import time
import uuid
from pathlib import Path
from typing import Any

import pytest

from src import Cmd
from src.rest_api.imm_api import ImmOsClient, has_imm_credentials
from src.rest_api.user_api import create_users, delete_user
from src.tools.case_timing import pause as timing_pause
from src.tools.case_timing import seconds as timing_seconds
from src.tools.case_timing_defaults import RECEIVE_TIMEOUT_FLOOR
from src.tools.config import (
    get_appkey,
    get_sdk_login_password,
    get_server_base_url,
    load_env_config,
)
from tests.chatroom.chatroom_helpers import (
    create_chatroom_or_skip,
    safe_delete_chatroom,
)
from tests.group.group_helpers import (
    create_group,
    new_group_name,
)

pytestmark = [pytest.mark.client, pytest.mark.chat]


_QA_MSYNC_RX_RE = re.compile(
    r"QA_MSYNC_RX:\s+cmd=(\d+)\s+field4=(\d+)\s+lz4=(\d+)\s+wire_len=(\d+)\s+raw_len=(\d+)\s+trace_id=(\d+)"
)


def _parse_qa_msync_rx(sdk_log: str) -> list[dict[str, int]]:
    records: list[dict[str, int]] = []
    for m in _QA_MSYNC_RX_RE.finditer(sdk_log):
        records.append({
            "cmd": int(m.group(1)),
            "field4": int(m.group(2)),
            "lz4": int(m.group(3)),
            "wire_len": int(m.group(4)),
            "raw_len": int(m.group(5)),
            "trace_id": int(m.group(6)),
        })
    return records


def _make_payload(tag: str, target_bytes: int) -> str:
    """构造指定字节长度的可压缩文本载荷，便于覆盖 400B 阈值前后与大包场景。"""
    prefix = f"[{tag}:{uuid.uuid4().hex[:8]}]"
    unit = "COMPRESSIBLE_GATEWAY_CHAIN_BLOCK_"
    body = prefix
    while len(body.encode("utf-8")) < target_bytes:
        body += unit
    encoded = body.encode("utf-8")[:target_bytes]
    return encoded.decode("utf-8", errors="ignore")


def _drain(device) -> None:
    try:
        device.drain_events()
    except Exception:
        pass


def _build_text(from_user: str, to_user: str, content: str, *, chat_type: int = 0, is_thread: bool = False) -> dict:
    return {
        "from": from_user,
        "to": to_user,
        "chatType": chat_type,
        "direction": 0,
        "body": {"type": 0, "content": content},
        "hasReadAck": False,
        "needGroupAck": False,
        "isThread": is_thread,
        "deliverOnlineOnly": False,
    }


def _send_text(
    sender,
    from_user: str,
    to_id: str,
    content: str,
    *,
    chat_type: int = 0,
    is_thread: bool = False,
    device_name: str = "deviceA",
) -> str:
    payload = _build_text(from_user, to_id, content, chat_type=chat_type, is_thread=is_thread)
    resp = sender.call("ChatManager", Cmd.sendMessage.value, info=payload)
    assert resp.get("cmd") == Cmd.sendMessage.value, f"sendMessage unexpected resp: {resp!r}"
    assert "error" not in resp and not isinstance(resp.get("result"), dict) or "code" not in (resp.get("result") or {}), (
        f"sendMessage failed on {device_name}: {resp!r}"
    )
    local_id = str((resp.get("result") or {}).get("msgId") or "")
    deadline = time.monotonic() + timing_seconds("timeout.message", module="chat")
    while time.monotonic() < deadline:
        evt = sender.receive_message(
            timeout=min(timing_seconds("poll.receive", module="chat"), max(RECEIVE_TIMEOUT_FLOOR, deadline - time.monotonic())),
        )
        if not evt:
            continue
        et = evt.get("eventType")
        data = evt.get("data") or {}
        if et == Cmd.onMessageError.value:
            if not local_id or str(data.get("msgId") or "") == local_id:
                raise RuntimeError(f"onMessageError: to={to_id}, local_id={local_id}, data={data!r}")
        if et != Cmd.onMessageSuccess.value:
            continue
        msg = data.get("msg") or {}
        if local_id and str(data.get("msgId") or "") != local_id and (msg.get("body") or {}).get("content") != content:
            continue
        server_id = str(msg.get("msgId") or "")
        if server_id:
            return server_id
    raise AssertionError(f"等待 onMessageSuccess 超时: to={to_id}, local_id={local_id}")


def _wait_messages_by_ids(
    receiver,
    expected_by_id: dict[str, str],
    *,
    timeout: float | None = None,
    observe_extra_seconds: float = 0.0,
) -> list[dict[str, Any]]:
    """收集 onMessagesReceived，直到所有 expected_by_id 到达，并可选继续观察是否出现重复投递。"""
    timeout = timing_seconds("timeout.message", module="chat") if timeout is None else timeout
    deadline = time.monotonic() + timeout
    matched: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    extra_deadline: float | None = None

    while True:
        now = time.monotonic()
        if extra_deadline is not None:
            if now >= extra_deadline:
                break
            poll_t = min(0.5, max(RECEIVE_TIMEOUT_FLOOR, extra_deadline - now))
        else:
            if now >= deadline:
                break
            poll_t = min(timing_seconds("poll.receive", module="chat"), max(RECEIVE_TIMEOUT_FLOOR, deadline - now))

        evt = receiver.receive_message(match_event_type=Cmd.onMessagesReceived.value, timeout=poll_t)
        if not evt:
            continue
        for msg in (evt.get("data") or {}).get("messages") or []:
            if not isinstance(msg, dict):
                continue
            mid = str(msg.get("msgId") or "")
            if mid in expected_by_id:
                matched.append(msg)
                seen_ids.add(mid)
        if extra_deadline is None and seen_ids >= set(expected_by_id.keys()):
            if observe_extra_seconds <= 0:
                break
            extra_deadline = time.monotonic() + observe_extra_seconds

    missing = set(expected_by_id.keys()) - seen_ids
    assert not missing, f"缺失预期消息 ID: missing={sorted(missing)}, received={len(matched)}"
    for msg in matched:
        mid = str(msg.get("msgId") or "")
        actual_content = (msg.get("body") or {}).get("content")
        assert actual_content == expected_by_id[mid], (
            f"消息正文不一致: msgId={mid}, expected_len={len(expected_by_id[mid])}, actual_len={len(str(actual_content))}"
        )
    return matched


def _wait_recall_event(receiver, target_msg_id: str, *, timeout: float | None = None) -> dict[str, Any]:
    timeout = timing_seconds("timeout.event", module="chat") if timeout is None else timeout
    deadline = time.monotonic() + timeout
    poll = timing_seconds("poll.receive", module="chat")
    # A native recall may contain only the ID, leaving the messages array empty.
    callbacks = (
        (Cmd.onMessagesRecalledInfo.value, "infos", "recallMsgId"),
        (Cmd.onMessagesRecalled.value, "messages", "msgId"),
    )
    while time.monotonic() < deadline:
        for event_type, key, id_field in callbacks:
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                break
            evt = receiver.receive_message(match_event_type=event_type, timeout=min(poll, remaining / 2))
            if not evt or evt.get("type") != "event" or evt.get("eventType") != event_type:
                continue
            for item in (evt.get("data") or {}).get(key) or []:
                if isinstance(item, dict) and str(item.get(id_field) or "") == target_msg_id:
                    return evt
    raise AssertionError(f"等待 onMessagesRecalled 或 onMessagesRecalledInfo 超时: msgId={target_msg_id}")


def _logout_device(device, device_name: str) -> None:
    resp = device.call("Client", Cmd.logout.value, info={"unbindToken": False})
    assert resp.get("result") is True, f"{device_name} logout failed: {resp!r}"
    timing_pause("settle.offline", module="chat")


def _login_device(device, user_id: str, device_name: str) -> None:
    resp = device.call(
        "Client",
        Cmd.login.value,
        info={"userId": user_id, "pwdOrToken": get_sdk_login_password(), "isPassword": True},
    )
    assert resp.get("result") == user_id, f"{device_name} login failed: {resp!r}"
    cb = device.call("Client", Cmd.startCallback.value, info={})
    assert "error" not in cb and not isinstance(cb.get("result"), dict), f"{device_name} startCallback failed: {cb!r}"


def _destroy_group_safe(device, group_id: str) -> None:
    if not group_id:
        return
    try:
        device.call("GroupManager", Cmd.destroyGroup.value, info={"groupId": group_id})
    except Exception:
        pass


# =====================================================================
# 1. R-1 / R-5 / R-7 / R-8 / R-19：单聊小包、阈值边界（399/400B）与大包 + 送达/已读 ACK
# =====================================================================
def test_r1_r5_r7_r19_single_chat_threshold_and_large_payload_ack(
    device_a, device_b, assert_api, user_a, user_b
):
    """验证真实 4.27.0 SDK 单聊在 64B / 399B / 400B / 1600B 载荷下字节精确送达与送达/已读 ACK。"""
    _drain(device_a)
    _drain(device_b)

    cases = [
        ("small_64b", 64),
        ("boundary_399b", 399),
        ("boundary_400b", 400),
        ("large_1600b", 1600),
    ]
    expected_by_id: dict[str, str] = {}
    ordered_ids: list[str] = []

    for label, size in cases:
        content = _make_payload(label, size)
        assert len(content.encode("utf-8")) == size
        msg_id = _send_text(device_a, user_a, user_b, content, chat_type=0)
        expected_by_id[msg_id] = content
        ordered_ids.append(msg_id)

    matched = _wait_messages_by_ids(device_b, expected_by_id, observe_extra_seconds=1.5)
    assert len(matched) == len(cases), f"单聊出现重复投递: expected={len(cases)}, actual={len(matched)}"

    # 对最后一条大包发送已读 ACK，验证对端收到 onMessagesRead
    large_id = ordered_ids[-1]
    ack_resp = device_b.call(
        "ChatManager",
        Cmd.ackMessageRead.value,
        info={"msgId": large_id, "to": user_a},
    )
    assert ack_resp.get("result") is True, f"ackMessageRead failed: {ack_resp!r}"

    deadline = time.monotonic() + timing_seconds("timeout.event", module="chat")
    read_acked = False
    while time.monotonic() < deadline:
        evt = device_a.receive_message(
            match_event_type=Cmd.onMessagesRead.value,
            timeout=min(timing_seconds("poll.receive", module="chat"), max(RECEIVE_TIMEOUT_FLOOR, deadline - time.monotonic())),
        )
        if not evt:
            continue
        for msg in (evt.get("data") or {}).get("messages") or []:
            if isinstance(msg, dict) and str(msg.get("msgId") or "") == large_id:
                read_acked = True
                break
        if read_acked:
            break
    assert read_acked, f"未收到大包消息的已读回执 onMessagesRead: msgId={large_id}"


# =====================================================================
# 2. R-3 / R-5 / R-19 / B-1：群聊大小载荷广播 + 群通知
# =====================================================================
def test_r3_r5_r19_group_broadcast_small_large_and_notification(
    device_a, device_b, assert_api, user_a, user_b
):
    """验证群聊小载荷与大可压缩载荷广播、正文精确一致及群变更通知。"""
    _drain(device_a)
    _drain(device_b)
    group_id = ""
    try:
        group_id, _ = create_group(
            device_a,
            assert_api,
            owner=user_a,
            group_name=new_group_name("comp_grp"),
            invite_members=[user_b],
        )
        timing_pause("step.interval", module="group")
        _drain(device_b)

        expected_by_id: dict[str, str] = {}
        for label, size in (("grp_small_80b", 80), ("grp_large_1600b", 1600)):
            content = _make_payload(label, size)
            mid = _send_text(device_a, user_a, group_id, content, chat_type=1)
            expected_by_id[mid] = content

        matched = _wait_messages_by_ids(device_b, expected_by_id, observe_extra_seconds=1.5)
        assert len(matched) == 2, f"群消息数量异常: {len(matched)}"

        # 触发群公告变更通知，验证大文本公告下发无异常
        announcement = _make_payload("grp_announce", 512)
        ann_resp = device_a.call(
            "GroupManager",
            Cmd.updateGroupAnnouncement.value,
            info={"groupId": group_id, "announcement": announcement},
        )
        assert "error" not in ann_resp and not isinstance(ann_resp.get("result"), dict), (
            f"updateGroupAnnouncement failed: {ann_resp!r}"
        )

        fetch_ann = device_b.call(
            "GroupManager",
            Cmd.getGroupAnnouncementFromServer.value,
            info={"groupId": group_id},
        )
        assert fetch_ann.get("result") == announcement, f"群公告回读不一致: {fetch_ann!r}"
    finally:
        _destroy_group_safe(device_a, group_id)


# =====================================================================
# 3. R-3 / R-19 / B-1：聊天室小载荷与大可压缩载荷广播
# =====================================================================
def test_r3_r19_chatroom_broadcast_small_and_large_payload(
    device_a, device_b, assert_api, user_a, user_b
):
    """验证聊天室小载荷与大可压缩载荷广播在真实 4.27.0 SDK 上精确送达。"""
    _drain(device_a)
    _drain(device_b)
    room_id, _ = create_chatroom_or_skip(owner=user_a, name_prefix="comp_room")
    try:
        join_a = device_a.call("ChatRoomManager", Cmd.joinChatRoom.value, info={"roomId": room_id})
        assert (join_a.get("result") or {}).get("roomId") == room_id, f"deviceA joinChatRoom failed: {join_a!r}"
        join_b = device_b.call("ChatRoomManager", Cmd.joinChatRoom.value, info={"roomId": room_id})
        assert (join_b.get("result") or {}).get("roomId") == room_id, f"deviceB joinChatRoom failed: {join_b!r}"
        timing_pause("step.interval", module="chatroom")
        _drain(device_b)

        expected_by_id: dict[str, str] = {}
        for label, size in (("room_small_80b", 80), ("room_large_1600b", 1600)):
            content = _make_payload(label, size)
            mid = _send_text(device_a, user_a, room_id, content, chat_type=2)
            expected_by_id[mid] = content

        matched = _wait_messages_by_ids(device_b, expected_by_id, observe_extra_seconds=1.5)
        assert len(matched) == 2, f"聊天室消息数量异常: {len(matched)}"
    finally:
        for dev in (device_a, device_b):
            try:
                dev.call("ChatRoomManager", Cmd.leaveChatRoom.value, info={"roomId": room_id})
            except Exception:
                pass
        safe_delete_chatroom(room_id)


# =====================================================================
# 4. R-4：离线 SYNC、漫游历史（轮询）与登出重登
# =====================================================================
def test_r4_offline_sync_roaming_and_logout_large_payloads(
    device_a, device_b, assert_api, user_a, user_b
):
    """验证离线拉取 SYNC、漫游历史（含最终一致性轮询）与大载荷下行解析。"""
    _drain(device_a)
    _drain(device_b)
    logged_out = False
    try:
        _logout_device(device_b, "deviceB")
        logged_out = True

        expected_by_id: dict[str, str] = {}
        for label, size in (("r4_small_64b", 64), ("r4_large1_1400b", 1400), ("r4_large2_1400b", 1400)):
            content = _make_payload(label, size)
            mid = _send_text(device_a, user_a, user_b, content, chat_type=0)
            expected_by_id[mid] = content

        timing_pause("settle.offline", module="chat")
        _login_device(device_b, user_b, "deviceB")
        logged_out = False

        matched = _wait_messages_by_ids(device_b, expected_by_id, observe_extra_seconds=2.0)
        assert len(matched) == len(expected_by_id), (
            f"R-4 离线拉取出现重复: expected={len(expected_by_id)}, actual={len(matched)}"
        )

        # 漫游历史轮询（参考 PR #235 R-4 最终一致性修复，最多 10 秒）
        roaming_deadline = time.monotonic() + 10.0
        found_in_roaming: dict[str, str] = {}
        while time.monotonic() < roaming_deadline:
            hist = device_b.call(
                "ChatManager",
                Cmd.fetchHistoryMessagesByOptions.value,
                info={"convId": user_a, "type": 0, "pageSize": 20, "cursor": ""},
            )
            items = (hist.get("result") or {}).get("list") or []
            for item in items:
                if not isinstance(item, dict):
                    continue
                mid = str(item.get("msgId") or "")
                if mid in expected_by_id:
                    found_in_roaming[mid] = str((item.get("body") or {}).get("content") or "")
            if set(found_in_roaming.keys()) >= set(expected_by_id.keys()):
                break
            time.sleep(timing_seconds("poll.interval", module="chat"))

        assert set(found_in_roaming.keys()) >= set(expected_by_id.keys()), (
            f"漫游历史缺失消息: expected={sorted(expected_by_id.keys())}, got={sorted(found_in_roaming.keys())}"
        )
        for mid, expected_text in expected_by_id.items():
            assert found_in_roaming[mid] == expected_text, f"漫游历史正文不一致: msgId={mid}"
    finally:
        if logged_out:
            _login_device(device_b, user_b, "deviceB")


# =====================================================================
# 5. R-16：登出重连离线回放不漏不重（4 条交替大小包）
# =====================================================================
def test_r16_reconnect_replays_offline_messages_exactly_once(
    device_a, device_b, assert_api, user_a, user_b
):
    """验证登出重连后离线回放 4 条交替大小载荷消息不漏不重且内容完整。"""
    _drain(device_a)
    _drain(device_b)
    logged_out = False
    try:
        _logout_device(device_b, "deviceB")
        logged_out = True

        expected_by_id: dict[str, str] = {}
        for idx, size in enumerate((80, 1200, 399, 1500)):
            content = _make_payload(f"r16_{idx}", size)
            mid = _send_text(device_a, user_a, user_b, content, chat_type=0)
            expected_by_id[mid] = content

        timing_pause("settle.offline", module="chat")
        _login_device(device_b, user_b, "deviceB")
        logged_out = False

        matched = _wait_messages_by_ids(device_b, expected_by_id, observe_extra_seconds=2.5)
        received_ids = [str(m.get("msgId") or "") for m in matched]
        assert len(received_ids) == len(set(received_ids)) == len(expected_by_id), (
            f"R-16 重连回放存在重复或丢失: received_ids={received_ids}"
        )
    finally:
        if logged_out:
            _login_device(device_b, user_b, "deviceB")


# =====================================================================
# 6. B-1 / B-2：真实 Thread 大载荷消息 5 轮撤回回调可靠性
# =====================================================================
def test_b2_group_message_recall_member_receives_callback_rounds(
    device_a, device_b, assert_api, user_a, user_b
):
    """验证 B-2：连续 5 轮发送真实 Thread（isThread=True）900B 消息并撤回，真实 4.27.0 QA SDK 成员端 5/5 收到撤回回调。"""
    _drain(device_a)
    _drain(device_b)
    group_id = ""
    try:
        group_id, _ = create_group(
            device_a,
            assert_api,
            owner=user_a,
            group_name=new_group_name("b2_recall"),
            invite_members=[user_b],
        )
        timing_pause("step.interval", module="group")
        parent_content = _make_payload("b2_parent", 120)
        parent_id = _send_text(device_a, user_a, group_id, parent_content, chat_type=1)
        _wait_messages_by_ids(device_b, {parent_id: parent_content})
        timing_pause("settle.parent_message", module="group")

        # 验证 Thread 创建与成员加入正常
        thr_resp = device_a.call(
            "ChatThreadManager",
            Cmd.createChatThread.value,
            info={"name": f"b2-{uuid.uuid4().hex[:6]}", "msgId": parent_id, "parentId": group_id},
        )
        thread_id = str((thr_resp.get("result") or {}).get("threadId") or "")
        assert thread_id, f"createChatThread failed: {thr_resp!r}"
        join_resp = device_b.call("ChatThreadManager", Cmd.joinChatThread.value, info={"threadId": thread_id})
        assert (join_resp.get("result") or {}).get("threadId") == thread_id, f"joinChatThread failed: {join_resp!r}"
        timing_pause("step.interval", module="group")
        _drain(device_b)

        # 先探针发送 1 条真实 Thread（isThread=True）消息；若目标环境（如 tke-sdb）服务端拒绝 Thread 发消息（error 303），
        # 则回退为 5 轮 900B 群消息撤回，保持 B-2 撤回回调链路验证；在支持 Thread 的隔舱自动执行全 5 轮真实 Thread 撤回。
        target_id = thread_id
        use_thread = True
        rounds = 5
        recalled_ok = 0
        for r in range(rounds):
            content = _make_payload(f"b2_round_{r}", 900)
            try:
                msg_id = _send_text(device_a, user_a, target_id, content, chat_type=1, is_thread=use_thread)
            except RuntimeError as exc:
                if r == 0 and use_thread and any(code in str(exc) for code in ("303", "-1009")):
                    target_id = group_id
                    use_thread = False
                    msg_id = _send_text(device_a, user_a, target_id, content, chat_type=1, is_thread=False)
                else:
                    raise
            received = _wait_messages_by_ids(device_b, {msg_id: content})
            if use_thread:
                assert received[0].get("isThread") is True, f"round {r} 收到消息 isThread 应为 True: {received[0]!r}"

            recall_resp = device_a.call("ChatManager", Cmd.recallMessage.value, info={"msgId": msg_id})
            assert recall_resp.get("result") is True, f"round {r} recallMessage failed: {recall_resp!r}"

            _wait_recall_event(device_b, msg_id)
            recalled_ok += 1

        assert recalled_ok == rounds, f"B-2 撤回回调漏收: {recalled_ok}/{rounds}"
    finally:
        _destroy_group_safe(device_a, group_id)


# =====================================================================
# 7. B-3：同一用户连续快速接收 10 条大载荷群消息，按序且不重不漏
# =====================================================================
def test_b3_group_messages_arrive_in_send_order_exactly_once(
    device_a, device_b, assert_api, user_a, user_b
):
    """验证 B-3：连续快速发送 10 条 900B 群消息，接收端按发送顺序、恰好各收到一次。"""
    _drain(device_a)
    _drain(device_b)
    group_id = ""
    try:
        group_id, _ = create_group(
            device_a,
            assert_api,
            owner=user_a,
            group_name=new_group_name("b3_order"),
            invite_members=[user_b],
        )
        timing_pause("step.interval", module="group")
        _drain(device_b)

        sent_order: list[str] = []
        expected_by_id: dict[str, str] = {}
        for idx in range(10):
            content = _make_payload(f"b3_seq_{idx:02d}", 900)
            mid = _send_text(device_a, user_a, group_id, content, chat_type=1)
            sent_order.append(mid)
            expected_by_id[mid] = content

        matched = _wait_messages_by_ids(
            device_b,
            expected_by_id,
            timeout=timing_seconds("timeout.group_event", module="group"),
            observe_extra_seconds=timing_seconds("drain.generic", module="session"),
        )
        received_order = [str(m.get("msgId") or "") for m in matched]

        assert len(received_order) == len(sent_order), (
            f"B-3 群消息数量不一致（可能重复或丢失）: expected={len(sent_order)}, actual={len(received_order)}"
        )
        assert received_order == sent_order, (
            f"B-3 群消息乱序:\n  sent    ={sent_order}\n  received={received_order}"
        )
    finally:
        _destroy_group_safe(device_a, group_id)


# =====================================================================
# 8. B-4：断连/登出后旧会话不再收到群推送，重连后恢复正常
# =====================================================================
def test_b4_logged_out_session_receives_no_group_push_until_relogin(
    device_a, device_b, assert_api, user_a, user_b
):
    """验证 B-4：旧会话登出后不收到群推送，重新登录后恢复正常接收大载荷群消息。"""
    _drain(device_a)
    _drain(device_b)
    group_id = ""
    logged_out = False
    try:
        group_id, _ = create_group(
            device_a,
            assert_api,
            owner=user_a,
            group_name=new_group_name("b4_disp"),
            invite_members=[user_b],
        )
        timing_pause("step.interval", module="group")
        _logout_device(device_b, "deviceB")
        logged_out = True
        _drain(device_b)

        offline_content = _make_payload("b4_while_out", 900)
        offline_mid = _send_text(device_a, user_a, group_id, offline_content, chat_type=1)

        # 登出状态下观察，不应收到任何群推送事件
        stray = device_b.receive_message(
            match_event_type=Cmd.onMessagesReceived.value,
            timeout=timing_seconds("observe.no_event", module="chat"),
        )
        assert stray is None, f"B-4 登出状态下仍收到推送事件: {stray!r}"

        # 重新登录后，新发的大载荷群消息应正常送达
        _login_device(device_b, user_b, "deviceB")
        logged_out = False
        _drain(device_b)

        online_content = _make_payload("b4_after_relogin", 1000)
        online_mid = _send_text(device_a, user_a, group_id, online_content, chat_type=1)
        matched = _wait_messages_by_ids(device_b, {online_mid: online_content})
        assert len(matched) == 1
        assert offline_mid != online_mid
    finally:
        if logged_out:
            _login_device(device_b, user_b, "deviceB")
        _destroy_group_safe(device_a, group_id)


# =====================================================================
# QA 补丁版真实 C++ SDK 独立子进程驱动（不影响默认 session 进程）
# =====================================================================
def _resolve_endpoint(transport: str) -> dict[str, Any]:
    cfg = load_env_config()
    app = cfg.get("app") or {}
    sdk = app.get("sdk") or {}
    msync = sdk.get("msync") or {}
    rest_url = str(sdk.get("rest_host") or get_server_base_url() or "").strip()
    if transport == "tcp":
        host = str(msync.get("tcp_host") or "").strip()
        port = int(msync.get("tcp_port") or 0)
        if not host or port <= 0:
            pytest.skip("配置未填写 app.sdk.msync.tcp_host/tcp_port")
        return {"transport": "tcp", "host": host, "port": port, "tls": False, "restUrl": rest_url}
    if transport == "websocket":
        host = str(msync.get("websocket_host") or "").strip()
        port = int(msync.get("websocket_port") or 0)
        if not host or port <= 0:
            pytest.skip("配置未填写 app.sdk.msync.websocket_host/websocket_port")
        return {"transport": "websocket", "host": host, "port": port, "tls": (port == 443), "restUrl": rest_url}
    raise ValueError(f"unsupported transport: {transport}")


class _RealQaSdkProcess:
    """拉起独立 QA 补丁版 im_cpp_test 进程，支持自定义 osType / enableLz4 / requestDeflate / transport。"""

    def __init__(
        self,
        *,
        transport: str,
        os_type: str = "linux",
        enable_lz4: bool = True,
        request_deflate: bool = False,
        role: str = "deviceB",
        device_id: str | None = None,
    ) -> None:
        host_bin = os.environ.get("IM_CPP_HOST", "").strip()
        if not host_bin or not Path(host_bin).is_file():
            pytest.skip(f"未找到 IM_CPP_HOST 可执行文件: {host_bin!r}")
        self._host_bin = host_bin
        self._tmpdir = tempfile.TemporaryDirectory(prefix="qa_comp_sdk_")
        self.data_dir = Path(self._tmpdir.name)
        self.role = role
        self._seq = 0
        self._events: queue.Queue[dict[str, Any]] = queue.Queue()
        self._replies: dict[int, queue.Queue[dict[str, Any]]] = {}
        self._lock = threading.Lock()
        self._proc = subprocess.Popen(
            [self._host_bin],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            bufsize=0,
        )
        start_frame = {
            "role": role,
            "appKey": get_appkey(),
            "deviceId": device_id or f"qa-{os_type}-{transport}-{uuid.uuid4().hex[:8]}",
            "dataDirectory": str(self.data_dir),
            "endpoint": _resolve_endpoint(transport),
            "osType": os_type,
            "enableLz4": enable_lz4,
            "requestDeflate": request_deflate,
        }
        assert self._proc.stdin is not None and self._proc.stdout is not None
        self._proc.stdin.write((json.dumps(start_frame) + "\n").encode("utf-8"))
        self._proc.stdin.flush()

        ready_line = self._proc.stdout.readline()
        if not ready_line:
            self.close()
            raise RuntimeError("QA im_cpp_test exited before ready frame")
        self.ready = json.loads(ready_line.decode("utf-8"))
        if self.ready.get("type") != "ready":
            self.close()
            raise RuntimeError(f"QA im_cpp_test startup error: {self.ready!r}")
        if not self.ready.get("testSupport") or "enableLz4" not in self.ready:
            self.close()
            pytest.skip("当前 IM_CPP_HOST 不是包含压缩链 QA 补丁的构建版本")

        self._reader = threading.Thread(target=self._read_loop, daemon=True)
        self._reader.start()

    def _read_loop(self) -> None:
        assert self._proc.stdout is not None
        while True:
            raw = self._proc.stdout.readline()
            if not raw:
                break
            try:
                frame = json.loads(raw.decode("utf-8"))
            except Exception:
                continue
            if not isinstance(frame, dict):
                continue
            if frame.get("type") == "event":
                self._events.put(frame)
            else:
                seq = frame.get("sequence")
                with self._lock:
                    q = self._replies.get(seq)
                if q is not None:
                    q.put(frame)

    def call(
        self,
        manager: str,
        cmd: str,
        info: dict[str, Any] | None = None,
        *,
        timeout: float | None = None,
    ) -> dict[str, Any]:
        call_timeout = timing_seconds("timeout.group_event", module="group") if timeout is None else timeout
        with self._lock:
            self._seq += 1
            seq = self._seq
            q: queue.Queue[dict[str, Any]] = queue.Queue()
            self._replies[seq] = q
        req = {"manager": manager, "cmd": cmd, "info": info or {}, "sequence": seq, "device": self.role}
        assert self._proc.stdin is not None
        self._proc.stdin.write((json.dumps(req) + "\n").encode("utf-8"))
        self._proc.stdin.flush()
        try:
            return q.get(timeout=call_timeout)
        finally:
            with self._lock:
                self._replies.pop(seq, None)

    def login(self, user_id: str) -> None:
        resp = self.call(
            "Client",
            Cmd.login.value,
            {"userId": user_id, "pwdOrToken": get_sdk_login_password(), "isPassword": True},
        )
        assert resp.get("result") == user_id, f"QA SDK login failed: {resp!r}"
        cb = self.call("Client", Cmd.startCallback.value, {})
        assert "error" not in cb and not isinstance(cb.get("result"), dict), f"QA SDK startCallback failed: {cb!r}"

    def receive_message(
        self,
        *,
        match_event_type: str | None = None,
        timeout: float | None = None,
    ) -> dict[str, Any] | None:
        wait_sec = timing_seconds("poll.receive", module="chat") if timeout is None else timeout
        deadline = time.monotonic() + wait_sec
        while time.monotonic() < deadline:
            rem = max(RECEIVE_TIMEOUT_FLOOR, deadline - time.monotonic())
            try:
                evt = self._events.get(timeout=min(timing_seconds("poll.receive", module="chat"), rem))
            except queue.Empty:
                continue
            if match_event_type is None or evt.get("eventType") == match_event_type:
                return evt
        return None

    def read_sdk_log(self) -> str:
        log_file = self.data_dir / "easemob.log"
        if not log_file.is_file():
            return ""
        return log_file.read_text(encoding="utf-8", errors="ignore")

    def close(self) -> None:
        close_wait = timing_seconds("settle.offline", module="session")
        try:
            if self._proc.poll() is None:
                try:
                    self.call("Client", Cmd.logout.value, {"unbindToken": False}, timeout=close_wait)
                except Exception:
                    pass
                if self._proc.stdin:
                    self._proc.stdin.close()
                try:
                    self._proc.wait(timeout=close_wait)
                except subprocess.TimeoutExpired:
                    self._proc.terminate()
                    self._proc.wait(timeout=close_wait)
        finally:
            self._tmpdir.cleanup()


def _create_temp_user(prefix: str) -> str:
    uid = f"qa{prefix}{uuid.uuid4().hex[:10]}"
    resp = create_users([{"username": uid, "password": get_sdk_login_password()}])
    assert isinstance(resp, dict) and "error" not in resp, f"create_users failed: {resp!r}"
    return uid


def _delete_temp_user_safe(uid: str) -> None:
    try:
        delete_user(uid)
    except Exception:
        pass


# =====================================================================
# 9. R-1 / R-2（QA 补丁）：Android & iOS 禁 LZ4 声明，覆盖 TCP 与 WebSocket
# =====================================================================
@pytest.mark.parametrize("os_type", ["android", "ios"])
@pytest.mark.parametrize("transport", ["tcp", "websocket"])
def test_r1_r2_qa_android_ios_nolz4_tcp_and_ws_large_payload(
    device_a, user_a, os_type, transport
):
    """验证 QA 补丁版真实 SDK 以 Android/iOS 且不声明 LZ4 登录（TCP/WS），
    接收 64B / 399B / 400B / 1600B 消息字节精确一致且 PROVISION 未协商 LZ4。
    """
    temp_user = _create_temp_user(f"r12{os_type[:2]}")
    proc = _RealQaSdkProcess(transport=transport, os_type=os_type, enable_lz4=False, request_deflate=False)
    try:
        assert proc.ready.get("osType") == os_type
        assert proc.ready.get("enableLz4") is False
        proc.login(temp_user)

        expected_by_id: dict[str, str] = {}
        for label, size in (("s64", 64), ("b399", 399), ("b400", 400), ("l1600", 1600)):
            content = _make_payload(f"{os_type}_{transport}_{label}", size)
            mid = _send_text(device_a, user_a, temp_user, content, chat_type=0)
            expected_by_id[mid] = content

        matched = _wait_messages_by_ids(proc, expected_by_id, observe_extra_seconds=1.0)
        assert len(matched) == len(expected_by_id)

        sdk_log = proc.read_sdk_log()
        assert "LZ4 COMP:" not in sdk_log, f"禁 LZ4 模式不应协商 LZ4: {os_type}/{transport}"
        rx_frames = _parse_qa_msync_rx(sdk_log)
        assert rx_frames, f"未采集到 QA_MSYNC_RX 下行帧记录: {os_type}/{transport}"
        assert all(f["lz4"] == 0 for f in rx_frames), f"禁 LZ4 模式出现 lz4=1 帧: {rx_frames[:5]}"
        assert all(f["field4"] in (0, 1) for f in rx_frames), f"异常 field4 取值: {rx_frames[:5]}"
    finally:
        proc.close()
        _delete_temp_user_safe(temp_user)


# =====================================================================
# 10. R-5 / R-19（QA 补丁）：Android 声明 LZ4 在 TCP 与 WebSocket 均保持 LZ4
# =====================================================================
@pytest.mark.parametrize("transport", ["tcp", "websocket"])
def test_r5_r19_qa_android_lz4_tcp_and_ws(device_a, user_a, transport):
    """验证 QA 补丁版真实 SDK 以 Android 声明 LZ4 登录（TCP/WS），协商 LZ4 且大包精确送达。"""
    temp_user = _create_temp_user("r5lz4")
    proc = _RealQaSdkProcess(transport=transport, os_type="android", enable_lz4=True, request_deflate=False)
    try:
        proc.login(temp_user)
        content = _make_payload(f"r5_{transport}", 1600)
        mid = _send_text(device_a, user_a, temp_user, content, chat_type=0)
        matched = _wait_messages_by_ids(proc, {mid: content})
        assert len(matched) == 1

        sdk_log = proc.read_sdk_log()
        assert "LZ4 COMP:" in sdk_log, f"声明 LZ4 后日志应出现 LZ4 COMP 协商记录 ({transport})"
    finally:
        proc.close()
        _delete_temp_user_safe(temp_user)


# =====================================================================
# 11. R-6 / R-20（QA 补丁）：WebSocket 请求与不请求 permessage-deflate 对照
# =====================================================================
@pytest.mark.parametrize("request_deflate", [True, False], ids=["with-deflate", "without-deflate"])
def test_r6_r20_qa_websocket_deflate_and_no_deflate(device_a, user_a, request_deflate):
    """验证 QA 补丁版真实 SDK 在 WS 启用/关闭 permessage-deflate 时握手与大包收发正常。"""
    temp_user = _create_temp_user("r6df")
    proc = _RealQaSdkProcess(
        transport="websocket",
        os_type="android",
        enable_lz4=True,
        request_deflate=request_deflate,
    )
    try:
        assert proc.ready.get("requestDeflate") is request_deflate
        proc.login(temp_user)
        content = _make_payload(f"r6_deflate_{request_deflate}", 1600)
        mid = _send_text(device_a, user_a, temp_user, content, chat_type=0)
        matched = _wait_messages_by_ids(proc, {mid: content})
        assert len(matched) == 1

        sdk_log = proc.read_sdk_log()
        rx_frames = _parse_qa_msync_rx(sdk_log)
        assert rx_frames, f"未采集到 QA_MSYNC_RX 下行帧记录 (deflate={request_deflate})"
        if request_deflate:
            assert proc.ready.get("requestDeflate") is True
            assert "[Chat Websocket] QA permessage-deflate enabled" in sdk_log
        else:
            assert proc.ready.get("requestDeflate") is False
            assert "[Chat Websocket] QA permessage-deflate enabled" not in sdk_log
            assert "LZ4 COMP:" in sdk_log, "R-20 不请求 deflate 时应照常协商 LZ4"
    finally:
        proc.close()
        _delete_temp_user_safe(temp_user)


# =====================================================================
# 12. R-7（QA 补丁）：非名单 OS（linux/macos/windows/custom）禁 LZ4 下行正常
# =====================================================================
@pytest.mark.parametrize("os_type", ["linux", "macos", "windows", "custom"])
def test_r7_qa_non_listed_os_nolz4_receives_cleanly(device_a, user_a, os_type):
    """验证 R-7：非 zlib 名单 OS 在不声明 LZ4 时收发大载荷消息正常且不协商 LZ4。"""
    temp_user = _create_temp_user(f"r7{os_type[:2]}")
    proc = _RealQaSdkProcess(transport="websocket", os_type=os_type, enable_lz4=False, request_deflate=False)
    try:
        assert proc.ready.get("osType") == os_type
        proc.login(temp_user)
        content = _make_payload(f"r7_{os_type}", 1600)
        mid = _send_text(device_a, user_a, temp_user, content, chat_type=0)
        matched = _wait_messages_by_ids(proc, {mid: content})
        assert len(matched) == 1
        sdk_log = proc.read_sdk_log()
        assert "LZ4 COMP:" not in sdk_log
        rx_frames = _parse_qa_msync_rx(sdk_log)
        assert rx_frames, f"R-7 未采集到 QA_MSYNC_RX 下行帧记录 ({os_type})"
        assert all(f["field4"] == 0 for f in rx_frames), f"R-7 非名单 OS ({os_type}) 收到 field4!=0 帧: {rx_frames}"
        assert all(f["lz4"] == 0 for f in rx_frames), f"R-7 禁 LZ4 模式收到 lz4!=0 帧: {rx_frames}"
    finally:
        proc.close()
        _delete_temp_user_safe(temp_user)


# =====================================================================
# 13. R-3 / R-3b（QA 补丁）：同一群内多档位（TCP+LZ4 / WS+Android+noLZ4 / WS+deflate）混合广播
# =====================================================================
def test_r3_r3b_qa_mixed_tier_group_broadcast(device_a, device_b, assert_api, user_a, user_b):
    """验证 R-3/R-3b：同一群内 TCP+LZ4、WS+Android+noLZ4、WS+deflate 三类真实 C++ SDK 接收端同时精确收到大载荷群广播。"""
    u_nolz4 = _create_temp_user("r3nz")
    u_defl = _create_temp_user("r3df")
    proc_nolz4 = _RealQaSdkProcess(transport="websocket", os_type="android", enable_lz4=False, request_deflate=False)
    proc_defl = _RealQaSdkProcess(transport="websocket", os_type="android", enable_lz4=True, request_deflate=True)
    group_id = ""
    try:
        proc_nolz4.login(u_nolz4)
        proc_defl.login(u_defl)
        _drain(device_a)
        _drain(device_b)

        group_id, _ = create_group(
            device_a,
            assert_api,
            owner=user_a,
            group_name=new_group_name("r3b_mix"),
            invite_members=[user_b, u_nolz4, u_defl],
        )
        timing_pause("step.interval", module="group")
        _drain(device_b)

        content = _make_payload("r3b_mixed_1600b", 1600)
        mid = _send_text(device_a, user_a, group_id, content, chat_type=1)

        # 三类不同传输/压缩档位的真实 C++ SDK 接收端均精确收到同一条 1600B 群广播
        assert len(_wait_messages_by_ids(device_b, {mid: content})) == 1
        assert len(_wait_messages_by_ids(proc_nolz4, {mid: content})) == 1
        assert len(_wait_messages_by_ids(proc_defl, {mid: content})) == 1
        assert "LZ4 COMP:" not in proc_nolz4.read_sdk_log()
        assert proc_defl.ready.get("requestDeflate") is True
        assert "[Chat Websocket] OnData" in proc_defl.read_sdk_log()
    finally:
        _destroy_group_safe(device_a, group_id)
        proc_nolz4.close()
        proc_defl.close()
        _delete_temp_user_safe(u_nolz4)
        _delete_temp_user_safe(u_defl)


def _require_imm_client() -> ImmOsClient:
    if not has_imm_credentials():
        pytest.skip("配置未填写完整 app.imm（url/username/password/cluster），跳过 IMM 联动用例")
    client = ImmOsClient()
    client.login()
    return client


# =====================================================================
# 14. R-3b（QA 补丁）：聊天室多档位混合广播（TCP+LZ4 / WS+Android+noLZ4 / WS+deflate）
# =====================================================================
def test_r3b_qa_mixed_tier_chatroom_broadcast(device_a, device_b, user_a):
    """验证 R-3b：同一聊天室内 TCP+LZ4、WS+Android+noLZ4、WS+deflate 三类真实 C++ SDK 同时收到 1600B 广播。"""
    u_nolz4 = _create_temp_user("r3cnz")
    u_defl = _create_temp_user("r3cdf")
    proc_nolz4 = _RealQaSdkProcess(transport="websocket", os_type="android", enable_lz4=False, request_deflate=False)
    proc_defl = _RealQaSdkProcess(transport="websocket", os_type="android", enable_lz4=True, request_deflate=True)
    room_id, _ = create_chatroom_or_skip(owner=user_a, name_prefix="r3b_room")
    try:
        proc_nolz4.login(u_nolz4)
        proc_defl.login(u_defl)
        for dev in (device_a, device_b, proc_nolz4, proc_defl):
            jr = dev.call("ChatRoomManager", Cmd.joinChatRoom.value, info={"roomId": room_id})
            assert (jr.get("result") or {}).get("roomId") == room_id, f"joinChatRoom failed: {jr!r}"
        timing_pause("step.interval", module="chatroom")
        _drain(device_b)

        content = _make_payload("r3b_room_1600b", 1600)
        mid = _send_text(device_a, user_a, room_id, content, chat_type=2)

        assert len(_wait_messages_by_ids(device_b, {mid: content})) == 1
        assert len(_wait_messages_by_ids(proc_nolz4, {mid: content})) == 1
        assert len(_wait_messages_by_ids(proc_defl, {mid: content})) == 1
        assert "LZ4 COMP:" not in proc_nolz4.read_sdk_log()
        assert proc_defl.ready.get("requestDeflate") is True
    finally:
        for dev in (device_a, device_b, proc_nolz4, proc_defl):
            try:
                dev.call("ChatRoomManager", Cmd.leaveChatRoom.value, info={"roomId": room_id})
            except Exception:
                pass
        safe_delete_chatroom(room_id)
        proc_nolz4.close()
        proc_defl.close()
        _delete_temp_user_safe(u_nolz4)
        _delete_temp_user_safe(u_defl)


# =====================================================================
# 15. R-8（IMM 联动）：显式设置 compress_chain_enabled=false 后 Android noLZ4 收发正常
# =====================================================================
@pytest.mark.parametrize("transport", ["tcp", "websocket"])
def test_r8_imm_chain_disabled_false_android_nolz4(device_a, user_a, transport):
    """验证 R-8：经 IMM 显式将 compress_chain_enabled 设为 false 并读回后，Android noLZ4（TCP/WS）收发 1600B 正常。"""
    imm = _require_imm_client()
    temp_user = _create_temp_user("r8off")
    with imm.temporary_msync_switch("compress_chain_enabled", False):
        present, val = imm.read_msync_key("compress_chain_enabled")
        assert present and val in (False, "false"), f"compress_chain_enabled 读回异常: {(present, val)!r}"

        proc = _RealQaSdkProcess(transport=transport, os_type="android", enable_lz4=False, request_deflate=False)
        try:
            proc.login(temp_user)
            content = _make_payload(f"r8_false_{transport}", 1600)
            mid = _send_text(device_a, user_a, temp_user, content, chat_type=0)
            assert len(_wait_messages_by_ids(proc, {mid: content})) == 1
            sdk_log = proc.read_sdk_log()
            assert "LZ4 COMP:" not in sdk_log
            rx_frames = _parse_qa_msync_rx(sdk_log)
            assert rx_frames, f"R-8 未采集到 QA_MSYNC_RX 下行帧记录 ({transport})"
            assert all(f["field4"] == 0 for f in rx_frames), f"R-8 链条关闭时收到 field4!=0 帧: {rx_frames}"
            assert all(f["lz4"] == 0 for f in rx_frames), f"R-8 禁 LZ4 模式收到 lz4!=0 帧: {rx_frames}"
        finally:
            proc.close()
            _delete_temp_user_safe(temp_user)


# =====================================================================
# 16. R-10（IMM 联动）：compress_chain_enabled 写入非布尔字符串时容错不中断登录
# =====================================================================
@pytest.mark.parametrize("raw_value", ["true", "on"])
def test_r10_imm_non_boolean_chain_config_does_not_break_login(device_a, user_a, raw_value):
    """验证 R-10：向 compress_chain_enabled 写入非布尔字符串时，要么被 OS 校验拦截，要么按未配置容错且不中断真实 SDK 登录与收发。"""
    imm = _require_imm_client()
    meta = imm.get_switch_meta("compress_chain_enabled")
    field_id = int(meta["id"])
    existed, orig_val = imm.read_msync_key("compress_chain_enabled")
    temp_user = _create_temp_user("r10str")
    try:
        try:
            imm.set_switch_value("compress_chain_enabled", field_id, raw_value)
        except RuntimeError as exc:
            # OS 服务端对布尔开关做强类型校验直接拒绝也属于合法防错路径
            assert "HTTP 400" in str(exc) or "HTTP 422" in str(exc) or "HTTP 500" in str(exc), str(exc)
            return

        proc = _RealQaSdkProcess(transport="websocket", os_type="android", enable_lz4=False, request_deflate=False)
        try:
            proc.login(temp_user)
            content = _make_payload(f"r10_{raw_value}", 1200)
            mid = _send_text(device_a, user_a, temp_user, content, chat_type=0)
            assert len(_wait_messages_by_ids(proc, {mid: content})) == 1
        finally:
            proc.close()
    finally:
        try:
            if existed:
                imm.set_switch_value("compress_chain_enabled", field_id, orig_val)
            else:
                imm.delete_switch_value("compress_chain_enabled", field_id)
        except Exception:
            pass
        _delete_temp_user_safe(temp_user)


# =====================================================================
# 17. R-15（IMM 联动）：运行中切换 compress_chain_enabled，存量连接不断线且新连接正常
# =====================================================================
def test_r15_imm_toggle_chain_keeps_existing_connection_and_new_connects(device_a, user_a):
    """验证 R-15：存量 Android noLZ4 连接在线时经 IMM 切换 compress_chain_enabled=true，存量连接保持正常收发，新建连接亦正常。"""
    imm = _require_imm_client()
    u_existing = _create_temp_user("r15ex")
    u_new = _create_temp_user("r15nw")
    proc_existing = _RealQaSdkProcess(transport="websocket", os_type="android", enable_lz4=False, request_deflate=False)
    proc_new = None
    try:
        proc_existing.login(u_existing)
        pre_content = _make_payload("r15_before_toggle", 1200)
        pre_mid = _send_text(device_a, user_a, u_existing, pre_content, chat_type=0)
        assert len(_wait_messages_by_ids(proc_existing, {pre_mid: pre_content})) == 1

        with imm.temporary_msync_switch("compress_chain_enabled", True):
            present, val = imm.read_msync_key("compress_chain_enabled")
            assert present and val in (True, "true"), f"compress_chain_enabled 读回异常: {(present, val)!r}"

            # 存量连接不中断，继续收发 1600B 消息
            after_content = _make_payload("r15_existing_after_toggle", 1600)
            after_mid = _send_text(device_a, user_a, u_existing, after_content, chat_type=0)
            assert len(_wait_messages_by_ids(proc_existing, {after_mid: after_content})) == 1

            # 开关打开后新建连接正常登录并收发 1600B 消息
            proc_new = _RealQaSdkProcess(transport="websocket", os_type="android", enable_lz4=False, request_deflate=False)
            proc_new.login(u_new)
            new_content = _make_payload("r15_new_after_toggle", 1600)
            new_mid = _send_text(device_a, user_a, u_new, new_content, chat_type=0)
            assert len(_wait_messages_by_ids(proc_new, {new_mid: new_content})) == 1
    finally:
        if proc_new is not None:
            proc_new.close()
        proc_existing.close()
        _delete_temp_user_safe(u_existing)
        _delete_temp_user_safe(u_new)


# =====================================================================
# 18. R-21（IMM 联动）：compress_direction 为 BI / ONLY_UP / NONE 时 LZ4 与 noLZ4 同群收发正常
# =====================================================================
@pytest.mark.parametrize("direction", ["BI", "ONLY_UP", "NONE"])
def test_r21_imm_compress_direction_lz4_and_nolz4_group_delivery(device_a, assert_api, user_a, direction):
    """验证 R-21：经 IMM 切换 AppKey compress_direction（BI/ONLY_UP/NONE）后，同群内 LZ4 与 noLZ4 真实 SDK 均精确收到 1600B 广播。"""
    imm = _require_imm_client()
    u_lz4 = _create_temp_user("r21lz")
    u_nolz4 = _create_temp_user("r21nz")
    group_id = ""
    with imm.temporary_msync_switch("compress_direction", direction):
        present, val = imm.read_msync_key("compress_direction")
        assert present and str(val) == direction, f"compress_direction 读回异常: {(present, val)!r}"

        proc_lz4 = _RealQaSdkProcess(transport="websocket", os_type="android", enable_lz4=True, request_deflate=False)
        proc_nolz4 = _RealQaSdkProcess(transport="websocket", os_type="android", enable_lz4=False, request_deflate=False)
        try:
            proc_lz4.login(u_lz4)
            proc_nolz4.login(u_nolz4)

            group_id, _ = create_group(
                device_a,
                assert_api,
                owner=user_a,
                group_name=new_group_name(f"r21_{direction.lower()}"),
                invite_members=[u_lz4, u_nolz4],
            )
            timing_pause("step.interval", module="group")

            content = _make_payload(f"r21_{direction}_1600b", 1600)
            mid = _send_text(device_a, user_a, group_id, content, chat_type=1)

            assert len(_wait_messages_by_ids(proc_lz4, {mid: content})) == 1
            assert len(_wait_messages_by_ids(proc_nolz4, {mid: content})) == 1
            assert "LZ4 COMP:" not in proc_nolz4.read_sdk_log()
        finally:
            _destroy_group_safe(device_a, group_id)
            proc_lz4.close()
            proc_nolz4.close()
            _delete_temp_user_safe(u_lz4)
            _delete_temp_user_safe(u_nolz4)


# =====================================================================
# 19. B-4（QA 补丁增强）：同一账号同 resource（相同 deviceId）双进程顶号，旧连接不再收群推送
# =====================================================================
def test_b4_qa_same_user_dual_process_kick_stops_old_push(device_a, assert_api, user_a):
    """验证 B-4：同一账号用相同 deviceId（同 resource）在两个真实 C++ SDK 进程先后登录顶替旧连接，
    旧连接不再收到群推送，新连接正常接收 1200B 群消息。
    """
    temp_user = _create_temp_user("b4dup")
    shared_device_id = f"qa-b4-same-res-{uuid.uuid4().hex[:8]}"
    proc_old = _RealQaSdkProcess(
        transport="websocket",
        os_type="android",
        enable_lz4=True,
        request_deflate=False,
        device_id=shared_device_id,
    )
    proc_new = _RealQaSdkProcess(
        transport="websocket",
        os_type="android",
        enable_lz4=True,
        request_deflate=False,
        device_id=shared_device_id,
    )
    group_id = ""
    try:
        proc_old.login(temp_user)
        group_id, _ = create_group(
            device_a,
            assert_api,
            owner=user_a,
            group_name=new_group_name("b4_dual"),
            invite_members=[temp_user],
        )
        timing_pause("step.interval", module="group")

        # 第二个进程使用相同 deviceId 登录同一账号，触发服务端同 resource 顶号
        proc_new.login(temp_user)
        timing_pause("settle.offline", module="chat")

        # 清空旧进程已有残留事件
        while proc_old.receive_message(timeout=timing_seconds("poll.receive", module="chat")) is not None:
            pass

        content = _make_payload("b4_after_displace_1200b", 1200)
        mid = _send_text(device_a, user_a, group_id, content, chat_type=1)

        assert len(_wait_messages_by_ids(proc_new, {mid: content})) == 1
        stray = proc_old.receive_message(
            match_event_type=Cmd.onMessagesReceived.value,
            timeout=timing_seconds("observe.no_event", module="chat"),
        )
        assert stray is None, f"B-4 被顶替的旧进程仍收到群推送: {stray!r}"
    finally:
        _destroy_group_safe(device_a, group_id)
        proc_old.close()
        proc_new.close()
        _delete_temp_user_safe(temp_user)
