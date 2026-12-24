import 'package:flutter_test/flutter_test.dart';
import 'package:im_flutter_sdk/im_flutter_sdk.dart';
import 'package:im_flutter_sdk_interface/im_flutter_sdk_interface.dart'
    show Client;

import '../support/recording_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const method = 'fetchReactionDetailBatch';
  const id = '9007199254740993';
  late RecordingClient client;
  dynamic response;

  setUp(() {
    final original = Client.instance;
    addTearDown(() => Client.instance = original);
    client = RecordingClient((_, __, ___) async => response);
    Client.instance = client;
  });

  test('one request with a string ID and no pagination, newest users first',
      () async {
    response = {
      method: [
        {
          'reaction': 'like',
          'count': 71,
          'isAddedBySelf': true,
          'userList': ['new', 'u3', 'u2', 'old']
        },
        {
          'reaction': 'smile',
          'count': 1,
          'isAddedBySelf': false,
          'userList': ['u1']
        },
      ]
    };
    final reactions = await ChatClient.getInstance.chatManager
        .fetchReactionDetailBatch(messageId: id);
    final call = client.calls.single;
    expect(call.manager, 'chat');
    expect(call.method, method);
    expect(call.arguments, {'msgId': id, 'limit': 50});
    final byReaction = {for (final item in reactions) item.reaction: item};
    expect(byReaction['like']!.userCount, 71);
    expect(byReaction['like']!.userList, ['new', 'u3', 'u2', 'old']);
    expect(byReaction['like']!.isAddedBySelf, isTrue);
    expect(byReaction['smile']!.isAddedBySelf, isFalse);
  });

  test('both limits are inclusive and an empty array is success', () async {
    response = {method: []};
    for (final limit in [1, 50]) {
      expect(
          await ChatClient.getInstance.chatManager
              .fetchReactionDetailBatch(messageId: id, limit: limit),
          isEmpty);
      expect(client.calls.last.arguments, {'msgId': id, 'limit': limit});
    }
  });

  test('reject invalid inputs locally with 110, never clamp or dispatch',
      () async {
    for (final pair in [
      ('', 50),
      ('  ', 50),
      ('\t\n', 1),
      ('\u00a0\u3000', 50),
      ('\ufeff', 1),
      (id, -1),
      (id, 0),
      (id, 51),
      (id, 1 << 32)
    ]) {
      await expectLater(
          ChatClient.getInstance.chatManager
              .fetchReactionDetailBatch(messageId: pair.$1, limit: pair.$2),
          throwsA(isA<ChatError>().having((e) => e.code, 'code', 110)));
    }
    expect(client.calls, isEmpty);
  });

  test('a permission error or missing result never becomes an empty list',
      () async {
    for (final code in [403, 404, 1300]) {
      response = {
        method: [],
        'error': {'code': code, 'description': 'native'}
      };
      await expectLater(
          ChatClient.getInstance.chatManager
              .fetchReactionDetailBatch(messageId: id),
          throwsA(isA<ChatError>().having((e) => e.code, 'code', code)));
    }
    for (response in [
      null,
      {},
      {method: null},
      {method: {}}
    ]) {
      await expectLater(
          ChatClient.getInstance.chatManager
              .fetchReactionDetailBatch(messageId: id),
          throwsA(isA<ChatError>()));
    }
  });
}
