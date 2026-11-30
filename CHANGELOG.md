# CHANGELOG

## 1.16.0-ohos

鸿蒙线发布版本 `1.16.0-ohos`（主包 `im_flutter_sdk` 按 Git tag 分发，实现包 `im_flutter_sdk_ohos` 发布到 pub.dev，两者版本号一致）。原生基线升级为 HarmonyOS `@easemob/chatsdk` 1.16.0（平版 native 4.26.1 开发基线），以 ohpm 版本号依赖接入。

**新增**（chatsdk 1.16.0 原生新增能力的 Dart 平版）

- `ChatClient.getConnectionState`：获取 SDK 与服务器的连接状态，新增枚举 `ChatConnectionState`（`disconnected` / `connecting` / `connected`，数值与原生 ordinal 对齐），可区分"连接中"状态；`isConnected` 自本版本起在文档中标记废弃；
- `ChatOptions.disconnectNotifyThreshold`：断开连接通知的时间阈值（秒），原生默认 `10`；小于等于 `0` 关闭断开通知平滑；为 `null` 时不下发，使用原生默认值；
- 断开通知平滑（原生行为）：可恢复错误（如网络波动）导致的断开按阈值延迟回调 `onDisconnected`，阈值内恢复连接则不通知；致命错误（如被踢下线）立即回调；
- `ChatConversation.markMessagesAsReadWithTimestamp`：将会话中时间戳不晚于指定时间的未读接收消息置为已读；本地操作，不发送已读回执，未读数相应扣减；
- `ChatOptions.usePushInBackground`：退后台且已绑定推送 token 时，SDK 延迟 10 秒主动断连，期间消息通过离线推送送达，回前台自动重连，默认关闭；
- 连接监听注册回放（原生行为）：`addConnectionListener` 注册时异步回放一次当前连接状态（已连接回调 `onConnected`；已登录未连接回调 `onDisconnected(NETWORK_ERROR)`）。

**HarmonyOS wrapper 平版**（`im_flutter_sdk_ohos`）

- `ClientWrapper` 新增 `getConnectionState` 路由（`isConnected` 保留）；`MethodKeys.ets` 由 `tool/check_method_keys.py --generate` 重新生成；
- `ConversationWrapper` 新增 `markMessagesAsReadWithTimestamp` 路由；
- `ChatOptionsHelper` 新增 `disconnectNotifyThreshold`、`usePushInBackground` 两个选项的下发；
- 连接监听注册回放与断开通知平滑为原生行为，wrapper 事件链路无需改动。

**修复**（随原生 1.16.0 获得）

- 修复流式消息后续分片未整表覆盖本地 ext 的问题；
- 修复聊天室跨登录会话 join/leave 竞态问题；
- 修复自动登录/重连时 host 列表耗尽直接登出的问题，改为刷新 DNS 退避重连（HIM-24079）。

**说明**

- 主包只声明 HarmonyOS 平台；Android/iOS 请使用 pub.dev 官方发布线（4.25.0 / 5.0.0）。
- `im_flutter_sdk_interface` / `im_flutter_sdk_android` / `im_flutter_sdk_ios` 为复用包，使用 pub.dev 已发布 **4.25.0**，**不发布新版本**。
