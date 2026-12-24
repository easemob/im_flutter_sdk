// ignore_for_file: constant_identifier_names

/// ~english
/// The error class defined by the SDK.
/// ~end
///
/// ~chinese
/// SDK 定义的错误类。
/// ~end
class ChatError {
  ChatError(this.code, this.description);

  /// ~english
  /// The app has not enabled the Reaction service.
  /// ~end
  ///
  /// ~chinese
  /// App 未开通 Reaction 服务。
  /// ~end
  static const int REACTION_NOT_ENABLED = 1303;

  /// ~english
  /// The Reaction `ext` exceeds 1,024 bytes.
  /// ~end
  ///
  /// ~chinese
  /// Reaction 的 `ext` 超过 1,024 字节。
  /// ~end
  static const int REACTION_EXT_TOO_LARGE = 1307;

  /// ~english
  /// The Reaction record to update does not exist.
  /// ~end
  ///
  /// ~chinese
  /// 要修改的 Reaction 记录不存在。
  /// ~end
  static const int REACTION_UPDATE_TARGET_NOT_FOUND = 1309;

  /// ~english
  /// The current user is not allowed to add or update a Reaction on the
  /// message.
  /// ~end
  ///
  /// ~chinese
  /// 当前用户无权对该消息添加或修改 Reaction。
  /// ~end
  static const int REACTION_MESSAGE_NOT_ALLOWED = 1311;

  /// ~english
  /// The error code.
  /// ~end
  ///
  /// ~chinese
  /// 错误码。
  /// ~end
  final int code;

  /// ~english
  /// The error description.
  /// ~end
  ///
  /// ~chinese
  /// 错误描述。
  /// ~end
  final String description;

  factory ChatError.fromJson(Map map) {
    return ChatError(map['code'], map['description']);
  }

  static void hasErrorFromResult(Map map) {
    if (map['error'] == null) {
      return;
    } else {
      try {
        throw (ChatError.fromJson(map['error']));
        // ignore: empty_catches
      } on Exception {}
    }
  }

  @override
  String toString() {
    return "code: $code desc: $description";
  }
}
