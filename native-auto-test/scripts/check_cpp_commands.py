"""List statically visible command/event names. This is not an execution result."""
from __future__ import annotations

import argparse
import ast
from collections import defaultdict
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]


def command_usage(path: Path, enums: dict) -> dict:
    """Find Cmd references (including parametrization) and literal manager calls."""
    used = defaultdict(set)
    for node in ast.walk(ast.parse(path.read_text(encoding="utf-8"))):
        name = None
        if isinstance(node, ast.Attribute) and isinstance(node.value, ast.Name) and node.value.id == "Cmd":
            name = enums.get(node.attr)
        if isinstance(node, ast.Call):
            kw = {item.arg: item.value for item in node.keywords}
            manager = node.args[0] if node.args else kw.get("manager")
            cmd = node.args[1] if len(node.args) > 1 else kw.get("cmd")
            if (isinstance(manager, ast.Constant) and isinstance(manager.value, str)
                    and (manager.value == "Client" or manager.value.endswith("Manager"))
                    and isinstance(cmd, ast.Constant) and isinstance(cmd.value, str)):
                name = cmd.value
        if name and not name.startswith("on"):
            used[name].add(node.lineno)
    return used


def host_commands(source: str) -> set[str]:
    routes = set(re.findall(r'\bcmd\s*==\s*"(\w+)"', source))
    settings = re.findall(r'\{\s*"(\w+)",\s*"\w+",\s*&OptionsSnapshot::', source)
    return routes.union(settings)


def inventory():
    enum_tree = ast.parse((ROOT / "src/sdk_api/cmd_keys.py").read_text(encoding="utf-8"))
    enums = {n.targets[0].id: n.value.value for n in ast.walk(enum_tree)
             if isinstance(n, ast.Assign) and isinstance(n.targets[0], ast.Name)
             and isinstance(n.value, ast.Constant) and isinstance(n.value.value, str)}
    uses = defaultdict(list)
    for base in ("tests", "src/test_flow", "src/tools"):
        for path in sorted((ROOT / base).rglob("*.py")):
            rel = path.relative_to(ROOT)
            if rel.parts[:2] == ("tests", "tools"):
                continue
            for name, lines in command_usage(path, enums).items():
                uses[name].extend(f"{rel}:{line}" for line in sorted(lines))

    host = ROOT.parent / "im_cpp_test"
    files = [*host.glob("*.cpp"), *host.glob("*.h")]
    if not files:
        raise FileNotFoundError(f"missing Desktop host source at {host}")
    stock = "\n".join(path.read_text(encoding="utf-8") for path in files if path.name != "extension.cpp")
    extension = (host / "extension.cpp").read_text(encoding="utf-8")
    source = stock + "\n" + extension
    commands = host_commands(source)
    dart = ROOT.parent / "im_flutter_test/lib/bridge/event_bridge_handler.dart"
    events = set(re.findall(r"""sendEvent\(\s*['"](on[A-Z]\w+)['"]""", dart.read_text(encoding="utf-8")))
    emitted = set(re.findall(r'"(on[A-Z]\w+)"', source))
    return {
        "referenced_commands": len(uses),
        "commands_with_routes": sorted(commands.intersection(uses)),
        "extension_commands": sorted((commands - host_commands(stock)).intersection(uses)),
        "extension_events": sorted((emitted - set(re.findall(r'"(on[A-Z]\w+)"', stock))) & events),
        "missing_commands": {k: uses[k] for k in sorted(uses.keys() - commands)},
        "flutter_events": len(events),
        "events_with_names": sorted(events & emitted),
        "missing_events": sorted(events - emitted),
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--json", action="store_true", help="include reference locations for gaps")
    data = inventory()
    if parser.parse_args().json:
        print(json.dumps(data, indent=2, ensure_ascii=False))
    else:
        print("Static only. Command matches do not verify arguments, response fields or callbacks.")
        print(f"Command names: {len(data['commands_with_routes'])}/{data['referenced_commands']}")
        print(f"  requires test SDK: {len(data['extension_commands'])} commands, {len(data['extension_events'])} events")
        for key, locations in data["missing_commands"].items():
            print(f"  {key}  {locations[0]}")
        print(f"Event names: {len(data['events_with_names'])}/{data['flutter_events']}")
        print("  " + ", ".join(data["missing_events"]))
