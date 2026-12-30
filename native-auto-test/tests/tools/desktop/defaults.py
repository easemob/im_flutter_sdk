"""Fill the Desktop private test seam. No unimplemented operation may succeed."""
from pathlib import Path
import re
import sys

source = Path(sys.argv[1])
api = (source / "backend.h").read_text()
thread = (source / "thread_backend.h").read_text()
unavailable = '{ return {ErrorCode::internal_failure, 0, "offline: not provided"}; }'
parts = []
for name, args in re.findall(r"^\s*Error (\w+)(\([^;]*\));", thread, re.M):
    parts.append(f"Error ThreadBackend::{name}{args} {unavailable}")
parts.append("struct Unsupported : Backend {")
for name, args in re.findall(r"virtual Error (\w+)(\([^;]*\)) = 0;", api):
    parts.append(f"Error {name}{args} override {unavailable}")
parts.append("ThreadBackend threads() override { throw std::logic_error(\"no offline threads\"); }")
parts.append("};")
Path("defaults.inc").write_text("\n".join(parts) + "\n", encoding="utf-8")
