import 'package:im_flutter_sdk/im_flutter_sdk.dart';

import '../api_entry.dart';

/// ChatRoomManager related entries.
final roomApis = <ApiEntry>[
  ApiEntry(
    name: 'ChatRoomManager.joinChatRoom',
    group: 'ChatRoomManager',
    description: '加入聊天室。',
    paramsTemplate: '{"roomId": "roomId"}',
    invoke: (p) => ChatClient.getInstance.chatRoomManager.joinChatRoom(
      p['roomId'] as String,
    ),
  ),
  ApiEntry(
    name: 'ChatRoomManager.leaveChatRoom',
    group: 'ChatRoomManager',
    description: '退出聊天室。',
    paramsTemplate: '{"roomId": "roomId"}',
    invoke: (p) => ChatClient.getInstance.chatRoomManager.leaveChatRoom(
      p['roomId'] as String,
    ),
  ),
  ApiEntry(
    name: 'ChatRoomManager.updateChatRoomAnnouncement',
    group: 'ChatRoomManager',
    description: '更新聊天室公告。',
    paramsTemplate: '{"roomId": "roomId", "announcement": "announcement"}',
    invoke: (p) =>
        ChatClient.getInstance.chatRoomManager.updateChatRoomAnnouncement(
      p['roomId'] as String,
      p['announcement'] as String,
    ),
  ),
  ApiEntry(
    name: 'ChatRoomManager.fetchChatRoomAnnouncement',
    group: 'ChatRoomManager',
    description: '从服务器获取聊天室公告。',
    paramsTemplate: '{"roomId": "roomId"}',
    invoke: (p) => ChatClient.getInstance.chatRoomManager
        .fetchChatRoomAnnouncement(p['roomId'] as String),
  ),
  ApiEntry(
    name: 'ChatRoomManager.muteChatRoomMembers',
    group: 'ChatRoomManager',
    description: '禁言聊天室成员，duration 为禁言时长（毫秒）。',
    paramsTemplate:
        '{"roomId": "roomId", "muteMembers": ["userId"], "duration": 60000}',
    invoke: (p) => ChatClient.getInstance.chatRoomManager.muteChatRoomMembers(
      p['roomId'] as String,
      (p['muteMembers'] as List).cast<String>(),
      duration: p['duration'] as int? ?? -1,
    ),
  ),
  ApiEntry(
    name: 'ChatRoomManager.unMuteChatRoomMembers',
    group: 'ChatRoomManager',
    description: '解除聊天室成员禁言。',
    paramsTemplate: '{"roomId": "roomId", "unMuteMembers": ["userId"]}',
    invoke: (p) => ChatClient.getInstance.chatRoomManager.unMuteChatRoomMembers(
      p['roomId'] as String,
      (p['unMuteMembers'] as List).cast<String>(),
    ),
  ),
  ApiEntry(
    name: 'ChatRoomManager.fetchChatRoomMuteList',
    group: 'ChatRoomManager',
    description: '获取聊天室禁言列表（成员 ID 列表）。',
    paramsTemplate: '{"roomId": "roomId", "pageNum": 1, "pageSize": 200}',
    invoke: (p) => ChatClient.getInstance.chatRoomManager.fetchChatRoomMuteList(
      p['roomId'] as String,
      pageNum: p['pageNum'] as int? ?? 1,
      pageSize: p['pageSize'] as int? ?? 200,
    ),
  ),
  // HIM-24589: fetchChatRoomMuteListFromServer is hidden in 5.2.0 because the
  // iOS native SDK has no chat room mute list API returning durations, so the
  // platforms are not aligned. Re-expose in 5.2.1 if iOS catches up.
  // ApiEntry(
  //   name: 'ChatRoomManager.fetchChatRoomMuteListFromServer',
  //   group: 'ChatRoomManager',
  //   description:
  //       '从服务器获取聊天室禁言列表（5.2.0 新增，返回成员 ID 到禁言时长的 Map）。iOS 原生不支持，返回错误码 111。',
  //   paramsTemplate: '{"roomId": "roomId", "pageNum": 1, "pageSize": 200}',
  //   invoke: (p) =>
  //       ChatClient.getInstance.chatRoomManager.fetchChatRoomMuteListFromServer(
  //     p['roomId'] as String,
  //     pageNum: p['pageNum'] as int? ?? 1,
  //     pageSize: p['pageSize'] as int? ?? 200,
  //   ),
  // ),
];
