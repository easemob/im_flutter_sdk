# Flutter 业务用例的 Linux C++ 执行端

保留原有 Python pytest 业务用例、WebSocket 请求和回调格式、YAML、重试与 Allure。运行入口仅支持 Linux x86_64。每组启动两个独立的 C++ 进程，分别代表 deviceA 和 deviceB，无需移动 SDK、APK、ADB 或模拟器。这里验证的是 Desktop SDK / Core 行为，Flutter 插件、Dart 层和手机系统行为不在覆盖范围内。

## 快速开始

在本仓库 `native-auto-test` 目录运行。收集清单和工具测试无需 SDK 或真实账号，macOS 也能运行。

```bash
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
make test-tools
bash scripts/run.sh --collect-only
```

### 独立运行包

在完整工作区执行 `make package` 生成 `out/native-auto-test.tar.gz`。包内含执行脚本、控制器、pytest 业务用例、桥接配置、环境模板和五个媒体样本。SDK 宿主及其动态库、私有环境、构建缓存、测试报告和 AI 技能不进入包。此命令仅做本地打包，不触发发布。

在 Linux x86_64 的独立工作目录中解压。下列步骤先检查清单，再检查两个 SDK 进程的初始化和退出。替换宿主及 YAML 的绝对路径，保留宿主随包的动态库目录结构。

```bash
tar -xzf native-auto-test.tar.gz
cd native-auto-test
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
bash scripts/run.sh --collect-only
export IM_CPP_HOST=/path/to/runner/bin/im_cpp_test
bash scripts/run.sh --config /path/to/environment.yaml --lanes 1 --check
```

联网运行前按授权加上具体用例选择器，移除 `--check`。默认使用 Allure CLI 生成报告，未安装时传入 `--no-report --no-open`，每次运行仍写出结果和原始日志。集成约定见[迁移说明](../docs/testing/linux-cpp.md#独立运行与迁移)。

### 在 Linux 构建和检查 SDK

需要完整的 252 个命令和 91 个事件映射时，用 [Linux 测试扩展](../im_cpp_test/qa/README.md) 构建配套的 SDK 和执行端。扩展调用真实 Core。下列命令在源码和完整依赖已就绪时可用。

```bash
make cpp-qa CORE_SOURCE=/path/to/emclient-linux EMCLIENT_DEPENDENCY_ROOT=/path/to/deps
export IM_CPP_HOST="$PWD/.local/cpp-qa/runner/bin/im_cpp_test"
make cpp-check ARGS='--config config/config.yaml --lanes 2 --sample-memory'
```

使用 SDK 团队的标准安装包时，可跳过扩展构建。标准版缺少 21 个命令和 4 个事件的测试入口。两种构建均不包含移动执行端。

需要 CMake 3.24+、Make、Clang、与发行包相同的 C++ 标准库、nlohmann-json 3.11+ 的 CMake 配置。使用 SDK 团队提供的**完整 Linux x86_64 安装前缀**，包含 `include/`、`EMClientConfig.cmake`、`libemclient_sdk.so`、`libaosl.so` 及其依赖。安装包采用 libc++ 时需安装 libc++ 和 libc++abi 开发包。只有源码、摘要或单独两个 so 无法构建本程序。

```bash
make cpp-build SDK_PREFIX=/path/to/emclient/install
cp -n config/env.yaml.template config/config.yaml
# 在本地配置获授权的测试环境，替换占位符
make cpp-check ARGS='--config config/config.yaml --lanes 2'
```

`cpp-check` 只初始化和关闭 SDK，校验进程数、角色及版本，无账号创建、登录或用例执行。默认宿主为 `.local/cpp-build/im_cpp_test`，可通过 `--host` 或 `IM_CPP_HOST` 指定已构建文件。缺少安装包时，见[独立的离线验证](../docs/testing/linux-cpp.md)。

### 在授权测试环境执行业务用例

以下命令会创建测试账号、登录 SDK，并按用例发送消息或改变业务数据。明确传入用例选择范围。未传选择器会运行默认业务集。

```bash
bash scripts/run.sh --config config/config.yaml --lanes 2 --retries 1 --no-open \
  tests/client/test_client.py::test_client_get_current_user \
  tests/chat/test_chat_crud.py::test_chat_send_and_received
```

- `make test-local ARGS='--config config/config.yaml --lanes 2 -q tests/chat --no-open'` 使用相同入口。可传文件、完整 nodeid、`-k`、`-m` 等 pytest 参数。参数化 ID 要加引号。
- 默认实时显示 pytest 的逐条结果。即便命令带 `-q`，也能看到 `[lane0 attempt1] tests/chat/…::test_… PASSED [ 25%]`。百分比按该组本轮计算。失败重试显示在 `attempt2` 等后续轮次中，最终以合并汇总为准。
- `--pytest-output full` 实时显示完整 pytest 输出，包括失败详情。需要同时查看用例内的 print 时可加 `-s`。完整输出和本地日志可能包含敏感信息，请勿直接分享。`--pytest-output log` 仅将 pytest 输出写入日志，终端保留启动信息与最终汇总。三种模式均保留 `lane*/attempt*.log`，可加 `--color=yes` 显式启用颜色。
- `--lanes N` 将实际收集的 nodeid 轮流分给最多 N 组，每组两个 SDK 进程，独立数据目录、设备 ID、回环端口、随机 topic 和三个账号。同组用例串行，重试只选本组失败或出错的 ID，复用该组账号和进程。为保证标识一致，所有轮次固定 `PYTHONHASHSEED=0`。
- 传入 `--sample-memory` 后，控制器每 4 秒读取同一批 SDK 进程的 PSS 和 RSS。汇总在 `run.json` 的 `memory`，分进程样本在 `memory.jsonl`，单位 KiB。PSS 分摊共享内存。采样最大值可能低于实际峰值。Python、系统及虚拟机额外开销另算。
- `run.json` 的 `testSupport` 标明是否开启测试扩展，`offline` 标明是否离线。每个设备的 `eventCounts` 统计实际收到的回调，`missingLocalMessages` 记录本地未找到消息时的幂等处理次数。退出聊天室和下载群共享文件的同步响应只表示已受理，核对 `nativeCompletionCodes` 中的实际完成码，详情见[验收说明](../docs/testing/linux-cpp.md)。
- 含 REST 凭据时，仅清理本次确认创建的账号。显式 `KEEP_TEST_USERS=1` 可保留。缺少 REST 凭据时，改用 SDK 开放注册，注册的账号需要另行清理。被中断后检查 `lane*.accounts.json` 的 `owned` 列表。不要把私有配置、SDK 日志或报告加入版本库。
- 联网任务必须在环境 YAML 的 `app.sdk.user_login_password` 中配置测试账号密码。注册、初次登录、切换用户、重登及失败重跑共用该值。数字开头或含前导零的密码请用引号包住。仅收集用例或执行 `--check` 无需密码。
- 配置优先级为 `--config`、`IM_TEST_CONFIG`、`config/config.yaml`。连接超时取自 `--bridge-config`、`IM_BRIDGE_CONFIG` 或 `config/bridge.yaml`，地址和 topic 由执行器生成。
- `app.sdk.enable_auto_sync_contacts` 默认关闭，和移动测试应用一致。需要验证登录时的 `onFriendStartSync` 和 `onFriendSyncFinished` 时，单独打开并在报告注明。启动时会核对该设置。
- 两个 MSYNC 主机都空时，SDK 通过 DNS 发现服务，按下发策略选择连接。两个端口也要留空，`sdk.rest_host` 可留空或与 `server.base_url` 一致。此模式下 `msync.use_ssl=1` 需要配套 QA 构建，握手会校验 `dnsTls`。填了主机时按 `protocol` 使用单一 TCP 或 WebSocket 地址，TLS 取 `msync.use_ssl`，SDK REST 取 `sdk.rest_host` 或 `server.base_url`。REST 地址须带协议且不含路径。
- 支持共享配置的 `enable_lz4` 与 `compress_algorimth` 两组参数，分别为 `0 / COMPRESS_ZLIB` 和 `1 / COMPRESS_NONE`。与移动端一致，实际压缩由 Core 协商。不能据此验证指定算法或自定义 DataSync 通道。
- 每次启动创建 `out/cpp/<运行ID>/`。查看 `run.json`、`lane*.nodeids`、`lane*.result.json`、`lane*/attempt*.log` 及 `allure-results/`。进程异常、未适配命令、未报告用例或账号清理失败均以非零状态退出。最终结论要同时核对运行状态和报告。
- 有 Allure CLI 时默认生成并打开报告，`--no-open` 只生成，`--no-report` 只存原始结果。`--attempt-html` 另存每轮 pytest HTML。可在 run 目录下执行 `allure serve -h 127.0.0.1 allure-results`。

### macOS 用 Podman 查看 pytest 实时输出

以下示例使用本地验证过的 Linux x86_64 镜像和 4.27.0 QA 执行包。先进入 `native-auto-test`。假设 `.local/cpp-lite-qa/runner/` 下有配套的 `bin/im_cpp_test` 和 `lib/`。如果使用 `make cpp-qa` 的默认产物，请将下方路径换为 `.local/cpp-qa/runner`。迁移后请重新定义一次函数，旧终端仍会引用之前的技能目录。

```bash
if [ "$(podman machine inspect podman-machine-default --format '{{.State}}')" != running ]; then
  podman machine start podman-machine-default
fi
mkdir -p out/cpp

run_cpp_test() {
  local cfg="${CPP_TEST_YAML:-lite-test.yaml}"
  podman run --rm --pull=never --platform linux/amd64 \
    -v "$PWD:/project/native-auto-test:ro" \
    -v "$PWD/out/cpp:/project/native-auto-test/out/cpp:rw" \
    -v "$PWD/../im_flutter_test/assets/media:/project/im_flutter_test/assets/media:ro" \
    -w /project/native-auto-test \
    -e PYTHON=python3 -e PYTHONDONTWRITEBYTECODE=1 \
    -e IM_CPP_HOST=/project/native-auto-test/.local/cpp-lite-qa/runner/bin/im_cpp_test \
    localhost/im-cpp-toolchain:bookworm-52b803d \
    bash scripts/run.sh --config "config/$cfg" \
    --retries 1 --sample-memory --no-report --no-open -q "$@"
}
```

下列全量命令任选一条。四组并行启动八个 SDK 进程，默认在 Lite 运行并仅重试失败和出错的用例一次。查看输出时无需另开终端。完整输出中可能出现帐号或请求内容，分享前先脱敏。

```bash
# 显示每条用例的 PASSED、FAILED、SKIPPED 等原始结果
run_cpp_test --lanes 4 --color=yes
# 包含 pytest 会话、失败堆栈和汇总
run_cpp_test --lanes 4 --pytest-output full --color=yes
# 同时实时显示用例中的 print()
run_cpp_test --lanes 4 --pytest-output full --color=yes -s
```

按范围在 NGI 复测时，一次性指定配置文件名。以下示例不重试，去掉 `--collect-only` 后才真正登录和执行业务。

```bash
CPP_TEST_YAML=ngi.yaml run_cpp_test --lanes 1 --retries 0 --collect-only \
  tests/chat/test_chat_reaction_fetch.py::test_chat_fetch_reaction_list_invalid_chat_type \
  tests/chatroom/test_chatroom_management_boundaries.py::test_chatroom_change_subject_too_long \
  tests/chatroom/test_chatroom_management_boundaries.py::test_chatroom_change_description_too_long
```

终端前缀 `[lane1 attempt2]` 表示第 1 号组第 2 轮，百分比仅对应本组本轮。查看最后的合并汇总了解重试后各用例的最终状态。容器退出后，在 Mac 进入本次 `out/cpp/<运行ID>` 目录，可用 `allure serve -h 127.0.0.1 allure-results` 打开报告。

## Cases 时间配置

在当前环境文件（默认 `config/config.yaml`，可通过 `IM_TEST_CONFIG` 指定）的 `app.case_timing` 中配置，单位统一为秒。例如：

```yaml
app:
  case_timing:
    step: 1.0             # 普通业务步骤；含回调验证到下次操作
    settle:
      offline: 3.0        # 退出后、重登前、重登后
      normal: 5.0         # 常规历史消息、群成员/配置稳定
      slow: 15.0          # 好友、reaction
    timeout:
      group:
        group_event: 30.0 # 可选：只调 Group 的群事件预算
```

按语义组织 `step / settle / timeout / observe / poll / drain / retry`；代码使用 `seconds('timeout.event', module='contact')`、`pause('step.interval', module='group')`。所有段统一优先级：**模块语义值 > 全局语义值 > 模块 default > 全局 default > 内置默认**。模块标量是模块 default 的简写；`step: 1` 等价于 `step: {interval: 1}`。未填字段无需补齐，59 个语义键及用途见 [时间配置词汇表](../docs/testing/case-timing-inventory.md)，模板见 `config/env.yaml.template`。

- 普通依赖步骤默认 1 秒，离线三个边界默认各 3 秒；已有较长专用等待保留。普通多步链路在回调验证完成到下一个依赖操作前同样等待 1 秒，同次操作的多个回调之间不额外暂停。历史命令、辅助函数和等待索引见 [依赖边界盘点](../docs/testing/case-dependency-audit.md)；当前执行数量以收集结果为准。
- `settle` 常用配置只需 offline/normal/slow 三项；父消息 `parent_message=5`、排序间距、30 秒缩略图完成稳定等待使用独立语义键，不随 normal/slow 改变。
- **迁移注意**：原文件/函数长键、`step.group` 等调用形式以及 `offline_before_login` 等别名已移除。旧 YAML 键报错；原 `*_SETTLE_SECONDS` 时间环境变量不再读取，统一改用 YAML。真实环境文件不会由迁移脚本自动改写。
- 登录后等待只暂停操作，不清空离线回调；事件匹配及业务断言不变。
- `step/settle/drain/retry` 可为 0；`timeout/observe/poll` 必须为有限正数，不接受布尔值、负数或非有限数。
- 优先修改具体语义值；宽泛 default 会影响该范围内未显式配置的预算。`poll.receive*` 是单次读取上限，`poll.interval/server_state/member_state` 是轮询 sleep；算法读取下限不开放配置。
- 业务时间戳、禁言期限、订阅 expiry 等不是执行等待，不随这些参数改变。
- `app.wait` 继续不消费；传输连接/响应超时仍配置在 `bridge.yaml`。改文件后重新启动 pytest。
- `pytest tests` 默认排除 tools；维护等待逻辑时可显式执行 `pytest tests/tools`。

## 协议和用例规范

- [Linux C++ 改造与验证记录](../docs/testing/linux-cpp.md)说明离线复现步骤、已知限制和真实 SDK 验收条件。用 `.venv/bin/python scripts/check_cpp_commands.py --json` 查看未接入的命令、用例引用位置和缺少的事件。
- [测试工作约定](AGENTS.md)列出常用入口。[用例规范](../docs/testing/case-authoring.md)规定业务断言。已有用例直接运行，未实现的 SDK 能力会明确报错。
- `src/cpp_runner/` 负责进程、账号、分片、重试和报告，`../im_cpp_test/` 对接 Desktop API 及可选测试扩展，`tests/tools/desktop/` 仅供离线契约测试。媒体用例复用仓库中的 `../im_flutter_test/assets/media/` 样本。
- 稳定命令和事件名称见 `src/sdk_api/cmd_keys.py`、`src/sdk_api/event_keys.py`。调试单个用例时可用 `CASES_DISCOVER=1`，验收时关闭发现模式。不要为了兼容缺失字段而放宽业务断言。

## 断言用法

- `assert_api.assert_success(resp)`：要求成功。
- `assert_api.assert_error(resp, code=..., description=...)`：要求失败并校验错误。
- `assert_api.assert_result_equals(resp, expected)`：`result == expected`。
- `assert_api.assert_result_matches(resp, key=value, ...)`：`result` 为 dict 且包含指定键值。

### 预期 JSON 比对（占位符 + 忽略时间戳）

- `assert_api.assert_response_matches(actual, expected, context=None, ignore_keys=None)`：用预期 JSON 与 actual 比对，**不一致时列出所有差异**。
- **占位符**：在 expected 里用 `{{key}}` 或 `{{path.to.key}}`，从 `context` 取值替换（如请求里的 userId 可带入预期）。
- **忽略字段**：时间戳等变化字段默认不参与比对（见 `response_match.DEFAULT_IGNORE_KEYS`）；可传 `ignore_keys` 追加。
- **比对规则**：只校验 expected 中出现的键；actual 多出的键不报错；列表按顺序逐项比对。

示例：

```python
# 请求参数已知，带入预期
context = {"userId": USER_B, "request": {"info": {"userId": USER_B}}}
assert_api.assert_response_matches(
    resp_add,
    expected={"manager": "ContactManager", "cmd": "addContact", "result": "{{userId}}"},
    context=context,
)
# 需额外忽略的 key
assert_api.assert_response_matches(actual, expected, ignore_keys={"requestId"})
```

```python
from src import gt, lt, ne, ge, le, eq
assert_api.assert_response_matches(
    resp_status,
    expected={
        "manager": "PresenceManager",
        "cmd": Cmd.fetchPresenceStatus.value,
        "result": [
            {
                "statusDescription": eq("online"),   # 等于字符串
                "publisher":         "{{publisher}}", # 占位符，同之前
                "lastTime":          gt(0),           # 大于 0
                "expiryTime":        gt(0),           # 大于 0
                "active":            ne(False),       # 不等于 false
            }
        ],
    },
    context={"publisher": USER_A},
    ignore_keys={"statusDetails"},
)
```

## 模块台账与导出

[模块台账](../docs/cases/) 按 API 记录覆盖和暂缓状态，[发版矩阵](../docs/coverage/) 按版本记录覆盖范围。运行 `.venv/bin/python scripts/gen_cases_table.py` 将业务函数表写入 `out/CASES_TABLE.zh.md`，安装可选依赖 openpyxl 时同时写入 Excel。函数表不含工具测试，不展开参数。执行清单以 `--collect-only` 输出为准。

运行 `make skills-validate` 检查技能元数据、文档链接和台账读取。目录约定见 [AGENTS.md](AGENTS.md)。

## 辅助工具

用 `make help` 查看本地命令。运行流程见 [im-flutter-run](../.agents/skills/im-flutter-run/SKILL.md)。[im-ws](../.agents/skills/im-ws/SKILL.md) 和 [im-contact-flow](../.agents/skills/im-contact-flow/SKILL.md) 使用 WebSocket，诊断时指定本次运行生成的 `IM_BRIDGE_CONFIG`，勿串用其他组的配置。[im-rest-users](../.agents/skills/im-rest-users/SKILL.md) 可单独管理已获授权的测试账号。
