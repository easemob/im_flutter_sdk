"""Make and direct shell entry have the same Linux-only behavior."""
import json
from pathlib import Path
import shutil
import subprocess
import sys

import pytest

ROOT = Path(__file__).resolve().parents[2]


@pytest.mark.parametrize('target', ['test-local', 'test', 'test-allure'])
def test_make_collects_exact_selection_without_devices(target):
    case = 'tests/client/test_client.py::test_client_get_current_user'
    cmd = ['make', '-s', target, f'PY={sys.executable}', f'ARGS=--collect-only --lanes 2 {case}']
    r = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=60)
    assert r.returncode == 0, r.stderr
    assert r.stdout.strip() == case


def test_make_cpp_build_and_removed_mobile_targets():
    build = subprocess.run(['make', '-n', 'cpp-build', 'SDK_PREFIX=/sdk/path'],
                           cwd=ROOT, capture_output=True, text=True)
    assert build.returncode == 0 and 'cmake' in build.stdout and '/sdk/path' in build.stdout
    for name in ['setup-emulator', 'ws-bridge-up', 'ws-bridge-reverse']:
        r = subprocess.run(['make', '-n', name], cwd=ROOT, capture_output=True)
        assert r.returncode != 0, name


def test_nodeids_survive_shell_make_and_pytest(tmp_path):
    shutil.copy(ROOT / 'Makefile', tmp_path)
    target = tmp_path / 'scripts'
    target.mkdir(parents=True)
    shutil.copy(ROOT / 'scripts/run.sh', target)
    src = tmp_path / 'src'
    src.mkdir()
    (src / '__init__.py').touch()
    (src / 'cpp_runner.py').write_text(
        'import sys,json,shlex,os\n'
        'print(json.dumps(sys.argv[1:] + shlex.split(os.getenv("IM_CPP_MAKE_ARGS",""))))\n')
    cases = ['tests/chatroom/test_room.py::test_empty[usernames is null or empty!]',
             "tests/chatroom/test_room.py::test_empty[Server is unreachable-$HOME-$(touch INJECTED)-it's]"]
    import shlex
    result = subprocess.run(['make', '-s', 'test-local', f'PY={sys.executable}', 'ARGS=' + shlex.join(cases)],
                            cwd=tmp_path, capture_output=True, text=True)
    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout) == cases
    assert not (tmp_path / 'INJECTED').exists()


def test_contract_target_is_separate_from_the_real_sdk_build():
    dry = subprocess.run(['make', '-n', 'cpp-contract', 'CORE_SOURCE=/sdk/source'],
                         cwd=ROOT, capture_output=True, text=True)
    assert dry.returncode == 0 and '/sdk/source' in dry.stdout
    assert 'tests/tools/desktop' in dry.stdout and 'ctest' in dry.stdout
    assert 'cpp-build' not in dry.stdout
