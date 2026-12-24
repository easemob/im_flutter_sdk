// ignore_for_file: constant_identifier_names

import 'chat_enums.dart';

/// ~english
/// The state of the current user's reaction on a message (Reaction V2).
/// ~end
///
/// ~chinese
/// 当前用户在某条消息上对某种 Reaction 的状态（Reaction V2）。
/// ~end
enum ChatOwnReactionStateV2 {
  /// ~english
  /// Unknown, for example the history message has not been fetched yet or the
  /// message is not stored locally. Treat it as not added.
  /// ~end
  ///
  /// ~chinese
  /// 未知，例如历史消息尚未拉取或消息不在本地。按未添加处理。
  /// ~end
  Unknown,

  /// ~english
  /// The current user has added the reaction.
  /// ~end
  ///
  /// ~chinese
  /// 当前用户已添加该 Reaction。
  /// ~end
  Added,

  /// ~english
  /// The current user has not added the reaction.
  /// ~end
  ///
  /// ~chinese
  /// 当前用户未添加该 Reaction。
  /// ~end
  NotAdded,
}

/// ~english
/// Operation type of a Reaction V2 change.
/// ~end
///
/// ~chinese
/// Reaction V2 变化中的操作类型。
/// ~end
enum ChatReactionOperationTypeV2 {
  /// ~english
  /// Add
  /// ~end
  ///
  /// ~chinese
  /// 添加
  /// ~end
  Add,

  /// ~english
  /// Update
  /// ~end
  ///
  /// ~chinese
  /// 修改
  /// ~end
  Update,

  /// ~english
  /// Remove
  /// ~end
  ///
  /// ~chinese
  /// 删除
  /// ~end
  Remove,
}

/// ~english
/// Input for adding a reaction (Reaction V2).
/// ~end
///
/// ~chinese
/// 添加 Reaction 的入参（Reaction V2）。
/// ~end
class ChatReactionInputV2 {
  /// ~english
  /// The reaction identifier.
  /// ~end
  ///
  /// ~chinese
  /// Reaction 标识。
  /// ~end
  final String reaction;

  /// ~english
  /// The score. Defaults to `1`.
  /// ~end
  ///
  /// ~chinese
  /// 分值，默认为 `1`。
  /// ~end
  final int score;

  /// ~english
  /// The custom content. Not sent when `null`.
  /// ~end
  ///
  /// ~chinese
  /// 自定义内容。为 `null` 时不发送。
  /// ~end
  final String? ext;

  ChatReactionInputV2({required this.reaction, this.score = 1, this.ext});

  Map toJson() {
    Map data = {'reaction': reaction, 'score': score};
    if (ext != null) {
      data['ext'] = ext;
    }
    return data;
  }
}

/// ~english
/// Input for updating an existing reaction of the current user (Reaction V2).
/// ~end
///
/// ~chinese
/// 修改当前用户已有 Reaction 的入参（Reaction V2）。
/// ~end
class ChatReactionUpdateV2 {
  /// ~english
  /// The reaction identifier.
  /// ~end
  ///
  /// ~chinese
  /// Reaction 标识。
  /// ~end
  final String reaction;

  /// ~english
  /// The new score. Not sent when `null`; `0` is sent.
  /// ~end
  ///
  /// ~chinese
  /// 修改后的分值。为 `null` 时不发送；`0` 会发送。
  /// ~end
  final int? score;

  /// ~english
  /// The new custom content. Not sent when `null`; `""` is sent.
  /// ~end
  ///
  /// ~chinese
  /// 修改后的自定义内容。为 `null` 时不发送；`""` 会发送。
  /// ~end
  final String? ext;

  ChatReactionUpdateV2({required this.reaction, this.score, this.ext});

  Map toJson() {
    Map data = {'reaction': reaction};
    if (score != null) {
      data['score'] = score;
    }
    if (ext != null) {
      data['ext'] = ext;
    }
    return data;
  }
}

/// ~english
/// Options for adding a reaction (Reaction V2).
/// ~end
///
/// ~chinese
/// 添加 Reaction 的选项（Reaction V2）。
/// ~end
class ChatAddReactionOptionV2 {
  /// ~english
  /// Whether to replace the other reactions added by the current user on the
  /// message. Defaults to `false`.
  /// ~end
  ///
  /// ~chinese
  /// 是否唯一添加，成功后当前用户在该消息上只保留这一种 Reaction。默认为 `false`。
  /// ~end
  final bool enforceUnique;

  /// ~english
  /// Whether to trigger an offline push. Defaults to `false`.
  /// ~end
  ///
  /// ~chinese
  /// 是否离线推送给原消息的发送方。默认为 `false`。
  /// ~end
  final bool offlinePush;

  ChatAddReactionOptionV2({
    this.enforceUnique = false,
    this.offlinePush = false,
  });

  Map toJson() {
    return {'enforceUnique': enforceUnique, 'offlinePush': offlinePush};
  }
}

/// ~english
/// The record of one user's reaction on a message (Reaction V2).
/// ~end
///
/// ~chinese
/// 某个用户在某条消息上的一条 Reaction 记录（Reaction V2）。
/// ~end
class ChatMessageReactionDetailV2 {
  /// ~english
  /// The message ID.
  /// ~end
  ///
  /// ~chinese
  /// 消息 ID。
  /// ~end
  final String messageId;

  /// ~english
  /// The user ID who added the reaction.
  /// ~end
  ///
  /// ~chinese
  /// 添加该 Reaction 的用户 ID。
  /// ~end
  final String userId;

  /// ~english
  /// The reaction identifier.
  /// ~end
  ///
  /// ~chinese
  /// Reaction 标识。
  /// ~end
  final String reaction;

  /// ~english
  /// The score.
  /// ~end
  ///
  /// ~chinese
  /// 分值。
  /// ~end
  final int score;

  /// ~english
  /// The custom content. Empty string when there is none.
  /// ~end
  ///
  /// ~chinese
  /// 自定义内容，无内容时为空字符串。
  /// ~end
  final String ext;

  /// ~english
  /// The time when the reaction was added.
  /// ~end
  ///
  /// ~chinese
  /// 添加该 Reaction 的时间。
  /// ~end
  final int createdAt;

  /// ~english
  /// The time when the score or the ext was last updated.
  /// ~end
  ///
  /// ~chinese
  /// 分值或自定义内容最后一次更新的时间。
  /// ~end
  final int updatedAt;

  ChatMessageReactionDetailV2({
    required this.messageId,
    required this.userId,
    required this.reaction,
    required this.score,
    required this.ext,
    required this.createdAt,
    required this.updatedAt,
  });

  factory ChatMessageReactionDetailV2.fromJson(Map map) {
    return ChatMessageReactionDetailV2(
      messageId: map['messageId'] ?? '',
      userId: map['userId'] ?? '',
      reaction: map['reaction'] ?? '',
      score: map['score'] ?? 0,
      ext: map['ext'] ?? '',
      createdAt: map['createdAt'] ?? 0,
      updatedAt: map['updatedAt'] ?? 0,
    );
  }

  Map toJson() {
    return {
      'messageId': messageId,
      'userId': userId,
      'reaction': reaction,
      'score': score,
      'ext': ext,
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    };
  }
}

/// ~english
/// The aggregation of one reaction on a message (Reaction V2).
/// ~end
///
/// ~chinese
/// 某条消息上一种 Reaction 的聚合信息（Reaction V2）。
/// ~end
class ChatMessageReactionV2 {
  /// ~english
  /// The reaction identifier.
  /// ~end
  ///
  /// ~chinese
  /// Reaction 标识。
  /// ~end
  final String reaction;

  /// ~english
  /// The number of users who added the reaction.
  /// ~end
  ///
  /// ~chinese
  /// 添加该 Reaction 的用户数。
  /// ~end
  final int count;

  /// ~english
  /// The sum of scores of all users.
  /// ~end
  ///
  /// ~chinese
  /// 所有用户的分值之和。
  /// ~end
  final int scoreSum;

  /// ~english
  /// The time when this reaction was first added.
  /// ~end
  ///
  /// ~chinese
  /// 该 Reaction 首次被添加的时间。
  /// ~end
  final int firstReactionAt;

  /// ~english
  /// The time when this reaction was last added.
  /// ~end
  ///
  /// ~chinese
  /// 该 Reaction 最后一次被添加的时间。
  /// ~end
  final int lastReactionAt;

  /// ~english
  /// The latest user IDs who added the reaction, at most 10, newest first.
  /// `null` means the local cache does not know.
  /// ~end
  ///
  /// ~chinese
  /// 最新添加该 Reaction 的用户 ID 列表，最多 10 个，新的在前。
  /// `null` 表示本地缓存未知。
  /// ~end
  final List<String>? latestUsers;

  ChatMessageReactionV2({
    required this.reaction,
    required this.count,
    required this.scoreSum,
    required this.firstReactionAt,
    required this.lastReactionAt,
    this.latestUsers,
  });

  factory ChatMessageReactionV2.fromJson(Map map) {
    List<String>? latestUsers;
    final rawLatestUsers = map['latestUsers'];
    if (rawLatestUsers is List) {
      latestUsers = rawLatestUsers.map((e) => e.toString()).toList();
    }
    return ChatMessageReactionV2(
      reaction: map['reaction'] ?? '',
      count: map['count'] ?? 0,
      scoreSum: map['scoreSum'] ?? 0,
      firstReactionAt: map['firstReactionAt'] ?? 0,
      lastReactionAt: map['lastReactionAt'] ?? 0,
      latestUsers: latestUsers,
    );
  }

  Map toJson() {
    Map data = {
      'reaction': reaction,
      'count': count,
      'scoreSum': scoreSum,
      'firstReactionAt': firstReactionAt,
      'lastReactionAt': lastReactionAt,
    };
    if (latestUsers != null) {
      data['latestUsers'] = latestUsers;
    }
    return data;
  }
}

/// ~english
/// The reaction summary of a message (Reaction V2).
/// ~end
///
/// ~chinese
/// 某条消息的 Reaction 汇总（Reaction V2）。
/// ~end
class ChatMessageReactionSummaryV2 {
  /// ~english
  /// The message ID.
  /// ~end
  ///
  /// ~chinese
  /// 消息 ID。
  /// ~end
  final String messageId;

  /// ~english
  /// The reactions whose count is greater than 0, ordered by the first reaction
  /// time from earliest to latest. Empty when the message has no reaction.
  /// ~end
  ///
  /// ~chinese
  /// 数量大于 0 的 Reaction 列表，按首次添加时间从早到晚排列。消息没有 Reaction 时为空列表。
  /// ~end
  final List<ChatMessageReactionV2> reactions;

  ChatMessageReactionSummaryV2({
    required this.messageId,
    required this.reactions,
  });

  /// ~english
  /// Gets one reaction of the summary.
  /// ~end
  ///
  /// ~chinese
  /// 获取汇总中的某一种 Reaction。
  /// ~end
  ChatMessageReactionV2? reaction(String reaction) {
    for (var item in reactions) {
      if (item.reaction == reaction) {
        return item;
      }
    }
    return null;
  }

  factory ChatMessageReactionSummaryV2.fromJson(Map map) {
    List<ChatMessageReactionV2> reactions = [];
    final rawReactions = map['reactions'];
    if (rawReactions is List) {
      for (var item in rawReactions) {
        reactions.add(ChatMessageReactionV2.fromJson(item));
      }
    }
    return ChatMessageReactionSummaryV2(
      messageId: map['messageId'] ?? '',
      reactions: reactions,
    );
  }

  Map toJson() {
    return {
      'messageId': messageId,
      'reactions': reactions.map((e) => e.toJson()).toList(),
    };
  }
}

/// ~english
/// One reaction operation in a Reaction V2 change.
/// ~end
///
/// ~chinese
/// Reaction V2 变化中的一次操作。
/// ~end
class ChatMessageReactionOperationV2 {
  /// ~english
  /// The operation type.
  /// ~end
  ///
  /// ~chinese
  /// 操作类型。
  /// ~end
  final ChatReactionOperationTypeV2 operation;

  /// ~english
  /// The record that was operated on. For Remove it is the record before
  /// removal.
  /// ~end
  ///
  /// ~chinese
  /// 被操作的记录。删除时为删除前的记录。
  /// ~end
  final ChatMessageReactionDetailV2 detail;

  ChatMessageReactionOperationV2({
    required this.operation,
    required this.detail,
  });

  factory ChatMessageReactionOperationV2.fromJson(Map map) {
    ChatReactionOperationTypeV2 operation = ChatReactionOperationTypeV2.Add;
    final rawOperation = map['operation'];
    if (rawOperation == 1) {
      operation = ChatReactionOperationTypeV2.Update;
    } else if (rawOperation == 2) {
      operation = ChatReactionOperationTypeV2.Remove;
    }
    return ChatMessageReactionOperationV2(
      operation: operation,
      detail: ChatMessageReactionDetailV2.fromJson(map['detail'] ?? {}),
    );
  }

  Map toJson() {
    return {'operation': operation.index, 'detail': detail.toJson()};
  }
}

/// ~english
/// The latest merged state of one message in a Reaction V2 change event.
/// ~end
///
/// ~chinese
/// Reaction V2 变化事件中某条消息合并后的最新状态。
/// ~end
class ChatMessageReactionChangeV2 {
  /// ~english
  /// The message ID.
  /// ~end
  ///
  /// ~chinese
  /// 消息 ID。
  /// ~end
  final String messageId;

  /// ~english
  /// The conversation type.
  /// ~end
  ///
  /// ~chinese
  /// 会话类型。
  /// ~end
  final ChatType conversationType;

  /// ~english
  /// The conversation ID.
  /// ~end
  ///
  /// ~chinese
  /// 会话 ID。
  /// ~end
  final String conversationId;

  /// ~english
  /// The latest summary of the message.
  /// ~end
  ///
  /// ~chinese
  /// 该消息最新的 Reaction 汇总。
  /// ~end
  final ChatMessageReactionSummaryV2 summary;

  /// ~english
  /// The latest reactions added by the current user. `null` means the current
  /// user's state is unknown.
  /// ~end
  ///
  /// ~chinese
  /// 当前用户添加的 Reaction 列表。`null` 表示当前用户的状态未知。
  /// ~end
  final List<String>? ownReactions;

  /// ~english
  /// The reactions whose count or score sum changed compared with the previous
  /// event.
  /// ~end
  ///
  /// ~chinese
  /// 相比上一次事件，数量或分值总和发生变化的 Reaction 列表。
  /// ~end
  final List<String> changedReactions;

  /// ~english
  /// The operations that caused this change. Only from server notifications.
  /// ~end
  ///
  /// ~chinese
  /// 导致本次变化的操作列表。仅来自服务端通知。
  /// ~end
  final List<ChatMessageReactionOperationV2>? operations;

  ChatMessageReactionChangeV2({
    required this.messageId,
    required this.conversationType,
    required this.conversationId,
    required this.summary,
    this.ownReactions,
    required this.changedReactions,
    this.operations,
  });

  factory ChatMessageReactionChangeV2.fromJson(Map map) {
    List<String>? ownReactions;
    final rawOwnReactions = map['ownReactions'];
    if (rawOwnReactions is List) {
      ownReactions = rawOwnReactions.map((e) => e.toString()).toList();
    }
    List<String> changedReactions = [];
    final rawChangedReactions = map['changedReactions'];
    if (rawChangedReactions is List) {
      changedReactions = rawChangedReactions.map((e) => e.toString()).toList();
    }
    List<ChatMessageReactionOperationV2>? operations;
    final rawOperations = map['operations'];
    if (rawOperations is List) {
      operations = [];
      for (var item in rawOperations) {
        operations.add(ChatMessageReactionOperationV2.fromJson(item));
      }
    }
    final rawConversationType = map['conversationType'];
    ChatType conversationType = ChatType.Chat;
    if (rawConversationType is int &&
        rawConversationType >= 0 &&
        rawConversationType < ChatType.values.length) {
      conversationType = ChatType.values[rawConversationType];
    }
    return ChatMessageReactionChangeV2(
      messageId: map['messageId'] ?? '',
      conversationType: conversationType,
      conversationId: map['conversationId'] ?? '',
      summary: ChatMessageReactionSummaryV2.fromJson(map['summary'] ?? {}),
      ownReactions: ownReactions,
      changedReactions: changedReactions,
      operations: operations,
    );
  }

  Map toJson() {
    Map data = {
      'messageId': messageId,
      'conversationType': conversationType.index,
      'conversationId': conversationId,
      'summary': summary.toJson(),
      'changedReactions': changedReactions,
    };
    if (ownReactions != null) {
      data['ownReactions'] = ownReactions;
    }
    if (operations != null) {
      data['operations'] = operations!.map((e) => e.toJson()).toList();
    }
    return data;
  }
}

/// ~english
/// The result of one message in a batch summary fetch (Reaction V2).
/// ~end
///
/// ~chinese
/// 批量获取 Reaction 汇总时某条消息的结果（Reaction V2）。
/// ~end
class ChatFetchReactionResultV2 {
  /// ~english
  /// The summary. `null` when the message failed.
  /// ~end
  ///
  /// ~chinese
  /// Reaction 汇总。该消息失败时为 `null`。
  /// ~end
  final ChatMessageReactionSummaryV2? summary;

  /// ~english
  /// The reactions added by the current user. `null` when the message failed.
  /// ~end
  ///
  /// ~chinese
  /// 当前用户添加的 Reaction 列表。该消息失败时为 `null`。
  /// ~end
  final List<String>? ownReactions;

  /// ~english
  /// The error code of the message. `0` when the message succeeded.
  /// ~end
  ///
  /// ~chinese
  /// 该消息的错误码。成功时为 `0`。
  /// ~end
  final int errorCode;

  /// ~english
  /// The error description of the message. `null` when the message succeeded.
  /// ~end
  ///
  /// ~chinese
  /// 该消息的错误描述。成功时为 `null`。
  /// ~end
  final String? errorDescription;

  ChatFetchReactionResultV2({
    this.summary,
    this.ownReactions,
    required this.errorCode,
    this.errorDescription,
  });

  factory ChatFetchReactionResultV2.fromJson(Map map) {
    ChatMessageReactionSummaryV2? summary;
    if (map['summary'] != null) {
      summary = ChatMessageReactionSummaryV2.fromJson(map['summary']);
    }
    List<String>? ownReactions;
    final rawOwnReactions = map['ownReactions'];
    if (rawOwnReactions is List) {
      ownReactions = rawOwnReactions.map((e) => e.toString()).toList();
    }
    return ChatFetchReactionResultV2(
      summary: summary,
      ownReactions: ownReactions,
      errorCode: map['errorCode'] ?? 0,
      errorDescription: map['errorDescription'],
    );
  }
}

/// ~english
/// The result of one message in a batch latest-users fetch (Reaction V2).
/// ~end
///
/// ~chinese
/// 批量获取 Reaction 最新用户时某条消息的结果（Reaction V2）。
/// ~end
class ChatFetchReactionLatestUsersResultV2 {
  /// ~english
  /// The latest user IDs keyed by reaction. `null` when the message failed.
  /// ~end
  ///
  /// ~chinese
  /// 按 Reaction 分组的最新用户 ID 列表。该消息失败时为 `null`。
  /// ~end
  final Map<String, List<String>>? latestUsers;

  /// ~english
  /// The error code of the message. `0` when the message succeeded.
  /// ~end
  ///
  /// ~chinese
  /// 该消息的错误码。成功时为 `0`。
  /// ~end
  final int errorCode;

  /// ~english
  /// The error description of the message. `null` when the message succeeded.
  /// ~end
  ///
  /// ~chinese
  /// 该消息的错误描述。成功时为 `null`。
  /// ~end
  final String? errorDescription;

  ChatFetchReactionLatestUsersResultV2({
    this.latestUsers,
    required this.errorCode,
    this.errorDescription,
  });

  factory ChatFetchReactionLatestUsersResultV2.fromJson(Map map) {
    Map<String, List<String>>? latestUsers;
    final rawLatestUsers = map['latestUsers'];
    if (rawLatestUsers is Map) {
      latestUsers = {};
      rawLatestUsers.forEach((key, value) {
        List<String> users = [];
        if (value is List) {
          users = value.map((e) => e.toString()).toList();
        }
        latestUsers![key.toString()] = users;
      });
    }
    return ChatFetchReactionLatestUsersResultV2(
      latestUsers: latestUsers,
      errorCode: map['errorCode'] ?? 0,
      errorDescription: map['errorDescription'],
    );
  }
}
