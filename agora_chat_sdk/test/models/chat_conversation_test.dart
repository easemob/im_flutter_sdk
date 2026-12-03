import 'package:flutter_test/flutter_test.dart';
import 'package:agora_chat_sdk/agora_chat_sdk.dart';
import 'package:agora_chat_sdk_interface/agora_chat_sdk_interface.dart';

import '../support/recording_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Client originalClient;
  late RecordingClient recordingClient;

  setUp(() {
    originalClient = Client.instance;
    recordingClient = RecordingClient(
      (manager, method, arguments) async => <String, Object>{},
    );
    Client.instance = recordingClient;
  });

  tearDown(() {
    Client.instance = originalClient;
  });

  test(
      'deleteLocalAndServerMessagesByTime sends the conversation fields '
      'the native wrappers use to resolve the conversation', () async {
    final conversation = ChatConversation.fromJson(<String, dynamic>{
      'convId': 'conv-1',
      'type': ChatConversationType.GroupChat.index,
    });

    await conversation.deleteLocalAndServerMessagesByTime(beforeMs: 1500);

    final call = recordingClient.calls.single;
    expect(call.manager, 'conversation');
    expect(call.method, 'conversationDeleteServerMessageWithTime');
    expect(call.arguments, <String, Object>{
      'type': ChatConversationType.GroupChat.index,
      'convId': 'conv-1',
      'isThread': false,
      'beforeTs': 1500,
    });
  });
}
