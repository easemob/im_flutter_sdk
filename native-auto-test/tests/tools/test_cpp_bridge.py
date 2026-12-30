"""The controller uses the same framed transport for every Desktop SDK process."""
import asyncio
import json
import os
from pathlib import Path
import sys

import pytest
import websockets

from src.cpp_runner.bridge import Pair

pytestmark = pytest.mark.asyncio
CONFIG = {"appKey": "offline#bridge"}
TEMPLATE = {"websocket": {"response_timeout": 2}}


@pytest.fixture
def host(tmp_path, monkeypatch):
    monkeypatch.setenv("IM_TEST_CONFIG", "/sensitive/yaml")
    monkeypatch.setenv("SDK_SERVER_SECRET", "private")
    peer = tmp_path / "process"
    peer.write_text(f"#!{sys.executable}\n" + r'''
import json, os, sys, time
conf = json.loads(input())
assert "IM_TEST_CONFIG" not in os.environ and "SDK_SERVER_SECRET" not in os.environ
role = conf["role"]
def send(data):
    print(json.dumps(data), flush=True)
if conf["appKey"] == "broken#init" and role == "deviceB":
    print("a secret that is never copied", file=sys.stderr)
    sys.exit(2)
ready = dict(type="ready", role=role, sdkVersion="offline", pid=os.getpid())
if conf["appKey"] == "qa#stock":
    send(dict(type="startupError", code=-2000, feature="dnsTls"))
    sys.exit(2)
if conf["appKey"] == "qa#mixed":
    ready["testSupport"] = role == "deviceA"
elif conf["appKey"] == "qa#bad":
    ready["testSupport"] = "false"
elif conf["appKey"] == "qa#full":
    ready["testSupport"] = True
send(ready)
buffer = []
for line in sys.stdin:
    req = json.loads(line)
    cmd = req['cmd']
    if cmd == "crash":
        sys.exit(4)
    if cmd == "framing":
        print("not JSON", flush=True)
        continue
    if cmd == "stall":
        time.sleep(120)
    if cmd == "event":
        send(dict(type="event", eventType="observed", data=role))
    if cmd == "sync":
        send(dict(type="event", eventType="onFriendStartSync", data={"payload": "never stored"}))
    req['result'] = req.pop('info', {}).get("label", role)
    if cmd in ("ackMessageRead", "ackGroupMessageRead"):
        req.update(result=True, missingLocalMessage=True)
    if cmd in ("leaveChatRoom", "downloadGroupSharedFile", "unexpectedCompletion"):
        req.update(result=True, nativeCompletionCode=5678)
    if cmd == "unknown":
        req.pop('result')
        req.update(bridgeError=True, error={"code": -2000})
    if cmd == "buffer":
        buffer.append(req)
        if len(buffer) == 2:
            for item in reversed(buffer):
                send(item)
    else:
        send(req)
''')
    peer.chmod(0o700)
    return peer


def url(pair, role):
    return pair.config["websocket"]["base_url"] + "?topic=" + pair.config["topics"][role]


async def reply(ws):
    return json.loads(await asyncio.wait_for(ws.recv(), 4))


def request(cmd="getCurrentUser", **extra):
    return json.dumps(dict(manager="Client", cmd=cmd, sequence=1, **extra))


def assert_closed(records):
    for rec in records:
        with pytest.raises(ProcessLookupError):
            os.kill(rec["pid"], 0)


@pytest.mark.parametrize(("variant", "expected"), [("qa#full", True), ("offline#bridge", False)])
async def test_host_advertises_test_support(host, tmp_path, variant, expected):
    async with Pair(host, tmp_path / "lane", {"appKey": variant}, TEMPLATE) as pair:
        assert all(row["testSupport"] is expected for row in pair.ready)


@pytest.mark.parametrize(("variant", "error"), [
    ("qa#mixed", "differ within lane"), ("qa#bad", "invalid readiness")
])
async def test_inconsistent_or_invalid_support_stops_lane(host, tmp_path, variant, error):
    with pytest.raises(RuntimeError, match=error):
        async with Pair(host, tmp_path / "lane", {"appKey": variant}, TEMPLATE):
            pytest.fail("incompatible startup accepted")


@pytest.mark.parametrize("key", ["offline#bridge", "qa#stock"])
async def test_old_host_must_not_silently_drop_dns_tls(host, tmp_path, key):
    with pytest.raises(RuntimeError, match="DNS TLS"):
        async with Pair(host, tmp_path / "lane", dict(appKey=key, dnsTls=True), TEMPLATE):
            pytest.fail("host silently ignored the requested DNS TLS setting")


async def test_event_counts_are_per_process_and_exclude_payloads(host, tmp_path):
    async with Pair(host, tmp_path / "lane", CONFIG, TEMPLATE) as pair:
        async with websockets.connect(url(pair, "deviceA")) as a:
            for _ in range(2):
                await a.send(request("sync"))
                assert (await reply(a))["eventType"] == "onFriendStartSync"
                assert (await reply(a))["result"] == "deviceA"
        assert pair.ready[0]["eventCounts"] == {"onFriendStartSync": 2}
        assert pair.ready[1]["eventCounts"] == {}
        assert "never stored" not in json.dumps(pair.ready)


async def test_missing_local_message_count_stays_internal(host, tmp_path):
    async with Pair(host, tmp_path / "lane", {"appKey": "qa#full"}, TEMPLATE) as pair:
        async with websockets.connect(url(pair, "deviceA")) as a:
            await a.send(json.dumps(dict(manager="ChatManager", cmd="ackMessageRead", sequence=42)))
            assert await reply(a) == dict(manager="ChatManager", cmd="ackMessageRead", sequence=42, result=True)
        assert pair.ready[0]["missingLocalMessages"] == {"ackMessageRead": 1}
        assert pair.ready[1]["missingLocalMessages"] == {}


async def test_mobile_dispatch_keeps_native_completion_codes_out_of_the_wire(host, tmp_path):
    async with Pair(host, tmp_path / "lane", CONFIG, TEMPLATE) as pair:
        async with websockets.connect(url(pair, "deviceA")) as a:
            for manager, command in (("ChatRoomManager", "leaveChatRoom"),
                                     ("GroupManager", "downloadGroupSharedFile"),
                                     ("ChatManager", "ackGroupMessageRead")):
                request = dict(manager=manager, cmd=command, sequence=42)
                await a.send(json.dumps(request))
                assert await reply(a) == dict(request, result=True)
        assert pair.ready[0]["nativeCompletionCodes"] == {
            "leaveChatRoom": {"5678": 1}, "downloadGroupSharedFile": {"5678": 1},
        }
        assert pair.ready[1]["nativeCompletionCodes"] == {}
        assert pair.ready[0]["missingLocalMessages"] == {"ackGroupMessageRead": 1}


async def test_unknown_native_completion_field_stops_host(host, tmp_path):
    with pytest.raises(RuntimeError, match="invalid native completion"):
        async with Pair(host, tmp_path / "lane", CONFIG, TEMPLATE) as pair:
            async with websockets.connect(url(pair, "deviceA")) as a:
                await a.send(json.dumps(dict(manager="Client", cmd="unexpectedCompletion", sequence=42)))
                await asyncio.wait_for(pair.monitor(), 1)


async def test_two_pairs_isolated_replies_only_to_origin_and_events_fan_out(host, tmp_path):
    async with Pair(host, tmp_path / "lane0", CONFIG, TEMPLATE) as p, \
               Pair(host, tmp_path / "lane1", CONFIG, TEMPLATE) as q:
        records = p.ready + q.ready
        assert len({row["pid"] for row in records}) == 4
        assert url(p, "deviceA") != url(q, "deviceA")
        async with websockets.connect(url(p, "deviceA")) as a, \
                   websockets.connect(url(p, "deviceA")) as other, \
                   websockets.connect(url(p, "deviceB")) as b, \
                   websockets.connect(url(q, "deviceA")) as outsider:
            # Identical user-supplied ids on two connections. Native callbacks arrive reversed.
            for ws, name in ((a, "first"), (other, "second")):
                await ws.send(request("buffer", id="same", info={"label": name}))
            assert (await reply(a)) == dict(manager="Client", cmd="buffer", id="same",
                                            sequence=1, result="first")
            assert (await reply(other))["result"] == "second"
            await a.send(request("event"))
            for ws in (a, other):
                assert (await reply(ws))["eventType"] == "observed"
            assert (await reply(a))["sequence"] == 1
            for ws, role in ((b, "deviceB"), (outsider, "deviceA")):
                await ws.send(request())
                assert (await reply(ws))["result"] == role
        assert not p.errors and not q.errors
    assert_closed(records)


@pytest.mark.parametrize("fault", ["crash", "framing"])
async def test_pipeline_exits_and_reaps_both_processes(host, tmp_path, fault):
    with pytest.raises(RuntimeError, match="deviceA"):
        async with Pair(host, tmp_path / "run", CONFIG, TEMPLATE) as pair:
            async with websockets.connect(url(pair, "deviceA")) as ws:
                await ws.send(request(fault))
                await asyncio.wait_for(pair.monitor(), 4)
    assert_closed(pair.ready)


async def test_invalid_topic_command_envelope_and_adapter_failure(host, tmp_path):
    async with Pair(host, tmp_path / "run", CONFIG, TEMPLATE) as pair:
        addr = url(pair, "deviceB")
        for endpoint, data in ((addr + "x", None), (addr, request(device="deviceA")),
                               (addr, request(result=True)), (addr, request(type="event"))):
            async with websockets.connect(endpoint) as ws:
                with pytest.raises(websockets.exceptions.ConnectionClosed):
                    if data:
                        await ws.send(data)
                    await reply(ws)
        async with websockets.connect(addr) as ws:
            await ws.send(request("unknown"))
            assert (await reply(ws))["bridgeError"]
            assert "Client.unknown" in str(pair.errors)


async def test_one_failed_init_cleans_peer_and_does_not_copy_secrets(host, tmp_path):
    pair = Pair(host, tmp_path / "run", {"appKey": "broken#init"}, TEMPLATE)
    with pytest.raises(RuntimeError, match="deviceB") as error:
        async with pair:
            pytest.fail("startup unexpectedly succeeded")
    assert "secret" not in str(error.value)
    assert all(child.returncode is not None for child in pair.processes)


async def test_cancellation_closes_even_unresponsive_children(host, tmp_path):
    active = asyncio.Event()
    pair = Pair(host, tmp_path / "run", CONFIG, TEMPLATE)

    async def job():
        async with pair:
            async with websockets.connect(url(pair, "deviceA")) as ws:
                await ws.send(request("stall"))
                active.set()
                await pair.monitor()

    task = asyncio.create_task(job())
    await asyncio.wait_for(active.wait(), 4)
    task.cancel()
    with pytest.raises(asyncio.CancelledError):
        await asyncio.wait_for(task, 8)
    assert_closed(pair.ready)


async def test_crash_without_monitor_is_never_a_success(host, tmp_path):
    pair = Pair(host, tmp_path / "run", CONFIG, TEMPLATE)
    with pytest.raises(RuntimeError, match="deviceA"):
        async with pair:
            async with websockets.connect(url(pair, "deviceA")) as ws:
                await ws.send(request("crash"))
                await asyncio.wait_for(pair.processes[0].wait(), 3)
    assert_closed(pair.ready)


async def test_shutdown_while_request_backpressured(host, tmp_path):
    pair = Pair(host, tmp_path / "run", CONFIG, TEMPLATE)
    class Terminated(Exception):
        pass

    async def job():
        async with pair:
            ws = await websockets.connect(url(pair, "deviceA"))
            await ws.send(request("stall"))
            await ws.send(request(info={"large": "x" * 2_000_000}))
            await asyncio.sleep(.15)
            raise Terminated()

    try:
        with pytest.raises(Terminated):
            await asyncio.wait_for(job(), 8)
    finally:
        for child in pair.processes:
            if child.returncode is None:
                child.kill()
                await child.wait()
    assert_closed(pair.ready)


async def test_startup_error_preserves_only_numeric_code(host, tmp_path):
    host.write_text(f"#!{sys.executable}\n" + """
import json,sys
json.loads(input())
print(json.dumps(dict(type="startupError", code=107, description="private-sentinel")))
""")
    with pytest.raises(RuntimeError, match="107") as error:
        async with Pair(host, tmp_path / "run", CONFIG, TEMPLATE):
            pytest.fail("startup unexpectedly succeeded")
    assert "private-sentinel" not in str(error.value)


@pytest.mark.skipif(not sys.platform.startswith("linux"), reason="Linux procfs accounting")
async def test_host_peak_rss_saved_before_pair_teardown(host, tmp_path):
    async with Pair(host, tmp_path / "run", CONFIG, TEMPLATE) as pair:
        assert len(pair.ready) == 2
    assert all(device["peakRssKiB"] > 0 for device in pair.ready)
