# 1.16.0-ohos.1 平版与验收报告

## 背景

- 目标线：Flutter 鸿蒙线（`im_flutter_sdk` 仓库，分支 `ohos-1.16.0+1`，基于 `ohos` 9411bcb7）。
- 平台版本号：`1.16.0-ohos.1`（用户指定；`ohos-1.16.0+1` 为分支名，不能直接作 pub 版本号）。
- 原生基线不变：`@easemob/chatsdk` 1.16.0（ohpm 版本号依赖），无 native bump。
- 变更规模：仅 2 个 API，本文件合并承载 diff / contract / implementation / verification / 验收表五部分。

## 1. API Diff（阶段一）

源：emclient_harmony tag `v1.16.0`，`hyphenate/src/main/ets/ChatClient.ets`。本次非版本升级 diff，而是补平 chatsdk 既有、Flutter 尚未平版的公开 API（用户指定范围）。

| id | 类型 | 领域 | HarmonyOS 源签名 | 决策 | 状态 |
|---|---|---|---|---|---|
| `client_is_logged_in` | new_api | client | `isLoggedIn(): boolean`（ChatClient.ets:548，检查用户是否登录 Chat 服务，同步） | include | implemented |
| `client_is_auto_login` | new_api | client | `isAutoLogin(): Promise<boolean>`（ChatClient.ets:317，options.isAutoLogin 为 true 且存在上次登录凭证时为 true） | include | implemented |

未匹配清单：无（两个 API 源签名明确、语义无歧义）。

## 2. 跨端契约（阶段二）

| 要素 | 取值 |
|---|---|
| method key | `isLoggedIn` / `isAutoLogin`（Dart `ChatMethodKeys` 与 `MethodKeys.ets` 逐字一致，`MethodKeys.ets` 由 `check_method_keys.py --generate` 生成） |
| 参数 | 无 |
| 返回包装 | `{<method key>: boolean}`（wrapper `onSuccess(result, call.method, ...)` / `handlePromise` 既有约定） |
| Dart 公开 API | `ChatClient.isLoggedIn()` → `Future<bool>`；`ChatClient.isAutoLogin()` → `Future<bool>` |
| Wrapper | `ClientWrapper.ets` 注册两个分支：`isLoggedIn` 同步布尔走 `onSuccess`；`isAutoLogin` 为 Promise，走 `handlePromise` |
| 版本注释 | `// 1.16.0-ohos.1`（Dart + ArkTS 双侧） |
| 依赖 | `oh-package.json5` `@easemob/chatsdk` 保持 `1.16.0`，与发布包 major.minor 一致 |

## 3. 实现（阶段三）

改动清单（worktree `im_flutter_sdk/.worktree/ohos-1.16.0-1`，分支 `ohos-1.16.0+1`）：

- `im_flutter_sdk/lib/src/managers/chat_client.dart`：新增 `isLoggedIn()` / `isAutoLogin()`，中英双语注释，按原生语义描述（`isAutoLogin` 明确为"可使用上次登录凭证自动登录"，避免与开关读取混淆）。
- `im_flutter_sdk/lib/src/internal/chat_method_keys.dart`：新增两个方法名常量。
- `im_flutter_sdk_ohos/ohos/src/main/ets/components/plugin/MethodKeys.ets`：`check_method_keys.py --generate` 重新生成。
- `im_flutter_sdk_ohos/ohos/src/main/ets/components/plugin/ClientWrapper.ets`：注册两个路由分支与实现。
- `im_flutter_sdk/pubspec.yaml`、`im_flutter_sdk_ohos/pubspec.yaml`：版本 `1.16.0-ohos.1`；主包依赖 `im_flutter_sdk_ohos: 1.16.0-ohos.1`。
- `im_flutter_sdk_ohos/ohos/oh-package.json5`：ohpm 模块版本同步 `1.16.0-ohos.1`。
- `im_flutter_sdk/CHANGELOG.md`、`im_flutter_sdk_ohos/CHANGELOG.md`：新增 `1.16.0-ohos.1` 条目。
- `im_flutter_sdk/example/lib/registry/apis/client_apis.dart`：注册 `ChatClient.isLoggedIn` / `ChatClient.isAutoLogin` 两个 `ApiEntry`。
- `testing/single/cases/script_1.16.0_apis_positive.json`：新增 `client_is_logged_in`、`client_is_auto_login` 两个步骤，断言 `equals: true`（`isAutoLogin` 断言依赖 init 默认开启 autoLogin 且引擎登录已存凭证，已在 `_comment` 注明）。

interface / android / ios 复用包未改动（冻结在 4.25.0）。

## 4. 验证（阶段四）

| 验证项 | 结果 | 备注 |
|---|---|---|
| `python3 im_flutter_sdk_ohos/tool/check_method_keys.py`（双向一致性） | ✅ | 273 method keys / 52 event constants，diff 为空 |
| 质量门禁 `FORMAT_BASE_SHA=HEAD bash tool/ci/run_quality.sh` | ✅ | 54 个单测全过；format/analyze/case mapping/contracts 通过；版本一致性输出 `HarmonyOS release line 1.16.0-ohos.1`，chatsdk `1.16.0` 同 major.minor |
| 鸿蒙构建 `fvm flutter build hap --debug --no-codesign` | ✅ | 产物 `entry-default-unsigned.hap`。两次前置问题已解决：①新 worktree 缺 gitignored 的 `example/ohos/build-profile.json5`，从 `.example` 模板补齐；②hvigor `00306003` 拒绝含 `+` 的项目路径，worktree 目录已从 `ohos-1.16.0+1` 改为 `ohos-1.16.0-1`（分支名不变，见 troubleshooting 记录） |
| 单设备 auto 脚本 positive（含新增 2 步） | ✅ | 2026-12-17 模拟器 Huawei_Phone（HarmonyOS 5.0.2 / API 14，`127.0.0.1:5555`）实跑，run `20261217022851`，18/18 步通过（含 `client_is_logged_in`/`client_is_auto_login` 均返回 `true`）；报告在 `artifacts/single/20261217022851/ohos/`。前置修复：原配置群已被服务端清理，重建测试群并同步 `config.local.json` + `env.dart` |

## 5. 验收表

| 变更项 | HarmonyOS 源 | Dart | Ohos Wrapper | 状态 |
|---|---|---|---|---|
| `isLoggedIn` | 有（ChatClient.ets:548） | 已实现 | 已实现（同步布尔） | ✅ |
| `isAutoLogin` | 有（ChatClient.ets:317） | 已实现 | 已实现（Promise→handlePromise） | ✅ |

## 待用户决策项

1. 版本号 `1.16.0-ohos.1` 打破了"版本号严格跟随 chatsdk"的惯例（chatsdk 无新版本，仅 Flutter 侧补 API）；发布 tag 将使用 `1.16.0-ohos.1`。
2. `isAutoLogin` 的 single 断言为 `true`：若 CI/本地 env 配置显式关闭 autoLogin，该步会失败，届时按环境配置调整断言或配置。

## 代码状态

已提交：`bc6e34ec feat(ohos): add ChatClient isLoggedIn and isAutoLogin (1.16.0-ohos.1)`（2026-12-09）；2026-12-17 补齐单设备实机验证（见第 4 节），验证记录随本文件更新。
