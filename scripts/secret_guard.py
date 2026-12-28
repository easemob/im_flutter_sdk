#!/usr/bin/env python3
"""Block local SDK config and credentials in the index and outgoing history."""

import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile


PROTECTED = {
    b"im_flutter_sdk/example/scripts/config.json",
    b"im_flutter_sdk/example/config.local.json",
    b"im_flutter_sdk/example/lib/env.dart",
    b"workbench/config.local.json",
    b"workbench/lib/env.dart",
    b"example/config.local.json",
    b"example/src/env.ts",
}
TEMP_ENV = re.compile(
    rb"(?:(?:im_flutter_sdk/example|workbench)/lib/\.env-[^/]+/env\.dart|"
    rb"example/src/\.env\.ts\.[^/]+\.tmp)"
)
# Match literal assignments in config, generated code, logs and documentation.
LITERAL = re.compile(
    rb"""(?ix)(?<![\w-])(?:e2e_)?(client[_-]?(?:id|secret)|mm|"""
    rb"""(?:app|access|user)?[_-]?token)["']?[ \t]*[:=]\s*"""
    rb"""(?:(["'\x60])([^\r\n]*?)\2|([\w+/=-]{6,})(?=\s|[,;\]}]|$))"""
)
PLACEHOLDER = re.compile(
    rb"(?i)^(?:TODO(?:[_ -]|$)|YOUR[_ -]|<|\$|fixture[-_:]|"
    rb"(?:local|client|app|user|test|mock|fake)[-_](?:client|id|secret|token)$|"
    rb"(?:(?:rn|flutter)-ci-invalid-token|local-test-token|host-only|test-only|token:fixture|forbidden)$)"
)
MATERIAL = re.compile(
    rb"-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----(?=\s|\\n|$)|"
    rb"\bBearer\s+[A-Za-z0-9_./+=-]{32,}|\beyJ[\w-]+\.[\w-]+\.[\w-]+",
    re.I,
)


def git(*args, data=b""):
    return subprocess.check_output(
        ["git", "--no-replace-objects", *args], input=data, stderr=subprocess.PIPE
    )


def scan_text(data, location):
    if b"\0" in data[:8192]:
        return
    for match in LITERAL.finditer(data):
        key, quote, literal, bare = match.groups()
        value = literal or bare
        if not value or PLACEHOLDER.match(value):
            continue
        # Short token strings also occur in negative test cases and type names.
        threshold = {b"token": 22, b"mm": 6}.get(key.lower(), 8)
        if len(value) < threshold or (not value.isascii() and b' ' in value):
            continue
        if not quote and len(value) < 24 and not re.search(rb"\d", value):
            continue
        line = data.count(b"\n", 0, match.start()) + 1
        sys.exit(f"SDK-credential: {location}:{line}")
    match = MATERIAL.search(data)
    if match:
        line = data.count(b"\n", 0, match.start()) + 1
        sys.exit(f"SDK-key: {location}:{line}")


def scan_files(files, revision, read):
    for mode, oid, path in files:
        location = f"{revision} {os.fsdecode(path)!r}"
        if path.lower() in PROTECTED or TEMP_ENV.fullmatch(path.lower()):
            sys.exit(f"SDK-local-file: {location}")
        if mode != b"160000":
            read(oid, location)


def changes(*args):
    diff = git(*args, "--raw", "--no-abbrev", "--no-renames", "--diff-filter=AMT", "-z")
    parts = iter(diff.split(b"\0")[:-1])
    for metadata, path in zip(parts, parts):
        _, mode, _, oid, _ = metadata.split()
        yield mode, oid, path


def tree(commit):
    for entry in git("ls-tree", "-r", "-z", commit).split(b"\0")[:-1]:
        metadata, path = entry.split(b"\t", 1)
        mode, _, oid = metadata.split()
        yield mode, oid, path


def remote_tips(url):
    # A new ref has no old SHA. Only exclude objects advertised by this remote.
    advertised = git("ls-remote", "--heads", "--tags", "--", url)
    tips = {line.split()[0] for line in advertised.splitlines()}
    if not tips:
        return []
    known = git("cat-file", "--batch-check", data=b"\n".join(tips) + b"\n")
    return [line.split()[0] for line in known.splitlines() if b" commit " in line]


def scan_push(url, read):
    tips = set()
    bases = set()
    new_ref = False
    for line in sys.stdin.buffer:
        _, oid, _, old = line.split()
        if not oid.strip(b"0"):
            continue
        while git("cat-file", "-t", oid).strip() == b"tag":
            tag = git("cat-file", "tag", oid)
            scan_text(tag, f"tag {oid[:12].decode()}")
            oid = tag.splitlines()[0].split()[1]
        tips.add(git("rev-parse", "--verify", oid + b"^{commit}").strip())
        if old.strip(b"0"):
            bases.add(git("rev-parse", "--verify", old + b"^{commit}").strip())
        else:
            new_ref = True
    if not tips:
        return
    if git("rev-parse", "--is-shallow-repository").strip() == b"true":
        sys.exit("SDK-guard: fetch full history before pushing.")
    if new_ref:
        bases.update(remote_tips(url))
    for tip in tips:
        scan_files(tree(tip), tip[:12].decode(), read)
    revisions = [*tips, *(b"^" + base for base in bases)]
    commits = git("rev-list", "--stdin", data=b"\n".join(revisions) + b"\n")
    for commit in commits.splitlines():
        short = commit[:12].decode()
        message = git("cat-file", "commit", commit).partition(b"\n\n")[2]
        scan_text(message, short)
        files = changes("diff-tree", "--root", "-m", "-r", "--no-commit-id", commit)
        scan_files(files, short, read)


def check(hook):
    seen = set()
    with subprocess.Popen(
        ["git", "--no-replace-objects", "cat-file", "--batch"],
        stdin=subprocess.PIPE, stdout=subprocess.PIPE,
    ) as blobs:
        def read(oid, location):
            if oid in seen:
                return
            seen.add(oid)
            blobs.stdin.write(oid + b"\n")
            blobs.stdin.flush()
            _, kind, size = blobs.stdout.readline().split()
            data = blobs.stdout.read(int(size))
            if kind != b"blob" or blobs.stdout.read(1) != b"\n":
                sys.exit("SDK-guard: cannot read Git object.")
            scan_text(data, location)

        if hook == "pre-push":
            scan_push(sys.argv[3], read)
        elif hook in ("pre-commit", "pre-merge-commit"):
            scan_files(changes("diff", "--cached"), "index", read)
        else:
            sys.exit("Usage: python3 scripts/secret_guard.py install")


def install():
    hooks = Path(os.fsdecode(git("rev-parse", "--git-common-dir").strip())) / "hooks"
    effective = Path(os.fsdecode(git("rev-parse", "--git-path", "hooks").strip()))
    if effective.resolve() != hooks.resolve():
        sys.exit("SDK-guard: custom core.hooksPath detected. Keep existing hooks and review setup.")
    hooks.mkdir(exist_ok=True)
    names = ["pre-commit", "pre-merge-commit", "pre-push"]
    wrapper = b'''#!/bin/sh
# Easemob SDK guard
exec python3 "$(dirname "$0")/secret_guard.py" "$(basename "$0")" "$@"
'''
    for name in names:
        path = hooks / name
        if path.is_symlink() or (path.exists() and path.read_bytes() != wrapper):
            sys.exit(f"SDK-guard: existing {name} hook. Keep it and review setup.")
    with tempfile.TemporaryDirectory(dir=hooks) as temp:
        script = Path(temp) / "secret_guard.py"
        script.write_bytes(Path(__file__).read_bytes())
        script.replace(hooks / script.name)
        for name in names:
            path = Path(temp) / name
            path.write_bytes(wrapper)
            path.chmod(0o755)
            path.replace(hooks / name)


if __name__ == "__main__":
    try:
        if sys.argv[1] == "install":
            install()
        else:
            check(sys.argv[1])
    except (IndexError, ValueError, OSError, subprocess.CalledProcessError):
        sys.exit("SDK-guard: check failed. Verify dependencies, fetch remote refs and retry.")
