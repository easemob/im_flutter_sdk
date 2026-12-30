"""Linux C++ local execution entry point, with the existing pytest selectors."""
from __future__ import annotations

import argparse
import asyncio
import os
import platform
from pathlib import Path
import shlex
import subprocess
import sys

from .plan import shards

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_HOST = ROOT / ".local/cpp-build/im_cpp_test"


def arguments(argv):
    parser = argparse.ArgumentParser(
        allow_abbrev=False, description="Linux x86_64 C++ IM tests. Remaining options go to pytest.")
    parser.add_argument("--config", type=Path, help="private app YAML or IM_TEST_CONFIG")
    parser.add_argument("--bridge-config", type=Path, help="local bridge timeout settings")
    parser.add_argument("--host", type=Path, default=Path(os.environ.get("IM_CPP_HOST") or DEFAULT_HOST),
                        help="path to the compiled im_cpp_test binary")
    parser.add_argument("--lanes", type=int, default=1, help="parallel groups of two SDK processes")
    parser.add_argument("--sample-memory", action="store_true",
                        help="sample Linux SDK process PSS and RSS every four seconds")
    parser.add_argument("--retries", type=int, default=0, help="retry only failed nodeids")
    parser.add_argument("--pytest-output", choices=("cases", "full", "log"), default="cases",
                        help="show native pytest result lines (default), all output, or log only")
    parser.add_argument("--collect-only", "--co", action="store_true", help="list exact cases, no SDK needed")
    parser.add_argument("--no-open", action="store_true", help="do not open the Allure server")
    parser.add_argument("--attempt-html", action="store_true", help="save pytest HTML per attempt")
    parser.add_argument("--no-report", action="store_true", help="keep raw Allure results only")
    parser.add_argument("--check", action="store_true", help="initialize and close local SDK pairs only")
    opts, passthrough = parser.parse_known_args(argv)
    if opts.lanes < 1 or opts.retries < 0:
        parser.error("--lanes must be positive and --retries must be nonnegative")
    for arg in passthrough:
        if arg.split("=")[0] in {"--keep-emulator", "--build", "--refresh-apk", "--repo", "--lane",
                                 "--skip-setup", "--alluredir", "--clean-alluredir", "-n", "--numprocesses"}:
            parser.error(f"incompatible runner option {arg.split('=')[0]}")
    if opts.check and (passthrough or opts.collect_only or opts.retries):
        parser.error("--check cannot be combined with pytest selection or retries")
    return opts, passthrough


def main(argv=None):
    if argv is None:
        argv = sys.argv[1:] + shlex.split(os.environ.pop('IM_CPP_MAKE_ARGS', ''))
    opts, pytest_args = arguments(argv)
    os.umask(0o077)
    for name, value in (("IM_TEST_CONFIG", opts.config), ("IM_BRIDGE_CONFIG", opts.bridge_config)):
        if value:
            os.environ[name] = str(value.expanduser().resolve())
    for key in ("IM_FLUTTER_LANE_NODEIDS", "IM_FLUTTER_LANE_RESULT", "WS_BASE_URL", "WS_DEBUG",
                "WS_RELAX", "IM_CPP_ACCOUNTS", "PYTEST_ADDOPTS"):
        os.environ.pop(key, None)
    os.environ["PYTHONHASHSEED"] = "0"
    if not opts.check:
        # pytest 9.2 shortens long string parameters by default. Keep the original
        # IDs identical in the selection manifest, pytest retries and Allure.
        pytest_args = ["-o", "parametrize_long_str_id_strategy=legacy", *pytest_args]
        result = subprocess.run([sys.executable, "-m", "scripts.collect_cases", *pytest_args],
                                capture_output=True, text=True, cwd=ROOT)
        if result.returncode:
            sys.stderr.write("pytest collection failed\n" + result.stderr)
            return result.returncode
        nodeids = result.stdout.splitlines()
        selections = shards(nodeids, opts.lanes)
        if opts.collect_only:
            print(*nodeids, sep="\n")
            return 0
    else:
        selections = [[] for _ in range(opts.lanes)]
    if not sys.platform.startswith("linux") or platform.machine().lower() not in ("x86_64", "amd64"):
        raise ValueError("run inside Linux x86_64; only --collect-only runs outside Linux")
    from .runner import execute
    return asyncio.run(execute(opts, pytest_args, selections))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, RuntimeError) as exc:
        print(f"Linux C++: {exc}", file=sys.stderr)
        sys.exit(2)
    except KeyboardInterrupt:
        sys.exit(130)
