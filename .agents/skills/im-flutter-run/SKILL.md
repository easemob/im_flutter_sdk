---
name: im-flutter-run
description: Run this repository's existing IM pytest cases with pairs of native Linux x86_64 C++ Desktop SDK processes. Use for local case selection, parallel execution, targeted retries and Allure reports.
---

# 在 Linux 运行 IM 业务用例

以下命令在 `native-auto-test` 目录执行。执行端只使用 Linux x86_64 C++。macOS 使用 [Podman 命令](../../../native-auto-test/README.md#macos-用-podman-查看-pytest-实时输出)。分发到独立目录时使用 [make package](../../../native-auto-test/README.md#独立运行包)，只需运行包、配套宿主及私有环境配置。

每组默认实时显示 pytest 用例结果，前缀标识分组及轮次。用 `--pytest-output full` 查看完整 pytest 输出，或用 `--pytest-output log` 只保留文件日志。查看完整输出时注意失败详情和捕获内容中的敏感数据。

1. 安装 `requirements.txt`，执行 `make test-tools` 和 `bash scripts/run.sh --collect-only <选择器>` 检查范围。收集不建号、不启动 SDK。
2. 使用完整 4.x Desktop 安装目录执行 `make cpp-build SDK_PREFIX=/path/to/install`。需要测试扩展的命令与回调时，在 Linux 用 `make cpp-qa CORE_SOURCE=/path/to/source EMCLIENT_DEPENDENCY_ROOT=/path/to/deps`，通过 `--host .local/cpp-qa/runner/bin/im_cpp_test` 选择测试构建。已有宿主时可指定 `IM_CPP_HOST`。依赖、ABI 和离线验证方式见 [执行说明](../../../docs/testing/linux-cpp.md)。
3. 执行 `make cpp-check ARGS='--config config/config.yaml --lanes 2'` 检查两组宿主初始化和退出。两个 MSYNC 主机留空且 `use_ssl` 开启时需要 QA 版。先确认 `run.json` 每个设备的 `dnsTls` 为真，实际连接类型以 SDK 日志为准。
4. 仅在获准的环境和范围内执行业务。下方示例用同一组登录账号验证连接、收发和回执。通过 REST 或 SDK 创建临时账号，并按用例操作真实数据。没有 REST 凭据时，SDK 注册账号不会自动删除。私有配置和日志保留在本机。

```bash
bash scripts/run.sh --config config/config.yaml --lanes 1 --no-open \
  tests/client/test_client.py::test_client_get_current_user \
  tests/client/test_client_remaining_api_coverage.py::test_client_connection_state_queries \
  tests/chat/test_chat_crud.py::test_chat_send_and_received \
  tests/chat/test_chat_ack_read_strict.py::test_chat_ack_message_read_success_with_event
```

每组独立 A/B 进程和账号。需要测量时传入 `--sample-memory`，从 `run.json` 的 `memory` 读取进程合计 PSS，单进程峰值不能相加。核对 `testSupport` 与 `offline` 标记。重试只执行失败及出错项。按 `Run dir` 查看 `run.json`、`lane*.result.json`、`lane*.accounts.json`、`lane*/attempt*.log` 和 Allure 报告。报告执行范围、通过、失败、错误、跳过和未报告的实际数量。区分桥接缺口、真实 SDK 返回和测试后端结果。不要将离线 Wrapper 结果计作真实联网验收。
