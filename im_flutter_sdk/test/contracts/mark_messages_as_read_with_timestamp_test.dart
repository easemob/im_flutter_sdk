import 'package:flutter_test/flutter_test.dart';
import 'package:im_flutter_sdk/im_flutter_sdk.dart';
import 'package:im_flutter_sdk_interface/im_flutter_sdk_interface.dart'
    show Client;

import '../support/recording_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const method = ChatMethodKeys.markMessagesAsReadWithTimestamp;
  final conversation = ChatConversation.fromJson({'convId': 'peer', 'type': 0});
  late RecordingClient client;
  late Map<String, dynamic> response;

  setUp(() {
    final original = Client.instance;
    addTearDown(() => Client.instance = original);
    response = {method: true};
    client = RecordingClient((_, __, ___) async => response);
    Client.instance = client;
  });

  for (final timestamp in [0, -1]) {
    test('rejects $timestamp with 110 before calling native', () async {
      await expectLater(
        conversation.markMessagesAsReadWithTimestamp(timestamp),
        throwsA(isA<ChatError>().having((e) => e.code, 'code', 110)),
      );
      expect(client.calls, isEmpty);
    });
  }

  for (final timestamp in [1, 1700000000123]) {
    test('passes the inclusive millisecond boundary $timestamp unchanged',
        () async {
      await conversation.markMessagesAsReadWithTimestamp(timestamp);
      final call = client.calls.single;
      expect(call.manager, 'conversation');
      expect(call.method, method);
      expect(call.arguments, {
        'convId': 'peer',
        'type': 0,
        'isThread': false,
        'timestamp': timestamp,
      });
    });
  }

  test('false without a native error reports only a general failure', () async {
    response = {method: false};
    await expectLater(
      conversation.markMessagesAsReadWithTimestamp(1),
      throwsA(isA<ChatError>().having((e) => e.code, 'code', 1).having(
          (e) => e.description,
          'description',
          'Failed to mark messages as read.')),
    );
    expect(client.calls, hasLength(1));
  });

  for (final (code, description) in [
    (3, 'Native DB error'),
    (201, 'Not login')
  ]) {
    test('preserves native error $code even when the result is false',
        () async {
      response = {
        method: false,
        'error': {'code': code, 'description': description},
      };
      await expectLater(
        conversation.markMessagesAsReadWithTimestamp(1),
        throwsA(isA<ChatError>()
            .having((e) => e.code, 'code', code)
            .having((e) => e.description, 'description', description)),
      );
    });
  }
}
