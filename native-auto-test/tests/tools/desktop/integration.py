"""Synthetic localhost REST and Desktop wrapper integration. Never read a real test YAML."""
from collections import Counter
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
from threading import Thread
import time

import yaml

ROOT = Path(__file__).resolve().parents[3]
RUN = ROOT / "scripts/run.sh"
USER = "tests/client/test_client.py::test_client_get_current_user"
STATE = "tests/client/test_client_remaining_api_coverage.py::test_client_connection_state_queries"
CHAT = "tests/chat/test_chat_crud.py::test_chat_send_and_received"
MISSING = "tests/chat/test_chat_crud.py::test_chat_get_message_invalid_id_returns_none"
UNMAPPED = "tests/client/test_client.py::test_client_change_app_id"


@contextmanager
def local_api():
    calls = []
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def send(self, obj):
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(json.dumps(obj).encode())

        def do_POST(self):
            data = json.loads(self.rfile.read(int(self.headers.get("Content-Length"))))
            if self.path == "/offline/bridge/token":
                return self.send(dict(access_token="offline-token", expires_in=600))
            assert self.path == "/offline/bridge/users" and len(data) == 1
            name = data[0]["username"]
            calls.append(("create", name))
            self.send({"entities": [{"username": name}]})

        def do_DELETE(self):
            assert self.path.startswith("/offline/bridge/users/")
            calls.append(("delete", self.path.rsplit("/", 1)[-1]))
            self.send({})

    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        worker = Thread(target=server.serve_forever, daemon=True)
        worker.start()
        try:
            yield f"http://127.0.0.1:{server.server_port}", calls
        finally:
            server.shutdown()
            worker.join()


def launch(host, directory, url, args, *, expected=0, cancel_marker=None, check_output=None):
    env_file = directory / "synthetic.yaml"
    env_file.write_text(yaml.safe_dump(dict(app=dict(
        appkey="offline#bridge", server=dict(base_url=url, client_id="fixture", client_secret="private-sentinel"),
        sdk=dict(user_login_password="1", msync=dict(protocol="tcp", tcp_host="127.0.0.1",
                                                     tcp_port=6717, use_ssl=False)),
        case_timing={"step": 0, "settle": {"normal": 0, "parent_message": 0, "sort_spacing": 0},
                     "drain": {"generic": 0.01, "offline": 0.01}}))))
    env = {k: os.environ[k] for k in ("HOME", "PATH", "LANG", "LD_LIBRARY_PATH") if k in os.environ}
    env.update(PYTHON=sys.executable, NO_PROXY="*", IM_BRIDGE_CONFIG=str(ROOT / "config/bridge.yaml"))
    cmd = ["bash", str(RUN), "--host", str(host), "--config", str(env_file),
           "--no-report", "--no-open", *args]
    with subprocess.Popen(cmd, cwd=ROOT, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          text=True) as result:
        try:
            if cancel_marker is not None:
                deadline = time.monotonic() + 60
                while not cancel_marker.exists() and result.poll() is None and time.monotonic() < deadline:
                    time.sleep(.1)
                assert cancel_marker.exists(), "pytest never reached the cancellation point"
                result.terminate()
            output, _ = result.communicate(timeout=20 if cancel_marker else 200)
        finally:
            if result.poll() is None:
                result.terminate()
                try:
                    result.wait(15)
                except subprocess.TimeoutExpired:
                    result.kill()
                    result.wait()
    assert "private-sentinel" not in output
    print(output, flush=True)
    assert result.returncode == expected, result.returncode
    folder = Path(next(line[9:] for line in output.splitlines() if line.startswith("Run dir: ")))
    if check_output is not None:
        check_output(output)
    info = json.loads((folder / "run.json").read_text())
    assert info["offline"] and info["exit"] == expected
    devices = [d for row in info["lanes"] for d in row["devices"]]
    assert all(d["sdkVersion"].endswith("offline-wrapper") for d in devices)
    assert len(devices) == len(set(d["pid"] for d in devices)) == 2 * len(info["lanes"])
    for dev in devices:
        assert dev["peakRssKiB"] > 0
        assert not Path(f'/proc/{dev["pid"]}').exists()
    return folder


def assert_cleanup(calls, count):
    created = [name for cmd, name in calls if cmd == "create"]
    deleted = [name for cmd, name in calls if cmd == "delete"]
    assert len(created) == len(set(created)) == count
    assert Counter(created) == Counter(deleted)
    calls.clear()


def verify(host, directory):
    with local_api() as (url, calls):
        check = launch(host, directory, url, ["--check", "--lanes", "4", "--sample-memory"])
        info = json.loads((check / "run.json").read_text())
        assert len(info["lanes"]) == 4 and not info["testSupport"]
        sample = info["memory"]
        assert sample["samples"] >= 1 and sample["medianPssKiB"] > 0
        assert sample["pids"] == [d["pid"] for lane in info["lanes"] for d in lane["devices"]]
        assert all(len(json.loads(line)["pssKiB"]) == 8
                   for line in (check / "memory.jsonl").read_text().splitlines())
        assert not calls
        cases = [
            USER, CHAT, MISSING, STATE,
            "tests/chat/test_chat_s2_server_ops.py::test_chat_fetch_conversations_from_server_with_page_success",
            "tests/chat/test_chat_s4_load_messages_by_ids.py::test_chat_load_messages_with_ids_single_and_multi_success",
            "tests/chat/test_chat_manager_remaining_api_coverage.py::test_chat_manager_message_count_and_search_options_boundaries",
            "tests/chat/test_chat_s4_local_keyword_search.py::test_chat_load_conversation_messages_with_keyword_success",
            "tests/chat/test_chat_s4_local_keyword_search.py::test_chat_load_conversation_messages_with_keyword_no_hit",
            "tests/chat/test_conversation_remaining_api_coverage.py::test_conversation_type_keyword_and_options_search_current_behavior",
            "tests/contact/test_contact.py::test_friend_add_accept_and_list",
            "tests/contact/test_contact.py::test_friend_add_decline_and_verify_not_friends",
            "tests/chat/test_chat_send_with_type.py::test_send_message_with_type_cmd_received_by_cmd_callback",
            "tests/chat/test_chat_manager_remaining_api_coverage.py::test_chat_manager_delete_all_message_and_conversation_local",
            "tests/chat/test_conversation_remaining_api_coverage.py::test_conversation_latest_and_last_received_messages",
            "tests/chat/test_conversation_remaining_api_coverage.py::test_conversation_read_count_and_mark_read",
            "tests/chat/test_conversation_remaining_api_coverage.py::test_conversation_load_message_and_message_lists",
            "tests/chat/test_conversation_remaining_api_coverage.py::test_conversation_local_insert_append_update_and_delete",
            "tests/chat/test_chat_s1_local_conversation.py::test_chat_delete_conversation_existing_then_not_found",
            "tests/chat/test_chat_s1_local_conversation.py::test_chat_delete_messages_before_timestamp_future_removes_msg",
            "tests/chat/test_chat_s1_local_conversation.py::test_chat_delete_messages_before_timestamp_zero_keeps_recent_msg",
            "tests/push/test_push_remaining_api_coverage.py::test_push_global_silent_mode_flow",
            "tests/push/test_push_remaining_api_coverage.py::test_push_conversation_silent_mode_flow",
            "tests/group/test_group_joined_groups.py::test_group_get_joined_groups_local_contains_created_group",
            "tests/group/test_group_joined_groups.py::test_group_get_joined_groups_from_server_contains_created_group",
            "tests/chat/test_chat_s1_local_conversation.py::test_chat_get_conversation_success",
            "tests/chat/test_chat_s1_local_conversation.py::test_chat_get_conversation_not_exist_without_create",
            "tests/chat/test_chat_s1_local_conversation.py::test_chat_get_unread_count_positive_then_zero",
            "tests/chat/test_chat_s1_local_conversation.py::test_chat_mark_all_as_read_idempotent",
            "tests/client/test_client_remaining_api_coverage.py::test_client_init_repeated_call_idempotent",
            "tests/chat/test_chat_send_with_type.py::test_send_message_with_type_text_basic",
            "tests/user_info/test_user_info.py::test_user_info_update_own_set_and_modify",
            "tests/user_info/test_user_info.py::test_user_info_update_own_with_type_nickname",
            "tests/user_info/test_user_info.py::test_user_info_update_then_fetch_user_info_by_id",
            "tests/user_info/test_user_info.py::test_user_info_update_then_fetch_own_info",
            "tests/user_info/test_user_info.py::test_user_info_update_then_fetch_user_info_by_id_with_type",
            "tests/presence/test_presence.py::test_presence_publish_subscribe_query_unsubscribe",
            "tests/presence/test_presence.py::test_presence_publish_empty_desc_then_fetch",
            "tests/group/test_group_inviter.py::test_group_inviter_user_success",
            "tests/group/test_group_member_list.py::test_group_get_group_member_list_from_server_success",
        ]
        def check_passes(output):
            for i, nodeid in enumerate(cases):
                assert f"[lane{i % 2} attempt1] {nodeid} PASSED" in output, nodeid

        folder = launch(host, directory, url, ["--lanes", "2", "-q", *cases], check_output=check_passes)
        assert_cleanup(calls, 6)
        results = {}
        for n in range(2):
            lane = json.loads((folder / f"lane{n}.result.json").read_text())
            results.update(lane["results"])
        assert results == dict.fromkeys(cases, "passed")
        reports = [json.loads(p.read_text()) for p in (folder / "allure-results").glob("*-result.json")]
        assert len(reports) == len(cases) == len({r["historyId"] for r in reports})
        assert {label["value"] for r in reports for label in r["labels"]
                if label["name"] == "pytest_nodeid"} == set(cases)

        # Two independent SDK processes share only the offline lane's ordered reaction operations.
        batch = "tests/chat/test_chat_reaction_batch.py::test_batch_"
        reaction_cases = [batch + name + "[single]" for name in (
            "ascending", "matches_full_detail", "limit_one_vs_first_page", "independent_reactions",
            "readd_moves_to_end", "duplicate_keeps_order", "repeatable", "empty_and_removed", "logged_out",
        )] + [batch + "empty_message_id"]
        folder = launch(host, directory, url, ["-q", *reaction_cases])
        assert_cleanup(calls, 3)
        results = json.loads((folder / "lane0.result.json").read_text())["results"]
        assert results == dict.fromkeys(reaction_cases, "passed")

        # No compatibility fallback and no successful negative assertion on bridge failures.
        folder = launch(host, directory, url, ["-q", UNMAPPED], expected=1)
        assert_cleanup(calls, 3)
        assert "Client.changeAppId" in (folder / "run.json").read_text()

        # Exercise actual pytest + Allure reruns without altering any business test.
        source = directory / "test_once.py"
        source.write_text("""from pathlib import Path
def test_once():
    path = Path(__file__).with_suffix('.flag')
    if not path.exists():
        path.touch()
        assert False
def test_always():
    assert True
""")
        def check_retry(output):
            assert any("[lane0 attempt1]" in line and "::test_once FAILED" in line for line in output.splitlines())
            assert any("[lane0 attempt2]" in line and "::test_once PASSED" in line for line in output.splitlines())

        folder = launch(host, directory, url, ["--retries", "1", "-q", str(source)], check_output=check_retry)
        assert_cleanup(calls, 3)
        assert len((folder / "lane0/attempt1.nodeids").read_text().splitlines()) == 2
        assert (folder / "lane0/attempt2.nodeids").read_text().strip().endswith("::test_once")
        reports = [json.loads(p.read_text()) for p in (folder / "allure-results").glob("*-result.json")]
        assert len(reports) == 3
        assert sum(bool((r.get("statusDetails") or {}).get("flaky")) for r in reports) == 1

        # pytest -x must not mark untouched cases as failures or retry them.
        source.with_suffix(".flag").unlink()
        folder = launch(host, directory, url, ["--retries", "1", "-x", "-q", str(source)], expected=1)
        assert_cleanup(calls, 3)
        assert not (folder / "lane0/attempt2.nodeids").exists()
        observed = json.loads((folder / "lane0.result.json").read_text())["results"]
        assert len(observed) == 1 and list(observed.values()) == ["failed"]

        # Terminate the actual launcher after the lane process has started.
        source = directory / "test_interrupted.py"
        source.write_text("""from pathlib import Path
import os, time
def test_wait_for_cancel():
    Path(__file__).with_suffix('.pid').write_text(str(os.getpid()))
    time.sleep(120)
""")
        marker = source.with_suffix(".pid")
        launch(host, directory, url, ["-q", str(source)], expected=130, cancel_marker=marker)
        assert not Path(f"/proc/{int(marker.read_text())}").exists()
        assert_cleanup(calls, 3)


if __name__ == "__main__":
    with TemporaryDirectory() as temp:
        verify(Path(sys.argv[1]).resolve(), Path(temp))
    print("Linux Desktop controller + pytest + Allure: OK (offline only)")
