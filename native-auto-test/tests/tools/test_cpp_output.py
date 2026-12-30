"""Run real pytest subprocesses without a network, accounts or SDK."""
import asyncio
import json
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import AsyncMock

import pytest

from src.cpp_runner import runner

ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture
def local_lane(tmp_path, monkeypatch):
    monkeypatch.setattr(runner, 'ROOT', tmp_path)
    monkeypatch.setenv('PYTHONPATH', str(ROOT))
    monkeypatch.setenv('PYTEST_ADDOPTS', '')
    (tmp_path / 'unused.yaml').touch()
    monkeypatch.setenv('IM_TEST_CONFIG', str(tmp_path / 'unused.yaml'))
    monkeypatch.delenv('PYTEST_DISABLE_PLUGIN_AUTOLOAD', raising=False)
    (tmp_path / 'allure-results').mkdir()

    def start(number, names, *args, **options):
        folder = tmp_path / f'lane{number}'
        folder.mkdir()
        pair = SimpleNamespace(directory=folder, errors=[], config={'websocket': {'base_url': 'unused'}})
        accounts = SimpleNamespace(users=['synthetic-user1'], path=tmp_path / 'unused', provision=AsyncMock())
        cases = [f'test_sample.py::{name}' for name in names]
        return runner.lane(number, tmp_path, pair, accounts, cases, ['-q', *args, 'test_sample.py'],
                           1, {}, False, **options)
    return start


async def test_live_native_lines_before_exit_and_after_retry(tmp_path, local_lane, capsys):
    (tmp_path / 'test_sample.py').write_text('''
import time, pytest
from pathlib import Path

@pytest.fixture
def delayed_teardown():
    yield
    Path("waiting").touch()
    for _ in range(500):
        if Path("resume").exists(): return
        time.sleep(.02)
    pytest.fail("controller did not resume")
def test_pass(delayed_teardown): pass
def test_wait(): pass
def test_retry():
    if not Path("retried").exists():
        Path("retried").touch()
        print("private-sentinel")
        assert False
def test_skip(): pytest.skip("deferred")
''')
    task = asyncio.gather(
        local_lane(0, ['test_pass', 'test_wait']),
        local_lane(1, ['test_retry', 'test_skip']),
    )
    try:
        async def first_result():
            while not (tmp_path / 'waiting').exists() and not task.done():
                await asyncio.sleep(.02)
        await asyncio.wait_for(first_result(), timeout=45)
        first = ''
        for _ in range(50):
            first += capsys.readouterr().out
            if '[lane0 attempt1] test_sample.py::test_pass PASSED' in first:
                break
            await asyncio.sleep(.02)
        assert not task.done() and '[lane0 attempt1] test_sample.py::test_pass PASSED' in first
    finally:
        (tmp_path / 'resume').touch()
        codes = await asyncio.wait_for(task, timeout=90)
    assert codes == [0, 0]
    output = first + capsys.readouterr().out
    for lane, attempt, name, status in [(0, 1, 'wait', 'PASSED'), (1, 1, 'retry', 'FAILED'),
                                         (1, 1, 'skip', 'SKIPPED'), (1, 2, 'retry', 'PASSED')]:
        raw = (tmp_path / f'lane{lane}/attempt{attempt}.log').read_text().splitlines()
        line, = [s for s in raw if s.startswith(f'test_sample.py::test_{name} {status}')]
        assert f'[lane{lane} attempt{attempt}] {line}' in output.splitlines()
    assert 'private-sentinel' not in output
    assert 'private-sentinel' in (tmp_path / 'lane1/attempt1.log').read_text()
    assert json.loads((tmp_path / 'lane1.result.json').read_text())['results'] == {
        'test_sample.py::test_retry': 'passed', 'test_sample.py::test_skip': 'skipped'}


async def test_full_output_and_large_lines(tmp_path, local_lane, capsys):
    from src.cpp_runner.__main__ import arguments
    opts, rest = arguments(['--pytest-output', 'full', '-q'])
    assert rest == ['-q']
    (tmp_path / 'test_sample.py').write_text('''
def test_long():
    print("marker-" + "a" * 150000)
    print("你好")
''')
    assert await local_lane(0, ['test_long'], '-s', output=opts.pytest_output) == 0
    raw = (tmp_path / 'lane0/attempt1.log').read_text()
    assert 'marker-' + 'a' * 150000 in raw
    assert '你好' in raw and '1 passed' in raw
    lines = capsys.readouterr().out.splitlines()[1:]
    assert lines == ['[lane0 attempt1] ' + line for line in raw.splitlines()]


async def test_ansi_status_and_captured_output_are_distinct(tmp_path, local_lane, capsys):
    (tmp_path / 'test_sample.py').write_text('''
import pytest
@pytest.fixture
def bad_setup():
    print("other.py::test_example FAILED private-sentinel")
    raise ValueError("private-sentinel")
def test_setup_error(bad_setup): pass
@pytest.mark.xfail
def test_expected(): assert False
@pytest.mark.xfail
def test_fixed(): pass
''')
    assert await local_lane(0, ['test_setup_error', 'test_expected', 'test_fixed'], '--color=yes') == 1
    output = capsys.readouterr().out
    assert 'private-sentinel' not in output
    assert 'test_setup_error \x1b[31mERROR' in output
    assert 'test_expected \x1b[33mXFAIL' in output
    assert 'test_fixed \x1b[33mXPASS' in output
    assert output.count('test_setup_error ') == 2


async def test_log_only_retains_quiet_output(tmp_path, local_lane, capsys):
    (tmp_path / 'test_sample.py').write_text('def test_quiet(): pass\n')
    assert await local_lane(0, ['test_quiet'], output='log') == 0
    assert 'test_quiet' not in capsys.readouterr().out
    assert '1 passed' in (tmp_path / 'lane0/attempt1.log').read_text()
