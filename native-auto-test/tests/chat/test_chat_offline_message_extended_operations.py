"""单聊离线扩展后操作：首次接收前变更、类型化已读与撤回。"""
from __future__ import annotations
from src.tools.case_timing import pause as timing_pause
from src.tools.case_timing import seconds as timing_seconds

import time
import uuid

import pytest

from src import Cmd, gt
from src.tools.response_match import _Matcher
from src.test_flow.offline_test_flow import (
    login_preserving_offline_events,
    logout_for_offline,
)
from tests.chat.test_chat_offline_message_delivery import (
    _COMBINE_DYNAMIC_KEYS,
    _MEDIA_DYNAMIC_KEYS,
    _MESSAGE_DYNAMIC_KEYS,
    _assert_call,
    _assert_received_message,
    _assert_send_response_and_success,
    _prepare_offline_friend,
    _restore_case,
    _wait_message_event,
)
from tests.chat.test_chat_offline_message_extended_delivery import (
    _assert_delivered_message,
)
from tests.chat.test_chat_offline_message_operations import (
    _wait_content_changed,
    _wait_recall_info,
)


pytestmark = [pytest.mark.client, pytest.mark.chat]


class _VoiceDownloadStatus(_Matcher):
    """本组三条验证离线操作，附件下载状态不代表发送或业务操作结果。"""

    def __init__(self):
        super().__init__(
            "in", lambda actual, allowed: type(actual) is int and actual in allowed,
            (0, 1, 2, 3),
        )

    def describe(self) -> str:
        return "合法下载状态整数：0=下载中，1=成功，2=失败，3=等待下载（非发送结果）"


_TYPED_OPERATION_CASES = [
    pytest.param(
        "file",
        {"targetId": "{{userB}}"},
        {"type": 5, "displayName": "bigPic.jpg", "fileStatus": 3},
        {"type": 5, "displayName": "bigPic.jpg", "fileStatus": 3},
        id="file",
    ),
    pytest.param(
        "image",
        {"targetId": "{{userB}}", "thumbnailLocalPath": ""},
        {"type": 1, "displayName": "bigPic.jpg", "fileStatus": 3},
        {"type": 1, "displayName": "bigPic.jpg", "fileStatus": 3},
        id="image",
    ),
    pytest.param(
        "video",
        {"targetId": "{{userB}}", "thumbnailLocalPath": ""},
        {"type": 2, "displayName": "video.mov", "fileStatus": 3, "duration": 0},
        {"type": 2, "displayName": "video.mov", "fileStatus": 3, "duration": 0},
        id="video",
    ),
    pytest.param(
        "voice",
        {"targetId": "{{userB}}", "duration": 1},
        {"type": 4, "displayName": "voice.mp3", "fileStatus": _VoiceDownloadStatus(), "duration": 1},
        {"type": 4, "displayName": "voice.mp3", "fileStatus": _VoiceDownloadStatus(), "duration": 1},
        id="voice",
    ),
    pytest.param(
        "location",
        {
            "targetId": "{{userB}}",
            "latitude": 30.2741,
            "longitude": 120.1551,
            "address": "offline-operation-location",
            "buildingName": "offline-operation-building",
        },
        {
            "type": 3,
            "latitude": 30.2741,
            "longitude": 120.1551,
            "address": "offline-operation-location",
            "buildingName": "offline-operation-building",
        },
        {
            "type": 3,
            "latitude": 30.2741,
            "longitude": 120.1551,
            "address": "offline-operation-location",
            "buildingName": "offline-operation-building",
        },
        id="location",
    ),
    pytest.param(
        "custom",
        {
            "targetId": "{{userB}}",
            "event": "offline-operation-custom",
            "params": {"source": "offline-extended", "value": "operation"},
        },
        {
            "type": 7,
            "event": "offline-operation-custom",
            "params": {"source": "offline-extended", "value": "operation"},
        },
        {
            "type": 7,
            "event": "offline-operation-custom",
            "params": {"source": "offline-extended", "value": "operation"},
        },
        id="custom",
    ),
]


def _case_payload_and_bodies(
    type_key: str,
    payload_template: dict,
    sent_template: dict,
    received_template: dict,
    user_b: str,
) -> tuple[dict, dict, dict]:
    marker = uuid.uuid4().hex[:8]
    payload = {
        key: (user_b if value == "{{userB}}" else value)
        for key, value in payload_template.items()
    }
    sent_body = dict(sent_template)
    received_body = dict(received_template)
    if type_key == "location":
        for key in ("address", "buildingName"):
            payload[key] = f"{payload[key]}-{marker}"
            sent_body[key] = payload[key]
            received_body[key] = payload[key]
    elif type_key == "custom":
        payload["event"] = f"{payload['event']}-{marker}"
        sent_body["event"] = payload["event"]
        received_body["event"] = payload["event"]
    return payload, sent_body, received_body


def _send_online_typed(
    device_a,
    device_b,
    assert_api,
    *,
    user_a: str,
    user_b: str,
    type_key: str,
    payload: dict,
    sent_body: dict,
    received_body: dict,
) -> tuple[str, dict]:
    ignore_keys = _MEDIA_DYNAMIC_KEYS if type_key in {"file", "image", "video", "voice"} else _MESSAGE_DYNAMIC_KEYS
    response_body = dict(sent_body)
    if type_key == "txt":
        response_body.pop("translations", None)
    _, real_id, _ = _assert_send_response_and_success(
        device_a,
        assert_api,
        type_key=type_key,
        payload=payload,
        user_a=user_a,
        user_b=user_b,
        response_body=response_body,
        success_body=sent_body,
        ignore_keys=ignore_keys,
    )
    received = _wait_message_event(
        device_b, Cmd.onMessagesReceived.value, real_id=real_id
    )
    _assert_received_message(
        assert_api,
        received,
        event_type=Cmd.onMessagesReceived.value,
        real_id=real_id,
        user_a=user_a,
        user_b=user_b,
        body=received_body,
        ignore_keys=ignore_keys,
    )
    delivered = _wait_message_event(
        device_a, Cmd.onMessagesDelivered.value, real_id=real_id
    )
    _assert_delivered_message(
        assert_api,
        delivered,
        real_id=real_id,
        user_a=user_a,
        user_b=user_b,
        body=sent_body,
        ignore_keys=ignore_keys,
    )
    return real_id, received


def _send_online_combine(
    device_a,
    device_b,
    assert_api,
    *,
    user_a: str,
    user_b: str,
) -> tuple[str, dict, dict]:
    marker = uuid.uuid4().hex[:8]
    source_ids: list[str] = []
    for index in range(2):
        content = f"offline-operation-combine-source-{index}-{marker}"
        source_id, _ = _send_online_typed(
            device_a,
            device_b,
            assert_api,
            user_a=user_a,
            user_b=user_b,
            type_key="txt",
            payload={"targetId": user_b, "content": content},
            sent_body={"type": 0, "content": content, "translations": {}},
            received_body={"type": 0, "content": content, "translations": {}},
        )
        source_ids.append(source_id)
        timing_pause('step.interval', module='chat')

    title = f"offline-operation-combine-{marker}"
    summary = "offline operation combine summary"
    compatible_text = "offline operation combine compatible"
    response_body = {
        "type": 8,
        "title": title,
        "summary": summary,
        "compatibleText": compatible_text,
        "fileStatus": 3,
    }
    sender_body = {**response_body, "fileStatus": 1}
    timing_pause('step.interval', module='chat')
    _, real_id, _ = _assert_send_response_and_success(
        device_a,
        assert_api,
        type_key="combine",
        payload={
            "targetId": user_b,
            "title": title,
            "summary": summary,
            "compatibleText": compatible_text,
            "msgIds": source_ids,
        },
        user_a=user_a,
        user_b=user_b,
        response_body=response_body,
        success_body=sender_body,
        ignore_keys=_COMBINE_DYNAMIC_KEYS,
    )
    received = _wait_message_event(
        device_b, Cmd.onMessagesReceived.value, real_id=real_id
    )
    _assert_received_message(
        assert_api,
        received,
        event_type=Cmd.onMessagesReceived.value,
        real_id=real_id,
        user_a=user_a,
        user_b=user_b,
        body=response_body,
        ignore_keys=_COMBINE_DYNAMIC_KEYS,
    )
    delivered = _wait_message_event(
        device_a, Cmd.onMessagesDelivered.value, real_id=real_id
    )
    _assert_delivered_message(
        assert_api,
        delivered,
        real_id=real_id,
        user_a=user_a,
        user_b=user_b,
        body=sender_body,
        ignore_keys=_COMBINE_DYNAMIC_KEYS,
    )
    return real_id, sender_body, response_body


def _assert_read_event(
    assert_api,
    event: dict,
    *,
    real_id: str,
    user_a: str,
    user_b: str,
    body: dict,
    ignore_keys: set[str],
) -> None:
    assert_api.assert_response_matches(
        event,
        expected={
            "type": "event",
            "eventType": Cmd.onMessagesRead.value,
            "data": {
                "messages": [
                    {
                        "msgId": real_id,
                        "from": user_a,
                        "to": user_b,
                        "convId": user_b,
                        "chatType": 0,
                        "direction": 0,
                        "status": 2,
                        "hasRead": True,
                        "hasReadAck": True,
                        "hasDeliverAck": True,
                        "needGroupAck": False,
                        "isThread": False,
                        "isContentReplaced": False,
                        "deliverOnlineOnly": False,
                        "body": body,
                    }
                ]
            },
        },
        ignore_keys=ignore_keys,
    )


def _assert_recall_info(
    assert_api,
    event: dict,
    *,
    real_id: str,
    user_a: str,
    user_b: str,
    body: dict,
    ignore_keys: set[str],
) -> None:
    assert_api.assert_response_matches(
        event,
        expected={
            "type": "event",
            "eventType": Cmd.onMessagesRecalledInfo.value,
            "data": {
                "infos": [
                    {
                        "recallBy": user_a,
                        "recallMsgId": real_id,
                        "convId": user_a,
                        "msg": {
                            "msgId": real_id,
                            "from": user_a,
                            "to": user_b,
                            "convId": user_a,
                            "chatType": 0,
                            "direction": 1,
                            "status": 2,
                            "hasRead": False,
                            "hasReadAck": False,
                            "hasDeliverAck": True,
                            "needGroupAck": False,
                            "isThread": False,
                            "isContentReplaced": False,
                            "deliverOnlineOnly": False,
                            "body": body,
                        },
                        "ext": "",
                    }
                ]
            },
        },
        ignore_keys=ignore_keys,
    )


def _assert_pre_receive_recall_events(
    assert_api,
    recalled_info: dict,
    recalled: dict,
    *,
    real_id: str,
    user_a: str,
) -> None:
    assert_api.assert_response_matches(
        recalled_info,
        expected={
            "type": "event",
            "eventType": Cmd.onMessagesRecalledInfo.value,
            "data": {
                "infos": [
                    {
                        "recallBy": user_a,
                        "recallMsgId": real_id,
                        "convId": user_a,
                        "ext": "",
                    }
                ]
            },
        },
        ignore_keys={"timestamp"},
    )
    assert_api.assert_response_matches(
        recalled,
        expected={
            "type": "event",
            "eventType": Cmd.onMessagesRecalled.value,
            "data": {"messages": []},
        },
        ignore_keys={"timestamp"},
    )


@pytest.mark.parametrize(
    ("type_key", "payload_template", "sent_template", "received_template"),
    _TYPED_OPERATION_CASES,
)
def test_chat_offline_typed_message_read_after_sender_relogin(
    device_a,
    device_b,
    assert_api,
    user_a,
    user_b,
    type_key,
    payload_template,
    sent_template,
    received_template,
):
    """A 离线期间 B 已读类型消息；A 重登收到同一 msgId 的已读回执。"""
    payload, sent_body, received_body = _case_payload_and_bodies(
        type_key, payload_template, sent_template, received_template, user_b
    )
    ignore_keys = _MEDIA_DYNAMIC_KEYS if type_key in {"file", "image", "video", "voice"} else _MESSAGE_DYNAMIC_KEYS
    try:
        # ensure_friends 已确认双方好友关系，避免重复申请产生旧回调。
        timing_pause('step.interval', module='chat')
        real_id, _ = _send_online_typed(
            device_a,
            device_b,
            assert_api,
            user_a=user_a,
            user_b=user_b,
            type_key=type_key,
            payload=payload,
            sent_body=sent_body,
            received_body=received_body,
        )
        device_a.drain_events(timeout=timing_seconds('drain.offline', module='chat'))
        logout_for_offline(device_a, assert_api, device_name="deviceA", module='chat')
        ack = device_b.call(
            "ChatManager",
            Cmd.ackMessageRead.value,
            info={"msgId": real_id, "to": user_a},
        )
        _assert_call(
            assert_api,
            ack,
            manager="ChatManager",
            cmd=Cmd.ackMessageRead.value,
            device_name="deviceB",
            result=True,
        )
        login_preserving_offline_events(
            device_a, assert_api, device_name="deviceA", user_id=user_a
        , module='chat')
        read = _wait_message_event(
            device_a, Cmd.onMessagesRead.value, real_id=real_id
        )
        _assert_read_event(
            assert_api,
            read,
            real_id=real_id,
            user_a=user_a,
            user_b=user_b,
            body=sent_body,
            ignore_keys=ignore_keys,
        )
    finally:
        _restore_case(
            device_a, device_b, user_a=user_a, user_b=user_b
        )


@pytest.mark.parametrize(
    ("type_key", "payload_template", "sent_template", "received_template"),
    _TYPED_OPERATION_CASES,
)
def test_chat_offline_typed_message_recall_after_recipient_relogin(
    device_a,
    device_b,
    assert_api,
    user_a,
    user_b,
    type_key,
    payload_template,
    sent_template,
    received_template,
):
    """B 已收类型消息后离线；A 撤回后 B 重登收到撤回事件且本地消息删除。"""
    payload, sent_body, received_body = _case_payload_and_bodies(
        type_key, payload_template, sent_template, received_template, user_b
    )
    ignore_keys = _MEDIA_DYNAMIC_KEYS if type_key in {"file", "image", "video", "voice"} else _MESSAGE_DYNAMIC_KEYS
    recall_body = sent_body if type_key == "voice" else received_body
    try:
        # ensure_friends 已确认双方好友关系，避免重复申请产生旧回调。
        timing_pause('step.interval', module='chat')
        real_id, _ = _send_online_typed(
            device_a,
            device_b,
            assert_api,
            user_a=user_a,
            user_b=user_b,
            type_key=type_key,
            payload=payload,
            sent_body=sent_body,
            received_body=received_body,
        )
        device_b.drain_events(timeout=timing_seconds('drain.offline', module='chat'))
        logout_for_offline(device_b, assert_api, device_name="deviceB", module='chat')
        recall = device_a.call(
            "ChatManager", Cmd.recallMessage.value, info={"msgId": real_id}
        )
        _assert_call(
            assert_api,
            recall,
            manager="ChatManager",
            cmd=Cmd.recallMessage.value,
            device_name="deviceA",
            result=True,
        )
        login_preserving_offline_events(
            device_b, assert_api, device_name="deviceB", user_id=user_b
        , module='chat')
        recalled_info = _wait_recall_info(device_b, real_id=real_id)
        _assert_recall_info(
            assert_api,
            recalled_info,
            real_id=real_id,
            user_a=user_a,
            user_b=user_b,
            body=recall_body,
            ignore_keys=ignore_keys,
        )
        recalled = _wait_message_event(
            device_b, Cmd.onMessagesRecalled.value, real_id=real_id
        )
        _assert_received_message(
            assert_api,
            recalled,
            event_type=Cmd.onMessagesRecalled.value,
            real_id=real_id,
            user_a=user_a,
            user_b=user_b,
            body=recall_body,
            ignore_keys=ignore_keys,
        )
        # 负向断言（撤回后本地不应存在该消息）：必须等满窗口，不能改成有界等待提前返回。
        timing_pause('step.interval', module='chat')
        local = device_b.call(
            "ChatManager", Cmd.getMessage.value, info={"msgId": real_id}
        )
        _assert_call(
            assert_api,
            local,
            manager="ChatManager",
            cmd=Cmd.getMessage.value,
            device_name="deviceB",
            result=None,
        )
    finally:
        _restore_case(
            device_a, device_b, user_a=user_a, user_b=user_b
        )


def test_chat_offline_combine_message_read_after_sender_relogin(
    device_a,
    device_b,
    assert_api,
    user_a,
    user_b,
):
    """A 离线期间 B 已读 combine；A 重登收到同一 msgId 的已读回执。"""
    try:
        timing_pause('step.interval', module='chat')
        real_id, sender_body, _ = _send_online_combine(
            device_a,
            device_b,
            assert_api,
            user_a=user_a,
            user_b=user_b,
        )
        device_a.drain_events(timeout=timing_seconds('drain.offline', module='chat'))
        logout_for_offline(device_a, assert_api, device_name="deviceA", module='chat')
        ack = device_b.call(
            "ChatManager",
            Cmd.ackMessageRead.value,
            info={"msgId": real_id, "to": user_a},
        )
        _assert_call(
            assert_api,
            ack,
            manager="ChatManager",
            cmd=Cmd.ackMessageRead.value,
            device_name="deviceB",
            result=True,
        )
        login_preserving_offline_events(
            device_a, assert_api, device_name="deviceA", user_id=user_a
        , module='chat')
        read = _wait_message_event(
            device_a, Cmd.onMessagesRead.value, real_id=real_id
        )
        _assert_read_event(
            assert_api,
            read,
            real_id=real_id,
            user_a=user_a,
            user_b=user_b,
            body=sender_body,
            ignore_keys=_COMBINE_DYNAMIC_KEYS,
        )
    finally:
        _restore_case(device_a, device_b, user_a=user_a, user_b=user_b)


def test_chat_offline_combine_message_recall_after_recipient_relogin(
    device_a,
    device_b,
    assert_api,
    user_a,
    user_b,
):
    """B 已收 combine 后离线；A 撤回后 B 重登收到原 combine 信息。"""
    try:
        timing_pause('step.interval', module='chat')
        real_id, _, received_body = _send_online_combine(
            device_a,
            device_b,
            assert_api,
            user_a=user_a,
            user_b=user_b,
        )
        device_b.drain_events(timeout=timing_seconds('drain.offline', module='chat'))
        logout_for_offline(device_b, assert_api, device_name="deviceB", module='chat')
        recall = device_a.call(
            "ChatManager", Cmd.recallMessage.value, info={"msgId": real_id}
        )
        _assert_call(
            assert_api,
            recall,
            manager="ChatManager",
            cmd=Cmd.recallMessage.value,
            device_name="deviceA",
            result=True,
        )
        login_preserving_offline_events(
            device_b, assert_api, device_name="deviceB", user_id=user_b
        , module='chat')
        recalled_info = _wait_recall_info(device_b, real_id=real_id)
        _assert_recall_info(
            assert_api,
            recalled_info,
            real_id=real_id,
            user_a=user_a,
            user_b=user_b,
            body=received_body,
            ignore_keys=_COMBINE_DYNAMIC_KEYS,
        )
        recalled = _wait_message_event(
            device_b, Cmd.onMessagesRecalled.value, real_id=real_id
        )
        _assert_received_message(
            assert_api,
            recalled,
            event_type=Cmd.onMessagesRecalled.value,
            real_id=real_id,
            user_a=user_a,
            user_b=user_b,
            body=received_body,
            ignore_keys=_COMBINE_DYNAMIC_KEYS,
        )
        # 负向断言（撤回后本地不应存在该消息）：必须等满窗口，不能改成有界等待提前返回。
        timing_pause('step.interval', module='chat')
        local = device_b.call(
            "ChatManager", Cmd.getMessage.value, info={"msgId": real_id}
        )
        _assert_call(
            assert_api,
            local,
            manager="ChatManager",
            cmd=Cmd.getMessage.value,
            device_name="deviceB",
            result=None,
        )
    finally:
        _restore_case(device_a, device_b, user_a=user_a, user_b=user_b)


_skip_offline_edit = pytest.mark.skip(
    reason="HIM-25093：非文本消息离线编辑后，Core 读库缺少编辑人、时间和次数"
)


@_skip_offline_edit
def test_chat_offline_custom_body_modified_after_recipient_relogin(
    device_a,
    device_b,
    assert_api,
    user_a,
    user_b,
):
    """B 已收 custom 后离线；A 修改 body，B 重登收到最终自定义正文。"""
    marker = uuid.uuid4().hex[:8]
    old_event = f"offline-custom-old-{marker}"
    new_event = f"offline-custom-new-{marker}"
    old_params = {"revision": "0", "source": "offline"}
    new_params = {"revision": "1", "source": "offline"}
    try:
        timing_pause('step.interval', module='chat')
        real_id, _ = _send_online_typed(
            device_a,
            device_b,
            assert_api,
            user_a=user_a,
            user_b=user_b,
            type_key="custom",
            payload={"targetId": user_b, "event": old_event, "params": old_params},
            sent_body={"type": 7, "event": old_event, "params": old_params},
            received_body={"type": 7, "event": old_event, "params": old_params},
        )
        time.sleep(timing_seconds('settle.normal', module='chat'))
        device_b.drain_events(timeout=timing_seconds('drain.offline', module='chat'))
        logout_for_offline(device_b, assert_api, device_name="deviceB", module='chat')
        modify = device_a.call(
            "ChatManager",
            Cmd.modifyMessage.value,
            info={
                "msgId": real_id,
                "msgBody": {"type": 7, "event": new_event, "params": new_params},
            },
        )
        assert_api.assert_response_matches(
            modify,
            expected={
                "manager": "ChatManager",
                "cmd": Cmd.modifyMessage.value,
                "device": "deviceA",
                "result": {
                    "msgId": real_id,
                    "from": user_a,
                    "to": user_b,
                    "convId": user_b,
                    "chatType": 0,
                    "direction": 0,
                    "status": 2,
                    "hasRead": True,
                    "hasReadAck": False,
                    "hasDeliverAck": True,
                    "needGroupAck": False,
                    "isThread": False,
                    "isContentReplaced": False,
                    "body": {
                        "type": 7,
                        "event": new_event,
                        "params": new_params,
                        "operatorId": user_a,
                        "operatorTime": gt(0),
                        "operatorCount": gt(0),
                    },
                },
            },
            ignore_keys=_MESSAGE_DYNAMIC_KEYS | {"deliverOnlineOnly"},
        )
        login_preserving_offline_events(
            device_b, assert_api, device_name="deviceB", user_id=user_b
        , module='chat')
        changed = _wait_content_changed(device_b, real_id=real_id)
        final_body = {"type": 7, "event": new_event, "params": new_params}
        assert_api.assert_response_matches(
            changed,
            expected={
                "type": "event",
                "eventType": Cmd.onMessageContentChanged.value,
                "data": {
                    "message": {
                        "msgId": real_id,
                        "from": user_a,
                        "to": user_b,
                        "convId": user_a,
                        "chatType": 0,
                        "direction": 1,
                        "status": 2,
                        "hasRead": False,
                        "hasReadAck": False,
                        "hasDeliverAck": True,
                        "needGroupAck": False,
                        "isThread": False,
                        "isContentReplaced": False,
                        "body": final_body,
                    },
                    "operatorId": user_a,
                    "operationTime": gt(0),
                },
            },
            ignore_keys=_MESSAGE_DYNAMIC_KEYS
            | {"deliverOnlineOnly", "receiverList"},
        )
        assert_api.assert_response_eventually(
            lambda: device_b.call(
                "ChatManager", Cmd.getMessage.value, info={"msgId": real_id}
            ),
            key='step.interval', module='chat',
            expected={
                "manager": "ChatManager",
                "cmd": Cmd.getMessage.value,
                "device": "deviceB",
                "result": {
                    "msgId": real_id,
                    "from": user_a,
                    "to": user_b,
                    "convId": user_a,
                    "chatType": 0,
                    "direction": 1,
                    "status": 2,
                    "hasRead": False,
                    "hasReadAck": False,
                    "hasDeliverAck": True,
                    "needGroupAck": False,
                    "isThread": False,
                    "isContentReplaced": False,
                    "body": {
                        **final_body,
                        "operatorId": user_a,
                        "operatorTime": gt(0),
                        "operatorCount": gt(0),
                    },
                },
            },
            ignore_keys=_MESSAGE_DYNAMIC_KEYS,
        )
    finally:
        _restore_case(device_a, device_b, user_a=user_a, user_b=user_b)


@_skip_offline_edit
@pytest.mark.parametrize(
    ("type_key", "payload_template", "sent_template", "received_template"),
    _TYPED_OPERATION_CASES[:4],
)
def test_chat_offline_media_attributes_modified_after_recipient_relogin(
    device_a,
    device_b,
    assert_api,
    user_a,
    user_b,
    type_key,
    payload_template,
    sent_template,
    received_template,
):
    """B 已收媒体后离线；A 修改 attributes，B 重登收到并保存扩展。"""
    payload, sent_body, received_body = _case_payload_and_bodies(
        type_key, payload_template, sent_template, received_template, user_b
    )
    attributes = {"offlineMediaEdit": type_key, "revision": "1"}
    changed_body = dict(received_body)
    try:
        # ensure_friends 已确认双方好友关系，避免重复申请产生旧回调。
        timing_pause('step.interval', module='chat')
        real_id, _ = _send_online_typed(
            device_a,
            device_b,
            assert_api,
            user_a=user_a,
            user_b=user_b,
            type_key=type_key,
            payload=payload,
            sent_body=sent_body,
            received_body=received_body,
        )
        time.sleep(timing_seconds('settle.normal', module='chat'))
        device_b.drain_events(timeout=timing_seconds('drain.offline', module='chat'))
        logout_for_offline(device_b, assert_api, device_name="deviceB", module='chat')
        modify = device_a.call(
            "ChatManager",
            Cmd.modifyMessage.value,
            info={"msgId": real_id, "attributes": attributes},
        )
        assert_api.assert_response_matches(
            modify,
            expected={
                "manager": "ChatManager",
                "cmd": Cmd.modifyMessage.value,
                "device": "deviceA",
                "result": {
                    "msgId": real_id,
                    "from": user_a,
                    "to": user_b,
                    "convId": user_b,
                    "chatType": 0,
                    "direction": 0,
                    "status": 2,
                    "hasRead": True,
                    "hasReadAck": False,
                    "hasDeliverAck": True,
                    "needGroupAck": False,
                    "isThread": False,
                    "isContentReplaced": False,
                    "attributes": attributes,
                    "body": {
                        **sent_body,
                        "operatorId": user_a,
                        "operatorTime": gt(0),
                        "operatorCount": gt(0),
                    },
                },
            },
            ignore_keys=_MEDIA_DYNAMIC_KEYS | {"deliverOnlineOnly"},
        )
        login_preserving_offline_events(
            device_b, assert_api, device_name="deviceB", user_id=user_b
        , module='chat')
        changed = _wait_content_changed(device_b, real_id=real_id)
        assert_api.assert_response_matches(
            changed,
            expected={
                "type": "event",
                "eventType": Cmd.onMessageContentChanged.value,
                "data": {
                    "message": {
                        "msgId": real_id,
                        "from": user_a,
                        "to": user_b,
                        "convId": user_a,
                        "chatType": 0,
                        "direction": 1,
                        "status": 2,
                        "hasRead": False,
                        "hasReadAck": False,
                        "hasDeliverAck": True,
                        "needGroupAck": False,
                        "isThread": False,
                        "isContentReplaced": False,
                        "attributes": attributes,
                        "body": changed_body,
                    },
                    "operatorId": user_a,
                    "operationTime": gt(0),
                },
            },
            ignore_keys=_MEDIA_DYNAMIC_KEYS
            | {"deliverOnlineOnly", "receiverList"},
        )
        assert_api.assert_response_eventually(
            lambda: device_b.call(
                "ChatManager", Cmd.getMessage.value, info={"msgId": real_id}
            ),
            key='step.interval', module='chat',
            expected={
                "manager": "ChatManager",
                "cmd": Cmd.getMessage.value,
                "device": "deviceB",
                "result": {
                    "msgId": real_id,
                    "from": user_a,
                    "to": user_b,
                    "convId": user_a,
                    "chatType": 0,
                    "direction": 1,
                    "status": 2,
                    "hasRead": False,
                    "hasReadAck": False,
                    "hasDeliverAck": True,
                    "needGroupAck": False,
                    "isThread": False,
                    "isContentReplaced": False,
                    "attributes": attributes,
                    "body": {
                        **changed_body,
                        "operatorId": user_a,
                        "operatorTime": gt(0),
                        "operatorCount": gt(0),
                    },
                },
            },
            ignore_keys=_MEDIA_DYNAMIC_KEYS,
        )
    finally:
        _restore_case(
            device_a, device_b, user_a=user_a, user_b=user_b
        )


def test_chat_offline_text_recalled_before_first_recipient_login(
    device_a,
    device_b,
    assert_api,
    user_a,
    user_b,
):
    """B 首次接收前 A 已撤回文本；B 重登按真实离线合并语义收到撤回。"""
    content = f"offline-pre-recall-{uuid.uuid4().hex[:8]}"
    body = {"type": 0, "content": content, "translations": {}}
    try:
        _prepare_offline_friend(device_a, device_b, assert_api, user_a=user_a, user_b=user_b)
        _, real_id, _ = _assert_send_response_and_success(
            device_a,
            assert_api,
            type_key="txt",
            payload={"targetId": user_b, "content": content},
            user_a=user_a,
            user_b=user_b,
            response_body={"type": 0, "content": content},
            success_body=body,
        )
        timing_pause('step.interval', module='chat')
        recall = device_a.call(
            "ChatManager", Cmd.recallMessage.value, info={"msgId": real_id}
        )
        _assert_call(
            assert_api,
            recall,
            manager="ChatManager",
            cmd=Cmd.recallMessage.value,
            device_name="deviceA",
            result=True,
        )
        login_preserving_offline_events(
            device_b, assert_api, device_name="deviceB", user_id=user_b
        , module='chat')
        recalled_info = _wait_recall_info(device_b, real_id=real_id)
        recalled = device_b.receive_message(
            match_event_type=Cmd.onMessagesRecalled.value, timeout=timing_seconds('timeout.message', module='chat')
        )
        _assert_pre_receive_recall_events(
            assert_api,
            recalled_info,
            recalled,
            real_id=real_id,
            user_a=user_a,
        )
        # 负向断言（撤回后本地不应存在该消息）：必须等满窗口，不能改成有界等待提前返回。
        timing_pause('step.interval', module='chat')
        local = device_b.call(
            "ChatManager", Cmd.getMessage.value, info={"msgId": real_id}
        )
        _assert_call(
            assert_api,
            local,
            manager="ChatManager",
            cmd=Cmd.getMessage.value,
            device_name="deviceB",
            result=None,
        )
    finally:
        _restore_case(device_a, device_b, user_a=user_a, user_b=user_b)


def test_chat_offline_text_modified_before_first_recipient_login(
    device_a,
    device_b,
    assert_api,
    user_a,
    user_b,
):
    """B 首次接收前 A 已修改文本；B 重登直接收到最终正文。"""
    marker = uuid.uuid4().hex[:8]
    old_content = f"offline-pre-modify-old-{marker}"
    new_content = f"offline-pre-modify-new-{marker}"
    try:
        _prepare_offline_friend(device_a, device_b, assert_api, user_a=user_a, user_b=user_b)
        _, real_id, _ = _assert_send_response_and_success(
            device_a,
            assert_api,
            type_key="txt",
            payload={"targetId": user_b, "content": old_content},
            user_a=user_a,
            user_b=user_b,
            response_body={"type": 0, "content": old_content},
            success_body={"type": 0, "content": old_content, "translations": {}},
        )
        timing_pause('step.interval', module='chat')
        modify = device_a.call(
            "ChatManager",
            Cmd.modifyMessage.value,
            info={"msgId": real_id, "msgBody": {"type": 0, "content": new_content}},
        )
        assert_api.assert_response_matches(
            modify,
            expected={
                "manager": "ChatManager",
                "cmd": Cmd.modifyMessage.value,
                "device": "deviceA",
                "result": {
                    "msgId": real_id,
                    "from": user_a,
                    "to": user_b,
                    "convId": user_b,
                    "chatType": 0,
                    "direction": 0,
                    "status": 2,
                    "hasRead": True,
                    "hasReadAck": False,
                    "hasDeliverAck": False,
                    "needGroupAck": False,
                    "isThread": False,
                    "isContentReplaced": False,
                    "body": {
                        "type": 0,
                        "content": new_content,
                        "operatorId": user_a,
                        "operatorTime": gt(0),
                        "operatorCount": gt(0),
                    },
                },
            },
            ignore_keys=_MESSAGE_DYNAMIC_KEYS | {"deliverOnlineOnly", "translations"},
        )
        login_preserving_offline_events(
            device_b, assert_api, device_name="deviceB", user_id=user_b
        , module='chat')
        received = _wait_message_event(
            device_b, Cmd.onMessagesReceived.value, real_id=real_id
        )
        final_body = {"type": 0, "content": new_content, "translations": {}}
        _assert_received_message(
            assert_api,
            received,
            event_type=Cmd.onMessagesReceived.value,
            real_id=real_id,
            user_a=user_a,
            user_b=user_b,
            body=final_body,
            ignore_keys=_MESSAGE_DYNAMIC_KEYS,
        )
        delivered = _wait_message_event(
            device_a, Cmd.onMessagesDelivered.value, real_id=real_id
        )
        _assert_delivered_message(
            assert_api,
            delivered,
            real_id=real_id,
            user_a=user_a,
            user_b=user_b,
            body=final_body,
            ignore_keys=_MESSAGE_DYNAMIC_KEYS,
        )
        assert_api.assert_response_eventually(
            lambda: device_b.call(
                "ChatManager", Cmd.getMessage.value, info={"msgId": real_id}
            ),
            key='step.interval', module='chat',
            expected={
                "manager": "ChatManager",
                "cmd": Cmd.getMessage.value,
                "device": "deviceB",
                "result": {
                    "msgId": real_id,
                    "from": user_a,
                    "to": user_b,
                    "convId": user_a,
                    "chatType": 0,
                    "direction": 1,
                    "status": 2,
                    "hasRead": False,
                    "hasReadAck": False,
                    "hasDeliverAck": True,
                    "needGroupAck": False,
                    "isThread": False,
                    "isContentReplaced": False,
                    "body": {
                        **final_body,
                        "operatorId": user_a,
                        "operatorTime": gt(0),
                        "operatorCount": gt(0),
                    },
                },
            },
            ignore_keys=_MESSAGE_DYNAMIC_KEYS,
        )
    finally:
        _restore_case(device_a, device_b, user_a=user_a, user_b=user_b)
