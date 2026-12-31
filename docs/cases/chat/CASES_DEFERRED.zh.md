# Chat 模块 Cases 暂缓清单（按 API）

## 网关压缩专项 B-2

NGI 的 B-2 超时待真实环境复测。离线已覆盖仅含撤回 ID 的回调和错误 ID 拒绝路径，历史报告缺少接收端原始撤回事件，无法据此确认历史超时原因。

## fetchReactionDetailBatch 前置条件与稳定性

- [批量详情用例](CASES_RECORD.zh.md) 在 NGI 重试后全部通过。两次全量运行中，`test_batch_limit_one_vs_first_page[single]` 首轮均在消息准备阶段等待 `onMessagesDelivered` 超时。保留送达断言，超时原因待排查。
- SDK-15 通过服务端成员名单和 B 端收信确认群已就绪。此前 51 人建群时未收到 B 端自动入群回调，该回调的可靠性需单独验证。
- 4 人、51 人和注销场景共 5 条依赖 REST，缺少凭据会显式跳过。51 人场景需要群容量至少 51，额外创建 48 个临时账号。启用 `KEEP_TEST_USERS=1` 时保留账号并跳过注销用例。中断后检查同一运行目录下 `lane*.accounts.*.extra.json` 的 `owned`。

## modifyMessage / getMessage 离线编辑后读回

[HIM-25093](https://j1.private.easemob.com/browse/HIM-25093) 跟踪 C++ Core 4.27.0 非文本消息的编辑信息持久化问题。以下 5 条用例保留在 `tests/chat/test_chat_offline_message_extended_operations.py` 中，用 `pytest.mark.skip` 暂停执行。

- `test_chat_offline_custom_body_modified_after_recipient_relogin`
- `test_chat_offline_media_attributes_modified_after_recipient_relogin[file]`
- `test_chat_offline_media_attributes_modified_after_recipient_relogin[image]`
- `test_chat_offline_media_attributes_modified_after_recipient_relogin[video]`
- `test_chat_offline_media_attributes_modified_after_recipient_relogin[voice]`

接收方已经收到修改回调，按原消息 ID 查询时缺少 `operatorId`、`operatorTime` 和 `operatorCount`。待 Core 修复后，移除这两个函数的 `_skip_offline_edit` 标记，按原断言复测以上 5 项，确认清缓存后仍能读回三个字段。文本消息和其他离线用例照常运行。

## 历史暂缓记录

> 以前已删除的 skip / xfail 用例见同目录 `CASES_RECORD.zh.md` 的“已删除的 skip / xfail 用例”节。该历史清单不包含上述 5 个保留的用例。

— 说明
- 本文件仅记录暂缓实现、skip、环境阻塞项。
- 每条按 API 归类，并写明暂缓原因、前置条件、恢复条件。

## updateChatMessage
- 原因：`message` 对象入参，当前批次暂缓。
- 前置条件：message 对象构造与端侧语义稳定。
- 恢复条件：专项开启后补齐正常/异常并 strict 冻结。

## importMessages
- 原因：`message` 对象入参，当前批次暂缓。
- 前置条件：同上。
- 恢复条件：同上。

## translateMessage
- 已覆盖：空语言、不支持语言、自定义消息、支持语言列表结构，以及带 `targetLanguages` 的自动翻译发送/接收结果。
- 自动翻译现状：当前 AppKey 已开启该能力；发送方和接收方均返回 `targetLanguages=[zh-Hans]` 及非空 `translations`，旧环境 `1113 Failed to translate the message` 不再作为预期。
- 未覆盖：显式调用 `translateMessage` 后得到非空正常翻译结果。
- 当前现象：`test_chat_translate_message_basic` 的显式调用仍返回空 `translations`；由于同一环境自动翻译已成功，不能继续笼统归因于 AppKey 总翻译开关未开启。
- 恢复条件：单独确认显式翻译接口的消息状态、源/目标语言和服务配置后，采集真实非空结果并收紧 strict 断言。

## ackGroupMessageRead / asyncFetchGroupAcks
- 原因：群组语义链路，当前批次暂缓。
- 前置条件：群组专项启用。
- 恢复条件：按群组前置补齐。

## ChatThread 归档位置
- ChatThread API 已具备群父消息前置和双设备链路，相关 cases 已迁移到
  `tests/group/test_group_chat_thread_remaining_api_coverage.py`、
  `tests/group/test_group_chat_thread_user_removed.py`，不再作为 Chat 模块暂缓项维护。

## resendMessage
- 原因：依赖失败消息前置构造，暂缓。
- 前置条件：可稳定构造失败消息。
- 恢复条件：补齐正常/异常链路。

## searchChatMsgFromDB
- 原因：历史存在 MissingPlugin 风险。
- 前置条件：桥接能力稳定。
- 恢复条件：移除 skip 并 strict。

## 已标记 skip（关联 API）
- `downloadAttachment.invalid_id`、`downloadThumbnail.invalid_id`
  - 文件：`tests/chat/test_chat_crud.py`
  - 原因：`message` 对象入参 + MissingPlugin 风险。
- `removeMessagesFromServerWithMsgIds`（缺失必填）、`removeMessagesFromServerWithTs`（缺失必填）、`reportMessage`（缺失必填）
  - 文件：`tests/chat/test_chat_s2_server_ops.py`
  - 原因：当前端缺失必填路径可能返回 MissingPlugin（非被测端语义）。

## 第二批单聊边界补充
- `tests/chat/test_chat_message_types_and_delivery.py::test_chat_missing_cmd_message_delivery_ack`
  - 原因：CMD 仅收到 `onCmdMessagesReceived`，未收到 `onMessagesDelivered`。
- `tests/chat/test_chat_report_message_boundaries.py::test_chat_report_message_typed_success[*]`
  - 原因：位置/自定义实测返回 `501 Message contains illegal content`，CMD 返回 `500 message id is invalid`，当前没有稳定成功语义。
- `tests/chat/test_chat_conversation_marks_boundaries.py::test_chat_fetch_conversations_invalid_mark`
  - 原因：Android bridge 对 `mark=999` 抛 `ArrayIndexOutOfBoundsException` 原始异常，无稳定业务 envelope。
- `tests/chat/test_chat_message_translation_boundaries.py::test_chat_translate_custom_message`
  - 原因：自定义消息翻译实测返回 `result={code:1,description:'General error'}`，按当前真实错误语义 strict；待后端支持自定义消息翻译后重新 discovery。
- `tests/chat/test_chat_message_translation_boundaries.py::test_chat_translate_message_unsupported_language`
  - 说明：当前端对不支持语言静默返回原消息、`targetLanguages=[]`、`translations={}`，已按兼容行为 strict，不视为翻译成功。

## 文档启用场景的功能开关与接口差异

- moderation 敏感词分支
  - 普通特殊字符的发送、接收和送达已 strict 覆盖。
  - 文档仅在 moderation 开启并命中敏感词时要求失败；当前 AppKey 未开启该能力，因此未将“未审核直接发送成功”当作审核功能预期。
  - 恢复条件：开启内容审核后提供可命中的测试词，再按真实审核错误和收发事件补充条件分支。
- Flutter 会话 API 与 Robot/WebIM 参数差异
  - `pinConversation` 公开 API 只有 `conversationId/isPinned`，没有 `conversationType`。
  - `addRemoteAndLocalConversationsMark` / `deleteRemoteAndLocalConversationsMark` 只有 `conversationIds/mark`，没有 `conversationType`。
  - `pinMessage` / `unpinMessage` 以消息 ID 操作，没有 Robot 模板中的额外 conversationType 参数。
  - 因此文档中仅改变 `conversationType` 的参数行无法在 Flutter 公共语义上独立映射；未向 generic bridge 塞入会被忽略的无效字段冒充覆盖。
- 类型消息举报
  - 位置/自定义实测返回 `501 Message contains illegal content`，CMD 返回 `500 message id is invalid`；这不是已知功能开关关闭态，但当前也没有成功语义。
  - 恢复条件：服务端确认这三类消息允许举报并提供可成功环境后重新 discovery；当前保持 skip，不把错误当成功预期。

## 当前环境阻塞

### 隔舱 TCP 消息 ACK 间歇超时

- 现象：`easemob-demo#qatest` 通过 `test.isolation.qa.easemob.com:4300` 发送消息时，SDK可登录、PROVISION、写出 `SYNC(meta)`，但部分时段连续两次未收到服务端消息 ACK，最终 `onMessageError(code=300, Server is unreachable)`。
- 与 case 的边界：同步 `sendMessage` 返回本地临时消息不代表服务端成功；case 必须等待匹配临时 msgId 的异步成功/错误终态。`300` 是发送前置环境失败，不是翻译、撤回、置顶业务预期。
- 2026-07-16 登录缓存修复后：类型消息 `from` 已稳定等于当天登录用户，不再出现旧用户导致的 `500 Message is invalid`；目标 custom translation case 曾完整通过，随后复跑才被 `300` 阻断。
- 恢复条件：隔舱 TCP 4300 上行能够稳定返回消息 ACK/server_id 后，复跑依赖新消息的 strict cases；无需开启业务功能开关。

### 第一批单聊基础消息补充
- `tests/chat/test_chat_message_types_and_delivery.py::test_chat_missing_cmd_message_delivery_ack`
  - 原因：已在 5556/5558 开启 `requireDeliveryAck=true`；文本和自定义消息收到 `onMessagesDelivered`，但 CMD 真实日志只收到 `onCmdMessagesReceived`，未收到送达事件。
  - 处理：不把“无事件”写成断言，case 暂时 skip。
  - 恢复条件：原生端/服务端明确 CMD 是否支持 delivery receipt，并能提供稳定真实事件后重新 discovery。
- `tests/chat/test_conversation_remaining_api_coverage.py::test_conversation_delete_local_and_server_messages_by_time_bridge_missing`
  - 原因：当前 Android direct cmd `conversationDeleteServerMessageWithTime` 返回 `MissingPluginException`，属于桥接缺口，不作为 SDK 业务预期。
  - 前置条件：桥接/native method 补齐。
  - 恢复条件：按补齐后的真实返回重新 discovery，并改为 strict 断言。

### 自定义消息交叉置顶与取消置顶

- `tests/chat/test_chat_typed_message_pin_flows.py::test_chat_typed_message_pin_and_cross_user_unpin[sender-custom-payload1]` 【对应已删除函数的历史记录】
- `tests/chat/test_chat_typed_message_pin_flows.py::test_chat_typed_message_pin_and_cross_user_unpin[receiver-custom-payload1]` 【对应已删除函数的历史记录】
  - 原因：用户提供的失败日志中，操作者端收到 `onMessagePinChanged`，与用例的无回调断言不一致；按用户要求暂缓这两条用例，不改写业务预期。
  - 处理：原先在 custom 参数行标记 `pytest.mark.skip`；按用户后续要求，现已在函数级标记 skip，包含 location 在内的全部参数化用例均跳过。
  - 恢复条件：用户确认恢复执行，并依据明确的置顶回调语义和真实事件重新验证后移除 skip。


## 用户指定跳过的失败用例

- `test_chat_offline_recipient_receives_message_pin_after_relogin`：按用户要求标记 skip，待确认后恢复。 【对应已删除函数的历史记录】
- `test_chat_offline_recipient_receives_message_unpin_after_relogin`：按用户要求标记 skip，待确认后恢复。 【对应已删除函数的历史记录】
- `test_chat_add_reaction_too_long_reaction`：按用户要求标记 skip，待确认后恢复。 【对应已删除函数的历史记录】
- `test_chat_typed_message_pin_and_cross_user_unpin`：按用户要求整个函数标记 skip，覆盖 sender/receiver × location/custom 共 4 条参数化用例，待确认后恢复。 【对应已删除函数的历史记录】
