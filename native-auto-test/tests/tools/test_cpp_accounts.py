"""No live provisioning. A lane may only delete confirmed, freshly created accounts."""
import asyncio
import json
import threading

import pytest

from src.cpp_runner import accounts


@pytest.fixture
def store(monkeypatch, tmp_path):
    calls = []
    def create(base, token, user):
        name = user["username"]
        calls.append(("create", name))
        assert user["password"] == "private-test-sentinel"
        return "created", {"entities": [{"username": name}]}
    monkeypatch.setattr(accounts, "authorization_header", lambda: "token")
    monkeypatch.setattr(accounts, "get_rest_base_url", lambda: "http://127.0.0.1")
    monkeypatch.setattr(accounts, "has_rest_credentials", lambda: True)
    monkeypatch.setattr(accounts, "_post_create_single_user", create)
    monkeypatch.setattr(accounts, "delete_user", lambda name: calls.append(("delete", name)))
    monkeypatch.setattr(accounts, "seconds", lambda *args, **kwargs: 0)
    monkeypatch.delenv("KEEP_TEST_USERS", raising=False)
    return calls


def allocation(tmp_path, label="lane0"):
    return accounts.Accounts(tmp_path / (label + ".json"), "private-test-sentinel")


@pytest.mark.asyncio
async def test_accounts_reused_across_attempts_deleted_only_once_on_failure(tmp_path, store):
    first, second = allocation(tmp_path), allocation(tmp_path, "lane1")
    assert not set(first.users) & set(second.users)
    with pytest.raises(RuntimeError, match="case"):
        async with first:
            await first.provision(None)
            assert len(store) == 3
            for _ in range(3):
                assert accounts.read_users(first.path) == first.users
            raise RuntimeError("case")
    assert store == [(cmd, name) for cmd in ("create", "delete") for name in first.users]
    assert "private-test-sentinel" not in first.path.read_text() and "token" not in first.path.read_text()
    assert json.loads(first.path.read_text())["owned"] == []


@pytest.mark.asyncio
@pytest.mark.parametrize("second", [("exists", None), ("error", {"details":"private-test-sentinel"}),
                                     ("created", {}), ("created", {"entities":[{"username":"foreign"}]})])
async def test_unconfirmed_account_never_deleted(tmp_path, monkeypatch, store, second):
    owned = allocation(tmp_path)
    def create(base, token, user):
        if user["username"] == owned.users[0]:
            return "created", {"entities": [user]}
        return second
    monkeypatch.setattr(accounts, "_post_create_single_user", create)
    with pytest.raises(RuntimeError, match="account") as e:
        async with owned:
            await owned.provision(None)
    assert store == [("delete", owned.users[0])]
    assert "private-test-sentinel" not in str(e.value)


@pytest.mark.asyncio
async def test_keep_users_is_explicit(tmp_path, monkeypatch, store):
    monkeypatch.setenv("KEEP_TEST_USERS", "1")
    async with allocation(tmp_path) as owned:
        await owned.provision(None)
    assert [row[0] for row in store] == ["create"] * 3


@pytest.mark.asyncio
async def test_inflight_creation_settles_before_cleanup(tmp_path, monkeypatch, store):
    entered, release = threading.Event(), threading.Event()
    def create(base, token, user):
        entered.set()
        assert release.wait(4)
        return "created", {"entities": [user]}
    monkeypatch.setattr(accounts, "_post_create_single_user", create)
    users = allocation(tmp_path)
    async def job():
        async with users:
            await users.provision(None)
    task = asyncio.create_task(job())
    assert await asyncio.to_thread(entered.wait, 4)
    task.cancel()
    release.set()
    with pytest.raises(asyncio.CancelledError):
        await task
    assert store == [("delete", users.users[0])]


@pytest.mark.asyncio
async def test_cleanup_failure_keeps_only_unresolved_in_journal(tmp_path, monkeypatch, store):
    owned = allocation(tmp_path)
    def delete(name):
        if name == owned.users[1]:
            raise RuntimeError("secret error")
    monkeypatch.setattr(accounts, "delete_user", delete)
    with pytest.raises(RuntimeError, match="cleanup") as e:
        async with owned:
            await owned.provision(None)
    assert "secret" not in str(e.value)
    assert json.loads(owned.path.read_text())["owned"] == [owned.users[1]]


@pytest.mark.asyncio
async def test_cleanup_finishes_even_if_journal_write_fails(tmp_path, store, monkeypatch):
    owned = allocation(tmp_path)
    def fail_save():
        raise OSError("disk full")
    with pytest.raises(OSError):
        async with owned:
            await owned.provision(None)
            monkeypatch.setattr(owned, "_save", fail_save)
    assert store[-3:] == [("delete", name) for name in owned.users]


@pytest.mark.asyncio
async def test_interrupt_during_deletion_still_cleans_the_lane(tmp_path, monkeypatch, store):
    entered, release = threading.Event(), threading.Event()
    owned = allocation(tmp_path)
    def delete(name):
        if not entered.is_set():
            entered.set()
            assert release.wait(4)
        store.append(("delete", name))
    monkeypatch.setattr(accounts, "delete_user", delete)

    async def job():
        async with owned:
            await owned.provision(None)

    task = asyncio.create_task(job())
    assert await asyncio.to_thread(entered.wait, 4)
    task.cancel()
    release.set()
    with pytest.raises(asyncio.CancelledError):
        await task
    assert store[-3:] == [("delete", name) for name in owned.users]
    assert json.loads(owned.path.read_text())["owned"] == []


@pytest.mark.asyncio
async def test_sdk_registration_without_rest_never_attempts_rest_deletion(tmp_path, store, monkeypatch):
    from websockets.legacy.server import serve

    monkeypatch.setattr(accounts, "has_rest_credentials", lambda: False)
    created = []

    async def register(ws):
        async for frame in ws:
            req = json.loads(frame)
            assert req["cmd"] == "createAccount" and req["manager"] == "Client"
            name = req["info"]["userId"]
            created.append(name)
            await ws.send(json.dumps(dict(type="event", eventType="notice")))
            await ws.send(json.dumps(dict(id=req["id"], result=name)))

    async with serve(register, "127.0.0.1", 0) as listener:
        port = listener.sockets[0].getsockname()[1]
        async with allocation(tmp_path) as owned:
            await owned.provision({"websocket": {"base_url": f"ws://127.0.0.1:{port}/", "response_timeout": 2},
                                   "topics": {"deviceA": "isolated"}})
            assert accounts.read_users(owned.path) == tuple(created) == owned.users
    assert store == []
    journal = json.loads(owned.path.read_text())
    assert journal["keep"] and not journal["ready"] and journal["owned"] == created
    assert "private-test-sentinel" not in owned.path.read_text()


def test_offline_relogin_uses_the_same_configured_password(tmp_path, monkeypatch):
    from src.test_flow import offline_test_flow as flow
    from src import Cmd
    from src.tools import assertions

    config = tmp_path / "login.yaml"
    config.write_text("app:\n  sdk:\n    user_login_password: fixture-only\n")
    monkeypatch.setenv("IM_TEST_CONFIG", str(config))
    monkeypatch.setenv("IM_CPP_ACCOUNTS", "managed")
    monkeypatch.setattr(flow, "pause", lambda *args, **kwargs: None)
    calls = []

    class Device:
        current = None

        def call(self, manager, cmd, info):
            calls.append((cmd, info.get("pwdOrToken")))
            if cmd == Cmd.login.value:
                self.current = info["userId"]
            return dict(manager=manager, cmd=cmd, device="deviceA",
                        result=self.current if cmd in (Cmd.login.value, Cmd.getCurrentUser.value) else None)

        def drain_events(self, **kwargs):
            pass

    flow.login_preserving_offline_events(Device(), assertions, device_name="deviceA",
                                         user_id="alice", module="chat")
    flow.restore_user_login(Device(), user_id="alice", module="chat")
    assert [pwd for name, pwd in calls if name == Cmd.login.value] == ["fixture-only"] * 2
