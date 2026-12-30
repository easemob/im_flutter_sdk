"""Only complete, simultaneous process sets may contribute to SDK memory totals."""
import json
from types import SimpleNamespace

import pytest

from src.cpp_runner.__main__ import arguments


def test_memory_option_never_reaches_pytest():
    opts, rest = arguments(["--lanes", "2", "--sample-memory", "-q", "tests/chat"])
    assert rest == ["-q", "tests/chat"] and opts.sample_memory
    assert not arguments([])[0].sample_memory


def write_sample(root, pid, pss, rss):
    prefs = root / str(pid)
    prefs.mkdir(exist_ok=True)
    (prefs / "smaps_rollup").write_text(
        f"Rss: {rss} kB\nPss: {pss} kB\nPss_Dirty: 56 kB\nSwapPss: 33 kB\n")


def process(pid):
    return SimpleNamespace(pid=pid, returncode=None)


def test_memory_uses_same_sample_not_sum_of_peak_rss(tmp_path):
    from src.cpp_runner.memory import MemorySampler
    tasks = [process(i) for i in range(4)]
    sampler = MemorySampler(tmp_path, tasks, proc=tmp_path)
    for i in range(4):
        write_sample(tmp_path, i, 20 if i == 0 else 10, 100)
    sampler.sample()
    write_sample(tmp_path, 0, 10, 80)
    write_sample(tmp_path, 1, 30, 130)
    sampler.sample()
    rows = [json.loads(row) for row in (tmp_path / "memory.jsonl").read_text().splitlines()]
    assert [row["pssKiB"] for row in rows] == [[20, 10, 10, 10], [10, 30, 10, 10]]
    assert sampler.summary["samples"] == 2
    assert sampler.summary["medianPssKiB"] == 55
    assert sampler.summary["sampledPeakPssKiB"] == 60
    assert sampler.summary["sampledPeakRssKiB"] == 410


@pytest.mark.asyncio
async def test_partial_or_terminated_groups_never_report_low_totals(tmp_path):
    from src.cpp_runner.memory import MemorySampler
    tasks = [process(1), process(2)]
    write_sample(tmp_path, 1, 20, 25)
    async with MemorySampler(tmp_path, tasks, proc=tmp_path) as sampler:
        (tmp_path / "1/smaps_rollup").write_text("Pss: 24 kB\n")
        write_sample(tmp_path, 2, 5, 10)
        sampler.sample()
        write_sample(tmp_path, 1, 20, 25)
        tasks[1].returncode = 0
        sampler.sample()
    assert sampler.summary["samples"] == 0 and sampler.summary["missed"] >= 3
    assert "sampledPeakPssKiB" not in sampler.summary
    assert not (tmp_path / "memory.jsonl").exists()
