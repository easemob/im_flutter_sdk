"""Offline checks for the two native recall callback shapes used by B-2."""
from types import SimpleNamespace

import pytest

from tests.chat import test_gateway_compression_chain_real_sdk as gateway


def _receiver(events):
    def receive_message(*, match_event_type, timeout):
        for i, event in enumerate(events):
            if event["eventType"] == match_event_type:
                return events.pop(i)
        return None

    return SimpleNamespace(receive_message=receive_message)


@pytest.mark.parametrize("kind,data", [
    ("onMessagesRecalled", {"messages": [{"msgId": "123"}]}),
    ("onMessagesRecalledInfo", {"infos": [{"recallMsgId": "123"}]}),
])
def test_b2_exact_recall_with_or_without_message(kind, data):
    event = {"type": "event", "eventType": kind, "data": data}
    events = [
        {"type": "event", "eventType": "onMessagesRecalled", "data": {"messages": []}},
        {"type": "event", "eventType": "onMessagesRecalledInfo", "data": {"infos": [{"recallMsgId": "12"}]}},
        event,
    ]
    assert gateway._wait_recall_event(_receiver(events), "123", timeout=0.1) is event


def test_b2_rejects_other_message_and_unrelated_event():
    events = [
        {"type": "event", "eventType": "onMessagesReceived", "data": {"messages": [{"msgId": "123"}]}},
        {"type": "event", "eventType": "onMessagesRecalledInfo", "data": {"infos": [{"recallMsgId": "1234"}]}},
    ]
    with pytest.raises(AssertionError, match="msgId=123"):
        gateway._wait_recall_event(_receiver(events), "123", timeout=0.01)
    assert events[0]["eventType"] == "onMessagesReceived"
