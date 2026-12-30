"""Optional per-run Linux memory evidence for the owned Desktop processes."""
from __future__ import annotations

import asyncio
import json
from pathlib import Path
from statistics import median
import time


class MemorySampler:
    interval = 4

    def __init__(self, root: Path, children, *, proc: Path = Path("/proc")):
        self.output = root / "memory.jsonl"
        self.children = tuple(children)
        self.proc = proc
        self.totals = []
        self.missed = 0
        self.stop = asyncio.Event()

    @property
    def summary(self):
        data = dict(samples=len(self.totals), missed=self.missed, intervalSeconds=self.interval,
                    pids=[child.pid for child in self.children])
        if self.totals:
            pss, rss = zip(*self.totals)
            data.update(medianPssKiB=median(pss), sampledPeakPssKiB=max(pss),
                        medianRssKiB=median(rss), sampledPeakRssKiB=max(rss))
        return data

    def sample(self):
        # PID order is stable for this lifecycle. Never combine per-PID high
        # water marks or count an unreadable / exited process as zero.
        pss, rss = [], []
        try:
            for child in self.children:
                if child.returncode is not None:
                    self.missed += 1
                    return
                page = self.proc / str(child.pid) / "smaps_rollup"
                values = {line.split()[0]: int(line.split()[1])
                          for line in page.read_text().splitlines() if line.startswith(("Pss:", "Rss:"))}
                pss.append(values["Pss:"])
                rss.append(values["Rss:"])
            if not pss or any(child.returncode is not None for child in self.children):
                self.missed += 1
                return
            with self.output.open("a", encoding="utf-8") as stream:
                print(json.dumps(dict(time=time.time(), pssKiB=pss, rssKiB=rss)), file=stream)
            self.totals.append((sum(pss), sum(rss)))
        except (OSError, KeyError, IndexError, ValueError):
            # Some kernels or restricted containers don't expose smaps_rollup.
            self.missed += 1

    async def _watch(self):
        while not self.stop.is_set():
            try:
                await asyncio.wait_for(self.stop.wait(), self.interval)
            except asyncio.TimeoutError:
                await asyncio.to_thread(self.sample)

    async def __aenter__(self):
        await asyncio.to_thread(self.sample)
        self.task = asyncio.create_task(self._watch())
        return self

    async def __aexit__(self, *exc):
        self.stop.set()
        await self.task
