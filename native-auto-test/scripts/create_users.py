#!/usr/bin/env python3
from __future__ import annotations
import argparse
import json
import sys
from pathlib import Path


def main() -> int:
    ap = argparse.ArgumentParser(description='Create test users via REST')
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument('--user', nargs='+', help='usernames to create using app.sdk.user_login_password')
    g.add_argument('--from-file', help='JSON file: an array of {"username","password"}')
    ap.add_argument('--password', help='override the configured password for --user')
    args = ap.parse_args()

    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

    from src.rest_api.user_api import create_users  # type: ignore
    from src.tools.config import get_sdk_login_password

    users: list[dict[str, str]]
    if args.from_file:
        p = Path(args.from_file)
        users = json.loads(p.read_text(encoding='utf-8'))
    else:
        try:
            password = args.password if args.password is not None else get_sdk_login_password()
        except (RuntimeError, ValueError) as exc:
            ap.error(str(exc))
        users = [{"username": u, "password": password} for u in args.user]

    try:
        result = create_users(users)
    except Exception as e:
        print(f"Error: {e}", file=sys.stderr)
        return 1
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
