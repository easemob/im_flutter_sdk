# Linux C++ 本地执行与验收

## 适用范围

在 `im_flutter_sdk` 的 `e2e_test` 分支内复用 `native-auto-test` 用例。只运行 Linux x86_64 Desktop SDK。没有 Android 执行分支、模拟器回退、APK 下载或 ADB 操作。平台、发布 SDK、移动测试 App、CI 和 sdk-test-hub 未切换。源码工作区仍使用移动 App 的事件定义和媒体样本。

```text
run.sh → Python 控制器 → pytest（每组一个进程）
                            ↕ 127.0.0.1 WebSocket
                     临时端口和随机 topic
                         ↙           ↘
                    deviceA         deviceB
                  C++ Client      C++ Client
```

每个角色使用独立进程、设备 ID、数据目录和日志目录，适配 Desktop 的 Client 单例。相同序号的不同连接由控制器分配内部 ID，响应只回原连接，事件只发给同一角色的连接。宿主从标准输入读取 JSON 行，使用独立输出描述符，SDK 控制台输出不会进入协议流。账号密码在注册和登录请求中传入，服务端凭据和整份 YAML 留在 Python 侧。

一组内 A/B 驱动同一用例，多组按完整 pytest nodeid 轮流分片。用例数少于请求组数时只开有用例的组。`--check` 可以直接验证指定组数。多个独立进程的并行与同一账号在服务端的多端在线策略需要分别验证。

## 真实 Core 构建

在 `native-auto-test` 目录使用 [README](../../native-auto-test/README.md) 的命令。CMake 入口为 [im_cpp_test](../../im_cpp_test/CMakeLists.txt)。需要与 [emclient-linux #2491](https://github.com/easemob/emclient-linux/pull/2491) 兼容的 4.x Linux x86_64 完整安装前缀。包内应含 `include/emclient/`、`EMClientConfig.cmake` 及引用的导出文件、`libemclient_sdk.so`、`libaosl.so` 与其余运行依赖，保留原有相对目录。宿主通过 `EMClient::SDK` 链接安装包。标准构建只调用公开 API。

本地验证用 4.27.0，来源为 #2491 的 `52b803d60ab21a5f1d22569dd378b0ad676b50d1`。使用完整 `EMCLIENT_DEPENDENCY_ROOT`，包括匹配的 Agora、AOSL、加密数据库和网络库。[sdk-test-hub #17](https://github.com/easemob/sdk-test-hub/pull/17) 提供的摘要只用于校验。当前 SDK 与执行端均为本地构建。

需要扩展命令和事件时，按照 [测试扩展构建步骤](../../im_cpp_test/qa/README.md) 使用 `make cpp-qa`。在源码副本扩展 Desktop Wrapper，不改 Core。测试库名为 `libemclient_qa_sdk.so`。执行端按安装前缀中的头文件编译。启动握手的 `testSupport` 字段区分两个版本，禁止同一轮混用。打包时先重解压安装包，再编译宿主并校验依赖。不要将标准版和测试版装到相同目录。

## 离线复现

只用 Linux x86_64、Python 3.11+、测试依赖、Clang、libc++、libc++abi、CMake 3.24+、Ninja、Make、nlohmann-json 3.11+ 和上述 PR 源码。将 `CORE_SOURCE` 指向完整的 emclient-linux 源码根目录，含 `desktop/sdk` 及 `3rd_party/rapidjson`。

```bash
cd native-auto-test
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
make test-tools
bash scripts/run.sh --collect-only
.venv/bin/python scripts/check_cpp_commands.py
make cpp-contract CORE_SOURCE=/path/to/emclient-linux
```

`cpp-contract` 构建独立目标 `offline_peer`，通过 `libtest_wrapper.so` 动态链接 PR 的 Client、各 Manager、消息校验、队列和回调代码。测试库使用 PR 的 Linux 符号导出表，在私有 Backend 接口注入仅用于测试的实现，不安装到正式环境。合成账号、回环 HTTP、角色间文件传递仅验证适配器行为。验证程序自己创建临时 YAML，限制 `offline#bridge` 和回环地址，不读取真实测试配置。版本标记 `-offline-wrapper` 和 `run.json` 的 `offline=true` 供报告区分。不要将其用作正式命令的宿主。

| 检查 | 观察结果 |
|---|---|
| 用例清单 | 保留原 738 个 nodeid 和长参数 ID，增加 31 条 Reaction 批量详情用例，共 769 条。其中 5 个非文本消息离线编辑场景因 [HIM-25093](https://j1.private.easemob.com/browse/HIM-25093) 显式跳过，原断言保留 |
| 工具与契约 | `make test-tools` 覆盖命令行、协议、临时账号清理、分片、内存采样和报告。Linux 还会验证真实 `/proc` 读取 |
| 独立编译检查 | 宿主与安装版 SDK 一起在 Linux 以 Clang、libc++ 和 C++17 编译 |
| codec | 9 类消息的公开数据类型、嵌套属性、HEIC 及媒体路径限制 |
| protocol | 两个真实 Wrapper 进程。检查本地受理 ID、终态 ID、收到和送达回调、通讯录、资料、群和聊天室、子区事件、免打扰、表情、编辑和翻译。103 条本地消息跨页，验证相邻会话不被修改 |
| integration | 4 组 8 个进程就绪和退出。以 2 组并行跑 40 条原有用例，检查每条的 Allure historyId 和 pytest_nodeid，核对 6 个模拟账号的创建和清理。用例列表见 [integration.py](../../native-auto-test/tests/tools/desktop/integration.py) |
| Reaction 批量详情 | 另用一组双进程执行 9 条单聊和 1 条空 ID 用例。模拟后端按顺序记录各账号的添加和移除操作，用于检查双端读取、分页和参数传递。服务端排序需单独联网验收 |
| 4 组复测 | 同一批 40 条用例按 10、10、10、10 分片，8 个进程并行，40 条均通过，无重复和漏报，12 个模拟账号均已清理。两轮按用例去重为 40 条 |
| 失败路径 | 未接入命令、故意先失败再通过、提前中止、SIGTERM、协议异常和进程崩溃独立检查，不计入 40 条通过项 |

## 兼容范围

运行 `python scripts/check_cpp_commands.py --json` 可定位引用文件及行号。静态分析统计可识别的命令名，覆盖 Cmd 引用和字面量调用。这里只核对名称，不推导用例通过率，也不保证每个参数、返回值、错误码或监听事件的语义相同。

目前在 253 个命令和 91 个事件中均能找到对应的处理逻辑。以下 21 个命令与 4 个事件需要配套的测试扩展。标准包缺少相关入口，收到未支持的命令会返回 `bridgeError` 并使执行失败。SDK 有原生错误码时透传，只有 Wrapper 错误时使用独立负数。

| 范围 | 需要测试扩展的命令 |
|---|---|
| Client | `changeAppId`、`changeAppKey`、`compressLogs`、`updateLoginExtensionInfo`、`updateRequireAckSetting` |
| 群组 | `clearAllGroupsFromDB` |
| 消息和子区 | `reportMessage`、`getThreadConversation`、`downloadBigImage`、`downloadMessageAttachmentInCombine`、`downloadMessageThumbnailInCombine` |
| 推送 | `bindDeviceToken`、`updateFCMPushToken`、`updateHMSPushToken`、`getImPushConfigFromServer`、`updateImPushStyle`、`updatePushNickname`、`getPushTemplate`、`setPushTemplate`、`fetchPreferredNotificationLanguage`、`setPreferredNotificationLanguage` |

扩展事件包括 `onChatThreadEvent`、`onFriendStartSync`、`onFriendSyncFinished` 和 `onReadAckForGroupMessageUpdated`。每进程的 `eventCounts` 在 WebSocket 转发前记录实际回调次数，不写消息体。群已读数量更新来自服务端离线统计，在线群回执另有回调。统计到名称不等于事件内容或时序验收通过。

### 已有处理逻辑的限制

- 标准包的部分运行时设置只提供快照。测试扩展调用 Core 设置方法并回读检查。两个 MSYNC 主机都空时按 Flutter 规则走 DNS，不能用独立的 REST 地址覆盖发现结果。DNS 模式下启用 TLS 需要 QA 版，它在初始化时设置 Core 的 TLS 和 HTTPS Only，避免明文 HTTP 解析器和未加密 WebSocket。握手中的 `dnsTls` 只证明配置已传入，具体协议和连接由 Core 按服务端发现结果选择。
- 与 Flutter 一样，压缩由 Core 协商。共享模板的 `0 / COMPRESS_ZLIB` 及 Lite 的 `1 / COMPRESS_NONE` 可读取，其他组合报错。不能用这两个配置项断定每一帧的压缩方式。暂不支持自定义 DataSync 地址。
- 普通消息和子区返回值分开处理。普通消息的 `isContentReplaced` 只能按无替换的普通场景兼容，不能用于审核替换验收。子区普通收发、任意本机文件路径、附件转发和移动端路径语义不完整。只允许仓库媒体样本。下载和重发的同步响应取本地消息，实际成功与否看 SDK 异步终态。
- 仅支持本地文本导入、插入、追加和更新。追加与插入都用 Desktop 的本地存储接口。测试扩展使用会话的原生批量已读和清空方法。标准包需要检查消息归属再逐条操作，无法提供数据库事务保证。全局关键词搜索遇到单会话结果可能达到 100 条的截断边界时明确报错。聊天室属性自动删除、部分群字段和服务端回执字段仍需按真实返回核对。
- 联网任务从所选 YAML 的 `app.sdk.user_login_password` 读取测试账号密码。账号注册、初次登录、离线重登、群组角色切换和会话恢复使用同一配置，缺失或为空时在建号前报错。错误密码用例单独提供无效凭据。
- 群邀请 `inviterUser` 和 `addMembers` 分别将 `reason` 和 `welcome` 传给 Desktop 的 `add_group_members`，与 Core 群邀请接口和 Flutter 的 iOS 映射一致。测试包把空成员列表一并交给 Core 处理。群申请通过回调沿用 Flutter iOS 的 `accepter = group.owner`，Core 只给群快照，不能单独证明是哪位管理员审批。
- 原生方法响应、Flutter 模型回调和消息构建器的字段集合不同。群成员批量通知同时派发对应的逐人通知。多端事件依据 Desktop 枚举映射，不据此认定同账号多端联网已成功。
- `ackMessageRead`、`ackGroupMessageRead` 和 `markMessageAsRead` 按原移动端约定对本地不存在的消息幂等返回。只在 Core 确认未查到消息时计入 `missingLocalMessages`，不会构造回执。验证真实已读时还要核对发送端的同一条消息 ID 和 `onMessagesRead`。
- `updateHMSPushToken` 把测试 token 交给 Core，未给厂商名时按原请求传空。只有服务端接受后才按原协议返回。FCM 没有配置 notifier 时按移动端返回参数错误。Linux 测试不覆盖厂商系统通知送达。

### 解释原业务用例时要注意的差异

- `fetchReactionDetailBatch` 通过 `ChatManager` 将 `msgId`、`limit` 传给 Desktop 的 `fetch_reaction_detail_batch`。沿用旧接口的 `count` 字段和 SDK 返回顺序。旧宿主需重新编译，详见[用例与账号要求](../cases/chat/CASES_DEFERRED.zh.md)。
- `fetchReactionList` 仅在 `chatType=1` 时使用 `groupchat`。移动端插件会把其余非零类型映射为 ChatRoom，但 Android SDK 的 `EMChatManager.getReactionList` 对非群聊仍使用 `chat`。C++ 宿主在这个命令中按最终请求转换，例如 `chatType=-1` 走 `chat`。其他接口保留各自的聊天室语义。不要将 HTTP 500 兜底为空列表。
- `changeChatRoomSubject` 和 `changeChatRoomDescription` 的错误描述由服务端返回。相同输入在 Lite 和 NGI 可返回不同的长度上限，详见[聊天室用例记录](../cases/chatroom/CASES_RECORD.zh.md)。超长用例只验证拒绝响应，不能证明临界值一定能成功写入。
- 原始请求沿用 Flutter 的方法通道。群名用 `name`，群描述用 `desc`。只发 `subject` 或 `description` 时移动端取空串。测试空串的结果不能证明长文本真的提交给了服务端。修改后应再从服务端读取非空值核对。
- `translateMessage` 从 `languages` 取目标语言。`targetLanguages` 属于消息体，只传它时不会发起指定语言的翻译。验证翻译需核对原消息 ID 和返回的目标语种文本。
- `leaveChatRoom` 在原移动插件中是无返回值调用，`downloadGroupSharedFile` 的同步响应只确认已受理。执行端等待原生回调，将实际完成码计入每台设备的 `nativeCompletionCodes`，按命令和错误码统计，再按原业务协议返回受理标志。0 表示原生成功。非零要单独分析，不能将其计作退出成功或文件下载成功。无原生码的 Wrapper 错误照常返回。实际下载需比对目标文件。
- `updateOwnUserInfo` 只在 SDK 更新成功后返回本次提交的模型。查询合并后的属性使用 `fetchUserInfoById`。群成员资料的 `string` 是同一组字段的 JSON 字符串，不保证和 Java 展示格式逐字相同。Core 的邀请接受通知没有理由字段，`onInvitationAcceptedFromGroup.reason` 使用移动端空串默认值。
- 离线撤回发生在首次收到原消息之前时，Core 可能只有撤回人、消息 ID、会话和附加信息。测试包保留这条通知，`onMessagesRecalledInfo` 不拼造原消息，`onMessagesRecalled` 的消息数组为空。

## 运行数据与验收

本机 Podman 的启动函数、逐条结果、完整 pytest 输出和指定用例复测命令见 [README](../../native-auto-test/README.md#macos-用-podman-查看-pytest-实时输出)。用 `--pytest-output full` 时，日志前缀区分不同组和轮次；`--color=yes` 可以保留 pytest 颜色。

在获准的配置和用例范围内运行。按完整 nodeid 比对所选项、结果和 Allure 标签，分别统计断言失败、准备或清理失败、跳过与漏报。重试只取同一 ID 最后一次结果。核对 `lane*.accounts.json` 中的 `owned`。

使用 `--lanes 2 --sample-memory` 对四个进程采样。`run.json` 包含 `startupSeconds`、`elapsedSeconds` 和每个宿主退出前的 `peakRssKiB`。单进程最大值不能相加代表同一时刻的内存。使用 `memory.medianPssKiB` 和 `memory.sampledPeakPssKiB` 查看同一批进程的合计值，除以 1024 得 MiB。原始数组顺序对应 `memory.pids`。缺少任一进程的统计时跳过该次并增加 `missed`。这些数字不包含 Python、操作系统与虚拟机其他开销。跨架构执行时包含进程内的翻译开销。

真实环境回归、离线契约和同规格性能对比各自记录。独立协议与并发审查、平台接入、发布和后续 sdk-test-hub 迁移需另行安排。


## 独立运行与迁移

- [打包与解压](../../native-auto-test/README.md#独立运行包)使用 `make package`，输出 `out/native-auto-test.tar.gz`。运行入口为包内 `bash scripts/run.sh`，由调用方传入 `IM_CPP_HOST` 或 `--host` 和 `--config`。宿主库与 SDK 版本需配套。
- 业务运行优先读取包内的 `assets/media/`。源码工作区从 `im_flutter_test/assets/media/` 取样。命令覆盖检查、C++ 构建、台账导出和技能校验在完整仓库执行。
- 接入其他工程时，为解压目录保留独立 Python 环境。用子进程调用脚本，避免合并两边同名的 `src` 和 `tests` 包。收集使用 `--collect-only`，保留参数化 nodeid。执行按退出码和本次 `Run dir` 读取 `run.json`、`lane*.result.json`、`allure-results/`，勿解析终端颜色或合并历史运行。
- 将来接入 sdk-test-hub 时，IM 专属能力归其 IM 模块，按目标项目的控制器接口接入。当前独立包尚未注册到该项目。集成测试可用 `tests/tools/desktop/integration.py` 与离线 Wrapper 复验，真实联网另行验收。
- 现有平台仍有设备诊断指向旧的 `skills/im-ws/scripts/ws_call.py`。接入时需改用 `scripts/ws_call.py` 并传入当前组的桥接配置，同时更新原先只导出测试子目录的打包方式以携带媒体。平台切换前继续使用原配套版本。
