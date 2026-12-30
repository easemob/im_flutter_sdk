"""Exact-nodeid lane selection; leave pytest's argument parsing and output intact."""
import json
import os
from pathlib import Path

import pytest


class _LaneResults:
    """One outcome per nodeid, without copying potentially sensitive failure text."""

    _priority = {name: rank for rank, name in enumerate(
        ('passed', 'skipped', 'xfailed', 'xpassed', 'failed', 'error')
    )}

    def __init__(self, path, live_config=None):
        self.path = Path(path)
        self.results = {}
        self.live_config = live_config

    @pytest.hookimpl(trylast=True)
    def pytest_runtest_logreport(self, report):
        if report.failed:
            outcome = 'failed' if report.when == 'call' else 'error'
        elif report.skipped:
            outcome = 'xfailed' if hasattr(report, 'wasxfail') else 'skipped'
        elif report.when == 'call' and report.passed:
            outcome = 'xpassed' if hasattr(report, 'wasxfail') else 'passed'
        else:
            return
        previous = self.results.get(report.nodeid)
        if previous is None or self._priority[outcome] > self._priority[previous]:
            self.results[report.nodeid] = outcome
        if self.live_config is not None:
            # pytest normally ends a verbose result line at the next test.
            # Flush it before a potentially slow fixture teardown instead.
            terminal = self.live_config.pluginmanager.getplugin('terminalreporter')
            if terminal is not None:
                terminal.ensure_newline()
                terminal.flush()

    def pytest_sessionfinish(self, session, exitstatus):
        temporary = self.path.with_name(self.path.name + '.tmp')
        temporary.write_text(json.dumps({
            'schema_version': 1, 'exitstatus': int(exitstatus), 'results': self.results,
        }), encoding='utf-8')
        temporary.replace(self.path)


def pytest_configure(config):
    path = os.environ.get('IM_FLUTTER_LANE_RESULT')
    if path:
        live = os.environ.get('IM_CPP_LIVE_OUTPUT') == '1'
        if live:
            # Even callers using -q need real pytest nodeids and status words.
            config.option.verbose = max(1, config.option.verbose)
        config.pluginmanager.register(_LaneResults(path, config if live else None), 'lane-results')


@pytest.hookimpl(trylast=True)
def pytest_collection_modifyitems(config, items):
    path = os.environ.get("IM_FLUTTER_LANE_NODEIDS")
    if not path:
        return
    selected = set(Path(path).read_text().splitlines())
    kept = [item for item in items if item.nodeid in selected]
    removed = [item for item in items if item.nodeid not in selected]
    items[:] = kept
    if removed:
        config.hook.pytest_deselected(items=removed)


@pytest.fixture(autouse=True)
def _reject_unhandled_adapter_failures():
    """Negative cases may catch SDK errors, but a missing bridge method is a test error."""
    if not os.environ.get("IM_CPP_ACCOUNTS"):
        yield
        return
    from src.tools.ws_client import _adapter_errors

    _adapter_errors.clear()
    yield
    if _adapter_errors:
        pytest.fail("Desktop adapter failure: " + ", ".join(sorted(_adapter_errors)), pytrace=False)
