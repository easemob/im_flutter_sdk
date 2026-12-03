# AGENTS.md

环信 IM Flutter SDK，采用 Federated Plugin 架构。本文档面向 AI Agent，说明项目结构、跨层链路与硬性约定；具体代码细节以仓库实际代码为准。

文档分工：本文档是 AI 的唯一必读文档。环境搭建、数据准备、验证流程等过程性内容见 `CONTRIBUTING.md`（仅当任务涉及时按需阅读）；`im_flutter_sdk/README.md` 面向 SDK 使用者，AI 无需阅读。

## 协作约定

- 排查方向不确定、或同一问题卡住超过几分钟时，先把现象和自己的假设同步给用户，再决定排查方向，不闷头钻到底——用户可能掌握 AI 不知道的背景（环境、历史决策、服务端状态）。

### 主/子代理执行与模型分工

- 主代理有权根据任务规模与难度选择执行策略，仅中大型任务采用主/子代理模式，小任务由主代理直接执行。
- 派发时按任务画像分配模型：量大、机械、规则明确的任务给 `deepseek-flash`（模型与密钥配置见 `~/.kimi-code/config.toml`，密钥由用户本地填写，不入库）；复杂、需要架构理解与取舍的任务给 `k3`；量大且复杂的任务可拆分——deepseek 做批量执行，k3 或主代理做复核。
- 子代理后台执行期间，主代理每 15 分钟检查一次进度（未完成则持续巡检）；同一任务检查不通过或产出有严重问题，升级更强模型重做（`deepseek-flash` → `k2.8` → `k3`），不做局部硬修。
- 最终质量责任在主代理。

### 工作日志

- 每完成一个任务，或做出重要决策、收到用户纠正时，追加到 `dailylog/<GitHub login>/YYYY-MM-DD.md`（本地日期），文件不存在则创建。
- 只追加，不修改已有内容。每条格式：`- HH:MM <做了什么/决定了什么>，原因：<…>`。
- 日志可以记录进度和过程。
- 纯只读会话（仅查询、阅读、分析，未修改任何仓库文件）不记录日志；但若只读分析产出了被采纳的结论或决策（如失败归因、方案取舍），记录一条决策即可，不记录查询过程。
- `dailylog/` 下的工作日志纳入 Git 版本管理，不加入 `.gitignore`；在执行用户授权的 Git 提交时，将本次日志变更一并提交。`dailylog/` 下的日志变更可随时提交并推送到所有远端，无需询问用户：提交在当前工作分支上（不直接提交到 `main`，`main` 通过正常 merge 流程获得日志），可随本次工作一并提交，也可单独提交（`docs(dailylog): ...`）；推送使用 `git push <remote> refs/heads/<branch>`。若该分支上还有用户未授权推送的非日志提交，先询问再推送。

## 项目架构

| 包 | 职责 |
|---|---|
| `im_flutter_sdk/` | 主包：公开 API、Model、Manager |
| `im_flutter_sdk_interface/` | 平台接口层：MethodChannel 抽象 |
| `im_flutter_sdk_android/` | Android 平台实现 |
| `im_flutter_sdk_ios/` | iOS 平台实现 |

调用链：`Dart API → MethodChannel (interface) → Native Wrapper → HyphenateChat SDK`

依赖方向：`im_flutter_sdk` → `im_flutter_sdk_android` / `im_flutter_sdk_ios` → `im_flutter_sdk_interface`。interface 是各平台包共享的契约，改动它会波及所有上层包。各包的 pubspec 保持发布用的版本依赖；本地开发运行 `make local-deps` 生成被 Git 忽略的 `pubspec_overrides.yaml`，`make deps` 和 CI 会自动执行。override 仅对当前解析的根包生效，example 也需要自己的文件，不会继承依赖包的 override。发布验证方式见 `CONTRIBUTING.md`。

## 开发环境初始化

项目根目录有 `Makefile`，提供一键初始化：

```bash
make setup   # config + deps + pods
```

| target | 作用 |
|--------|------|
| `make config` | 拷贝 `example/templates/config.example.json` → `example/scripts/config.json`（含敏感信息，已 gitignore） |
| `make local-deps` | 为主包、Android、iOS 和 example 生成本地依赖 override，保留已有文件 |
| `make deps` | 生成本地 override，再在 example 目录执行 `flutter pub get` |
| `make pods` | `pod install`（仅 Podfile/podspec 变更时执行，通过 mtime 检测） |
| `make clean` | 清理 build 产物和 Pods |

修改 podspec 中 native 依赖版本后必须执行 `make pods`，否则 iOS 侧会使用旧版本 native SDK 导致编译错误。这是 Flutter 的已知问题：`flutter run` 的 Fingerprinter 不追踪 podspec 文件，会跳过 `pod install`。

## 命名约定

- Dart 文件统一 snake_case；Manager 文件为业务名 + `_manager`：`chat_manager.dart`
- 公开 Dart 类统一 `Chat` 前缀：`ChatClient`、`ChatMessage`、`ChatError`（与海外版 agora_chat_sdk 命名一致）
- Manager 类：`Chat{业务}Manager`，如 `ChatGroupManager`；事件处理器：`Chat{业务}EventHandler`
- 原生类统一 `*Wrapper` 后缀：`ChatManagerWrapper.java` / `ChatManagerWrapper.m`；iOS 数据转换类用 `*Helper` 后缀
- Model 文件存在 `chat_` 前缀（`chat_message.dart`）与无前缀（如 `fetch_message_options.dart`）两种风格，新增时参考同类文件、保持类名 `Chat` 前缀即可
- 旧 `EM*` 命名已由 `lib/em_compat.dart` 中的 `@Deprecated` typedef 统一兼容（4.22.0 改名时聚拢，仅为兼容存量用户代码），**新代码不得再使用 `EM*` 名称**，也不得向 em_compat.dart 新增条目
- MethodChannel 统一前缀 `com.chat.im`，格式 `com.chat.im/{manager_name}`：`com.chat.im/chat_manager`

## 代码风格要点

- import 顺序：dart 标准库 → flutter → `im_flutter_sdk` → `im_flutter_sdk_interface`
- Manager 一律通过 `ChatClient.getInstance` 获取，禁止直接实例化
- Model 必须实现 `fromJson` 工厂构造与 `toJson()`；MethodChannel 传输格式为 JSON Map
- MethodChannel 方法名必须使用常量：Dart 侧 `ChatMethodKeys`、Android 侧 `MethodKey.java`、iOS 侧 `MethodKeys.h`，禁止在代码中硬编码字符串；原生回调事件名统一定义在 `chat_event_keys.dart`
- 事件处理器以唯一 id 为 key 存于 `Map<String, Handler>`，通过 `addEventHandler(id, handler)` / `removeEventHandler(id)` 管理

## 文档注释规范

代码内的普通注释（实现说明、版本标注等）一律使用英文；唯一的例外是公开 API 的文档注释，必须中英双语。

公开 API 必须使用中英双语注释，以 `~english` / `~chinese` / `~end` 标记分块，两语言块之间空一行：

```dart
/// ~english
/// The message class.
/// ~end
///
/// ~chinese
/// 消息对象类。
/// ~end
```

新增或修改公开 API 时，两种语言必须同步维护。

生成单语 API 文档：运行 `im_flutter_sdk/scripts/gen-apidoc.sh [cn|en]`（默认 `cn`），脚本会在临时副本中剥离另一语言块与标记行后用 `dart doc` 生成 HTML，输出到 `im_flutter_sdk/output/apidoc-<lang>/`（已 gitignore）。

## 新增 API 的标准链路

参照已有 API（如 `loadConversationMessagesWithKeyword`）按以下链路逐层实现，不可跨层跳过：

| 层 | 文件 | 动作 |
|---|---|---|
| Dart 实现 | `im_flutter_sdk/lib/src/managers/{业务}_manager.dart` | 新增公开方法与双语注释；可空参数用 `putIfNotNull` 组装请求 Map；用 `ChatError.hasErrorFromResult(result)` 处理错误；返回值转为强类型对象 |
| Dart 常量 | `im_flutter_sdk/lib/src/internal/chat_method_keys.dart` | 新增 `static const String` 方法名常量 |
| Android 常量 | `im_flutter_sdk_android/android/src/main/java/com/easemob/im_flutter_sdk/MethodKey.java` | 新增同名同值常量 |
| Android 实现 | 同目录下 `{业务}Wrapper.java` | `onMethodCall` 注册分支；参数校验与类型/枚举转换；调用 Hyphenate Android SDK 异步 API；回调中经 `updateObject` 返回可序列化结构 |
| iOS 常量 | `im_flutter_sdk_ios/ios/im_flutter_sdk_ios/Sources/im_flutter_sdk_ios/include/im_flutter_sdk_ios/MethodKeys.h` | 新增同名同值常量 |
| iOS 实现 | `im_flutter_sdk_ios/ios/im_flutter_sdk_ios/Sources/im_flutter_sdk_ios/{业务}Wrapper.m` | `handleMethodCall` 注册分支；参数校验与类型/枚举转换；调用 Hyphenate iOS SDK；completion 中经 `wrapperCallBack` 返回 |

同时还需：

- 按现有风格在新代码附近标注版本注释（如 `// 4.15.2`、`#pragma mark 4.15.2`）
- 更新 CHANGELOG（见下节）

提交前自检：

- [ ] 三端方法名常量的值完全一致
- [ ] Dart 请求参数 key 与原生读取 key 完全一致
- [ ] 枚举索引与原生枚举映射一致
- [ ] 返回结构可被 Dart 正确反序列化（注意 `Map<String, List<String>>` 等泛型）
- [ ] Android 与 iOS 的路由分支均已注册

新增 Model：在 `im_flutter_sdk/lib/src/models/` 建文件，类名 `Chat` 前缀，实现 `fromJson`/`toJson`，在 `im_flutter_sdk/lib/im_flutter_sdk.dart` 导出，写双语注释。

新增事件处理器：在 `im_flutter_sdk/lib/src/handlers/manager_event_handler.dart` 定义 `Chat{业务}EventHandler`，在对应 Manager 实现 `addEventHandler`/`removeEventHandler`，原生事件名加入 `lib/src/internal/chat_event_keys.dart`。

## 版本与 CHANGELOG

- 四个子包的版本号保持一致，禁止只修改其中某一个
- CHANGELOG 使用中文，格式为 `## 版本号` 标题 + `- 新增…` / `- 修复…` / `- 优化…` 条目
- 新增 API 时：主包 CHANGELOG 记录新 API 条目；interface / android / ios 的 CHANGELOG 按各自实际改动记录

## Git 分支管理（铁律）

分支角色：

| 分支 | 角色 |
|---|---|
| `main` | 默认分支，当前发布线指针，始终与当前发布长期线保持同步（原 `flutter2_stable`，已改名，历史引用视为 `main`） |
| `4.x` | 4 长期线：4 系版本分支的集成与归属 |
| `5.x` | 5 长期线：5 系版本分支的集成与归属 |
| `agora` | agora（海外）长期线：agora 系版本分支的集成与归属；内容由迁移脚本从 im 版本分支生成（覆盖 + 转换），不直接承载开发 |
| `ohos` | 鸿蒙长期线，独立演进；鸿蒙 Flutter 与官方 Flutter 不兼容，禁止与其他线合并 |
| `4.25.0`、`5.1.0`、`ohos-1.16.0`、`agora-2.0.0` 等 | 版本分支：4/5/ohos 系从对应长期线创建，agora 系由迁移脚本从 im 版本分支生成；仅承载该版本的 API 平版与修复变更 |

铁律（单向流动，不容侵犯）：

1. **改动只进工作分支，正向合并，永不反向**：修复与改动提交到当前版本分支（或长期线），验证后按「版本分支 → 长期线 → `main`」顺序合并；禁止直接在 `main` 上提交代码、测试或文档改动，禁止向已合并的上游分支做反向 cherry-pick（明确需要 backport 时，在目标版本分支上重新提交，再走正向合并）。
2. **4 线流向**：`4.25.0` → `4.x` → `main`。`main` 默认跟随 4 线，`4.x` 每次更新即合并进 `main`。
3. **5 线流向**：`5.1.0` → `5.x`。`5.x` 成为发布主线前不并入 `main`；届时再将默认分支语义切换到 5 线。
4. **ohos 线独立**：`ohos-x.y.z` 版本分支从 `ohos` 创建，发布后合并回 `ohos`；`ohos` 与 `4.x`/`5.x`/`main`/`agora` 之间禁止合并。
5. **agora 线独立**：`agora-x.y.z` 版本分支由 `scripts/migrate-chatsdk-to-agora.sh` 从 im 版本分支生成（覆盖 + 转换，非 git 合并），发布后合并回 `agora` 长期线；`agora` 与其他线之间禁止 git 合并，跨线同步一律走迁移脚本。
6. **测试框架与 SDK 架构变更落在开发长期线**（`4.x`/`5.x`/`ohos`），版本分支只承载 API 平版与修复；新版本分支从长期线创建，自然继承当时的最新架构。`agora` 线为发布镜像线，不承载独立架构变更，架构随迁移脚本从 im 侧继承。跨线迁移架构走「覆盖 + 适配」，不强行 cherry-pick。
7. **tag 与同名分支共存，职责不同**：版本分支是开发载体；tag 仅在发布 pub.dev 时打在发布 commit 上，tag 名即 pub.dev 版本号（沿用 `4.25.0`、`4.0.0+6` 历史命名），用于精准对应已发布版本。同名分支与 tag 共存，任何引用必须带全命名空间（`refs/heads/4.25.0` / `refs/tags/4.25.0`），推送分支一律 `git push <remote> refs/heads/<branch>`。
8. **切换或删除分支前确认工作区干净**（`git status` 无未提交改动）；不干净则停止操作并告知用户。**创建 worktree 统一放仓库根目录的 `.worktree/` 下**。
9. **ci-dispatch.yml 仅存在于 `main`**：每日设备回归的跨线调度器（见 `.github/workflows/ci-dispatch.yml`），禁止复制/合并到其他分支、禁止删除。它是铁律 1「禁止直提 `main`」的刻意例外，直接在 `main` 上维护——因为它一旦被合并进其他分支，就会随该分支的合并流被覆盖（各分支 workflow 文件在合并时取源分支内容），调度能力静默丢失。
10. **CI 触发范围以长期线为界**：`ci.yml`（质量门）push 触发白名单仅 `main`/`4.x`/`5.x` 三条长期线，文档类路径（`dailylog/**`、`docs/**`、`*.md`）不触发；pull request 对所有目标分支触发。版本分支 push 不触发任何 CI。`ci-device.yml`（设备回归）只有每日定时 + 手动 dispatch，任何 push/PR/merge 都不触发。需要当日设备验证时手动 dispatch。

## 平台支持

iOS 同时支持 CocoaPods 与 Swift Package Manager 两种集成，共用同一份源码（`ios/im_flutter_sdk_ios/Sources/`），两条链路的原生 SDK 版本保持一致：CocoaPods 走 `im_flutter_sdk_ios.podspec`（HyphenateChat 4.22.1，部署目标 13.0），SPM 走 `ios/im_flutter_sdk_ios/Package.swift`（HyphenateChat_iOS 4.22.1，部署目标 13.0）。

| 平台 | 最低版本 |
|---|---|
| Android | minSdk 21 |
| iOS | 13.0 |
| Dart | >=3.3.0 <4.0.0 |
| Flutter | >=3.3.0 |
