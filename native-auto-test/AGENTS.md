# Linux C++ 自动化测试

以下路径和命令相对 `native-auto-test/`。只用 Linux x86_64 Desktop SDK。macOS 上通过 Podman 运行，见 [README](README.md)。本地工具测试和收集无需启动 SDK。

## 按任务查阅

| 任务 | 入口 |
| --- | --- |
| 选择、执行、重试、查看 pytest 输出和报告 | [im-flutter-run](../.agents/skills/im-flutter-run/SKILL.md) |
| 适配命令、事件、构建与验收 | [Linux C++](../docs/testing/linux-cpp.md) · [QA 包](../im_cpp_test/qa/README.md) |
| 新增或修改用例 | [编写与断言](../docs/testing/case-authoring.md) · [群组补充规则](../docs/testing/group.md) · [模块台账](../docs/cases/) |
| 等待、重登和依赖排查 | [时间配置](../docs/testing/case-timing-inventory.md) · [依赖索引](../docs/testing/case-dependency-audit.md) · [离线边界](../docs/testing/offline-login-boundaries.md) |
| 诊断指定组、管理临时账号 | [WebSocket](../.agents/skills/im-ws/SKILL.md) · [好友流程](../.agents/skills/im-contact-flow/SKILL.md) · [REST 用户](../.agents/skills/im-rest-users/SKILL.md) |
| 版本覆盖 | [发版映射](../.agents/skills/release-note-case-mapping/SKILL.md) · [覆盖记录](../docs/coverage/) |

## 工作边界与验收

1. 先用 `bash scripts/run.sh --collect-only <选择器>` 核对完整 nodeid 和数量。省略选择器会收集全部业务用例。联网只运行获准的环境和范围，显式传 `--config`，先核对目标。账号、消息和群组操作会影响真实环境。
2. 变更用例先核对 Dart 协议、`src/sdk_api/` 枚举和 C++ 实现。成功断言信封及关键字段，错误断言码与描述，事件断言原始回调和关键数据。禁止用实际返回生成预期值或放宽断言掩盖差异。发现模式结果不计通过。
3. 工具修改运行 `make test-tools`。映射修改另跑 `.venv/bin/python scripts/check_cpp_commands.py --json`。SDK 初始化、离线契约和联网业务分别报告，注明通过、失败、错误、跳过和未报告项。
4. 运行结果按 `out/cpp/<run-id>/` 定位。仅在本地查看私有配置、账号和原始日志，对外提供脱敏证据。

## 维护与交付

- 通用实现放 `src/`，可执行入口和辅助脚本放 `scripts/`。业务用例放 `tests/<module>/`，离线工具检查放 `tests/tools/`。执行链须能脱离仓库文档和技能运行。
- 更新用例时同步维护 `../docs/cases/<module>/CASES_RECORD.zh.md` 与 `CASES_DEFERRED.zh.md`。其余归档和技能规则见[仓库约定](../AGENTS.md)。
- 私有环境放 `config/*.yaml`，仅提交模板和无凭据的 `config/bridge.yaml`。构建和依赖放 `.local/`，自动导出和报告放 `out/`。
- `make package` 生成独立执行包。变更入口、脚本或媒体加载时，在无仓库依赖的目录解包，核对原始 nodeid、分组结果和报告。SDK 宿主及环境配置由运行环境提供。
