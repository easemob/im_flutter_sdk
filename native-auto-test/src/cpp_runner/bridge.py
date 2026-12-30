"""One private loopback endpoint per pair of independently owned SDK processes."""
from __future__ import annotations

import asyncio
import json
import os
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

from websockets.exceptions import ConnectionClosed
from websockets.legacy.server import serve

from .lifecycle import finish
from .plan import ROLES, bridge_config, host_config

FRAME_LIMIT = 16 * 1024 * 1024


async def stop_process(proc, *, graceful=False):
    """Reap exactly the process we created. A wedged SDK must not block shutdown."""
    if proc.returncode is None and graceful and proc.stdin is not None:
        proc.stdin.close()
        try:
            await asyncio.wait_for(proc.wait(), 3)
        except asyncio.TimeoutError:
            pass
    for action in (proc.terminate, proc.kill):
        if proc.returncode is not None:
            break
        try:
            action()
            await asyncio.wait_for(proc.wait(), 3)
        except ProcessLookupError:
            break
        except asyncio.TimeoutError:
            continue
    return await proc.wait()


async def spawn(*args, **kwargs):
    """If cancellation races with exec, acquire and reap the child before returning."""
    pending = asyncio.create_task(asyncio.create_subprocess_exec(*args, **kwargs))
    try:
        return await asyncio.shield(pending)
    except asyncio.CancelledError:
        child = await pending
        if child.stdout is not None:
            await drain_and_stop(child)
        else:
            await stop_process(child)
        raise


async def drain_and_stop(proc):
    async def drain():
        while await proc.stdout.read(65536):
            pass

    # Process.wait() can be held up by a paused pipe when a host is verbose.
    reader = asyncio.create_task(drain())
    try:
        return await stop_process(proc, graceful=True)
    finally:
        reader.cancel()
        await asyncio.gather(reader, return_exceptions=True)


def encode(frame):
    return (json.dumps(frame, ensure_ascii=False, allow_nan=False) + "\n").encode()


class _Device:
    def __init__(self, role, proc, errors):
        self.role = role
        self.proc = proc
        self.errors = errors
        self.connections = set()
        self.pending = {}
        self.serial = 0
        self.missing_messages = {}
        self.completion_codes = {}
        self.event_counts = {}

    async def read(self):
        try:
            data = await self.proc.stdout.readline()
            if data:
                frame = json.loads(data)
                if isinstance(frame, dict):
                    return frame
        except (ValueError, UnicodeError):
            pass
        raise RuntimeError(f"{self.role}: host stopped or emitted an invalid frame")

    async def initialize(self, options):
        self.proc.stdin.write(encode(options))
        try:
            await self.proc.stdin.drain()
            ready = await asyncio.wait_for(self.read(), 50)
        except (asyncio.TimeoutError, ConnectionError):
            raise RuntimeError(f"{self.role}: SDK startup failed") from None
        if ready.get("type") == "startupError" and type(ready.get("code")) is int:
            if ready.get("code") == -2000 and ready.get("feature") == "dnsTls":
                raise RuntimeError(f"{self.role}: DNS TLS requires the matching QA host and SDK")
            raise RuntimeError(f"{self.role}: SDK initialization failed (code {ready['code']})")
        if (ready.get("type") != "ready" or ready.get("role") != self.role
                or ready.get("pid") != self.proc.pid or not isinstance(ready.get("sdkVersion"), str)
                or not ready["sdkVersion"] or type(ready.get("testSupport", False)) is not bool
                or ready.get("syncContacts", False) is not options.get("syncContacts", False)):
            raise RuntimeError(f"{self.role}: invalid readiness frame")
        if ready.get("dnsTls", False) is not options.get("dnsTls", False):
            raise RuntimeError(f"{self.role}: DNS TLS setting not confirmed by host, use the matching QA build")
        return {**{k: ready[k] for k in ("role", "pid", "sdkVersion")}, "dnsTls": ready.get("dnsTls", False),
                "testSupport": ready.get("testSupport", False), "missingLocalMessages": self.missing_messages,
                "nativeCompletionCodes": self.completion_codes,
                "syncContacts": ready.get("syncContacts", False), "eventCounts": self.event_counts}

    async def request(self, ws, data):
        frame = json.loads(data)
        if (not isinstance(frame, dict) or frame.get("device", self.role) != self.role
                or not all(isinstance(frame.get(k), str) and frame[k] for k in ("manager", "cmd"))
                or any(k in frame for k in ("result", "error", "eventType", "bridgeError"))
                or frame.get("type") == "event" or len(self.pending) >= 1024
                or not any(type(frame.get(k)) in (str, int) for k in ("id", "sequence"))):
            raise ValueError("invalid request")
        # A second API connection may reuse the same sequence/id. Keep them local
        # to its socket and give the native callbacks a process-wide unique id.
        self.serial += 1
        original = {k: frame.pop(k) for k in ("id", "sequence") if k in frame}
        frame["id"] = self.serial
        self.pending[self.serial] = (ws, original, frame["manager"], frame["cmd"])
        self.proc.stdin.write(encode(frame))
        await self.proc.stdin.drain()

    async def pump(self):
        while True:
            frame = await self.read()
            if frame.get("type") == "event":
                if not isinstance(frame.get("eventType"), str) or "data" not in frame:
                    raise RuntimeError(f"{self.role}: invalid event")
                # Count each native callback once, independent of WebSocket fan-out.
                # Do not retain message payloads, identities or request arguments.
                name = frame["eventType"]
                if name.startswith("on") and name.isascii() and name.isidentifier() and len(name) <= 96:
                    self.event_counts[name] = self.event_counts.get(name, 0) + 1
                listeners = tuple(self.connections)
            else:
                key = frame.pop("id", None)
                pending = self.pending.pop(key, None) if type(key) is int else None
                if not pending or ("result" in frame) == ("error" in frame):
                    raise RuntimeError(f"{self.role}: invalid or unmatched reply")
                ws, original, manager, cmd = pending
                if (frame.get("device", self.role) != self.role
                        or frame.get("manager") != manager or frame.get("cmd") != cmd):
                    raise RuntimeError(f"{self.role}: mismatched reply")
                if "nativeCompletionCode" in frame:
                    code = frame.pop("nativeCompletionCode")
                    if (type(code) is not int or code < 0 or frame.get("result") is not True
                            or (manager, cmd) not in {("ChatRoomManager", "leaveChatRoom"),
                                                     ("GroupManager", "downloadGroupSharedFile")}):
                        raise RuntimeError(f"{self.role}: invalid native completion")
                    counts = self.completion_codes.setdefault(cmd, {})
                    counts[str(code)] = counts.get(str(code), 0) + 1
                if "missingLocalMessage" in frame:
                    if (frame.pop("missingLocalMessage") is not True or frame.get("result") is not True
                            or (manager, cmd) not in {("ChatManager", "ackMessageRead"),
                                                     ("ChatManager", "ackGroupMessageRead"),
                                                     ("ConversationManager", "markMessageAsRead")}):
                        raise RuntimeError(f"{self.role}: invalid local lookup result")
                    self.missing_messages[cmd] = self.missing_messages.get(cmd, 0) + 1
                if frame.get("bridgeError"):
                    self.errors.add(f"{self.role} {manager}.{cmd}")
                frame.update(original)
                listeners = (ws,)
            payload = json.dumps(frame, ensure_ascii=False)
            for ws in listeners:
                try:
                    await asyncio.wait_for(ws.send(payload), 5)
                except ConnectionClosed:
                    self.connections.discard(ws)
                except asyncio.TimeoutError:
                    raise RuntimeError(f"{self.role}: slow WebSocket listener") from None


class Pair:
    def __init__(self, binary: Path, directory: Path, options: dict, template: dict):
        self.binary, self.directory = binary, directory
        self.options, self.template = options, template
        self.processes, self.tasks, self.ready = [], [], []
        self.errors = set()
        self.routes = {}
        self.server = None

    async def __aenter__(self):
        self.directory.mkdir(mode=0o700)
        try:
            devices = {}
            root = Path(__file__).resolve().parents[2]
            media = root / "assets/media"
            if not media.is_dir():
                media = root.parent / "im_flutter_test/assets/media"
            for role in ROLES:
                conf = host_config(self.options, self.directory, role)
                if media.is_dir():
                    conf["mediaDirectory"] = str(media)
                env = {k: os.environ[k] for k in ("LANG", "LC_ALL", "TZ", "LD_LIBRARY_PATH", "PATH")
                       if k in os.environ}
                env.update(HOME=conf["dataDirectory"], TMPDIR=conf["dataDirectory"])
                proc = await spawn(
                    str(self.binary), cwd=conf["dataDirectory"], env=env, limit=FRAME_LIMIT,
                    stdin=asyncio.subprocess.PIPE, stdout=asyncio.subprocess.PIPE,
                    stderr=asyncio.subprocess.DEVNULL)
                self.processes.append(proc)
                devices[role] = _Device(role, proc, self.errors)
                self.tasks.append(asyncio.create_task(devices[role].initialize(conf)))
            self.ready = list(await asyncio.gather(*self.tasks))
            if len({(row["sdkVersion"], row["testSupport"]) for row in self.ready}) != 1:
                raise RuntimeError("SDK builds differ within lane")
            self.tasks = [asyncio.create_task(d.pump()) for d in devices.values()]
            self.server = await serve(self._connect, "127.0.0.1", 0, max_size=FRAME_LIMIT,
                                      close_timeout=1, compression=None)
            port = self.server.sockets[0].getsockname()[1]
            self.config = bridge_config(self.template, port)
            self.routes = {self.config["topics"][role]: devices[role] for role in ROLES}
            return self
        except BaseException:
            await finish(self._close())
            raise

    async def _connect(self, ws):
        url = urlsplit(ws.path)
        query = parse_qs(url.query, keep_blank_values=True)
        topic = query.get("topic", [])
        device = self.routes.get(topic[0]) if len(topic) == 1 else None
        if not device or url.path != "/iov/websocket/dual":
            await ws.close(1008, "invalid endpoint")
            return
        device.connections.add(ws)
        try:
            async for data in ws:
                await device.request(ws, data)
        except (ValueError, UnicodeError):
            await ws.close(1008, "invalid request")
        except (ConnectionClosed, ConnectionError):
            pass
        finally:
            device.connections.discard(ws)

    async def monitor(self):
        finished, _ = await asyncio.wait(self.tasks, return_when=asyncio.FIRST_COMPLETED)
        for task in finished:
            task.result()
        raise RuntimeError("unexpected SDK exit")

    async def _close(self):
        # Read per-process resident high-water marks while we own the PID.
        # Individual peaks are not concurrent and must not be added as a total.
        for child, device in zip(self.processes, self.ready):
            if child.returncode is None:
                try:
                    status = Path(f"/proc/{child.pid}/status").read_text(encoding="utf-8", errors="replace")
                    for line in status.splitlines():
                        if line.startswith("VmHWM:"):
                            device["peakRssKiB"] = int(line.split()[1])
                except (OSError, ValueError, IndexError):
                    pass
        if self.server:
            self.server.close()
        for task in self.tasks:
            task.cancel()
        await asyncio.gather(*self.tasks, return_exceptions=True)
        # Close stdin before waiting for WebSocket handlers. A peer stalled in
        # the SDK may have filled its entire input pipe while a handler drains it.
        exits = await asyncio.gather(*(drain_and_stop(p) for p in self.processes))
        if self.server:
            await self.server.wait_closed()
        return exits

    async def __aexit__(self, exc_type, exc, tb):
        exits = await finish(self._close())
        if exc is None:
            for task in self.tasks:
                if not task.cancelled():
                    task.result()
            if any(exits):
                raise RuntimeError(f"Desktop host failed to shut down cleanly: {dict(zip(ROLES, exits))}")
