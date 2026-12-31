"""IMM / easemob-os 管理接口客户端（消费 app.imm 配置，支持读取、设置与自动恢复 msync AppConfig）。"""
from __future__ import annotations

import json
import urllib.error
import urllib.parse
import urllib.request
from contextlib import contextmanager
from typing import Any, Iterator

from src.tools.config import get_appkey, load_env_config


def get_imm_config() -> dict[str, str]:
    app = (load_env_config() or {}).get("app") or {}
    imm = app.get("imm") or {}
    return {
        "url": str(imm.get("url") or "").strip().rstrip("/"),
        "username": str(imm.get("username") or "").strip(),
        "password": str(imm.get("password") or ""),
        "cluster": str(imm.get("cluster") or "").strip(),
    }


def has_imm_credentials() -> bool:
    cfg = get_imm_config()
    return bool(cfg["url"] and cfg["username"] and cfg["password"] and cfg["cluster"])


class ImmOsClient:
    """精简版 easemob-os 开关读写客户端，接口契约与 im-test-hub src/imm 对齐。"""

    def __init__(
        self,
        *,
        base_url: str | None = None,
        username: str | None = None,
        password: str | None = None,
        cluster: str | None = None,
        app_key: str | None = None,
        timeout: float = 15.0,
    ) -> None:
        cfg = get_imm_config()
        self.base_url = (base_url or cfg["url"]).rstrip("/")
        self.username = username or cfg["username"]
        self.password = password if password is not None else cfg["password"]
        self.cluster = cluster or cfg["cluster"]
        self.app_key = app_key or get_appkey()
        self.timeout = timeout
        self._token: str = ""

    def _json_request(
        self,
        method: str,
        path: str,
        *,
        params: dict[str, Any] | None = None,
        body: dict[str, Any] | None = None,
        auth: bool = True,
    ) -> dict[str, Any]:
        url = self.base_url + path
        if params:
            url += "?" + urllib.parse.urlencode(params)
        headers = {
            "Accept": "application/json",
            "Content-Type": "application/json",
        }
        if auth:
            if not self._token:
                self.login()
            headers["Authorization"] = f"Bearer {self._token}"
        data = json.dumps(body).encode("utf-8") if body is not None else None
        req = urllib.request.Request(url, data=data, headers=headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=self.timeout) as resp:
                raw = resp.read().decode("utf-8", errors="replace")
                return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as exc:
            detail = exc.read().decode("utf-8", errors="replace")
            raise RuntimeError(f"IMM {method} {path} HTTP {exc.code}: {detail}") from exc

    def login(self) -> str:
        payload = self._json_request(
            "POST",
            "/os/login",
            body={"username": self.username, "password": self.password},
            auth=False,
        )
        token = str(payload.get("token") or payload.get("access_token") or "")
        if not token:
            raise RuntimeError("IMM /os/login response missing token")
        self._token = token
        return token

    def get_switch_meta(self, identifier: str) -> dict[str, Any]:
        payload = self._json_request(
            "GET",
            "/os/switch/key",
            params={"appKey": self.app_key, "cluster": self.cluster, "key": identifier},
        )
        entities = payload.get("entities") or []
        matches = [
            row for row in entities
            if isinstance(row, dict) and row.get("identifier") == identifier and isinstance(row.get("id"), int)
        ]
        if len(matches) != 1:
            raise RuntimeError(f"IMM switch lookup failed for {identifier!r}: {payload!r}")
        return dict(matches[0])

    def read_msync_key(self, key: str) -> tuple[bool, Any]:
        payload = self._json_request(
            "GET",
            "/os/appconfig/all",
            params={"cluster": self.cluster, "appkey": self.app_key, "configSet": "msync"},
        )
        for entity in payload.get("entities") or []:
            if not isinstance(entity, dict):
                continue
            for row in entity.get("msync") or []:
                if isinstance(row, dict) and row.get("key") == key:
                    return True, row.get("value")
        return False, None

    def set_switch_value(self, identifier: str, field_id: int, value: Any) -> dict[str, Any]:
        return self._json_request(
            "PUT",
            "/os/switch",
            body={
                "appKey": self.app_key,
                "cluster": self.cluster,
                "identifier": identifier,
                "id": field_id,
                "value": value,
            },
        )

    def delete_switch_value(self, identifier: str, field_id: int) -> dict[str, Any]:
        return self._json_request(
            "DELETE",
            "/os/switch",
            body={
                "appKey": self.app_key,
                "cluster": self.cluster,
                "identifier": identifier,
                "id": field_id,
            },
        )

    @contextmanager
    def temporary_msync_switch(self, identifier: str, value: Any) -> Iterator[dict[str, Any]]:
        """临时修改一个 msync 开关并在退出时自动恢复原值/删除新建键。"""
        meta = self.get_switch_meta(identifier)
        field_id = int(meta["id"])
        existed, orig_val = self.read_msync_key(identifier)
        try:
            resp = self.set_switch_value(identifier, field_id, value)
            yield {"meta": meta, "set_response": resp, "existed": existed, "original": orig_val}
        finally:
            try:
                if existed and orig_val not in (None, ""):
                    self.set_switch_value(identifier, field_id, orig_val)
                else:
                    self.delete_switch_value(identifier, field_id)
            except Exception:
                pass
