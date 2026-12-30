---
name: im-contact-flow
description: 在已授权的 Linux C++ 测试组内诊断好友关系、邀请、删除和黑名单操作。
---

# 好友流程

在与目标组相同的网络命名空间中进入 `native-auto-test/`。指定该组的 `IM_BRIDGE_CONFIG`，见 [连接说明](../im-ws/SKILL.md)。确认 A/B 已登录且为专用测试账号，避免干扰正在执行的用例。

- 建立好友关系用 `make contact-establish INITIATOR_DEVICE=deviceA PEER_DEVICE=deviceB USER_A=<A> USER_B=<B>`。
- 删除好友用 `make contact-delete INITIATOR_DEVICE=deviceA FRIEND_USER_ID=<B>`。需要保留会话时加 `KEEP_CONVERSATION=1`。
- 加入或移出黑名单用 `make contact-block DEVICE=deviceA USER_ID=<B>` 或 `make contact-unblock DEVICE=deviceA USER_ID=<B>`。

仅操作授权的关系，结束后核对恢复结果。业务用例优先复用[好友关系前置](../../../docs/testing/case-authoring.md)。
