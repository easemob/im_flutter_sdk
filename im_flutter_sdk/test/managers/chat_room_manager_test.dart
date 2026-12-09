import 'package:flutter_test/flutter_test.dart';
import 'package:im_flutter_sdk/im_flutter_sdk.dart';
import 'package:im_flutter_sdk_interface/im_flutter_sdk_interface.dart';

import '../support/recording_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Client originalClient;
  late RecordingClient recordingClient;

  tearDown(() {
    Client.instance = originalClient;
  });

  void installClient(MethodResponder responder) {
    originalClient = Client.instance;
    recordingClient = RecordingClient(responder);
    Client.instance = recordingClient;
  }

  test('fetchChatRoomMuteList still returns the plain member ID list',
      () async {
    installClient((manager, method, arguments) async {
      return <String, Object>{
        'fetchChatRoomMuteList': <String>['user-a', 'user-b'],
      };
    });

    final result =
        await ChatClient.getInstance.chatRoomManager.fetchChatRoomMuteList(
      'room-1',
    );

    expect(result, <String>['user-a', 'user-b']);
    _expectOnlyCall(recordingClient, 'fetchChatRoomMuteList', <String, Object>{
      'roomId': 'room-1',
      'pageNum': 1,
      'pageSize': 200,
    });
  });

  // 5.2.2 (HIM-24589): the new API must surface the mute expiration timestamps
  // that the wrapper used to drop.
  test(
      'fetchChatRoomMuteListFromServer returns member ID to mute expiration timestamp',
      () async {
    installClient((manager, method, arguments) async {
      return <String, Object>{
        'fetchChatRoomMuteListFromServer': <String, int>{
          'user-a': 600000,
          'user-b': 120000,
        },
      };
    });

    final result = await ChatClient.getInstance.chatRoomManager
        .fetchChatRoomMuteListFromServer('room-1', pageNum: 2, pageSize: 50);

    expect(result, <String, int>{'user-a': 600000, 'user-b': 120000});
    _expectOnlyCall(
      recordingClient,
      'fetchChatRoomMuteListFromServer',
      <String, Object>{'roomId': 'room-1', 'pageNum': 2, 'pageSize': 50},
    );
  });

  test('fetchChatRoomMuteListFromServer answers empty map for a null payload',
      () async {
    installClient((manager, method, arguments) async {
      return <String, Object?>{
        'fetchChatRoomMuteListFromServer': null,
      };
    });

    final result = await ChatClient.getInstance.chatRoomManager
        .fetchChatRoomMuteListFromServer('room-1');

    expect(result, isEmpty);
  });

  // Native error codes pass through unchanged; Dart must surface them as
  // ChatError (shown here with the operation-unsupported code 111).
  test('fetchChatRoomMuteListFromServer passes native error codes through',
      () async {
    installClient((manager, method, arguments) async {
      return <String, Object>{
        'error': <String, Object>{
          'code': 111,
          'description': 'operation unsupported',
        },
      };
    });

    await expectLater(
      ChatClient.getInstance.chatRoomManager
          .fetchChatRoomMuteListFromServer('room-1'),
      throwsA(isA<ChatError>().having((error) => error.code, 'code', 111)),
    );
  });
}

void _expectOnlyCall(
  RecordingClient recordingClient,
  String method,
  Map<String, Object> arguments,
) {
  expect(recordingClient.calls, hasLength(1));
  final call = recordingClient.calls.single;
  expect(call.manager, 'chatRoom');
  expect(call.method, method);
  expect(call.arguments, arguments);
}
