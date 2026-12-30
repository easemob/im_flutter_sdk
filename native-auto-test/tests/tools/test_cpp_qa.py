"""Coverage and read-only staging of the optional Linux test SDK."""
from pathlib import Path
import subprocess
import sys

from scripts.check_cpp_commands import inventory

ROOT = Path(__file__).resolve().parents[3]
STAGE = ROOT / "im_cpp_test/qa/stage.py"


def test_qa_routes_distinguish_stock_from_extension():
    summary = inventory()
    assert not summary["missing_events"]
    assert not summary["missing_commands"]
    assert set(summary["extension_events"]) == {
        "onChatThreadEvent", "onFriendStartSync", "onFriendSyncFinished",
        "onReadAckForGroupMessageUpdated",
    }
    assert {"reportMessage", "downloadBigImage", "clearAllGroupsFromDB",
            "changeAppId", "getPushTemplate", "getThreadConversation"} <= set(summary["extension_commands"])
    assert "login" not in summary["extension_commands"]


def test_qa_stage_rejects_source_changes_and_overwrite(tmp_path):
    source = tmp_path / "core"
    desktop = source / "desktop"
    desktop.mkdir(parents=True)
    cmake = desktop / "CMakeLists.txt"
    cmake.write_text("incompatible SDK\n")
    output = tmp_path / "copy"
    for target, diagnostic in [(source, "separate"), (source / "child", "separate"),
                               (output, "revision")]:
        result = subprocess.run([sys.executable, str(STAGE), "--source", str(source), "--output", str(target)],
                                text=True, capture_output=True)
        assert result.returncode != 0
        assert diagnostic in result.stderr
        assert cmake.read_text() == "incompatible SDK\n"
        assert not output.exists()


def test_package_refuses_mixed_sdk_before_writing_output(tmp_path):
    for rel in ("lib/libemclient_sdk.so", "lib/libemclient_qa_sdk.so", "lib/libaosl.so",
                "lib/cmake/EMClient/EMClientConfig.cmake", "include/emclient/test_support.h"):
        path = tmp_path / "sdk" / rel
        path.parent.mkdir(exist_ok=True, parents=True)
        path.write_text("fixture\n")
    licenses = tmp_path / "licenses"
    licenses.mkdir()
    result = subprocess.run(["bash", str(STAGE.with_name("package.sh")), str(tmp_path), str(licenses)],
                            text=True, capture_output=True)
    assert result.returncode != 0
    assert "mixed SDK" in result.stderr
    assert not (tmp_path / "runner").exists()
    assert not list(tmp_path.glob("*.tar.gz"))


def test_make_qa_requires_explicit_source_and_dependencies(tmp_path):
    result = subprocess.run(["make", "-C", str(ROOT / "native-auto-test"), "cpp-qa",
                             "CORE_SOURCE=", "EMCLIENT_DEPENDENCY_ROOT=", f"QA_OUT={tmp_path}"],
                            text=True, capture_output=True)
    assert result.returncode != 0 and "EMCLIENT_DEPENDENCY_ROOT" in result.stderr
    assert not list(tmp_path.iterdir())
