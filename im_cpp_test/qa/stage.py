"""Prepare a private test build from an unmodified emclient-linux #2491 checkout."""
from __future__ import annotations

import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
PATCH = HERE / "desktop.patch"
# Digest of the input files touched by the patch at 52b803d60ab21a5f1d22569dd378b0ad676b50d1.
BASE_HASH = "629d50b2de08d2c9712e1f51601f94bd5275067b171eff511b2e52ff105633fc"


def verify(source: Path):
    digest = hashlib.sha256()
    for line in PATCH.read_text(encoding="utf-8").splitlines():
        if not line.startswith("--- a/desktop/"):
            continue
        name = line.removeprefix("--- a/desktop/")
        path = source / "desktop" / name
        if not path.is_file() or not path.resolve().is_relative_to(source / "desktop"):
            raise ValueError(f"unexpected Desktop SDK revision, missing {name}")
        digest.update(name.encode() + b"\0" + hashlib.sha256(path.read_bytes()).digest())
    if digest.hexdigest() != BASE_HASH:
        raise ValueError("unexpected Desktop SDK revision, review the test extension before upgrading")


def stage(source: Path, output: Path):
    source, output = source.resolve(), output.resolve()
    if source == output or source in output.parents or output in source.parents:
        raise ValueError("source and output must be separate trees")
    if output.exists():
        raise ValueError("output already exists, choose a fresh staging path")
    verify(source)
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as work:
        tree = Path(work) / "sdk"
        tree.mkdir()
        # Only Desktop code is copied or patched. Core and its third-party
        # sources remain build inputs, never destinations of a write.
        for name in ("3rd_party", "include", "internal", "protocol", "src"):
            if not (source / name).is_dir():
                raise ValueError(f"missing Core directory: {name}")
            (tree / name).symlink_to(source / name, target_is_directory=True)
        shutil.copytree(source / "desktop", tree / "desktop")
        env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        env["GIT_CEILING_DIRECTORIES"] = work
        # Run from the staging area even if this script is invoked inside a repo.
        subprocess.run(["git", "apply", "--whitespace=error-all", str(PATCH)], cwd=tree, env=env, check=True)
        sdk = tree / "desktop/sdk"
        shutil.copy2(HERE / "test_support.h", sdk / "include/emclient")
        for name in ("test_support.cpp", "core_operations.inc"):
            shutil.copy2(HERE / name, sdk / "src")
        shutil.copy2(HERE / "mobile_conversion.cpp", tree / "desktop/tests")
        tree.rename(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        stage(args.source, args.output)
    except (OSError, ValueError, subprocess.CalledProcessError) as ex:
        parser.error(str(ex))
