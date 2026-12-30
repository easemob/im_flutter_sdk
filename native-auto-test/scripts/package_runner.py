"""Build a portable Linux pytest bundle. Supply the SDK host and private YAML separately."""
import argparse
from pathlib import Path
import tarfile
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
MEDIA = ("bigPic.jpg", "imgHeic.HEIC", "normalGif.gif", "video.mov", "voice.mp3")
SCRIPTS = (
    "run.sh", "collect_cases.py", "pytest_lane.py", "summarize_lanes.py", "mark_flaky.py",
    "ws_call.py", "ws_wait.py", "contact_flow.py", "create_users.py", "delete_user.py",
)


def files():
    for name in ("requirements.txt", "pytest.ini", "config/bridge.yaml", "config/env.yaml.template"):
        yield ROOT / name, Path(name)
    for name in SCRIPTS:
        yield ROOT / "scripts" / name, Path("scripts") / name
    for folder in ("src", "tests"):
        for path in sorted((ROOT / folder).rglob("*.py")):
            rel = path.relative_to(ROOT)
            if rel.parts[:2] != ("tests", "tools") and not any(p.startswith(".") for p in rel.parts):
                yield path, rel
    for name in MEDIA:
        rel = Path("assets/media") / name
        yield ROOT.parent / "im_flutter_test" / rel, rel


def package(output):
    output.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=output.parent) as tmp:
        part = Path(tmp) / "bundle.tar.gz"
        with tarfile.open(part, "w:gz", dereference=True) as archive:
            for source, relative in files():
                if source.resolve() != source or not source.is_file():
                    raise ValueError(f"Expected regular source file: {source}")
                archive.add(source, arcname=str(Path("native-auto-test") / relative), recursive=False)
        part.replace(output)
    print(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    package(parser.parse_args().output)
