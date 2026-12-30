"""Start, supervise and reap a local group of Linux Desktop test lanes."""
from __future__ import annotations

import asyncio
from contextlib import AsyncExitStack
from datetime import datetime
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import signal
import sys
import time
from urllib.parse import urlsplit

import yaml

from src.tools.config import get_sdk_login_password, load_bridge_config, load_env_config, resolve_env_config_path
from .accounts import Accounts
from .memory import MemorySampler
from .bridge import Pair, drain_and_stop, spawn, stop_process
from .plan import FAILED, attempt_result, bridge_config, sdk_options

ROOT = Path(__file__).resolve().parents[2]
HELPERS = ROOT / "scripts"


def save(path, obj):
    temp = path.with_suffix(".tmp")
    temp.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temp.replace(path)


def manifest(path, cases):
    path.write_text("".join(case + "\n" for case in cases), encoding="utf-8")


async def run_process(args, **kwargs):
    proc = await spawn(*args, cwd=ROOT, **kwargs)
    try:
        return await proc.wait()
    finally:
        if proc.returncode is None:
            await stop_process(proc)


async def supervise(job, peers):
    """An SDK crash interrupts pytest instead of burning every response timeout."""
    tasks = [asyncio.create_task(p.monitor()) for p in peers]
    work = asyncio.create_task(job)
    try:
        finished, _ = await asyncio.wait([work, *tasks], return_when=asyncio.FIRST_COMPLETED)
        for task in tasks:
            if task in finished:
                task.result()
        return work.result()
    finally:
        for pending in [work, *tasks]:
            pending.cancel()
        await asyncio.gather(work, *tasks, return_exceptions=True)


_COLOR = re.compile(r'\x1b\[[0-9;]*m')
_STATUS = re.compile(r'(\S.*::.+) (?:PASSED|FAILED|SKIPPED|ERROR|XFAIL|XPASS)'
                     r'(?: \(.*\))?\s*(?:\[\s*\d+%?\s*(?:/\s*\d+)?\])?\s*')


async def run_pytest(args, env, stream, prefix, output, selection):
    if output == "log":
        return await run_process(args, env=env, stdout=stream, stderr=asyncio.subprocess.STDOUT)
    selected = set(selection)
    proc = await spawn(*args, cwd=ROOT, env=dict(env, IM_CPP_LIVE_OUTPUT="1", PYTHONUNBUFFERED="1"),
                       stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.STDOUT)
    # Preserve the exact byte stream in the attempt log. Only mirror complete
    # lines, so that two lanes never interleave a nodeid and its result.
    def show(raw):
        line = raw.decode('utf-8', errors='replace')
        if output == "cases":
            # A failure traceback can itself contain things like "test_x FAILED".
            match = _STATUS.fullmatch(_COLOR.sub('', line))
            if not match:
                return
            # For external files pytest prints the path relative to cwd,
            # whereas the selection is relative to pytest's rootdir.
            node = match[1]
            if node not in selected and not (node.startswith("../") and
                                             any(node.endswith("/" + case) for case in selected)):
                return
        print(f"{prefix} {line}", flush=True)

    pending = bytearray()
    try:
        while chunk := await proc.stdout.read(65536):
            stream.write(chunk)
            stream.flush()
            # Captured payloads can exceed asyncio's readline limit.
            for part in chunk.splitlines(keepends=True):
                pending.extend(part)
                if part.endswith(b"\n"):
                    show(pending[:-1])
                    pending.clear()
        if pending:
            show(pending)
        return await proc.wait()
    finally:
        if proc.returncode is None:
            await drain_and_stop(proc)


async def lane(index, root, pair, accounts, cases, pytest_args, retries, metadata, html, output="cases"):
    label = f"lane{index}"
    folder = pair.directory
    bridge_path = folder / "bridge.yaml"
    bridge_path.write_text(yaml.safe_dump(pair.config), encoding="utf-8")
    env = dict(os.environ, IM_BRIDGE_CONFIG=str(bridge_path), IM_CPP_ACCOUNTS=str(accounts.path),
               IM_TEST_CONFIG=str(resolve_env_config_path()), TEST_USER_PREFIX=accounts.users[0][8:-5],
               WS_BASE_URL=pair.config["websocket"]["base_url"], PYTHONHASHSEED="0")
    env.pop("IM_CPP_LIVE_OUTPUT", None)
    args = [sys.executable, "-m", "pytest", "-p", "scripts.pytest_lane", "-p", "no:cacheprovider",
            f"--alluredir={root / 'allure-results'}", *pytest_args]
    code = 2
    merged = {}
    selection = cases
    try:
        await accounts.provision(pair.config)
        for attempt in range(1, 2 + retries):
            prefix = folder / f"attempt{attempt}"
            selected = prefix.with_suffix(".nodeids")
            result = prefix.with_suffix(".json")
            log = prefix.with_suffix(".log")
            manifest(selected, selection)
            env.update(IM_FLUTTER_LANE_NODEIDS=str(selected), IM_FLUTTER_LANE_RESULT=str(result))
            print(f"[{label}] attempt {attempt}, {len(selection)} case(s), log {log}", flush=True)
            extra = [f"--html={prefix.with_suffix('.html')}", "--self-contained-html"] if html else []
            with log.open("wb") as stream:
                status = await run_pytest([*args, *extra], env, stream, f"[{label} attempt{attempt}]",
                                          output, selection)
            metadata["attempts"] = attempt
            outcomes = attempt_result(result, selection, status)
            merged.update(outcomes)
            code = status
            if pair.errors:
                code = 1
                print(f"[{label}] adapter errors: {', '.join(sorted(pair.errors))}", file=sys.stderr)
                break
            if len(outcomes) != len(selection):
                # pytest -x / --maxfail. Preserve evidence and flag the unexecuted IDs.
                code = 1
                break
            selection = [nodeid for nodeid in selection if outcomes[nodeid] in FAILED]
            if not selection:
                break
            if attempt <= retries:
                # A partial retry cannot turn previous failures green.
                code = 2
        return code
    except asyncio.CancelledError:
        code = 130
        raise
    finally:
        save(root / f"{label}.result.json",
             dict(schema_version=1, exitstatus=code, results=merged))
        metadata["bridgeErrors"] = sorted(pair.errors)
        metadata["exit"] = code
        (root / f"{label}.exit").write_text(str(code) + "\n")


async def all_lanes(root, pairs, accounts, selections, args, retries, records, html, output):
    results = await asyncio.gather(*(
        lane(i, root, pair, accounts[i], selections[i], args, retries, records[i], html, output)
        for i, pair in enumerate(pairs)
    ), return_exceptions=True)
    for i, value in enumerate(results):
        if isinstance(value, BaseException):
            print(f"[lane{i}] {value}", file=sys.stderr)
    return int(any(results))


async def report(root, opts, count):
    summary = await run_process([sys.executable, str(HELPERS / "summarize_lanes.py"), str(root), str(count)])
    results = root / "allure-results"
    if not any(results.glob("*-result.json")):
        print("No Allure results were written", file=sys.stderr)
        return 1
    if opts.retries:
        if await run_process([sys.executable, str(HELPERS / "mark_flaky.py"), str(results)]):
            return 1
    if opts.no_report:
        return summary
    if not shutil.which("allure"):
        print(f"Allure CLI missing, raw results kept in {results}", file=sys.stderr)
        return summary
    html = root / "allure-report"
    if await run_process(["allure", "generate", str(results), "-o", str(html)]):
        return 1
    if not opts.no_open:
        if await run_process(["allure", "open", "-h", "127.0.0.1", str(html)]):
            return 1
    return summary


async def execute(opts, pytest_args, selections):
    binary = opts.host.expanduser().resolve()
    if not binary.is_file() or not os.access(binary, os.X_OK):
        raise ValueError(f"missing executable {binary}. Build with make cpp-build or set --host")
    try:
        app = load_env_config().get("app")
        template = load_bridge_config()
    except yaml.YAMLError:
        raise ValueError("invalid configuration YAML") from None
    bridge_config(template, 1)  # validate before starting a process
    options = sdk_options(app)
    password = None if opts.check else get_sdk_login_password()
    start = time.monotonic()
    run_id = datetime.now().strftime("%Y%m%d-%H%M%S-") + secrets.token_hex(5)
    root = ROOT / "out/cpp" / run_id
    root.mkdir(mode=0o700, parents=True)
    print(f"Run dir: {root}", flush=True)
    pairs = [Pair(binary, root / f"lane{i}", options, template) for i in range(len(selections))]
    records = [dict(lane=i, devices=[], selected=len(cases), attempts=0, bridgeErrors=[])
               for i, cases in enumerate(selections)]
    meta = dict(check=opts.check, lanes=records, offline=False, exit=2)
    if not opts.check:
        (root / "allure-results").mkdir()
        for i, cases in enumerate(selections):
            manifest(root / f"lane{i}.nodeids", cases)
    task = asyncio.current_task()
    loop = asyncio.get_running_loop()
    loop.add_signal_handler(signal.SIGTERM, task.cancel)
    status = 2
    sampler = None
    try:
        async with AsyncExitStack() as lifecycle:
            accounts = [] if opts.check else [
                await lifecycle.enter_async_context(Accounts(root / f"lane{i}.accounts.json", password))
                for i in range(len(pairs))]
            startup = await asyncio.gather(*(lifecycle.enter_async_context(p) for p in pairs),
                                           return_exceptions=True)
            versions = set()
            for i, pair in enumerate(pairs):
                records[i]["devices"] = pair.ready
                versions.update((d["sdkVersion"], d["testSupport"]) for d in pair.ready)
            for item in startup:
                if isinstance(item, BaseException):
                    raise item
            if len(versions) != 1:
                raise RuntimeError("different SDK builds across lanes")
            version, support = versions.pop()
            meta["testSupport"] = support
            meta["offline"] = version.endswith("-offline-wrapper")
            if meta["offline"] and urlsplit(app["server"]["base_url"]).hostname != "127.0.0.1":
                raise ValueError("offline test fixture requires loopback REST")
            meta["startupSeconds"] = round(time.monotonic() - start, 3)
            print(f"SDK {version}, testSupport={support}, {len(pairs)} lane(s), "
                  f"{len(pairs)*2} processes ready", flush=True)
            save(root / "run.json", meta)
            if opts.sample_memory:
                sampler = await lifecycle.enter_async_context(
                    MemorySampler(root, [child for pair in pairs for child in pair.processes]))
            if opts.check:
                status = 0
            else:
                (root / "allure-results/environment.properties").write_text(
                    f"DesktopSDK={version}\nTestSupport={support}\nLanes={len(pairs)}\nOfflineFixture={meta['offline']}\n")
                status = await supervise(all_lanes(root, pairs, accounts, selections, pytest_args,
                                                   opts.retries, records, opts.attempt_html, opts.pytest_output), pairs)
    except asyncio.CancelledError:
        status = 130
    except (RuntimeError, ValueError, OSError) as err:
        print(f"Desktop run failed: {err}", file=sys.stderr)
        status = 2
    finally:
        loop.remove_signal_handler(signal.SIGTERM)
        if sampler is not None:
            meta["memory"] = sampler.summary
        meta.update(exit=status, elapsedSeconds=round(time.monotonic() - start, 3))
        save(root / "run.json", meta)
    if not opts.check and status != 130:
        summary = await report(root, opts, len(pairs))
        status = status or summary
        meta["exit"] = status
        save(root / "run.json", meta)
    return status
