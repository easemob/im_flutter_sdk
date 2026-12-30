#!/usr/bin/env python3
from __future__ import annotations
import argparse
import sys
from pathlib import Path


def main() -> int:
    ap = argparse.ArgumentParser(description='Delete a test user via REST')
    ap.add_argument('--username', required=True)
    args = ap.parse_args()

    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

    from src.rest_api.user_api import delete_user  # type: ignore

    try:
        delete_user(args.username)
    except Exception as e:
        print(f"Error: {e}", file=sys.stderr)
        return 1
    print('ok')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
