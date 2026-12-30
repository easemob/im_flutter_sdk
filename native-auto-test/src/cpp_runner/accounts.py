"""Keep the same accounts across retries, with per-run ownership and cleanup."""
from __future__ import annotations

import asyncio
from contextlib import contextmanager
from datetime import datetime
import json
import os
from pathlib import Path
import re
import secrets
import sys

import websockets

from src.rest_api.auth import authorization_header
from src.rest_api.user_api import _post_create_single_user, delete_user
from src.tools.case_timing import seconds
from src.tools.config import get_rest_base_url, has_rest_credentials
from .lifecycle import finish


def read_users(path: Path) -> tuple[str, str, str]:
    data = json.loads(path.read_text(encoding="utf-8"))
    users = tuple(data["users"])
    if (not data["ready"] or len(users) != 3 or len(set(users)) != 3
            or not all(re.fullmatch(r"test[0-9]{4}[a-f0-9]{16}user[123]", u) for u in users)):
        raise RuntimeError("invalid or incomplete account allocation")
    return users


async def _finish_io(operation, *args):
    """A cancelled to_thread future doesn't stop an in-flight REST mutation."""
    return await finish(asyncio.to_thread(operation, *args))


class Accounts:
    def __init__(self, path: Path, password: str, *, count: int = 3):
        self.path, self.password = path, password
        prefix = datetime.now().strftime("test%m%d") + secrets.token_hex(8)
        self.users = tuple(f"{prefix}user{i}" for i in range(1, count + 1))
        self.owned = []
        self.rest = has_rest_credentials()
        self.keep = not self.rest or os.getenv("KEEP_TEST_USERS", "").lower() in ("true", "1")

    def _save(self, ready=False):
        tmp = self.path.with_suffix(".tmp")
        tmp.write_text(json.dumps(dict(users=self.users, owned=self.owned, ready=ready,
                                       keep=self.keep)), encoding="utf-8")
        tmp.replace(self.path)

    async def __aenter__(self):
        self._save()
        return self

    def _create(self, name):
        try:
            status, body = _post_create_single_user(get_rest_base_url(), authorization_header(),
                                                    {"username": name, "password": self.password})
            if status == "created" and [e["username"] for e in body["entities"]] == [name]:
                self.owned.append(name)
                self._save()
                return
        except Exception:
            # Never forward HTTP bodies, tokens or login credentials to a runner log.
            pass
        raise RuntimeError(f"REST account creation not confirmed for {name}, see {self.path}")

    async def _register(self, config):
        ws = config["websocket"]
        url = ws["base_url"] + "?topic=" + config["topics"]["deviceA"]
        async with websockets.connect(url, open_timeout=ws.get("connect_timeout", 10)) as sock:
            for name in self.users:
                await sock.send(json.dumps(dict(manager="Client", cmd="createAccount", id=name,
                                                info=dict(userId=name, password=self.password))))
                while True:
                    reply = json.loads(await asyncio.wait_for(sock.recv(), ws.get("response_timeout", 30)))
                    if reply.get("id") == name:
                        if reply.get("result") != name:
                            raise RuntimeError(f"SDK account creation failed for {name}")
                        self.owned.append(name)
                        self._save()
                        break

    async def provision(self, config):
        if self.rest:
            for name in self.users:
                await _finish_io(self._create, name)
        else:
            print("No REST credentials. SDK-registered accounts cannot be deleted automatically.",
                  file=sys.stderr)
            await self._register(config)
        self._save(ready=True)
        await asyncio.sleep(seconds("settle.normal", module="session"))

    async def __aexit__(self, exc_type, exc, tb):
        await finish(self._cleanup())

    async def _cleanup(self):
        if not self.keep:
            for name in self.owned.copy():
                try:
                    await asyncio.to_thread(delete_user, name)
                except Exception:
                    continue
                self.owned.remove(name)
                try:
                    self._save()
                except OSError:
                    # Still attempt to remove the other owned users. A persistent
                    # journal failure is reported on the final write below.
                    pass
        self._save()
        if self.owned and not self.keep:
            raise RuntimeError(f"account cleanup incomplete, see {self.path}")


@contextmanager
def additional_users(count: int, password: str):
    """Allocate case-local REST users without changing the lane's A/B/C or retry journal."""
    lane = Path(os.environ["IM_CPP_ACCOUNTS"])
    journal = lane.with_suffix(f".{secrets.token_hex(8)}.extra.json")
    extra = Accounts(journal, password, count=count)
    if not extra.rest:
        raise RuntimeError("additional users require REST credentials")
    try:
        for name in extra.users:
            extra._create(name)
        extra._save(ready=True)
        yield extra.users
    finally:
        asyncio.run(extra._cleanup())
