---
name: im-rest-users
description: 在明确授权的 IM 测试环境中通过 REST 手动创建或清理指定临时账号。
---

# 临时账号管理

在 `native-auto-test/` 操作。常规回归由控制器管理账号。仅在单独准备或清理时使用此工具。

- 将 `IM_TEST_CONFIG` 指向已授权的 YAML，核对 `app.appkey` 和 `app.server.base_url`。由 [认证模块](../../../native-auto-test/src/rest_api/auth.py) 使用 `client_id`、`client_secret` 获取临时 token。
- 创建指定账号用 `make create-users FROM_FILE=/path/to/private-users.json`。本地 JSON 数组元素包含 `username` 和 `password`。
- 清理前确认账号归属和范围，用 `make delete-user USERNAME=<测试账号>`。检查 REST 结果，勿输出认证信息或完整账号清单。
