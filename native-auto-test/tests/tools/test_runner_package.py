"""The packaged runtime must work without sibling projects or agent files."""
from pathlib import Path
import os
import subprocess
import sys
import tarfile

ROOT = Path(__file__).resolve().parents[2]


def test_standalone_package(tmp_path):
    output = tmp_path / "runtime.tar.gz"
    subprocess.run([sys.executable, ROOT / "scripts/package_runner.py", output],
                   cwd=tmp_path, check=True)
    with tarfile.open(output) as archive:
        for member in archive:
            name = Path(member.name)
            assert member.isfile() and name.parts[0] == "native-auto-test"
            assert not {"..", "skills", "docs", ".local", "out", "__pycache__"} & set(name.parts)
            assert not member.name.startswith("native-auto-test/tests/tools/")
            if name.suffix == ".yaml":
                assert name.as_posix() == "native-auto-test/config/bridge.yaml"
        archive.extractall(tmp_path, filter="data")
    runtime = tmp_path / "native-auto-test"
    media = runtime / "assets/media"
    assert {p.name for p in media.iterdir()} == {
        "video.mov", "voice.mp3", "normalGif.gif", "imgHeic.HEIC", "bigPic.jpg",
    }
    for asset in media.iterdir():
        original = ROOT.parent / "im_flutter_test/assets/media" / asset.name
        assert asset.read_bytes() == original.read_bytes()
    assert (runtime / "scripts/summarize_lanes.py").is_file()
    assert (runtime / "scripts/mark_flaky.py").is_file()
    env = dict(PATH=os.environ["PATH"], PYTHON=sys.executable, HOME=str(tmp_path), PYTHONDONTWRITEBYTECODE="1")
    cmd = ["bash", "scripts/run.sh", "--collect-only"]

    def collect(path):
        return subprocess.check_output(cmd, cwd=path, env=env, text=True, timeout=60).splitlines()

    selected = collect(runtime)
    assert selected and selected == collect(ROOT)
