#!/usr/bin/env bash
# Linux C++ test runner. Resolve from this script, independent of the caller.
set -euo pipefail
umask 077
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
python="${PYTHON:-$root/.venv/bin/python}"
if [[ ! -x "$python" && -z "${PYTHON:-}" ]]; then python=python3; fi
export PYTHONPATH="$root${PYTHONPATH:+:$PYTHONPATH}"
exec "$python" -m src.cpp_runner "$@"
