import 'package:flutter/services.dart';
import 'package:im_flutter_sdk/im_flutter_sdk.dart';
import 'package:im_flutter_sdk/src/tools/chat_extension.dart';
import 'package:im_flutter_sdk/src/tools/chat_log.dart';

import 'package:im_flutter_sdk_interface/im_flutter_sdk_interface.dart'
    as platform_interface;

/// ~english
/// The chat manager class, responsible for sending and receiving messages, loading and deleting conversations, and downloading attachments.
///
/// The sample code for sending a text message:
///
/// ```dart
///    ChatMessage msg = ChatMessage.createTxtSendMessage(
///        targetId: toChatUsername, content: content);
///    await ChatClient.getInstance.chatManager.sendMessage(msg);
/// ```
/// ~end
///
/// ~chinese
/// 聊天管理类，该类负责管理会话（加载，删除等）、发送消息、下载消息附件等。
///
/// 比如，发送一条文本消息：
///
/// ```dart
///    ChatMessage msg = ChatMessage.createTxtSendMessage(
///        targetId: toChatUsername, content: content);
///    await ChatClient.getInstance.chatManager.sendMessage(msg);
/// ```
/// ~end
class ChatManager {
  final Map<String, ChatEventHandler> _eventHandlesMap = {};

  ChatManager() {
    platform_interface.Client.instance.chatManager.updateNativeHandler((
      MethodCall call,
    ) {
      ChatLog.d("${call.method}: arguments: ${call.arguments}");
      if (call.method == ChatMethodKeys.onMessagesReceived) {
        return _onMessagesReceived(call.arguments);
      } else if (call.method == ChatMethodKeys.onStreamMessagesReceived) {
        return _onStreamMessagesReceived(call.arguments);
      } else if (call.method == ChatMethodKeys.onCmdMessagesReceived) {
        return _onCmdMessagesReceived(call.arguments);
      } else if (call.method == ChatMethodKeys.onMessageReadReceipts) {
        return _onMessageReadReceipts(call.arguments);
      } else if (call.method == ChatMethodKeys.onMessagesDelivered) {
        return _onMessagesDelivered(call.arguments);
      } else if (call.method == ChatMethodKeys.onConversationUpdate) {
        return _onConversationsUpdate(call.arguments);
      } else if (call.method == ChatMethodKeys.onMessageReactionDidChange) {
        return _messageReactionDidChange(call.arguments);
      } else if (call.method == ChatMethodKeys.onReactionChangedV2) {
        return _onReactionChangedV2(call.arguments);
      } else if (call.method == ChatMethodKeys.onMessageContentChanged) {
        return _onMessageContentChanged(call.arguments);
      } else if (call.method == ChatMethodKeys.onMessagePinChanged) {
        return _onMessagePinChanged(call.arguments);
      } else if (call.method == ChatMethodKeys.onMessagesRecalledInfo) {
        return _onMessagesRecalledInfo(call.arguments);
      }
      return Future.value();
    });
  }
  Future<void> _onMessagesReceived(List messages) async {
    List<ChatMessage> messageList = [];
    for (var message in messages) {
      messageList.add(ChatMessage.fromJson(message));
    }

    for (var item in _eventHandlesMap.values) {
      item.onMessagesReceived?.call(messageList);
    }
  }

  Future<void> _onStreamMessagesReceived(List messages) async {
    List<ChatMessage> messageList = [];
    for (var message in messages) {
      messageList.add(ChatMessage.fromJson(message));
    }

    for (var item in _eventHandlesMap.values) {
      item.onStreamMessagesReceived?.call(messageList);
    }
  }

  Future<void> _onCmdMessagesReceived(List messages) async {
    List<ChatMessage> list = [];
    for (var message in messages) {
      list.add(ChatMessage.fromJson(message));
    }

    for (var item in _eventHandlesMap.values) {
      item.onCmdMessagesReceived?.call(list);
    }
  }

  Future<void> _onMessageReadReceipts(Map payload) async {
    final receipts = (payload['receipts'] as List? ?? const [])
        .map((item) => ChatMessageReadReceipt.fromJson(item))
        .toList();
    for (var item in _eventHandlesMap.values) {
      item.onMessageReadReceipts?.call(receipts);
    }
  }

  Future<void> _onMessagesDelivered(List messages) async {
    List<ChatMessage> list = [];
    for (var message in messages) {
      list.add(ChatMessage.fromJson(message));
    }

    for (var item in _eventHandlesMap.values) {
      item.onMessagesDelivered?.call(list);
    }
  }

  Future<void> _onMessagesRecalledInfo(List infos) async {
    List<RecallMessageInfo> list = [];
    for (var info in infos) {
      list.add(RecallMessageInfo.fromJson(info));
    }

    for (var item in _eventHandlesMap.values) {
      item.onMessagesRecalledInfo?.call(list);
    }
  }

  Future<void> _onConversationsUpdate(dynamic obj) async {
    for (var item in _eventHandlesMap.values) {
      item.onConversationsUpdate?.call();
    }
  }

  Future<void> _messageReactionDidChange(List reactionChangeList) async {
    List<ChatMessageReactionEvent> list = [];
    for (var reactionChange in reactionChangeList) {
      list.add(ChatMessageReactionEvent.fromJson(reactionChange));
    }

    for (var item in _eventHandlesMap.values) {
      item.onMessageReactionDidChange?.call(list);
    }
  }

  Future<void> _onReactionChangedV2(List reactionChangeList) async {
    List<ChatMessageReactionChangeV2> list = [];
    for (var reactionChange in reactionChangeList) {
      list.add(ChatMessageReactionChangeV2.fromJson(reactionChange));
    }

    for (var item in _eventHandlesMap.values) {
      item.onReactionChangedV2?.call(list);
    }
  }

  Future<void> _onMessageContentChanged(dynamic obj) async {
    ChatMessage msg = ChatMessage.fromJson(obj["message"]);
    String operator = obj["operator"] ?? "";
    int operationTime = obj["operationTime"] ?? 0;
    for (var item in _eventHandlesMap.values) {
      item.onMessageContentChanged?.call(msg, operator, operationTime);
    }
  }

  Future<void> _onMessagePinChanged(dynamic obj) async {
    String messageId = obj["msgId"] ?? "";
    String conversationId = obj["convId"] ?? "";
    MessagePinOperation pinOperation =
        MessagePinOperation.values[obj["pinOperation"]];
    MessagePinInfo pinInfo = MessagePinInfo.fromJson(obj["pinInfo"]);
    for (var item in _eventHandlesMap.values) {
      item.onMessagePinChanged?.call(
        messageId,
        conversationId,
        pinOperation,
        pinInfo,
      );
    }
  }

  /// ~english
  /// Adds the chat event handler. After calling this method, you can handle for chat event when they arrive.
  ///
  /// Param [identifier] The custom handler identifier, is used to find the corresponding handler.
  ///
  /// Param [handler] The handler for chat event. See [ChatEventHandler].
  /// ~end
  ///
  /// ~chinese
  /// 添加事件监听。
  ///
  /// Param [identifier] 事件监听对应的 ID。
  ///
  /// Param [handler] 事件监听. 请见 [ChatEventHandler].
  /// ~end
  void addEventHandler(String identifier, ChatEventHandler handler) {
    _eventHandlesMap[identifier] = handler;
  }

  /// ~english
  /// Remove the chat event handler.
  ///
  /// Param [identifier] The custom handler identifier.
  /// ~end
  ///
  /// ~chinese
  /// 移除事件监听。
  ///
  /// Param [identifier] 要移除监听对应的 ID。
  /// ~end
  void removeEventHandler(String identifier) {
    _eventHandlesMap.remove(identifier);
  }

  /// ~english
  /// Get the chat event handler.
  ///
  /// Param [identifier] The custom handler identifier.
  ///
  /// **Return** The chat event handler.
  /// ~end
  ///
  /// ~chinese
  /// 获取事件监听。
  ///
  /// Param [identifier] 要获取监听对应的 ID。
  ///
  /// **Return** 事件监听。
  /// ~end
  ChatEventHandler? getEventHandler(String identifier) {
    return _eventHandlesMap[identifier];
  }

  /// ~english
  /// Clear all chat event handlers.
  /// ~end
  ///
  /// ~chinese
  /// 清除所有事件监听。
  /// ~end
  void clearEventHandlers() {
    _eventHandlesMap.clear();
  }

  /// ~english
  /// Adds a message status listener.
  ///
  /// Param [identifier] The ID of the message status listener. The ID is required when you delete a message status listener.
  ///
  /// Param [event] The message status event.
  /// ~end
  ///
  /// ~chinese
  /// 添加消息状态监听。
  ///
  /// Param [identifier] 消息状态监听 ID, 删除监听时需提供。
  ///
  /// Param [event] 消息状态事件。
  /// ~end
  void addMessageEvent(String identifier, ChatMessageEvent event) {
    MessageCallBackManager.getInstance.addMessageEvent(identifier, event);
  }

  /// ~english
  /// Removes a message status listener.
  ///
  /// Param [identifier] The ID of the message status listener. The ID is set when you add a message status listener.
  /// ~end
  ///
  /// ~chinese
  /// 移除消息状态监听。
  ///
  /// Param [identifier] 消息状态监听 ID, 在添加时设置。
  /// ~end
  void removeMessageEvent(String identifier) {
    MessageCallBackManager.getInstance.removeMessageEvent(identifier);
  }

  /// ~english
  /// Clears all message status listeners.
  /// ~end
  ///
  /// ~chinese
  /// 清空所有消息状态监听。
  /// ~end
  void clearMessageEvent() {
    MessageCallBackManager.getInstance.clearAllMessageEvents();
  }

  /// ~english
  /// Sends a message.
  ///
  /// **Note**
  /// For attachment messages such as voice, image, or video messages, the SDK automatically uploads the attachment.
  /// You can set whether to upload the attachment to the chat sever using [ChatOptions.serverTransfer].
  ///
  /// To listen for the status of sending messages, call [ChatManager.addMessageEvent].
  ///
  /// For a multi-body message (see [ChatMessage.bodies]), the SDK uploads the attachments of all bodies. The upload progress reported by [ChatMessageEvent.onProgress] is aggregated at the message level, weighted by the file size of each attachment, and ranges from 0 to 100.
  ///
  /// Param [message] The message object to be sent: [ChatMessage].
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 发消息
  ///
  /// **Note**
  /// 对于语音、图片、视频等附件消息，SDK会自动上传附件。
  /// 可以使用 [ChatOptions.serverTransfer] 设置是否将附件上传到聊天服务器。
  ///
  /// 添加发送状态监听使用 [ChatManager.addMessageEvent].
  ///
  /// 对于多消息体消息（详见 [ChatMessage.bodies]），SDK 会上传所有消息体的附件。[ChatMessageEvent.onProgress] 回调的上传进度为消息级聚合，按各附件的文件大小加权，取值范围为 0-100。
  ///
  /// Param [message] 需要发送的消息 [ChatMessage].
  ///
  /// **Throws** 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<ChatMessage> sendMessage(ChatMessage message) async {
    try {
      message.status = MessageStatus.PROGRESS;
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.sendMessage, message.toJson());
      ChatError.hasErrorFromResult(result);
      ChatMessage msg = ChatMessage.fromJson(
        result[ChatMethodKeys.sendMessage],
      );
      message.from = msg.from;
      message.to = msg.to;
      message.status = msg.status;
      return message;
    } catch (e) {
      message.status = MessageStatus.FAIL;
      rethrow;
    }
  }

  /// ~english
  /// Resends a message.
  ///
  /// Param [message] The message object to be resent: [ChatMessage].
  /// ~end
  ///
  /// ~chinese
  /// 重发消息。
  ///
  /// Param [message] 需要重发的消息。
  ///
  /// **Throws** 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<ChatMessage> resendMessage(ChatMessage message) async {
    try {
      message.status = MessageStatus.PROGRESS;
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.resendMessage, message.toJson());
      ChatError.hasErrorFromResult(result);
      ChatMessage msg = ChatMessage.fromJson(
        result[ChatMethodKeys.resendMessage],
      );
      message.from = msg.from;
      message.to = msg.to;
      message.status = msg.status;
      return message;
    } catch (e) {
      message.status = MessageStatus.FAIL;
      rethrow;
    }
  }

  /// ~english
  /// Sends read receipts for up to 50 messages in the same conversation.
  /// ~end
  ///
  /// ~chinese
  /// 批量发送同一会话中最多 50 条消息的已读回执。
  /// ~end
  Future<void> sendMessageReadReceipts(List<ChatMessage> messages) async {
    final req = {'msgIds': messages.map((e) => e.msgId).toList()};
    final result = await platform_interface.Client.instance.chatManager
        .callNativeMethod(ChatMethodKeys.sendMessageReadReceipts, req);
    ChatError.hasErrorFromResult(result);
  }

  /// ~english
  /// Clears the unread count of a conversation without sending read receipts.
  /// ~end
  ///
  /// ~chinese
  /// 清除指定会话未读数，但不发送消息已读回执。
  /// ~end
  Future<void> clearConversationUnreadMessageCount(
    String conversationId,
  ) async {
    final result = await platform_interface.Client.instance.chatManager
        .callNativeMethod(ChatMethodKeys.clearConversationUnreadMessageCount, {
      'conversationId': conversationId,
    });
    ChatError.hasErrorFromResult(result);
  }

  /// ~english
  /// Clears the unread count of all conversations.
  /// ~end
  ///
  /// ~chinese
  /// 清除全部会话的未读数。
  /// ~end
  Future<void> clearAllConversationUnreadMessageCount() async {
    final result =
        await platform_interface.Client.instance.chatManager.callNativeMethod(
      ChatMethodKeys.clearAllConversationUnreadMessageCount,
    );
    ChatError.hasErrorFromResult(result);
  }

  /// ~english
  /// Gets read-receipt summaries for up to 20 group messages in one conversation.
  /// ~end
  ///
  /// ~chinese
  /// 获取同一会话中最多 20 条群消息的已读回执汇总。
  /// ~end
  Future<List<ChatMessageReadReceipt>> getGroupMessageReadReceipts(
    List<ChatMessage> messages,
  ) async {
    final result = await platform_interface.Client.instance.chatManager
        .callNativeMethod(ChatMethodKeys.getGroupMessageReadReceipts, {
      'msgIds': messages.map((e) => e.msgId).toList(),
    });
    ChatError.hasErrorFromResult(result);
    return (result[ChatMethodKeys.getGroupMessageReadReceipts] as List? ??
            const [])
        .map((item) => ChatMessageReadReceipt.fromJson(item))
        .toList();
  }

  /// ~english
  /// Gets group-message read-receipt details with pagination.
  ///
  /// The [ChatCursorResult.totalCount] field is available only on iOS.
  /// ~end
  ///
  /// ~chinese
  /// 分页获取群消息已读回执详情。
  ///
  /// 返回结果中的 [ChatCursorResult.totalCount] 字段仅在 iOS 平台可用。
  /// ~end
  Future<ChatCursorResult<ChatGroupReadReceipt>> fetchGroupMessageReadReceipts(
    String messageId,
    String groupId, {
    String cursor = '',
    int pageSize = 20,
  }) async {
    final result = await platform_interface.Client.instance.chatManager
        .callNativeMethod(ChatMethodKeys.fetchGroupMessageReadReceipts, {
      'messageId': messageId,
      'groupId': groupId,
      'cursor': cursor,
      'pageSize': pageSize,
    });
    ChatError.hasErrorFromResult(result);
    return ChatCursorResult<ChatGroupReadReceipt>.fromJson(
      result[ChatMethodKeys.fetchGroupMessageReadReceipts],
      dataItemCallback: (item) => ChatGroupReadReceipt.fromJson(item),
    );
  }

  /// ~english
  /// Recalls the sent message.
  ///
  /// Param [messageId] The message ID.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 撤回发送成功的消息。
  ///
  /// Param [messageId] 消息 ID。
  ///
  /// **Throws** 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<void> recallMessage(String messageId, {String? ext}) async {
    try {
      Map req = {"msgId": messageId};
      req.putIfNotNull('ext', ext);
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.recallMessage, req);
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Loads a message from the local database by message ID.
  ///
  /// Param [messageId] The message ID.
  ///
  /// **Return** The message object specified by the message ID. Returns null if the message does not exist.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 从本地数据库获取指定 ID 的消息对象。
  ///
  /// Param [messageId] 消息 ID。
  ///
  /// **Return** 根据指定 ID 获取的消息对象，如果消息不存在会返回空值。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<ChatMessage?> loadMessage(String messageId) async {
    try {
      Map req = {"msgId": messageId};
      Map<String, dynamic> result = await platform_interface
          .Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.getMessage, req);
      ChatError.hasErrorFromResult(result);
      if (result.containsKey(ChatMethodKeys.getMessage)) {
        return ChatMessage.fromJson(result[ChatMethodKeys.getMessage]);
      } else {
        return null;
      }
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Loads messages from the local database by message IDs.
  ///
  /// Param [messageIds] The list of message IDs.
  ///
  /// Param [conversationId] The conversation ID.
  ///
  /// **Return** The list of message objects specified by the message IDs.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 根据消息 ID 列表从本地数据库加载消息。
  ///
  /// Param [messageIds] 消息 ID 列表。
  ///
  /// Param [conversationId] 会话 ID。
  ///
  /// **Return** 根据消息 ID 列表获取的消息对象列表。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<List<ChatMessage>> loadMessagesWithIds(
    List<String> messageIds,
    String conversationId,
  ) async {
    try {
      Map req = {"messageIds": messageIds, "conversationId": conversationId};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.loadMessagesWithIds, req);
      ChatError.hasErrorFromResult(result);
      List<ChatMessage> messageList = [];
      if (result.containsKey(ChatMethodKeys.loadMessagesWithIds)) {
        List messages = result[ChatMethodKeys.loadMessagesWithIds];
        for (var message in messages) {
          messageList.add(ChatMessage.fromJson(message));
        }
      }
      return messageList;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets the conversation by conversation ID and conversation type.
  ///
  /// Param [conversationId] The conversation ID.
  ///
  /// Param [type] The conversation type: [ChatConversationType].
  ///
  /// Param [createIfNeed] Whether to create the conversation if the conversation is not found:
  /// - (Default) `true`: Yes.
  /// - `false`: No.
  ///
  /// **Return** The conversation object found according to the conversation ID and type. The SDK returns null if the conversation is not found.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 根据指定会话 ID 和会话类型获取会话对象。
  ///
  /// 没有找到会返回空值。
  ///
  /// Param [conversationId] 会话 ID。
  ///
  /// Param [type] 会话类型，详见 [ChatConversationType]。
  ///
  /// Param [createIfNeed] 没找到相应会话时是否自动创建。
  ///   - （默认）`true` 表示自动创建会话。
  ///   - `false` 表示不创建会话。
  ///
  ///
  /// **Return**  根据指定 ID 以及会话类型找到的会话对象，如果没有找到会返回空值。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<ChatConversation?> getConversation(
    String conversationId, {
    ChatConversationType type = ChatConversationType.Chat,
    bool createIfNeed = true,
  }) async {
    try {
      Map req = {
        "convId": conversationId,
        "type": type.index,
        "createIfNeed": createIfNeed,
      };
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.getConversation, req);
      ChatError.hasErrorFromResult(result);
      if (result.containsKey(ChatMethodKeys.getConversation)) {
        return ChatConversation.fromJson(
          result[ChatMethodKeys.getConversation],
        );
      } else {
        return null;
      }
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets the thread conversation by thread ID.
  ///
  /// Param [threadId] The thread ID.
  ///
  /// **Return** The conversation object.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 根据 thread ID 获取 thread 会话。
  ///
  /// Param [threadId] Thread ID.
  ///
  /// **Return** 会话对象.
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<ChatConversation?> getThreadConversation(String threadId) async {
    try {
      Map req = {"convId": threadId};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.getThreadConversation, req);
      ChatError.hasErrorFromResult(result);
      if (result.containsKey(ChatMethodKeys.getThreadConversation)) {
        return ChatConversation.fromJson(
          result[ChatMethodKeys.getThreadConversation],
        );
      } else {
        return null;
      }
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets the count of the unread messages.
  ///
  /// Chat rooms and conversations with do-not-disturb enabled are excluded from the statistics.
  ///
  /// **Return** The count of the unread messages.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 获取未读消息数。
  ///
  /// 该统计不包含聊天室和已设置免打扰的会话。
  ///
  /// **Return** 未读消息数。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<int> getUnreadMessageCount() async {
    try {
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.getUnreadMessageCount);
      int ret = 0;
      ChatError.hasErrorFromResult(result);
      if (result.containsKey(ChatMethodKeys.getUnreadMessageCount)) {
        ret = result[ChatMethodKeys.getUnreadMessageCount] as int;
      }
      return ret;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Updates the local message.
  ///
  /// The message will be updated both in the cache and local database.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 更新本地消息。
  ///
  /// 会同时更新本地内存和数据库。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<void> updateMessage(ChatMessage message) async {
    try {
      Map req = {"message": message.toJson()};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.updateChatMessage, req);
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Imports messages to the local database.
  ///
  /// Before importing, ensure that the sender or recipient of the message is the current user.
  ///
  /// It is recommended that you import at most 1,000 messages each time.
  ///
  /// Param [messages] The message list.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 将消息导入本地数据库。
  ///
  /// 只能将当前用户发送或接收的消息导入本地数据库。
  /// 已经对函数做过速度优化，推荐一次导入 1,000 条以内的数据。
  ///
  /// Param [messages] 需要导入数据库的消息。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<void> importMessages(List<ChatMessage> messages) async {
    try {
      List<Map> list = [];
      for (var element in messages) {
        list.add(element.toJson());
      }
      Map req = {"messages": list};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.importMessages, req);
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Downloads the attachment files from the server.
  ///
  /// You can call the method again if the attachment download fails.
  ///
  /// For a multi-body message (see [ChatMessage.bodies]), this method applies to bodies of the following types: image, video, voice (treated as a regular attachment), file, and combine. Bodies of other types are silently skipped and are not treated as failures. If the message contains no body of an applicable type, the request succeeds without downloading anything.
  ///
  /// The download progress reported by [ChatMessageEvent.onProgress] is aggregated at the message level, weighted by the file size of each attachment, and ranges from 0 to 100.
  ///
  /// The download result is reported once for the whole request; if any attachment fails to download, the request fails immediately.
  ///
  /// Param [message] The message with the attachment that is to be downloaded.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 下载消息的附件。
  ///
  /// 若附件自动下载失败，也可以调用此方法下载。
  ///
  /// 对于多消息体消息（详见 [ChatMessage.bodies]），该方法适用于以下类型的消息体：图片、视频、语音（按普通附件处理）、文件和合并消息。其他类型的消息体会被静默跳过，不视为失败。如果消息不包含任何适用类型的消息体，请求直接成功，不进行实际下载。
  ///
  /// [ChatMessageEvent.onProgress] 回调的下载进度为消息级聚合，按各附件的文件大小加权，取值范围为 0-100。
  ///
  /// 下载结果按请求回调一次；任一附件下载失败，整个请求立即失败。
  ///
  /// Param [message] 要下载附件的消息。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<void> downloadAttachment(ChatMessage message) async {
    try {
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.downloadAttachment, {
        "message": message.toJson(),
      });
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Downloads the thumbnail if the message has not been downloaded before or if the download fails.
  ///
  /// For a multi-body message (see [ChatMessage.bodies]), this method downloads the thumbnails of image and video bodies. Bodies of other types are silently skipped and are not treated as failures. If the message contains no image or video body, the request succeeds without downloading anything.
  ///
  /// The download progress reported by [ChatMessageEvent.onProgress] is aggregated at the message level, weighted by the file size of each attachment, and ranges from 0 to 100.
  ///
  /// The download result is reported once for the whole request; if any thumbnail fails to download, the request fails immediately.
  ///
  /// Param [message] The message object.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 下载消息的缩略图。
  ///
  /// 对于多消息体消息（详见 [ChatMessage.bodies]），该方法下载图片和视频消息体的缩略图。其他类型的消息体会被静默跳过，不视为失败。如果消息不包含图片或视频消息体，请求直接成功，不进行实际下载。
  ///
  /// [ChatMessageEvent.onProgress] 回调的下载进度为消息级聚合，按各附件的文件大小加权，取值范围为 0-100。
  ///
  /// 下载结果按请求回调一次；任一缩略图下载失败，整个请求立即失败。
  ///
  /// Param [message] 要下载缩略图的消息，一般图片消息和视频消息有缩略图。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<void> downloadThumbnail(ChatMessage message) async {
    try {
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.downloadThumbnail, {
        "message": message.toJson(),
      });
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Downloads the attachment files from the server.
  ///
  /// You can call the method again if the attachment download fails.
  ///
  /// Param [message] The message with the attachment that is to be downloaded.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 下载消息的附件。
  ///
  /// 若附件自动下载失败，也可以调用此方法下载。
  ///
  /// Param [message] 要下载附件的消息。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<void> downloadMessageAttachmentInCombine(ChatMessage message) async {
    try {
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.downloadMessageAttachmentInCombine, {
        "message": message.toJson(),
      });
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Downloads the thumbnail if the message has not been downloaded before or if the download fails.
  ///
  /// Param [message] The message object.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 下载消息的缩略图。
  ///
  /// Param [message] 要下载缩略图的消息，一般图片消息和视频消息有缩略图。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<void> downloadMessageThumbnailInCombine(ChatMessage message) async {
    try {
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.downloadMessageThumbnailInCombine, {
        "message": message.toJson(),
      });
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets all conversations from the local database.
  ///
  /// Conversations will be first loaded from the cache. If no conversation is found, the SDK loads from the local database.
  ///
  /// Param [isSort] Whether to sort the conversations. Defaults to `true`.
  /// Pinned conversations come first, followed by unpinned conversations, in descending order of the latest message timestamp.
  /// If `false`, the order is unspecified.
  ///
  /// **Return** All the conversations from the cache or local database.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 获取本地数据库中所有会话。
  ///
  /// 会先从内存中获取，如果没有会从本地数据库获取。
  ///
  /// Param [isSort] 是否对会话排序，默认为 `true`。
  /// 按最近一条消息的时间戳倒序返回会话，置顶会话在前，非置顶会话在后。
  /// 为 `false` 时不保证会话顺序。
  ///
  /// **Return**  返回获取的会话。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  // 5.1.0
  Future<List<ChatConversation>> loadAllConversations({
    bool isSort = true,
  }) async {
    try {
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.loadAllConversations, {
        'isSort': isSort,
      });
      ChatError.hasErrorFromResult(result);
      List<ChatConversation> conversationList = [];
      result[ChatMethodKeys.loadAllConversations]?.forEach((element) {
        conversationList.add(ChatConversation.fromJson(element));
      });
      return conversationList;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets conversations from the local database with pagination.
  ///
  /// Set [ChatOptions.autoLoadConversations] to `false` before SDK initialization.
  /// Conversations are ordered by pinned state, the server timestamp of the latest
  /// message, and the case-insensitive conversation ID, all in descending order.
  ///
  /// Param [cursor] The cursor returned by the previous page. Omit it or pass an
  /// empty string for the first page. An empty returned cursor means the last page.
  /// Param [pageSize] The number of conversations per page, from 1 to 100. Defaults to 20.
  ///
  /// **Return** The conversations and the cursor for the next page.
  /// **Throws** A [ChatError] from the native SDK. An invalid cursor returns code 110.
  /// ~end
  ///
  /// ~chinese
  /// 分页从本地数据库获取会话。
  ///
  /// 调用前需在 SDK 初始化时将 [ChatOptions.autoLoadConversations] 设置为 `false`。
  /// 会话依次按置顶状态、最新一条消息的服务器时间、会话 ID（不区分大小写）降序返回。
  ///
  /// Param [cursor] 上一页返回的游标。不传或传空字符串时获取第一页，返回的游标为空字符串表示最后一页。
  /// Param [pageSize] 每页会话数，取值范围为 1–100，默认为 20。
  ///
  /// **Return** 会话列表及下一页游标。
  /// **Throws** 原生 SDK 返回的 [ChatError]。无效游标返回错误码 110。
  /// ~end
  // 5.1.0
  Future<ChatCursorResult<ChatConversation>> getConversationsFromDB({
    String? cursor,
    int pageSize = 20,
  }) async {
    Map request = {'pageSize': pageSize};
    request.putIfNotNull('cursor', cursor);
    Map result = await platform_interface.Client.instance.chatManager
        .callNativeMethod(ChatMethodKeys.getConversationsFromDB, request);
    ChatError.hasErrorFromResult(result);
    return ChatCursorResult<ChatConversation>.fromJson(
      result[ChatMethodKeys.getConversationsFromDB],
      dataItemCallback: (value) => ChatConversation.fromJson(value),
    );
  }

  /// ~english
  /// Unidirectionally removes historical message by message ID from the server.
  ///
  /// Param [conversationId] The conversation ID.
  ///
  /// Param [type] The conversation type.
  ///
  /// Param [msgIds] The list of IDs of messages to be removed.
  /// ~end
  ///
  /// ~chinese
  /// 根据消息ID 单向删除服务器会话中的消息和本地消息。
  ///
  /// Param [conversationId] 会话 ID。
  ///
  /// Param [type] 会话类型。
  ///
  /// Param [msgIds] 需要删除的消息 ID。
  /// ~end
  Future<void> deleteRemoteMessagesWithIds({
    required String conversationId,
    required ChatConversationType type,
    required List<String> msgIds,
  }) async {
    try {
      Map request = {
        "convId": conversationId,
        "type": type.index,
        "msgIds": msgIds,
      };
      Map result =
          await platform_interface.Client.instance.chatManager.callNativeMethod(
        ChatMethodKeys.removeMessagesFromServerWithMsgIds,
        request,
      );
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Unidirectionally removes historical message by timestamp from the server.
  ///
  /// Param [conversationId] The conversation ID.
  ///
  /// Param [type] The conversation type.
  ///
  /// Param [timestamp] The UNIX timestamp in millisecond. Messages with a timestamp smaller than the specified one will be removed.
  /// ~end
  ///
  /// ~chinese
  /// 根据时间 单向删除服务器会话中的消息和本地消息。
  /// Param [conversationId] 会话 ID。
  ///
  /// Param [type] 会话类型。
  ///
  /// Param [timestamp] 以毫秒为单位的UNIX时间戳。时间戳小于指定时间戳的消息将被删除。
  /// ~end

  Future<void> deleteRemoteMessagesBefore({
    required String conversationId,
    required ChatConversationType type,
    required int timestamp,
  }) async {
    try {
      Map request = {
        "convId": conversationId,
        "type": type.index,
        "timestamp": timestamp,
      };
      Map result =
          await platform_interface.Client.instance.chatManager.callNativeMethod(
        ChatMethodKeys.removeMessagesFromServerWithTs,
        request,
      );
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Deletes a conversation and its related messages from the local database.
  ///
  /// If you set [deleteMessages] to `true`, the local historical messages are deleted when the conversation is deleted.
  ///
  /// Param [conversationId] The conversation ID.
  ///
  /// Param [deleteMessages] Whether to delete the historical messages when deleting the conversation.
  /// - `true`: (default) Yes.
  /// - `false`: No.
  ///
  /// **Return** Whether the conversation is successfully deleted.
  /// - `true`: Yes;
  /// - `false`: No.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 删除本地会话。
  ///
  /// Param [deleteMessages] 删除会话时是否同时删除本地的聊天记录。
  ///                         - `true` 表示删除；
  ///                         - `false` 表示不删除。
  ///
  /// **Return** 删除会话结果。
  ///                        - `true` 代表删除成功；
  ///                        - `false` 代表删除失败。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<bool> deleteConversation(
    String conversationId, {
    bool deleteMessages = true,
  }) async {
    try {
      Map req = {"convId": conversationId, "deleteMessages": deleteMessages};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.deleteConversation, req);
      ChatError.hasErrorFromResult(result);
      return result.boolValue(ChatMethodKeys.deleteConversation);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Deletes multiple conversations from the local database.
  ///
  /// IDs of conversations that do not exist are ignored.
  ///
  /// Param [conversationIds] The list of conversation IDs to delete.
  ///
  /// Param [deleteMessages] Whether to delete the local historical messages in the conversations.
  /// - `true`: (default) Yes.
  /// - `false`: No.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 批量删除本地会话。
  ///
  /// 不存在的会话 ID 会被忽略。
  ///
  /// Param [conversationIds] 要删除的会话 ID 列表。
  ///
  /// Param [deleteMessages] 删除会话时是否同时删除本地的聊天记录。
  /// - （默认）`true`：删除；
  /// - `false`：不删除。
  ///
  /// **Throws** 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<void> deleteConversations(
    List<String> conversationIds, {
    bool deleteMessages = true,
  }) async {
    try {
      Map req = {"convIds": conversationIds, "deleteMessages": deleteMessages};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.deleteConversations, req);
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets historical messages of a conversation from the server according to [FetchMessageOptions].
  ///
  /// Param [conversationId] The conversation ID, which is the user ID of the peer user for one-to-one chat, but the group ID for group chat.
  ///
  /// Param [type] The conversation type. See [ChatConversationType].
  ///
  /// Param [options] The parameter configuration class for pulling historical messages from the server. See [FetchMessageOptions].
  ///
  /// Param [cursor] The cursor position from which to start querying data.
  ///
  /// Param [pageSize] The number of messages that you expect to get on each page. The value range is [1,50].
  /// ~end
  ///
  /// ~chinese
  /// 根据 [FetchMessageOptions] 从服务器分页获取指定会话的历史消息。
  ///
  /// Param [conversationId] 会话 ID。
  ///
  /// Param [type] 会话类型，详见 [ChatConversationType]
  ///
  /// Param [options] 查询历史消息的参数配置接口，详见 [FetchMessageOptions]。
  ///
  /// Param [cursor] 查询的起始游标位置。
  ///
  /// Param [pageSize] 每页期望获取的消息条数。取值范围为 [1,50]。
  /// ~end

  Future<ChatCursorResult<ChatMessage>> fetchHistoryMessagesByOption(
    String conversationId,
    ChatConversationType type, {
    FetchMessageOptions? options,
    String? cursor,
    int pageSize = 50,
  }) async {
    try {
      Map req = {};
      req.putIfNotNull('convId', conversationId);
      req.putIfNotNull('type', type.index);
      req.putIfNotNull('pageSize', pageSize);
      req.putIfNotNull('cursor', cursor);
      req.putIfNotNull('options', options?.toJson());
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.fetchHistoryMessagesByOptions, req);
      ChatError.hasErrorFromResult(result);
      return ChatCursorResult<ChatMessage>.fromJson(
        result[ChatMethodKeys.fetchHistoryMessagesByOptions],
        dataItemCallback: (value) {
          return ChatMessage.fromJson(value);
        },
      );
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Loads messages from the local database by the following parameters: keywords, timestamp, the number of messages to retrieve, message sender, search scope, and search direction.
  ///
  /// **Note** Pay attention to the memory usage when you retrieve a great number of messages.
  ///
  /// Param [keywords] The keywords in message.
  ///
  /// Param [sender] The user ID of the message sender. If you do not set this parameter, the SDK ignores this parameter when retrieving messages.
  ///
  /// Param [timestamp] The starting message timestamp for search.
  ///
  /// Param [count] The number of messages to retrieve.
  ///
  /// Param [searchScope] The message search scope. See [MessageSearchScope].
  ///
  /// Param [direction] The direction in which the message is loaded: ChatSearchDirection.
  /// `ChatSearchDirection.Up`: Gets the messages loaded before the timestamp of the specified message ID.
  /// `ChatSearchDirection.Down`: Gets the messages loaded after the timestamp of the specified message ID.
  ///
  /// **Returns** The list of retrieved messages.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 根据消息中的关键词、消息时间戳、要搜索的消息条数、搜索范围和搜索方向从 SDK 本地数据库中搜索指定数量的消息。
  ///
  /// 注意：若搜索的消息条数非常大，需要考虑内存消耗。
  ///
  /// Param [keywords] 搜索消息中的关键词。
  ///
  /// Param [sender] 消息发送方的用户 ID。若不设置该参数，SDK 搜索消息时会忽略该参数。
  ///
  /// Param [timestamp] 搜索的起始消息时间戳。
  ///
  /// Param [count] 搜索的消息条数。
  ///
  /// Param [searchScope] 消息搜索范围，详见 [MessageSearchScope]。
  ///
  /// Param [direction] 消息搜索方向。
  ///
  /// **Return** 消息列表。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end

  Future<List<ChatMessage>> loadMessagesWithKeyword(
    String keywords, {
    String? sender,
    int timestamp = -1,
    int count = 20,
    MessageSearchScope searchScope = MessageSearchScope.All,
    ChatSearchDirection direction = ChatSearchDirection.Up,
  }) async {
    try {
      Map req = {};
      req["keywords"] = keywords;
      req['count'] = count;
      req['timestamp'] = timestamp;
      req['searchScope'] = MessageSearchScope.values.indexOf(searchScope);
      req['direction'] = direction.index;
      req.putIfNotNull("from", sender);

      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.searchChatMsgFromDB, req);
      ChatError.hasErrorFromResult(result);
      List<ChatMessage> list = [];
      result[ChatMethodKeys.searchChatMsgFromDB]?.forEach((element) {
        list.add(ChatMessage.fromJson(element));
      });
      return list;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Deletes the specified conversation and the related historical messages from the server.
  ///
  /// Param [conversationId] The conversation ID.
  ///
  /// Param [conversationType] The conversation type. See  [ChatConversationType].
  ///
  /// Param [isDeleteMessage] Whether to delete the chat history when deleting the conversation.
  /// - (default) `true`: Yes.
  /// - `false`: No.
  ///
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 删除服务端的指定 ID 的会话和聊天记录。
  ///
  /// Param [conversationId] 会话 ID。
  ///
  /// Param [conversationType] 会话类型，详见 [ChatConversationType]。
  ///
  /// Param [isDeleteMessage] 删除会话时是否同时删除历史消息记录。
  ///
  /// - （默认）`true`：是；
  /// - `false`：否。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end

  Future<void> deleteRemoteConversation(
    String conversationId, {
    ChatConversationType conversationType = ChatConversationType.Chat,
    bool isDeleteMessage = true,
  }) async {
    try {
      Map req = {};
      req["convId"] = conversationId;
      if (conversationType == ChatConversationType.Chat) {
        req["conversationType"] = 0;
      } else if (conversationType == ChatConversationType.GroupChat) {
        req["conversationType"] = 1;
      } else {
        req["conversationType"] = 2;
      }
      req["isDeleteRemoteMessage"] = isDeleteMessage;

      Map data = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.deleteRemoteConversation, req);
      ChatError.hasErrorFromResult(data);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Deletes messages with the timestamp that is before the specified one.
  ///
  /// Param [timestamp]  The specified Unix timestamp(milliseconds).
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 根据时间删除本地消息。
  ///
  /// Param [timestamp] 指定的Unix时间戳(毫秒)。
  ///
  /// **Throws** 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end

  Future<void> deleteMessagesBefore(int timestamp) async {
    try {
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.deleteMessagesBeforeTimestamp, {
        "timestamp": timestamp,
      });
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Adds a Reaction.
  ///
  /// Param [messageId] The message ID.
  ///
  /// Param [reaction] The Reaction content.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 添加 Reaction。
  ///
  /// Param [messageId] 要添加 Reaction 的消息 ID。
  ///
  /// Param [reaction] Reaction 的内容。
  ///
  /// **Throws**  如果有异常会在此抛出，包括错误码和错误信息，详见 详见 [ChatError]。
  /// ~end
  Future<void> addReaction({
    required String messageId,
    required String reaction,
  }) async {
    try {
      Map req = {"reaction": reaction, "msgId": messageId};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.addReaction, req);
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Deletes a Reaction.
  ///
  /// Param [messageId] The message ID.
  ///
  /// Param [reaction] The Reaction content.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 删除 Reaction。
  ///
  /// Param [messageId] 添加了该 Reaction 的消息 ID。
  ///
  /// Param [reaction] 要删除的 Reaction。
  ///
  /// **Throws** 如果有异常会在此抛出，包括错误码和错误信息，详见 [ChatError]。
  /// ~end

  Future<void> removeReaction({
    required String messageId,
    required String reaction,
  }) async {
    try {
      Map req = {"reaction": reaction, "msgId": messageId};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.removeReaction, req);
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets the list of Reactions.
  ///
  /// Param [messageIds] The message IDs.
  ///
  /// Param [chatType] The chat type. Only one-to-one chat [ChatType.Chat] and group chat [ChatType.GroupChat] are allowed.
  ///
  /// Param [groupId] The group ID. This parameter is valid only when the chat type is group chat.
  ///
  /// **Return** The Reaction list under the specified message ID([ChatMessageReaction.userList] is the summary data, which only contains the information of the first three users).
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 获取 Reaction 列表。
  ///
  /// Param [messageIds] 消息 ID 列表。
  ///
  /// Param [chatType] 会话类型。
  ///
  /// Param [groupId] 群组 ID，该参数仅在会话类型为群聊时有效。
  ///
  /// **Return** 若调用成功，返回 Reaction 列表；失败则抛出异常。
  ///
  /// **Throws** 如果有异常会在此抛出，包括错误码和错误信息，详见 [ChatError]。
  /// ~end

  Future<Map<String, List<ChatMessageReaction>>> fetchReactionList({
    required List<String> messageIds,
    required ChatType chatType,
    String? groupId,
  }) async {
    try {
      Map req = {"msgIds": messageIds, "chatType": chatType.index};
      req.putIfNotNull("groupId", groupId);
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.fetchReactionList, req);
      ChatError.hasErrorFromResult(result);
      Map<String, List<ChatMessageReaction>> ret = {};
      for (var info in result[ChatMethodKeys.fetchReactionList].entries) {
        List<ChatMessageReaction> reactions = [];
        for (var item in info.value) {
          reactions.add(ChatMessageReaction.fromJson(item));
        }
        ret[info.key] = reactions;
      }
      return ret;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets the Reaction details.
  ///
  /// Param [messageId] The message ID.
  ///
  /// Param [reaction] The Reaction content.
  ///
  /// Param [cursor] The cursor position from which to get Reactions.
  ///
  /// Param [pageSize] The number of Reactions you expect to get on each page.
  ///
  /// **Return** The result callback, which contains the reaction list obtained from the server and the cursor for the next query. Returns null if all the data is fetched.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 获取 Reaction 详情。
  ///
  /// Param [messageId] 消息 ID。
  ///
  /// Param [reaction] Reaction 内容。
  ///
  /// Param [cursor] 开始获取 Reaction 的游标位置, 首次可以不传。
  ///
  /// Param [pageSize] 每页期望返回的 Reaction 数量。
  ///
  /// **Return** 若调用成功，返回 Reaction 详情。
  ///
  /// **Throws** 如果有异常会在此抛出，包括错误码和错误信息，详见 [ChatError]。
  /// ~end

  Future<ChatCursorResult<ChatMessageReaction>> fetchReactionDetail({
    required String messageId,
    required String reaction,
    String? cursor,
    int pageSize = 20,
  }) async {
    try {
      Map req = {"msgId": messageId, "reaction": reaction};
      req.putIfNotNull("cursor", cursor);
      req.putIfNotNull("pageSize", pageSize);
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.fetchReactionDetail, req);
      ChatError.hasErrorFromResult(result);
      final data = result[ChatMethodKeys.fetchReactionDetail];
      if (data != null) {
        return ChatCursorResult<ChatMessageReaction>.fromJson(
          data,
          dataItemCallback: (value) {
            return ChatMessageReaction.fromJson(value);
          },
        );
      } else {
        return ChatCursorResult<ChatMessageReaction>(null, []);
      }
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Adds a reaction to a message (Reaction V2).
  ///
  /// Param [messageId] The message ID.
  ///
  /// Param [input] The reaction to add.
  ///
  /// Param [option] The options. Uses the defaults if omitted.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 为消息添加 Reaction（Reaction V2）。
  ///
  /// Param [messageId] 消息 ID。
  ///
  /// Param [input] 要添加的 Reaction。
  ///
  /// Param [option] 选项，不传时使用默认值。
  ///
  /// **Throws** 如果有异常会在此抛出，包括错误码和错误信息，详见 [ChatError]。
  /// ~end
  Future<void> addReactionV2({
    required String messageId,
    required ChatReactionInputV2 input,
    ChatAddReactionOptionV2? option,
  }) async {
    _checkReactionStrings([messageId, input.reaction, input.ext]);
    _checkReactionInt32(input.score, 'score');
    try {
      Map req = {"messageId": messageId, "input": input.toJson()};
      if (option != null) {
        req["option"] = option.toJson();
      }
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.addReactionV2, req);
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Updates an existing reaction of the current user on a message
  /// (Reaction V2).
  ///
  /// Param [messageId] The message ID.
  ///
  /// Param [update] The reaction and the new score and/or ext.
  ///
  /// **Return** The updated record.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 修改当前用户在某条消息上已有的 Reaction（Reaction V2）。
  ///
  /// Param [messageId] 消息 ID。
  ///
  /// Param [update] Reaction 标识以及新的分值和/或自定义内容。
  ///
  /// **Return** 修改后的记录。
  ///
  /// **Throws** 如果有异常会在此抛出，包括错误码和错误信息，详见 [ChatError]。
  /// ~end
  Future<ChatMessageReactionDetailV2> updateReactionV2({
    required String messageId,
    required ChatReactionUpdateV2 update,
  }) async {
    _checkReactionStrings([messageId, update.reaction, update.ext]);
    _checkReactionInt32(update.score, 'score');
    try {
      Map req = {"messageId": messageId, "update": update.toJson()};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.updateReactionV2, req);
      ChatError.hasErrorFromResult(result);
      final data = result[ChatMethodKeys.updateReactionV2];
      return ChatMessageReactionDetailV2.fromJson(data ?? {});
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Removes one reaction of the current user from a message (Reaction V2).
  ///
  /// Param [messageId] The message ID.
  ///
  /// Param [reaction] The reaction identifier.
  ///
  /// **Return** The removed record, or `null` if the record did not exist.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 删除当前用户在某条消息上的一种 Reaction（Reaction V2）。
  ///
  /// Param [messageId] 消息 ID。
  ///
  /// Param [reaction] Reaction 标识。
  ///
  /// **Return** 被删除的记录；记录原本不存在时返回 `null`。
  ///
  /// **Throws** 如果有异常会在此抛出，包括错误码和错误信息，详见 [ChatError]。
  /// ~end
  Future<ChatMessageReactionDetailV2?> removeReactionV2({
    required String messageId,
    required String reaction,
  }) async {
    _checkReactionStrings([messageId, reaction]);
    try {
      Map req = {"messageId": messageId, "reaction": reaction};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.removeReactionV2, req);
      ChatError.hasErrorFromResult(result);
      final data = result[ChatMethodKeys.removeReactionV2];
      if (data != null) {
        return ChatMessageReactionDetailV2.fromJson(data);
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Fetches the reaction summaries and the reactions added by the current
  /// user for messages in a batch (Reaction V2).
  ///
  /// Param [messageIds] The message IDs, 1 to 20 per call.
  ///
  /// **Return** The results keyed by message ID.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 批量获取消息的 Reaction 汇总和当前用户添加的 Reaction（Reaction V2）。
  ///
  /// Param [messageIds] 消息 ID 列表，单次 1 到 20 条。
  ///
  /// **Return** 以消息 ID 为键的结果映射。
  ///
  /// **Throws** 如果有异常会在此抛出，包括错误码和错误信息，详见 [ChatError]。
  /// ~end
  Future<Map<String, ChatFetchReactionResultV2>> fetchReactionListV2({
    required List<String> messageIds,
  }) async {
    _checkReactionStrings(messageIds);
    try {
      Map req = {"messageIds": messageIds};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.getReactionListV2, req);
      ChatError.hasErrorFromResult(result);
      Map<String, ChatFetchReactionResultV2> ret = {};
      final data = result[ChatMethodKeys.getReactionListV2];
      if (data is Map) {
        data.forEach((key, value) {
          ret[key.toString()] = ChatFetchReactionResultV2.fromJson(value ?? {});
        });
      }
      return ret;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Fetches the latest users of each reaction on messages in a batch
  /// (Reaction V2).
  ///
  /// Param [messageIds] The message IDs, 1 to 20 per call.
  ///
  /// **Return** The results keyed by message ID.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 批量获取消息上每种 Reaction 的最新用户（Reaction V2）。
  ///
  /// Param [messageIds] 消息 ID 列表，单次 1 到 20 条。
  ///
  /// **Return** 以消息 ID 为键的结果映射。
  ///
  /// **Throws** 如果有异常会在此抛出，包括错误码和错误信息，详见 [ChatError]。
  /// ~end
  Future<Map<String, ChatFetchReactionLatestUsersResultV2>>
      fetchReactionLatestUsersV2({
    required List<String> messageIds,
  }) async {
    _checkReactionStrings(messageIds);
    try {
      Map req = {"messageIds": messageIds};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.getReactionLatestUsersV2, req);
      ChatError.hasErrorFromResult(result);
      Map<String, ChatFetchReactionLatestUsersResultV2> ret = {};
      final data = result[ChatMethodKeys.getReactionLatestUsersV2];
      if (data is Map) {
        data.forEach((key, value) {
          ret[key.toString()] =
              ChatFetchReactionLatestUsersResultV2.fromJson(value ?? {});
        });
      }
      return ret;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Fetches the reaction details of a message with pagination
  /// (Reaction V2).
  ///
  /// Param [messageId] The message ID.
  ///
  /// Param [reaction] The reaction identifier. Pass `null` or `""` to get all
  /// reactions.
  ///
  /// Param [cursor] The cursor. Do not pass it for the first page.
  ///
  /// Param [pageSize] The page size. The range is [1, 50]. Defaults to `20`.
  ///
  /// **Return** The reaction details and the cursor of the next page.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 分页获取消息的 Reaction 详情（Reaction V2）。
  ///
  /// Param [messageId] 消息 ID。
  ///
  /// Param [reaction] Reaction 标识。传 `null` 或 `""` 获取全部 Reaction。
  ///
  /// Param [cursor] 游标，首次获取可不传。
  ///
  /// Param [pageSize] 每页数量，范围 [1, 50]，默认为 `20`。
  ///
  /// **Return** Reaction 详情以及下一页的游标。
  ///
  /// **Throws** 如果有异常会在此抛出，包括错误码和错误信息，详见 [ChatError]。
  /// ~end
  Future<ChatCursorResult<ChatMessageReactionDetailV2>> fetchReactionDetailV2({
    required String messageId,
    String? reaction,
    String? cursor,
    int pageSize = 20,
  }) async {
    _checkReactionStrings([messageId, reaction, cursor]);
    _checkReactionInt32(pageSize, 'pageSize');
    try {
      Map req = {"messageId": messageId, "pageSize": pageSize};
      req.putIfNotNull("reaction", reaction);
      req.putIfNotNull("cursor", cursor);
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.getReactionDetailV2, req);
      ChatError.hasErrorFromResult(result);
      final data = result[ChatMethodKeys.getReactionDetailV2];
      if (data != null) {
        return ChatCursorResult<ChatMessageReactionDetailV2>.fromJson(
          data,
          dataItemCallback: (value) {
            return ChatMessageReactionDetailV2.fromJson(value);
          },
        );
      } else {
        return ChatCursorResult<ChatMessageReactionDetailV2>("", []);
      }
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Reads the locally cached reaction summary of a message
  /// (Reaction V2).
  ///
  /// Param [messageId] The message ID.
  ///
  /// **Return** The cached summary, or `null` if nothing is cached.
  /// ~end
  ///
  /// ~chinese
  /// 读取本地缓存的某条消息的 Reaction 汇总（Reaction V2）。
  ///
  /// Param [messageId] 消息 ID。
  ///
  /// **Return** 缓存的汇总；没有缓存时返回 `null`。
  /// ~end
  Future<ChatMessageReactionSummaryV2?> getLocalReactionSummaryV2({
    required String messageId,
  }) async {
    _checkReactionStrings([messageId]);
    try {
      Map req = {"messageId": messageId};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.getLocalReactionSummaryV2, req);
      ChatError.hasErrorFromResult(result);
      final data = result[ChatMethodKeys.getLocalReactionSummaryV2];
      if (data != null) {
        return ChatMessageReactionSummaryV2.fromJson(data);
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Reads the locally cached reactions added by the current user on a message
  /// (Reaction V2).
  ///
  /// Param [messageId] The message ID.
  ///
  /// **Return** The reactions, or `null` if the current user's state is
  /// unknown.
  /// ~end
  ///
  /// ~chinese
  /// 读取本地缓存的当前用户在某条消息上添加的 Reaction（Reaction V2）。
  ///
  /// Param [messageId] 消息 ID。
  ///
  /// **Return** Reaction 列表；当前用户状态未知时返回 `null`。
  /// ~end
  Future<List<String>?> getLocalOwnReactionsV2({
    required String messageId,
  }) async {
    _checkReactionStrings([messageId]);
    try {
      Map req = {"messageId": messageId};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.getLocalOwnReactionsV2, req);
      ChatError.hasErrorFromResult(result);
      final data = result[ChatMethodKeys.getLocalOwnReactionsV2];
      if (data is List) {
        return data.map((e) => e.toString()).toList();
      }
      return null;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Reads the current user's state of one reaction on a message
  /// (Reaction V2).
  ///
  /// Param [messageId] The message ID.
  ///
  /// Param [reaction] The reaction identifier.
  ///
  /// **Return** The state of the current user.
  /// ~end
  ///
  /// ~chinese
  /// 读取当前用户在某条消息上对某种 Reaction 的状态（Reaction V2）。
  ///
  /// Param [messageId] 消息 ID。
  ///
  /// Param [reaction] Reaction 标识。
  ///
  /// **Return** 当前用户的状态。
  /// ~end
  Future<ChatOwnReactionStateV2> getOwnReactionStateV2({
    required String messageId,
    required String reaction,
  }) async {
    _checkReactionStrings([messageId, reaction]);
    try {
      Map req = {"messageId": messageId, "reaction": reaction};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.getOwnReactionStateV2, req);
      ChatError.hasErrorFromResult(result);
      final state = result[ChatMethodKeys.getOwnReactionStateV2];
      if (state == 1) {
        return ChatOwnReactionStateV2.Added;
      } else if (state == 2) {
        return ChatOwnReactionStateV2.NotAdded;
      }
      return ChatOwnReactionStateV2.Unknown;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Translates a text message.
  ///
  /// Param [msg] The message object for translation.
  ///
  /// Param [languages] The list of target language codes.
  ///
  /// **Return** The translated message.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 翻译一条文本消息。
  ///
  /// Param [msg] 要翻译的文本消息。
  ///
  /// Param [languages] 目标语言代码列表。
  ///
  /// **Return** 译文。
  ///
  /// **Throws** 如果有异常会在此抛出，包括错误码和错误信息，详见 [ChatError]。
  /// ~end

  Future<ChatMessage> translateMessage({
    required ChatMessage msg,
    required List<String> languages,
  }) async {
    try {
      Map req = {};
      req["message"] = msg.toJson();
      req["languages"] = languages;
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.translateMessage, req);
      ChatError.hasErrorFromResult(result);
      return ChatMessage.fromJson(result[ChatMethodKeys.translateMessage]);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets all languages supported by the translation service.
  ///
  /// **Return** The supported languages.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 查询翻译服务支持的语言。
  ///
  /// **Return** 翻译服务支持的语言列表。
  ///
  /// **Throws** 如果有异常会在此抛出，包括错误码和错误信息，详见 [ChatError]。
  /// ~end

  Future<List<ChatTranslateLanguage>> fetchSupportedLanguages() async {
    try {
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.fetchSupportLanguages);
      ChatError.hasErrorFromResult(result);
      List<ChatTranslateLanguage> list = [];
      result[ChatMethodKeys.fetchSupportLanguages]?.forEach((element) {
        list.add(ChatTranslateLanguage.fromJson(element));
      });
      return list;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Sets whether to pin a conversation.
  ///
  /// Param [conversationId] The conversation ID.
  ///
  /// Param [isPinned]  Whether to pin a conversation:
  /// - true: Pin the conversation.
  /// - false: Unpin the conversation.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 设置是否置顶会话。
  ///
  /// Param [conversationId] 会话 ID。
  ///
  /// Param [isPinned] 是否置顶会话：
  /// - true: 置顶会话。
  /// - false: 取消置顶会话。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end

  Future<void> pinConversation({
    required String conversationId,
    required bool isPinned,
  }) async {
    try {
      Map map = {'convId': conversationId, 'isPinned': isPinned};

      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.pinConversation, map);
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Modifies a message.
  ///
  /// After this method is called to modify a message, both the local message and the message on the server are modified.
  ///
  /// This method can only modify a text message in one-to-one chats or group chats, but not in chat rooms.
  ///
  /// Param [messageId] The ID of the message to modify.
  ///
  /// Param [msgBody]  The modified message body [ChatMessageBody], only [ChatTextMessageBody] and [ChatCustomMessageBody] are supported.
  ///
  /// Param [attributes] The custom attributes of the message.
  ///
  /// **Return** The modified message.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 修改消息内容。
  ///
  /// 调用该方法修改消息内容后，本地和服务端的消息均会修改。
  ///
  /// 只能调用该方法修改单聊和群聊中的文本消息，不能修改聊天室消息。
  ///
  /// Param [messageId] 消息实例 ID。
  ///
  /// Param [msgBody] 息体实例 [ChatMessageBody], 只支持 [ChatTextMessageBody], [ChatCustomMessageBody]。
  ///
  /// Param [attributes] 消息的扩展字段
  ///
  /// **Return** 修改后的消息实例。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end

  Future<ChatMessage> modifyMessage({
    required String messageId,
    ChatMessageBody? msgBody,
    Map<String, dynamic>? attributes,
  }) async {
    try {
      Map map = {'msgId': messageId};
      map.putIfNotNull('msgBody', msgBody?.toJson());
      map.putIfNotNull('attributes', attributes);

      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.modifyMessage, map);
      ChatError.hasErrorFromResult(result);
      return ChatMessage.fromJson(result[ChatMethodKeys.modifyMessage]);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets the details of a combined message.
  ///
  /// Param [message] The combined message.
  ///
  /// **Return** The list of original messages included in the combined message.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 获取合并消息的详情。
  ///
  /// Param [message] 合并消息。
  ///
  /// **Return** 合并消息包含的原始消息列表。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end

  Future<List<ChatMessage>> fetchCombineMessageDetail({
    required ChatMessage message,
  }) async {
    try {
      Map map = {'message': message.toJson()};

      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.downloadAndParseCombineMessage, map);

      ChatError.hasErrorFromResult(result);
      List<ChatMessage> messages = [];
      List list = result[ChatMethodKeys.downloadAndParseCombineMessage];
      for (var element in list) {
        messages.add(ChatMessage.fromJson(element));
      }
      return messages;
    } catch (e) {
      rethrow;
    }
  }

  ///
  /// ~english
  /// Marks conversations.
  ///
  /// This method marks conversations both locally and on the server.
  ///
  /// Param [conversationIds] The list of conversation IDs to mark.
  ///
  /// Param [mark] The mark to add for the conversations. See [ConversationMarkType].
  ///
  /// **Throws** A description of the exception. See [ChatError].
  ///
  /// ~end
  ///
  /// ~chinese
  /// 标记会话。
  ///
  /// 调用该方法会同时为本地和服务器端的会话添加标记。
  ///
  /// Param [conversationIds] 要标记的会话 ID 列表。
  ///
  /// Param [mark] 要添加的会话标记，详见 [ConversationMarkType]。
  ///
  /// **Throws** 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  ///
  /// ~end

  Future<void> addRemoteAndLocalConversationsMark({
    required List<String> conversationIds,
    required ConversationMarkType mark,
  }) async {
    try {
      Map map = {'convIds': conversationIds, 'mark': mark.index};

      Map result =
          await platform_interface.Client.instance.chatManager.callNativeMethod(
        ChatMethodKeys.addRemoteAndLocalConversationsMark,
        map,
      );
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Unmarks conversations.
  ///
  /// This method unmarks conversations both locally and on the server.
  ///
  /// Param [conversationIds] The list of conversation IDs to unmark.
  /// Param [mark] The conversation mark to remove. See [ConversationMarkType].
  /// ~end
  ///
  /// ~chinese
  /// 取消标记会话。
  ///
  /// 本地和服务端取消标记会话。
  ///
  /// Param [conversationIds] 要取消标记的会话 ID 列表。
  /// Param [mark] 要移除的会话标记，详见 [ConversationMarkType]。
  /// ~end

  Future<void> deleteRemoteAndLocalConversationsMark({
    required List<String> conversationIds,
    required ConversationMarkType mark,
  }) async {
    try {
      Map map = {'convIds': conversationIds, 'mark': mark.index};

      Map result =
          await platform_interface.Client.instance.chatManager.callNativeMethod(
        ChatMethodKeys.deleteRemoteAndLocalConversationsMark,
        map,
      );

      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Clears all conversations and all messages in them.
  /// Param [clearServerData] Whether to clear all conversations and all messages in them on the server.
  /// - true: Yes. All conversations and all messages in them will be cleared on the server side.
  ///   The current user cannot retrieve messages and conversations from the server, while this has no impact on other users.
  /// - (Default) false:No. All local conversations and all messages in them will be cleared, while those on the server remain.
  /// ~end
  ///
  /// ~chinese
  /// 清空所有会话和会话中的所有消息。
  /// Param [clearServerData] 是否删除服务端所有会话及其消息：
  /// - true: 是。服务端的所有会话及其消息会被清除，当前用户无法再从服务端拉取消息和会话，其他用户不受影响。
  /// - （默认）false: 否。只清除本地所有会话及其消息，服务端的会话及其消息仍保留。
  /// ~end

  Future<void> deleteAllMessageAndConversation({
    bool clearServerData = false,
  }) async {
    try {
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.deleteAllMessageAndConversation, {
        'clearServerData': clearServerData,
      });
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Pins a message.
  /// Param [messageId] The message ID.
  ///
  /// Throws A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 置顶消息。
  /// Param [messageId] 消息 ID。
  ///
  /// Throws 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end

  Future<void> pinMessage({required String messageId}) async {
    try {
      Map map = {'msgId': messageId};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.pinMessage, map);
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Unpins a message.
  ///
  /// Param [messageId] The message ID.
  ///
  /// Throws A description of the exception. See [ChatError].
  /// ~end
  /// ~chinese
  /// 取消置顶消息。
  ///
  /// Param [messageId] 消息 ID。
  ///
  /// Throws 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end

  Future<void> unpinMessage({required String messageId}) async {
    try {
      Map map = {'msgId': messageId};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.unpinMessage, map);
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets the list of pinned messages from the server.
  ///
  /// Param [conversationId] The conversation ID.
  /// Returns The list of pinned messages.
  /// Throws A description of the exception. See [ChatError].
  /// ~end
  /// ~chinese
  /// 从服务端获取置顶消息。
  ///
  /// Param [conversationId] 会话 ID。
  /// Returns 置顶消息列表。
  /// Throws 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end

  Future<List<ChatMessage>> fetchPinnedMessages({
    required String conversationId,
  }) async {
    try {
      Map map = {'convId': conversationId};
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.fetchPinnedMessages, map);
      ChatError.hasErrorFromResult(result);
      List<ChatMessage> messages = [];
      List list = result[ChatMethodKeys.fetchPinnedMessages];
      for (var element in list) {
        messages.add(ChatMessage.fromJson(element));
      }
      return messages;
    } catch (e) {
      rethrow;
    }
  }

  // 481

  /// ~english
  /// Loads messages with the specified keyword from the local database.
  ///
  /// Param [options]  search options, see [MessageSearchOptions].
  ///
  /// **Returns** The list of retrieved messages.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 通过类型从数据库获取消息。
  ///
  /// Param [options] 搜索配置项, 详情查看 [MessageSearchOptions].
  ///
  /// **Return** 消息列表。
  ///
  /// **Throws** 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end

  Future<List<ChatMessage>> searchMsgsByOptions(
    MessageSearchOptions options,
  ) async {
    try {
      Map req = {};
      req['ts'] = options.ts;
      req['count'] = options.count;
      req['direction'] = options.direction.index;
      req.putIfNotNull("from", options.from);
      req['types'] = options.types.map((e) => e.index).toList();
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.searchMsgsByOptions, req);
      ChatError.hasErrorFromResult(result);
      List<ChatMessage> messages = [];
      List list = result[ChatMethodKeys.searchMsgsByOptions];
      for (var element in list) {
        messages.add(ChatMessage.fromJson(element));
      }
      return messages;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Get the message count from db.
  ///
  /// **Returns** The message count in db.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 获取数据库中的消息总数。
  ///
  /// **Return** 数据库中的消息总数。
  ///
  /// **Throws** 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError].
  /// ~end
  Future<int> getAllMessageCount() async {
    try {
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.getMessageCount);
      ChatError.hasErrorFromResult(result);
      if (result.containsKey(ChatMethodKeys.getMessageCount)) {
        return result[ChatMethodKeys.getMessageCount];
      } else {
        return 0;
      }
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Loads messages with the specified keyword from the local database,
  /// returning a map containing conversation IDs and message ID arrays.
  ///
  /// Param [keyword]      The search keyword, nil means ignore.
  /// Param [timestamp]    The starting Unix timestamp in milliseconds.
  ///                      Negative means fetch from the latest message.
  /// Param [sender]       The message sender, nil means ignore.
  /// Param [direction]    Message search direction, see [ChatSearchDirection].
  ///                      - Up: Reverse order by timestamp.
  ///                      - Down: Chronological order by timestamp.
  /// Param [scope]        Message search scope, see [MessageSearchScope].
  ///
  /// **Returns** A map where key is conversation ID, value is message ID list.
  ///
  /// **Throws** Exception description, see [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 通过关键词从本地数据库中获取消息，返回包含会话 ID 与消息 ID 数组的 Map。
  /// SDK 按时间顺序返回消息。
  ///
  /// Param [keyword]      搜索关键词，nil 表示忽略该参数。
  /// Param [timestamp]    搜索起始 Unix 时间戳，单位毫秒。
  ///                     为负数时从最新消息向前获取。
  /// Param [sender]       消息发送方，nil 表示忽略该参数。
  /// Param [direction]    消息搜索方向，详见 [ChatSearchDirection]。
  ///                     - Up：按时间戳逆序获取。
  ///                     - Down：按时间戳顺序获取。
  /// Param [scope]        消息搜索范围，详见 [MessageSearchScope]。
  ///
  /// **Return**  Map，key 为会话 ID，value 为消息 ID 列表。
  ///
  /// **Throws** 异常描述，详见 [ChatError]。
  /// ~end
  Future<Map<String, List<String>>> loadConversationMessagesWithKeyword({
    String? keyword,
    int timestamp = -1,
    String? sender,
    ChatSearchDirection direction = ChatSearchDirection.Up,
    MessageSearchScope scope = MessageSearchScope.All,
  }) async {
    try {
      Map req = {};
      req.putIfNotNull("keyword", keyword);
      req["timestamp"] = timestamp;
      req.putIfNotNull("sender", sender);
      req["direction"] = direction.index;
      req["scope"] = scope.index;
      Map result =
          await platform_interface.Client.instance.chatManager.callNativeMethod(
        ChatMethodKeys.loadConversationMessagesWithKeyword,
        req,
      );
      ChatError.hasErrorFromResult(result);
      Map<String, List<String>> resultMap = {};
      Map? data = result[ChatMethodKeys.loadConversationMessagesWithKeyword];
      if (data != null) {
        data.forEach((key, value) {
          resultMap[key] = List<String>.from(value);
        });
      }
      return resultMap;
    } catch (e) {
      rethrow;
    }
  }

  // 4.22.0

  /// ~english
  /// Downloads the original (big) image of an image message from the server.
  ///
  /// You can call the method again if the download fails.
  ///
  /// For a multi-body message (see [ChatMessage.bodies]), this method downloads the original (big) images of image bodies. Bodies of other types are silently skipped and are not treated as failures. If the message contains no image body, the request succeeds without downloading anything.
  ///
  /// The download progress reported by [ChatMessageEvent.onProgress] is aggregated at the message level, weighted by the file size of each attachment, and ranges from 0 to 100.
  ///
  /// The download result is reported once for the whole request; if any original image fails to download, the request fails immediately.
  ///
  /// Param [message] The image message with the original image that is to be downloaded.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 下载图片消息的原图（大图）。
  ///
  /// 若下载失败，可以再次调用此方法下载。
  ///
  /// 对于多消息体消息（详见 [ChatMessage.bodies]），该方法下载图片消息体的原图（大图）。其他类型的消息体会被静默跳过，不视为失败。如果消息不包含图片消息体，请求直接成功，不进行实际下载。
  ///
  /// [ChatMessageEvent.onProgress] 回调的下载进度为消息级聚合，按各附件的文件大小加权，取值范围为 0-100。
  ///
  /// 下载结果按请求回调一次；任一原图下载失败，整个请求立即失败。
  ///
  /// Param [message] 要下载原图（大图）的图片消息。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<void> downloadBigImage(ChatMessage message) async {
    try {
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.downloadBigImage, {
        "message": message.toJson(),
      });
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Converts the voice of a voice message to text.
  ///
  /// Param [message] The voice message to be converted to text.
  ///
  /// **Returns** The converted text.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 将语音消息转换为文字。
  ///
  /// Param [message] 要转换为文字的语音消息。
  ///
  /// **Return** 转换后的文本内容。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<String> voiceMessageToText(ChatMessage message) async {
    try {
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.voiceMessageToText, {
        "message": message.toJson(),
      });
      ChatError.hasErrorFromResult(result);
      return result[ChatMethodKeys.voiceMessageToText]?["text"];
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Converts a voice file to text.
  ///
  /// Param [filePath] The local path of the voice file.
  ///
  /// Param [voiceParam] (optional) The parameter that describes the format of the voice file. See [ChatVoiceParam].
  ///
  /// **Returns** The converted text.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 将语音文件转换为文字。
  ///
  /// Param [filePath] 语音文件的本地路径。
  ///
  /// Param [voiceParam] （可选）描述语音文件格式的参数，详见 [ChatVoiceParam]。
  ///
  /// **Return** 转换后的文本内容。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<String> voiceFileToText(
    String filePath, {
    ChatVoiceParam? voiceParam,
  }) async {
    try {
      Map req = {"filePath": filePath};
      req.putIfNotNull("voiceParam", voiceParam?.toJson());
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.voiceFileToText, req);
      ChatError.hasErrorFromResult(result);
      return result[ChatMethodKeys.voiceFileToText]?["text"];
    } catch (e) {
      rethrow;
    }
  }

  // 4.24.0

  /// ~english
  /// Searches for messages from the server.
  ///
  /// This feature is a value-added service. To use it, you need to activate the message search service on the Console.
  ///
  /// Param [option] The search option. See [ChatMessageSearchOption].
  ///
  /// Param [pageSize] The number of results per page, ranging from 1 to 100. The default value is 20.
  ///
  /// Param [pageNum] The page number, starting from 1.
  ///
  /// **Return** The search results sorted by relevance. See [ChatPageResult].
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 从服务器搜索消息。
  ///
  /// 该功能为增值服务，需在环信 Console 开通「消息搜索」服务后方可使用。
  ///
  /// Param [option] 搜索选项，详见 [ChatMessageSearchOption]。
  ///
  /// Param [pageSize] 每页返回的结果数量，取值范围为 [1,100]，默认为 20。
  ///
  /// Param [pageNum] 当前页码，从 1 开始。
  ///
  /// **Return** 搜索结果，按相关性排序，详见 [ChatPageResult]。
  ///
  /// **Throws** 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<ChatPageResult<ChatSearchServerMessageResult>>
      searchMessagesFromServer({
    required ChatMessageSearchOption option,
    int pageSize = 20,
    int pageNum = 1,
  }) async {
    try {
      Map req = {};
      req["option"] = option.toJson();
      req["pageSize"] = pageSize;
      req["pageNum"] = pageNum;
      Map result = await platform_interface.Client.instance.chatManager
          .callNativeMethod(ChatMethodKeys.searchMessagesFromServer, req);
      ChatError.hasErrorFromResult(result);
      return ChatPageResult<ChatSearchServerMessageResult>.fromJson(
        result[ChatMethodKeys.searchMessagesFromServer],
        dataItemCallback: (map) {
          return ChatSearchServerMessageResult.fromJson(map);
        },
      );
    } catch (e) {
      rethrow;
    }
  }
}

class MessageCallBackManager {
  static const _channelPrefix = 'com.chat.im';
  static const MethodChannel _emMessageChannel = MethodChannel(
    '$_channelPrefix/chat_message',
    JSONMethodCodec(),
  );
  Map<String, ChatMessageEvent> cacheHandleMap = {};
  static MessageCallBackManager? _instance;
  static MessageCallBackManager get getInstance =>
      _instance = _instance ?? MessageCallBackManager._internal();

  MessageCallBackManager._internal() {
    _emMessageChannel.setMethodCallHandler((MethodCall call) async {
      Map<String, dynamic> argMap = call.arguments;
      String? localId = argMap['localId'];
      if (localId == null) return;
      cacheHandleMap.forEach((key, value) {
        if (call.method == ChatMethodKeys.onMessageProgressUpdate) {
          int progress = argMap["progress"];
          value.onProgress?.call(localId, progress);
        } else if (call.method == ChatMethodKeys.onMessageError) {
          ChatMessage msg = ChatMessage.fromJson(argMap['message']);
          ChatError err = ChatError.fromJson(argMap['error']);
          value.onError?.call(localId, msg, err);
        } else if (call.method == ChatMethodKeys.onMessageSuccess) {
          ChatMessage msg = ChatMessage.fromJson(argMap['message']);
          value.onSuccess?.call(localId, msg);
        }
      });

      return null;
    });
  }

  void addMessageEvent(String key, ChatMessageEvent event) {
    cacheHandleMap[key] = event;
  }

  void removeMessageEvent(String key) {
    if (cacheHandleMap.containsKey(key)) {
      cacheHandleMap.remove(key);
    }
  }

  void clearAllMessageEvents() {
    cacheHandleMap.clear();
  }
}

// Dart combines valid surrogate pairs into one rune. Lone surrogates would
// otherwise reach the iOS JSON decoder as invalid string escapes.
void _checkReactionStrings(List<String?> values) {
  for (final value in values) {
    if (value != null &&
        value.runes.any((rune) => rune >= 0xD800 && rune <= 0xDFFF)) {
      throw ChatError(110, 'Invalid UTF-16 in Reaction V2 parameters');
    }
  }
}

void _checkReactionInt32(int? value, String field) {
  if (value != null && (value < -0x80000000 || value > 0x7FFFFFFF)) {
    throw ChatError(110, '$field must be a signed 32-bit integer');
  }
}
