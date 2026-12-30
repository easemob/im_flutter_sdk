---
name: im-ws
description: 在运行中的 Linux C++ 测试组内通过 WebSocket 调用 IM 命令或监听指定回调。
---

# 单组 WebSocket 诊断

在 `native-auto-test/` 操作。仅连接已授权的诊断组。控制器为每组分配本机临时端口和独立 topic，进程退出后连接失效。Podman 下需要进入同一容器。

1. 设置 `export IM_BRIDGE_CONFIG="$PWD/out/cpp/<run-id>/lane0/bridge.yaml"`，替换运行目录和组号。不要使用其他组的配置。
2. 查询当前用户可用 `make ws-call MANAGER=Client CMD=getCurrentUser DEVICE=deviceA`。监听邀请可用 `make ws-wait DEVICE=deviceB EVENT=onContactInvited TIMEOUT=10`。先监听，再触发事件。
3. 命令和回调名对照 [Cmd](../../../native-auto-test/src/sdk_api/cmd_keys.py) 与 [Event](../../../native-auto-test/src/sdk_api/event_keys.py)。响应和事件可能含私有数据，展示前脱敏。

诊断不替代[业务断言](../../../docs/testing/case-authoring.md)。不得在正式回归中放宽事件匹配或注入额外操作。
