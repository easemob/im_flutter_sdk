"""Offline checks for repository instructions, skills and case records."""
from pathlib import Path
import re

import pytest
import yaml

from scripts.gen_cases_table import build_rows, parse_record_docs

ROOT = Path(__file__).resolve().parents[2]
REPO = ROOT.parent
SKILL_DIR = REPO / ".agents/skills"
SKILLS = sorted(p for p in SKILL_DIR.iterdir() if p.is_dir() and not p.name.startswith((".", "_")))


@pytest.mark.parametrize("skill", SKILLS, ids=lambda p: p.name)
def test_skill_layout(skill):
    header = (skill / "SKILL.md").read_text().split("---", 2)
    assert header[0] == "" and len(header) == 3
    meta = yaml.safe_load(header[1])
    assert meta["name"] == skill.name and meta["description"].strip()
    assert not (skill / "openai.yaml").exists()
    ui = yaml.safe_load((skill / "agents/openai.yaml").read_text())["interface"]
    assert ui["display_name"] and ui["short_description"]
    assert f"${skill.name}" in ui["default_prompt"]


def test_case_records_feed_export():
    modules = {path.parent.name for path in (ROOT / "tests").glob("*/test_*.py")} - {"tools"}
    for module in modules:
        for kind in ("RECORD", "DEFERRED"):
            assert (REPO / f"docs/cases/{module}/CASES_{kind}.zh.md").is_file()
    records = parse_record_docs()
    assert records and "test_ws_sniff" not in records
    rows, counts = build_rows()
    assert set(counts) == modules
    assert any(row["func"] in records and row["category"] for row in rows)


def test_instruction_links():
    assert SKILLS
    assert not list((REPO / "docs").rglob("AGENTS*.md"))
    docs = [
        REPO / "AGENTS.md", REPO / "README.md", ROOT / "AGENTS.md", ROOT / "README.md",
        REPO / "im_cpp_test/qa/README.md", *(REPO / "docs").rglob("*.md"),
        *SKILL_DIR.rglob("*.md"),
    ]
    for doc in docs:
        for link in re.findall(r"\]\(([^)\s]+)\)", doc.read_text()):
            path = link.partition("#")[0]
            if path and "://" not in path:
                assert (doc.parent / path).exists(), (doc, link)
