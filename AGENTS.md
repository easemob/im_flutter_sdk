# 仓库工作入口

先按任务选目录。开始工作时按仓库约定检查适用的技能（using-superpowers）。不要把测试改造带入发布 SDK、CI 或外部平台。

| 任务 | 先读 | 代码边界 |
| --- | --- | --- |
| 执行、定位、编写业务用例 | [测试工作约定](native-auto-test/AGENTS.md) · [运行命令](native-auto-test/README.md) | `native-auto-test/` 的 pytest 用例和 Python 控制器 |
| C++ 宿主、Wrapper、测试包 | [Linux C++ 验收](docs/testing/linux-cpp.md) · [QA 构建](im_cpp_test/qa/README.md) | `im_cpp_test/`、`native-auto-test/src/cpp_runner/` |
| 移动 SDK 依赖、版本或 API 适配 | [SDK 维护](docs/guides/sdk.md) · [升级流程](docs/guides/upgrade-flow.md) · [speckit](docs/guides/speckit.md) | `im_flutter_sdk/` 和对应 Android、iOS、interface 插件 |

本地业务测试仅用 Linux x86_64 C++ Desktop SDK，每组启动两个独立进程。保留 Flutter 消息协议。媒体样本和事件映射检查仍引用 `im_flutter_test/`，该 App 另有发布工作流。业务测试无需构建或安装移动 App。Core 测试结果不能代替 Flutter 插件验收。

## 文件放置与验证

- 根目录和模块的 `AGENTS.md` 只记录入口、职责与验收。按[文档索引](docs/README.md)维护单一来源，历史命令只供追溯。
- 仓库技能放 `.agents/skills/<name>/SKILL.md`。界面元数据放技能内的 `agents/openai.yaml`，附加资料放 `references/`。技能负责选择和解释操作，运行代码放在对应模块，避免控制器依赖 AI 工具。
- 移动 SDK 维护脚本在 `im_flutter_sdk/scripts/`。Linux C++ 测试从 `native-auto-test/scripts/run.sh` 进入，业务用例、打包和验证见 [测试约定](native-auto-test/AGENTS.md)。
- 修改技能、目录或文档后运行 `make -C native-auto-test skills-validate`。私有配置、SDK 包和运行数据留在本地。
