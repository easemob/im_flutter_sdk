# 项目文档

日常测试从 [Linux C++ 运行指南](../native-auto-test/README.md) 开始。修改代码或使用 AI 辅助时先看[仓库约定](../AGENTS.md)。

| 内容 | 维护位置 |
| --- | --- |
| SDK 依赖切换、升级、API 适配 | [guides](guides/sdk.md) |
| Linux 执行与迁移、断言、时间配置 | [执行与验收](testing/linux-cpp.md) · [用例规范](testing/case-authoring.md) · [群组补充](testing/group.md) · [等待配置](testing/case-timing-inventory.md) |
| 需求、设计、任务和各阶段证据 | [specs](specs/) 下每个主题独立目录，沿用 `requirements.md`、`design.md`、`tasks.md` |
| 每个业务模块的覆盖和暂缓项 | [cases](cases/) 下按模块维护 `CASES_RECORD.zh.md`、`CASES_DEFERRED.zh.md` |
| 发版变更与用例映射 | [coverage](coverage/) |
| 已退役方案及历史验收记录 | [archive](archive/) |

历史文档反映当时的执行环境。运行指令、配置和打包以当前运行指南为准。私有配置、运行日志和自动导出表不放入文档目录。
