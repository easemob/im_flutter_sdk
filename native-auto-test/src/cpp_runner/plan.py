"""Validate a launch before reserving accounts, ports or processes."""
from __future__ import annotations

import json
from pathlib import Path
import re
import secrets
from urllib.parse import urlsplit

ROLES = ("deviceA", "deviceB")
FAILED = {"failed", "error"}
OUTCOMES = FAILED | {"passed", "skipped", "xfailed", "xpassed"}


def shards(nodeids: list[str], count: int) -> list[list[str]]:
    if count < 1 or not nodeids or len(set(nodeids)) != len(nodeids) or not all(nodeids):
        raise ValueError("empty or duplicate selection, or invalid lane count")
    return [nodeids[i::count] for i in range(min(count, len(nodeids)))]


def attempt_result(path: Path, selection: list[str], exit_code: int) -> dict[str, str]:
    """Retain observed failures on early stop. Incomplete success is invalid."""
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict) or data.get("schema_version") != 1:
        raise ValueError("invalid pytest result")
    results = data.get("results")
    if (not isinstance(results, dict) or not results or not set(results).issubset(selection)
            or (exit_code == 0 and len(results) != len(selection))
            or not all(isinstance(v, str) and v in OUTCOMES for v in results.values())
            or type(data.get("exitstatus")) is not int or data["exitstatus"] != exit_code
            or exit_code != int(any(v in FAILED for v in results.values()))):
        raise ValueError("incomplete pytest attempt or exit status mismatch")
    return results


def _flag(value, name):
    if type(value) in (int, str, bool):
        if str(value).lower() in ("1", "true"):
            return True
        if str(value).lower() in ("0", "false"):
            return False
    raise ValueError(f"{name} must be true/false or 1/0")


def _origin(value):
    if not isinstance(value, str) or re.search(r"[\s\\?#@]", value):
        raise ValueError("expected a REST origin")
    parsed = urlsplit(value)
    if (parsed.scheme not in ("http", "https") or not parsed.hostname
            or parsed.port == 0 or parsed.path not in ("", "/")):
        raise ValueError("REST origin must contain only scheme, host and optional port")
    return value.rstrip("/")


def sdk_options(app: dict) -> dict:
    """Allow-list the SDK payload; never send server credentials or the raw YAML."""
    if not isinstance(app, dict) or not isinstance(app.get("sdk"), dict):
        raise ValueError("missing app.sdk")
    key = app.get("appkey")
    if not isinstance(key, str) or not re.fullmatch(r"[^#\s<>/]+#[^#\s<>/]+", key):
        raise ValueError("app.appkey must be org#app")
    sdk = app["sdk"]
    route = sdk.get("msync")
    if not isinstance(route, dict) or route.get("protocol") not in ("tcp", "websocket"):
        raise ValueError("app.sdk.msync.protocol must be tcp or websocket")
    # The shared YAML also serves non-native clients. Flutter does not set
    # compression from these fields. Core negotiates its own LZ4 capability.
    compression = (_flag(route.get("enable_lz4", False), "app.sdk.msync.enable_lz4"),
                   route.get("compress_algorimth", "COMPRESS_ZLIB"))
    if compression not in ((False, "COMPRESS_ZLIB"), (True, "COMPRESS_NONE")):
        raise ValueError("Desktop SDK cannot override MSYNC compression or enable_lz4")
    datasync = app.get("datasync") or {}
    if (not isinstance(datasync, dict) or datasync.get("websocket_host")
            or datasync.get("websocket_port") or datasync.get("websocket_path", "/ws") != "/ws"):
        raise ValueError("Desktop SDK cannot override DataSync")
    server = app.get("server")
    if not isinstance(server, dict):
        raise ValueError("missing app.server")
    if bool(str(server.get("client_id") or "").strip()) != bool(str(server.get("client_secret") or "").strip()):
        raise ValueError("app.server.client_id and client_secret must be set together")
    origin = _origin(server.get("base_url"))
    raw_tls = route.get("use_ssl")
    tls = False if raw_tls in (None, "") else _flag(raw_tls, "app.sdk.msync.use_ssl")
    options = {"appKey": key}
    if "enable_auto_sync_contacts" in sdk:
        options["syncContacts"] = _flag(sdk["enable_auto_sync_contacts"], "app.sdk.enable_auto_sync_contacts")
    # As in EnvConfigLoader, only MSYNC hosts disable SDK DNS discovery.
    if all(str(route.get(k) if route.get(k) is not None else "").strip() == ""
           for k in ("tcp_host", "websocket_host")):
        if any(route.get(k) not in (None, "") for k in ("tcp_port", "websocket_port")):
            raise ValueError("MSYNC port without host")
        if sdk.get("rest_host") and _origin(sdk["rest_host"]) != origin:
            raise ValueError("Desktop DNS discovery cannot apply a separate REST override")
        if tls:
            options["dnsTls"] = True
        return options
    transport = route["protocol"]
    host = route.get(transport + "_host")
    port = route.get(transport + "_port")
    if not isinstance(host, str) or not re.fullmatch(r"[a-zA-Z0-9_.:-]+", host):
        raise ValueError("invalid MSYNC host for selected protocol")
    if not re.fullmatch(r"[0-9]{1,5}", str(port)) or not 1 <= int(port) <= 65535:
        raise ValueError("invalid MSYNC port for selected protocol")
    options["endpoint"] = dict(host=host, port=int(port), tls=tls, transport=transport,
                               restUrl=_origin(sdk.get("rest_host") or origin))
    return options


def host_config(options: dict, directory: Path, role: str) -> dict:
    if role not in ROLES:
        raise ValueError("invalid SDK role")
    data = directory.resolve() / role
    data.mkdir(mode=0o700)
    return dict(options, deviceId=secrets.token_hex(16), dataDirectory=str(data), role=role)


def bridge_config(template: dict, port: int) -> dict:
    ws = template.get("websocket")
    if not isinstance(ws, dict):
        raise ValueError("missing websocket section in bridge configuration")
    topics = {role: secrets.token_hex(20) for role in ROLES}
    settings = {key: ws[key] for key in ("connect_timeout", "response_timeout") if key in ws}
    for value in settings.values():
        if type(value) not in (int, float) or not 0 < value < float("inf"):
            raise ValueError("invalid websocket timeout")
    settings.update(base_url=f"ws://127.0.0.1:{port}/iov/websocket/dual",
                    default_topic=topics["deviceA"])
    return {"websocket": settings, "topics": topics}
