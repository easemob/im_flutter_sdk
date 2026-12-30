# Linux 测试扩展

这个目录用于在 Flutter 仓库验证 4.x Core。它给 Desktop Wrapper 增加测试入口，保留 Core 的联网、存储、错误和异步回调。标准版和测试扩展版都只在 Linux x86_64 运行。测试动态库的文件名是 `libemclient_qa_sdk.so`。它的消息和监听器布局与标准库有差异，测试宿主和测试库需要配套使用。

## 构建

在 Linux x86_64 安装 Git、Python 3.11、CMake 3.24 以上版本、Ninja、Clang、libc++、libc++abi、nlohmann-json 3.11 开发包、GNU tar 和 gzip。准备 [emclient-linux #2491](https://github.com/easemob/emclient-linux/pull/2491) 的 `52b803d60ab21a5f1d22569dd378b0ad676b50d1` 及完整 `EMCLIENT_DEPENDENCY_ROOT`。请使用区分大小写的 Linux 文件系统，保留源码中仅大小写不同的路径。

```bash
cd native-auto-test
make cpp-qa CORE_SOURCE=/path/to/emclient-linux \
  EMCLIENT_DEPENDENCY_ROOT=/path/to/linux-x86_64-deps QA_OUT=.local/cpp-qa
(cd .local/cpp-qa && sha256sum -c SHA256SUMS)
export IM_CPP_HOST="$PWD/.local/cpp-qa/runner/bin/im_cpp_test"
make cpp-check ARGS='--config config/config.yaml --lanes 2 --sample-memory'
```

每次构建选择一个新 `QA_OUT`，默认单任务，内存充足时可设置 `BUILD_JOBS=2`。输出的 `sdk.tar.gz` 用于编译，`runner.tar.gz` 含宿主、库和依赖许可证，解压后保留 `runner/bin` 与 `runner/lib` 的相对路径。运行还需要系统提供兼容的 libc++、libc++abi 和 glibc。检查 `ldd runner/bin/im_cpp_test` 和运行目录 `run.json` 的 `testSupport=true`、`offline=false`。私有 YAML、用例、媒体样本和 Python 环境仍由本仓库提供。

## 实现和升级

- `stage.py` 检查补丁涉及的每个文件的内容摘要，在新目录复制 `desktop/`，通过只读用途的链接引用 Core 输入目录。不要在暂存树中编辑这些链接指向的路径。补丁只改副本，输入变化会使暂存失败。
- `desktop.patch` 扩展消息、群、聊天室快照与回调，沿用 SDK 会话检查、队列和注销机制。测试构建允许 Core 接收一部分移动端边界参数。普通 Desktop 发送仍以登录用户为准。只有原始消息测试可另外提供发送人，Core 会校验其与登录用户的一致性。
- `test_support.cpp` 和 `core_operations.inc` 在 SDK 内部调真实 Core。组合消息下载只使用当前会话中最近解析出的消息对象。未知原生错误保留错误码。成功受理异步请求、收到回调、服务端实际完成和厂商推送送达是不同的验证点。
- `package.sh` 从新解压的测试 SDK 编译执行端，检查归档、动态库和摘要。不要将测试扩展 ABI 当作正式 SDK 发布。正式 SDK 发布时可以用 `make cpp-build SDK_PREFIX=...` 编译标准执行端。只有 SDK 已提供等价能力，才可逐项移除扩展并重验对应业务。
- 升级输入版本时逐项对比 Wrapper 与 Core，再更新摘要。先跑原生 CTest 及 `make cpp-contract CORE_SOURCE=/path/to/emclient-linux`，再用 `CPP_CONTRACT=.local/cpp-qa-contract CORE_SOURCE=.local/cpp-qa/source` 重跑扩展契约。两者的测试后端均只做离线验证。业务验证范围和报告见[执行说明](../../docs/testing/linux-cpp.md)。
