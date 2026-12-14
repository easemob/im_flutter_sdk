import 'package:flutter_test/flutter_test.dart';
import 'package:im_flutter_sdk/im_flutter_sdk.dart';
import 'package:im_flutter_sdk_interface/im_flutter_sdk_interface.dart';

import '../support/recording_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Client originalClient;
  late RecordingClient recordingClient;

  setUp(() {
    originalClient = Client.instance;
    recordingClient = RecordingClient((manager, method, arguments) async {
      return <String, Object?>{
        method: Map<String, dynamic>.from(arguments as Map),
      };
    });
    Client.instance = recordingClient;
  });

  tearDown(() {
    Client.instance = originalClient;
  });

  test('sendMessage preserves the outgoing text-message contract', () async {
    final message = ChatMessage.createTxtSendMessage(
      targetId: 'room-001',
      content: 'hello',
      targetLanguages: <String>['zh-Hans', 'en'],
      chatType: ChatType.ChatRoom,
    )
      ..from = 'alice'
      ..localTime = 1700000000000
      ..serverTime = 0
      ..attributes = <String, Object>{
        'trace': 'trace-001',
        'retry': 2,
        'silent': true,
        'score': 1.5,
        'meta': <String, Object>{'source': 'contract-test', 'level': 3},
        'tags': <String>['a', 'b'],
      }
      ..deliverOnlineOnly = true
      ..receiverList = <String>['bob', 'carol']
      ..chatroomMessagePriority = ChatRoomMessagePriority.High;
    final localId = message.msgId;

    final returned = await ChatClient.getInstance.chatManager.sendMessage(
      message,
    );

    expect(returned, same(message));
    expect(recordingClient.calls, hasLength(1));
    final call = recordingClient.calls.single;
    expect(call.manager, 'chat');
    expect(call.method, 'sendMessage');
    expect(call.arguments, <String, Object?>{
      'from': 'alice',
      'to': 'room-001',
      'body': <String, Object>{
        'type': MessageType.TXT.index,
        'content': 'hello',
        'targetLanguages': <String>['zh-Hans', 'en'],
      },
      'attributes': <String, Object>{
        'trace': 'trace-001',
        'retry': 2,
        'silent': true,
        'score': 1.5,
        'meta': <String, Object>{'source': 'contract-test', 'level': 3},
        'tags': <String>['a', 'b'],
      },
      'direction': MessageDirection.SEND.index,
      'hasRead': true,
      'hasReadAck': false,
      'hasDeliverAck': false,
      'needGroupAck': false,
      'msgId': localId,
      'convId': 'room-001',
      'chatType': ChatType.ChatRoom.index,
      'localTime': 1700000000000,
      'serverTime': 0,
      'status': MessageStatus.PROGRESS.index,
      'isThread': false,
      'isContentReplaced': false,
      'chatroomMessagePriority': ChatRoomMessagePriority.High.index,
      'deliverOnlineOnly': true,
      'receiverList': <String>['bob', 'carol'],
    });
  });

  const keys = [
    'conversationUpdateEnabled',
    'unreadEnabled',
    'historyStorageEnabled'
  ];

  test('all 27 combinations preserve presence across history and forwarding',
      () {
    const values = [null, true, false];
    final source =
        ChatMessage.createTxtSendMessage(targetId: 'peer', content: 'hi');
    for (final update in values) {
      for (final unread in values) {
        for (final history in values) {
          final controls = {
            if (update != null) keys[0]: update,
            if (unread != null) keys[1]: unread,
            if (history != null) keys[2]: history,
          };
          final received = ChatMessage.fromJson({
            ...source.toJson(),
            ...controls,
            'hasRead': false,
            'direction': MessageDirection.RECEIVE.index,
          });
          expect(received.conversationUpdateEnabled, update ?? true);
          expect(received.unreadEnabled, unread ?? true);
          expect(received.historyStorageEnabled, history ?? true);
          expect(received.hasRead, isFalse);
          final forwarded = ChatMessage.fromJson(received.toJson()).toJson();
          expect({
            for (final k in keys)
              if (forwarded.containsKey(k)) k: forwarded[k]
          }, controls);
        }
      }
    }
  });

  test('reading defaults never opts commands, rooms or threads into controls',
      () {
    for (final message in [
      ChatMessage.createCmdSendMessage(targetId: 'peer', action: 'test'),
      ChatMessage.createTxtSendMessage(
          targetId: 'room', content: 'hi', chatType: ChatType.ChatRoom),
      ChatMessage.createTxtSendMessage(
          targetId: 'thread', content: 'hi', chatType: ChatType.GroupChat)
        ..isChatThreadMessage = true,
    ]) {
      expect(message.conversationUpdateEnabled, isTrue);
      expect(message.unreadEnabled, isTrue);
      expect(message.historyStorageEnabled, isTrue);
      expect(message.toJson().keys.where(keys.contains), isEmpty);
    }
  });

  test('editing a controlled message sends the body, not the controls',
      () async {
    final original =
        ChatMessage.createTxtSendMessage(targetId: 'peer', content: 'old')
          ..historyStorageEnabled = false
          ..conversationUpdateEnabled = true
          ..unreadEnabled = false;
    final body = ChatTextMessageBody(content: 'edited');
    final client = RecordingClient((_, method, arguments) async {
      return {
        method: {...original.toJson(), 'body': body.toJson()}
      };
    });
    Client.instance = client;
    final edited = await ChatClient.getInstance.chatManager.modifyMessage(
      messageId: original.msgId,
      msgBody: body,
    );
    final call = client.calls.single;
    expect(call.method, 'modifyMessage');
    expect(call.arguments, {'msgId': original.msgId, 'msgBody': body.toJson()});
    expect(edited.historyStorageEnabled, isFalse);
    expect(edited.unreadEnabled, isFalse);
  });

  test('send and resend keep explicit true and false independent', () async {
    final message =
        ChatMessage.createTxtSendMessage(targetId: 'peer', content: 'hi')
          ..conversationUpdateEnabled = true
          ..unreadEnabled = false;
    final manager = ChatClient.getInstance.chatManager;
    await manager.sendMessage(message);
    final sent = recordingClient.calls.single.arguments as Map;
    expect(sent[keys[0]], true);
    expect(sent[keys[1]], false);
    expect(sent.containsKey(keys[2]), false);
    message.historyStorageEnabled = true;
    await manager.resendMessage(message);
    final resent = recordingClient.calls.last.arguments as Map;
    expect(keys.map((key) => resent[key]), [true, false, true]);
  });
}
