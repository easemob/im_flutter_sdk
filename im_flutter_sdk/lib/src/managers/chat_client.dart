import 'package:im_flutter_sdk/im_flutter_sdk.dart';
import 'package:im_flutter_sdk/src/tools/chat_extension.dart';
import 'package:im_flutter_sdk/src/tools/chat_log.dart';
import 'package:im_flutter_sdk_interface/im_flutter_sdk_interface.dart'
    as platform_interface;

/// ~english
/// The ChatClient class, which is the entry point of the Chat SDK.
/// With this class, you can log in, log out, and access other functionalities such as group and chatroom.
/// ~end
///
/// ~chinese
/// 该类是 Chat SDK 的入口，负责登录、退出及连接管理等，由此可以获得其他模块的入口。
/// ~end
class ChatClient {
  static ChatClient? _instance;

  static ChatClient get getInstance => _instance ??= ChatClient._internal();
  ChatClient._internal() {
    platform_interface.Client.instance.updateNativeHandler((call) async {
      Map<String, dynamic>? argMap = call.arguments;
      ChatLog.d("${call.method}: arguments: $argMap");
      if (call.method == ChatMethodKeys.onConnected) {
        return _onConnected();
      } else if (call.method == ChatMethodKeys.onDisconnected) {
        return _onDisconnected(argMap);
      } else if (call.method == ChatMethodKeys.onMultiDeviceGroupEvent) {
        _onMultiDeviceGroupEvent(argMap!);
      } else if (call.method == ChatMethodKeys.onMultiDeviceContactEvent) {
        _onMultiDeviceContactEvent(argMap!);
      } else if (call.method == ChatMethodKeys.onMultiDeviceThreadEvent) {
        _onMultiDeviceThreadEvent(argMap!);
      } else if (call.method ==
          ChatMethodKeys.onMultiDeviceRemoveMessagesEvent) {
        _onMultiDeviceRoamMessagesRemovedEvent(argMap!);
      } else if (call.method ==
          ChatMethodKeys.onMultiDevicesConversationEvent) {
        _onMultiDevicesConversationEvent(argMap!);
      } else if (call.method == ChatMethodKeys.onSendDataToFlutter) {
        _onReceiveCustomData(argMap!);
      } else if (call.method == ChatMethodKeys.onTokenWillExpire) {
        _onTokenWillExpire(argMap);
      } else if (call.method == ChatMethodKeys.onTokenDidExpire) {
        _onTokenDidExpire(argMap);
      } else if (call.method == ChatMethodKeys.onDataSyncStart) {
        _onDataSyncStart(argMap!);
      } else if (call.method == ChatMethodKeys.onDataSyncFinish) {
        _onDataSyncFinish(argMap!);
      } else if (call.method == ChatMethodKeys.onDatabaseOpened) {
        _onDatabaseOpened(argMap!);
      } else if (call.method == ChatMethodKeys.onOfflineMessageSyncStart) {
        _onOfflineMessageSyncStart(argMap);
      } else if (call.method == ChatMethodKeys.onOfflineMessageSyncFinish) {
        _onOfflineMessageSyncFinish(argMap);
      }
    });
  }

  Future<void> _onConnected() async {
    for (var handler in _connectionHandlers.values) {
      handler.onConnected?.call();
    }
  }

  Future<void> _onDisconnected(Map? map) async {
    final Object? rawCode = map?['errorCode'];
    final int? errorCode = rawCode is int ? rawCode : null;
    final String? deviceName = map?['deviceName'] as String?;
    final String? ext = map?['ext'] as String?;
    final LoginExtensionInfo? info = (deviceName == null || deviceName.isEmpty)
        ? null
        : LoginExtensionInfo(deviceName, ext: ext);
    for (var handler in _connectionHandlers.values) {
      handler.onDisconnected?.call(errorCode, info);
    }
  }

  void _onTokenWillExpire(Map? map) {
    for (var item in _connectionHandlers.values) {
      item.onTokenWillExpire?.call();
    }
  }

  void _onTokenDidExpire(Map? map) {
    for (var item in _connectionHandlers.values) {
      item.onTokenDidExpire?.call();
    }
  }

  void _onDataSyncStart(Map map) {
    for (var item in _connectionHandlers.values) {
      item.onDataSyncStart?.call(map['type']);
    }
  }

  void _onDataSyncFinish(Map map) {
    final error = map['error'] == null
        ? null
        : ChatError.fromJson(Map<String, dynamic>.from(map['error']));
    for (var item in _connectionHandlers.values) {
      item.onDataSyncFinish?.call(map['type'], error);
    }
  }

  void _onDatabaseOpened(Map map) {
    final error = map['error'] == null
        ? null
        : ChatError.fromJson(Map<String, dynamic>.from(map['error']));
    for (var item in _connectionHandlers.values) {
      item.onDatabaseOpened?.call(map['username'], error);
    }
  }

  void _onOfflineMessageSyncStart(Map? map) {
    for (var item in _connectionHandlers.values) {
      item.onOfflineMessageSyncStart?.call();
    }
  }

  void _onOfflineMessageSyncFinish(Map? map) {
    for (var item in _connectionHandlers.values) {
      item.onOfflineMessageSyncFinish?.call();
    }
  }

  Future<void> _onMultiDeviceGroupEvent(Map map) async {
    // A native event value the Dart table does not know must not crash the
    // handler: an unmapped value used to abort integration tests on iOS while
    // they were still loading. ChatMultiDevicesEvent.UnKnow mirrors the native
    // "unknown event" value (-1).
    ChatMultiDevicesEvent event =
        convertIntToChatMultiDevicesEvent(map['event']) ??
            ChatMultiDevicesEvent.UnKnow;
    String target = map['target'];
    List<String>? users = map.getList("userIds");

    for (var handler in _multiDeviceHandlers.values) {
      handler.onGroupEvent?.call(event, target, users);
    }
  }

  Future<void> _onMultiDeviceContactEvent(Map map) async {
    ChatMultiDevicesEvent event =
        convertIntToChatMultiDevicesEvent(map['event']) ??
            ChatMultiDevicesEvent.UnKnow;
    String target = map['target'];
    String? ext = map['ext'];

    for (var handler in _multiDeviceHandlers.values) {
      handler.onContactEvent?.call(event, target, ext);
    }
  }

  Future<void> _onMultiDeviceThreadEvent(Map map) async {
    ChatMultiDevicesEvent event =
        convertIntToChatMultiDevicesEvent(map['event']) ??
            ChatMultiDevicesEvent.UnKnow;
    String target = map['target'] ?? '';
    List<String> users = map.getList("userIds") ?? [];

    for (var handler in _multiDeviceHandlers.values) {
      handler.onChatThreadEvent?.call(event, target, users);
    }
  }

  Future<void> _onMultiDeviceRoamMessagesRemovedEvent(Map map) async {
    String convId = map['convId'];
    String deviceId = map['deviceId'];
    for (var handler in _multiDeviceHandlers.values) {
      handler.onRemoteMessagesRemoved?.call(convId, deviceId);
    }
  }

  Future<void> _onMultiDevicesConversationEvent(Map map) async {
    ChatMultiDevicesEvent event =
        convertIntToChatMultiDevicesEvent(map['event']) ??
            ChatMultiDevicesEvent.UnKnow;
    String convId = map['convId'];
    ChatConversationType type = ChatConversationType.values[map['convType']];
    for (var handler in _multiDeviceHandlers.values) {
      handler.onConversationEvent?.call(event, convId, type);
    }
  }

  void _onReceiveCustomData(Map map) {
    customEventHandler?.call(map);
  }

  ChatManager? _chatManager;
  ChatContactManager? _contactManager;
  ChatGroupManager? _groupManager;
  ChatRoomManager? _roomManager;
  ChatPresenceManager? _presenceManager;
  ChatPushManager? _pushManager;
  ChatThreadManager? _threadManager;
  ChatUserInfoManager? _userInfoManager;

  ChatManager get chatManager => _chatManager ??= ChatManager();
  ChatContactManager get contactManager =>
      _contactManager ??= ChatContactManager();
  ChatRoomManager get chatRoomManager => _roomManager ??= ChatRoomManager();
  ChatGroupManager get groupManager => _groupManager ??= ChatGroupManager();
  ChatPushManager get pushManager => _pushManager ??= ChatPushManager();
  ChatPresenceManager get presenceManager =>
      _presenceManager ??= ChatPresenceManager();
  ChatUserInfoManager get userInfoManager =>
      _userInfoManager ??= ChatUserInfoManager();

  ChatThreadManager get chatThreadManager =>
      _threadManager ??= ChatThreadManager();

  String? get currentUserId => _currentUserId;
  String? _currentUserId;

  ChatOptions? get options => _options;
  ChatOptions? _options;

  final Map<String, ConnectionEventHandler> _connectionHandlers = {};
  final Map<String, ChatMultiDeviceEventHandler> _multiDeviceHandlers = {};

  void Function(Map map)? customEventHandler;

  void _updataHandler() {
    chatManager;
    contactManager;
    chatRoomManager;
    groupManager;
    pushManager;
    presenceManager;
    userInfoManager;
    chatThreadManager;
  }

  /// ~english
  /// Adds the connection event handler. After calling this method, you can handle new connection events when they arrive.
  ///
  /// Param [identifier] The custom handler identifier, which is used to find the corresponding handler.
  ///
  /// Param [handler] The handler for connection event. See [ConnectionEventHandler].
  /// ~end
  ///
  /// ~chinese
  /// 添加连接状态监听事件。
  ///
  /// Param [identifier] 监听事件对应 ID。
  ///
  /// Param [handler] 监听的事件。 请见 [ConnectionEventHandler]。
  /// ~end
  void addConnectionEventHandler(
    String identifier,
    ConnectionEventHandler handler,
  ) {
    _connectionHandlers[identifier] = handler;
  }

  /// ~english
  /// Removes the connection event handler.
  ///
  /// Param [identifier] The custom handler identifier.
  /// ~end
  ///
  /// ~chinese
  /// 移除连接状态监听事件。
  ///
  /// Param [identifier] 监听事件对应 ID。
  /// ~end
  void removeConnectionEventHandler(String identifier) {
    _connectionHandlers.remove(identifier);
  }

  /// ~english
  /// Gets the connection event handler.
  ///
  /// Param [identifier] The custom handler identifier.
  ///
  /// **Return** The connection event handler.
  /// ~end
  ///
  /// ~chinese
  /// 获取连接状态监听事件。
  ///
  /// Param [identifier] 监听事件对应 ID。
  ///
  /// **Return** 连接状态监听。
  /// ~end
  ConnectionEventHandler? getConnectionEventHandler(String identifier) {
    return _connectionHandlers[identifier];
  }

  /// ~english
  /// Clears all connection event handlers.
  /// ~end
  ///
  /// ~chinese
  /// 清除所以连接状态监听。
  /// ~end
  void clearConnectionEventHandlers() {
    return _connectionHandlers.clear();
  }

  /// ~english
  /// Adds the multi-device event handler. After calling this method, you can handle for new multi-device events when they arrive.
  ///
  /// Param [identifier] The custom handler identifier, which is used to find the corresponding handler.
  ///
  /// Param [handler] The handler multi-device event. See [ChatMultiDeviceEventHandler].
  /// ~end
  ///
  /// ~chinese
  /// 添加多设备事件监听。
  ///
  /// Param [identifier] 多设备事件监听对应 ID。
  ///
  /// Param [handler] 多设备事件监听。 请见 [ChatMultiDeviceEventHandler]。
  /// ~end
  void addMultiDeviceEventHandler(
    String identifier,
    ChatMultiDeviceEventHandler handler,
  ) {
    _multiDeviceHandlers[identifier] = handler;
  }

  /// ~english
  /// Removes the multi-device event handler.
  ///
  /// Param [identifier] The custom handler identifier.
  /// ~end
  ///
  /// ~chinese
  /// 移除多设备事件监听。
  ///
  /// Param [identifier] 要移除多设备事件监听对应的 ID。
  /// ~end
  void removeMultiDeviceEventHandler(String identifier) {
    _multiDeviceHandlers.remove(identifier);
  }

  /// ~english
  /// Gets the multi-device event handler.
  ///
  /// Param [identifier] The custom handler identifier.
  ///
  /// **Return** The multi-device event handler.
  /// ~end
  ///
  /// ~chinese
  /// 获取多设备事件监听。
  ///
  /// Param [identifier] 多设备事件监听对应的 ID。
  ///
  /// **Return** 多设备事件监听。
  /// ~end
  ChatMultiDeviceEventHandler? getMultiDeviceEventHandler(String identifier) {
    return _multiDeviceHandlers[identifier];
  }

  /// ~english
  /// Clears all multi-device event handlers.
  /// ~end
  ///
  /// ~chinese
  /// 清除所有多设备事件监听。
  /// ~end
  void clearMultiDeviceEventHandlers() {
    return _multiDeviceHandlers.clear();
  }

  /// ~english
  /// Starts contact and group, chatroom callback.
  ///
  /// Call this method when you UI is ready, then will receive [ChatRoomEventHandler], [ChatContactEventHandler], [ChatGroupEventHandler] event.
  /// ~end
  ///
  /// ~chinese
  /// 开始回调通知。
  ///
  /// 当UI准备好后调用，调用之后才能收到 [ChatRoomEventHandler], [ChatContactEventHandler], [ChatGroupEventHandler] 监听。
  /// ~end
  Future<void> startCallback() async {
    try {
      await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.startCallback,
      );
    } catch (e) {
      rethrow;
    }
  }

  @Deprecated('Use getConnectionState instead.')

  /// ~english
  /// Checks whether the SDK is connected to the chat server.
  ///
  /// Deprecated. Use [getConnectionState] instead.
  ///
  /// **Return** Whether the SDK is connected to the chat server.
  /// `true`: The SDK is connected to the chat server.
  /// `false`: The SDK is not connected to the chat server.
  /// ~end
  ///
  /// ~chinese
  /// 检查 SDK 是否连接到 Chat 服务器。
  ///
  /// 已废弃，请使用 [getConnectionState]。
  ///
  /// **Return** SDK 是否连接到 Chat 服务器。
  /// - `true`：是；
  /// - `false`：否。
  /// ~end
  Future<bool> isConnected() async {
    try {
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.isConnected,
      );
      ChatError.hasErrorFromResult(result);
      return result.boolValue(ChatMethodKeys.isConnected);
    } catch (e) {
      rethrow;
    }
  }

  // 5.2.0

  /// ~english
  /// Gets the current connection state between the SDK and the chat server.
  ///
  /// **Return** The connection state. See [ChatConnectionState].
  /// - [ChatConnectionState.connected]: The SDK is connected to the chat server.
  /// - [ChatConnectionState.disconnected]: The SDK is disconnected from the chat server.
  /// - [ChatConnectionState.connecting]: The SDK is connecting to the chat server.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 获取 SDK 与聊天服务器的当前连接状态。
  ///
  /// **Return** 连接状态，详见 [ChatConnectionState]。
  /// - [ChatConnectionState.connected]：已连接；
  /// - [ChatConnectionState.disconnected]：已断开；
  /// - [ChatConnectionState.connecting]：正在连接。
  ///
  /// **Throws** 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<ChatConnectionState> getConnectionState() async {
    try {
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.getConnectionState,
      );
      ChatError.hasErrorFromResult(result);
      return ChatConnectionState
          .values[result[ChatMethodKeys.getConnectionState]];
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets the Agora RTC token, token expiration time, and RTC UID matching the current Agora Chat user ID according to the channel name.
  ///
  /// You must enable the Agora RTC feature before calling this API.
  ///
  /// If [channelName] is set to `null`, an RTC token valid for all channels will be generated.
  ///
  /// **Param** [channelName] The Agora RTC channel name.
  ///
  /// **Return** The RTC token information. See [ChatRTCTokenInfo].
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 根据频道名称获取 RTC token、token 过期时间以及当前即时通讯 IM 用户 ID 对应的 RTC UID。
  ///
  /// 调用该接口前需要先开通 RTC 功能。
  ///
  /// 如果 [channelName] 设置为 `null`，会生成支持所有频道的 RTC token。
  ///
  /// **Param** [channelName] 声网 RTC 频道名称。
  ///
  /// **Return** RTC Token 信息，详见 [ChatRTCTokenInfo]。
  ///
  /// **Throws** 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<ChatRTCTokenInfo> fetchRTCTokenInfo({String? channelName}) async {
    try {
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.fetchRTCTokenInfo,
        {'channelName': channelName},
      );
      ChatError.hasErrorFromResult(result);
      return ChatRTCTokenInfo.fromJson(
          result[ChatMethodKeys.fetchRTCTokenInfo]);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets the Agora Chat user IDs matching the Agora RTC UIDs.
  ///
  /// **Param** [rtcUids] The Agora RTC UID list.
  ///
  /// **Return** The map of Agora RTC UIDs to Agora Chat user IDs.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 获取声网 RTC UID 对应的即时通讯 IM 用户 ID。
  ///
  /// **Param** [rtcUids] 声网 RTC UID 列表。
  ///
  /// **Return** 声网 RTC UID 与即时通讯 IM 用户 ID 的映射表。
  ///
  /// **Throws** 如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<Map<int, String>> fetchUsersByRtcUids(List<int> rtcUids) async {
    try {
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.fetchUsersByRtcUids,
        {'rtcUids': rtcUids},
      );
      ChatError.hasErrorFromResult(result);
      Map data = result[ChatMethodKeys.fetchUsersByRtcUids];
      return data.map(
        (key, value) => MapEntry(int.parse(key.toString()), value as String),
      );
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets the current login user ID.
  ///
  /// **Return** The current login user ID.
  /// ~end
  ///
  /// ~chinese
  /// 获取当前登录的用户 ID。
  ///
  /// **Return** 当前登录的用户 ID。
  /// ~end
  Future<String?> getCurrentUserId() async {
    try {
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.getCurrentUser,
      );
      ChatError.hasErrorFromResult(result);
      _currentUserId = result[ChatMethodKeys.getCurrentUser];
      if (_currentUserId != null) {
        if (_currentUserId!.isEmpty) {
          _currentUserId = null;
        }
      }
      return _currentUserId;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets the token of the current logged-in user.
  /// ~end
  ///
  /// ~chinese
  /// 获取当前登录账号的 Token。
  ///
  /// **Return** 当前登录账号的 Token。
  /// ~end
  Future<String> getAccessToken() async {
    try {
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.getToken,
      );
      ChatError.hasErrorFromResult(result);
      return result[ChatMethodKeys.getToken];
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets the current device ID.
  ///
  /// **Return** The current device ID.
  /// ~end
  ///
  /// ~chinese
  /// 获取当前设备 ID。
  ///
  /// **Return** 当前设备 ID。
  /// ~end
  Future<String> getCurrentDeviceId() async {
    try {
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.getCurrentDeviceId,
      );
      ChatError.hasErrorFromResult(result);
      ChatDeviceInfo deviceInfo = ChatDeviceInfo.fromJson(
        result[ChatMethodKeys.getCurrentDeviceId],
      );
      return deviceInfo.deviceUUID ?? '';
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Initializes the SDK.
  ///
  /// Param [options] The configurations: [ChatOptions]. Ensure that you set this parameter.
  /// ~end
  ///
  /// ~chinese
  /// 初始化 SDK。
  ///
  /// Param [options] 配置，不可为空。
  /// ~end
  Future<void> init(ChatOptions options) async {
    _updataHandler();

    try {
      _options = options;
      ChatLog.v('init');
      await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.init,
        options.toJson(),
      );
      _currentUserId = await getCurrentUserId();
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Logs in to the chat server with a user ID and token.
  /// ~end
  ///
  /// ~chinese
  /// 使用用户 ID 和 Token 登录聊天服务器。
  /// ~end
  Future<void> loginWithToken(String userId, String token) async {
    try {
      ChatLog.v('loginWithToken: $userId, ******');
      Map req = {'userId': userId, 'token': token};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.login,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _currentUserId = userId;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Renews the token of the current login session.
  /// ~end
  ///
  /// ~chinese
  /// 更新当前登录会话的 Token。
  /// ~end
  Future<void> renewToken(String token) async {
    try {
      Map req = {'token': token};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.renewToken,
        req,
      );
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Logs out.
  ///
  /// Param [unbindDeviceToken] Whether to unbind the token upon logout.
  ///
  /// `true` (default) Yes.
  /// `false` No.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 退出登录。
  ///
  /// Param [unbindDeviceToken] 退出时是否解绑设备 token。
  /// - （默认）`true`：是。
  /// - `false`：否。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<void> logout([bool unbindDeviceToken = true]) async {
    try {
      ChatLog.v('logout unbindDeviceToken: $unbindDeviceToken');
      Map req = {'unbindToken': unbindDeviceToken};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.logout,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _clearAllInfo();
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Updates the App Key, which is the unique identifier to access Agora Chat.
  ///
  /// You can retrieve the new App Key from Agora Console.
  ///
  /// As this key controls all access to Agora Chat for your app, you can only update the key when the current user is logged out.
  ///
  /// Param [newAppKey] The App Key. Ensure that you set this parameter.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 修改 App Key。
  ///
  /// @note
  /// 只有在未登录状态才能修改 App Key。
  ///
  /// Param [newAppKey] App Key，请确保设置该参数。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<bool> changeAppKey({required String newAppKey}) async {
    try {
      ChatLog.v('changeAppKey');
      Map req = {'appKey': newAppKey};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.changeAppKey,
        req,
      );
      ChatError.hasErrorFromResult(result);
      return result.boolValue(ChatMethodKeys.changeAppKey);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Updates the App Id, which is the unique identifier to access Agora Chat.
  ///
  /// You can retrieve the new App Key from Agora Console.
  ///
  /// As this key controls all access to Agora Chat for your app, you can only update the key when the current user is logged out.
  ///
  /// Param [newAppId] The App Id. Ensure that you set this parameter.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 修改 App Id
  ///
  /// @note
  /// 只有在未登录状态才能修改 App Id
  ///
  /// Param [newAppId] App Id
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<bool> changeAppId({required String newAppId}) async {
    try {
      ChatLog.v('newAppId: $newAppId');
      Map req = {'appId': newAppId};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.changeAppId,
        req,
      );
      ChatError.hasErrorFromResult(result);
      return result.boolValue(ChatMethodKeys.changeAppKey);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Compresses the debug log into a gzip archive.
  ///
  /// Best practice is to delete this debug archive as soon as it is no longer used.
  ///
  /// **Return** The path of the compressed gzip file.
  ///
  /// **Throws** A description of the exception. See [ChatError].
  /// ~end
  ///
  /// ~chinese
  /// 压缩 log 文件，并返回压缩后的文件路径。强烈建议方法完成之后删除该压缩文件。
  ///
  /// **Return** 压缩后的 log 文件路径。
  ///
  /// **Throws**  如果有异常会在这里抛出，包含错误码和错误描述，详见 [ChatError]。
  /// ~end
  Future<String> compressLogs() async {
    try {
      ChatLog.v('compressLogs:');
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.compressLogs,
      );
      ChatError.hasErrorFromResult(result);
      return result[ChatMethodKeys.compressLogs];
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Gets the devices logged in to the specified account by token.
  /// ~end
  ///
  /// ~chinese
  /// 使用 Token 获取指定账号当前登录的设备列表。
  /// ~end
  Future<List<ChatDeviceInfo>> fetchLoggedInDevices({
    required String userId,
    required String token,
  }) async {
    try {
      Map req = {'userId': userId, 'token': token};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.getLoggedInDevicesFromServer,
        req,
      );
      ChatError.hasErrorFromResult(result);
      List<ChatDeviceInfo> list = [];
      result[ChatMethodKeys.getLoggedInDevicesFromServer]?.forEach((info) {
        list.add(ChatDeviceInfo.fromJson(info));
      });
      return list;
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Forces the specified account to log out from one device by token.
  /// ~end
  ///
  /// ~chinese
  /// 使用 Token 将指定账号的一个设备踢下线。
  /// ~end
  Future<void> kickDevice({
    required String userId,
    required String token,
    required String resource,
  }) async {
    try {
      Map req = {'userId': userId, 'token': token, 'resource': resource};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.kickDevice,
        req,
      );
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Forces the specified account to log out from all devices by token.
  /// ~end
  ///
  /// ~chinese
  /// 使用 Token 将指定账号的全部设备踢下线。
  /// ~end
  Future<void> kickAllDevices({
    required String userId,
    required String token,
  }) async {
    try {
      Map req = {'userId': userId, 'token': token};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.kickAllDevices,
        req,
      );
      ChatError.hasErrorFromResult(result);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateUsingHttpsOnlySetting(bool usingHttpsOnly) async {
    try {
      Map req = {'usingHttpsOnly': usingHttpsOnly};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.updateUsingHttpsOnlySetting,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _options = _options?.copyWith(usingHttpsOnly: usingHttpsOnly);
    } catch (e) {
      rethrow;
    }
  }

  /// ~english
  /// Updates the login extension information.
  /// ~end
  ///
  /// ~chinese
  /// 更新登录扩展信息。
  /// ~end
  Future<void> updateLoginExtensionInfoSetting(String extension) async {
    try {
      Map req = {'extension': extension};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.updateLoginExtensionInfo,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _options = _options?.copyWith(loginExtension: extension);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateDeleteMessagesWhenLeaveGroupSetting(
    bool deleteMessagesWhenLeaveGroup,
  ) async {
    try {
      Map req = {'deleteMessagesWhenLeaveGroup': deleteMessagesWhenLeaveGroup};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.updateDeleteMessagesWhenLeaveGroupSetting,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _options = _options?.copyWith(
        deleteMessagesWhenLeaveGroup: deleteMessagesWhenLeaveGroup,
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateDeleteMessageWhenLeaveRoomSetting(
    bool deleteMessageWhenLeaveRoom,
  ) async {
    try {
      Map req = {'deleteMessageWhenLeaveRoom': deleteMessageWhenLeaveRoom};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.updateDeleteMessageWhenLeaveRoomSetting,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _options = _options?.copyWith(
        deleteMessageWhenLeaveRoom: deleteMessageWhenLeaveRoom,
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateRoomOwnerCanLeaveSetting(bool roomOwnerCanLeave) async {
    try {
      Map req = {'roomOwnerCanLeave': roomOwnerCanLeave};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.updateRoomOwnerCanLeaveSetting,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _options = _options?.copyWith(roomOwnerCanLeave: roomOwnerCanLeave);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateAutoAcceptGroupInvitationSetting(
    bool autoAcceptGroupInvitation,
  ) async {
    try {
      Map req = {'autoAcceptGroupInvitation': autoAcceptGroupInvitation};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.updateAutoAcceptGroupInvitationSetting,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _options = _options?.copyWith(
        autoAcceptGroupInvitation: autoAcceptGroupInvitation,
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateAutoAcceptFriendInvitationSetting(
    bool acceptInvitationAlways,
  ) async {
    try {
      Map req = {'acceptInvitationAlways': acceptInvitationAlways};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.updateAcceptInvitationAlways,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _options = _options?.copyWith(
        acceptInvitationAlways: acceptInvitationAlways,
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateAutoDownloadAttachmentThumbnailSetting(
    bool autoDownloadThumbnail,
  ) async {
    try {
      Map req = {'autoDownloadThumbnail': autoDownloadThumbnail};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.updateAutoDownloadAttachmentThumbnailSetting,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _options = _options?.copyWith(
        autoDownloadThumbnail: autoDownloadThumbnail,
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateDeliveryAckSetting(bool requireDeliveryAck) async {
    try {
      Map req = {'requireDeliveryAck': requireDeliveryAck};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.updateDeliveryAckSetting,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _options = _options?.copyWith(requireDeliveryAck: requireDeliveryAck);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateSortMessageByServerTimeSetting(
    bool sortMessageByServerTime,
  ) async {
    try {
      Map req = {'sortMessageByServerTime': sortMessageByServerTime};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.updateSortMessageByServerTimeSetting,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _options = _options?.copyWith(
        sortMessageByServerTime: sortMessageByServerTime,
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateMessagesReceiveCallbackIncludeSendSetting(
    bool includeSend,
  ) async {
    try {
      Map req = {'includeSend': includeSend};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.updateMessagesReceiveCallbackIncludeSendSetting,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _options = _options?.copyWith(
        messagesReceiveCallbackIncludeSend: includeSend,
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<void> updateRegradeMessagesAsReadSetting(bool isRead) async {
    try {
      Map req = {'isRead': isRead};
      Map result = await platform_interface.Client.instance.callNativeMethod(
        ChatMethodKeys.updateRegradeMessagesSetting,
        req,
      );
      ChatError.hasErrorFromResult(result);
      _options = _options?.copyWith(regardImportMessagesAsRead: isRead);
    } catch (e) {
      rethrow;
    }
  }

  void _clearAllInfo() {
    _currentUserId = null;
    userInfoManager.clearUserInfoCache();
  }
}
