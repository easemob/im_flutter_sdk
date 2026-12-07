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

  // 5.2.0 (HIM-24603): parity with Android/iOS/Web/RN for the RTC token APIs.
  test('fetchRTCTokenInfo sends the channel name and parses the token info',
      () async {
    installClient((manager, method, arguments) async {
      return <String, Object>{
        'fetchRTCTokenInfo': <String, Object>{
          'rtcToken': 'token-1',
          'expireTimeStamp': 1733500800,
          'uid': 12345,
        },
      };
    });

    final ChatRTCTokenInfo info = await ChatClient.getInstance
        .fetchRTCTokenInfo(channelName: 'channel-1');

    expect(info.rtcToken, 'token-1');
    expect(info.expireTimeStamp, 1733500800);
    expect(info.uid, 12345);
    _expectOnlyCall(recordingClient, 'fetchRTCTokenInfo',
        <String, Object?>{'channelName': 'channel-1'});
  });

  test('fetchRTCTokenInfo passes a null channel name through', () async {
    installClient((manager, method, arguments) async {
      return <String, Object>{
        'fetchRTCTokenInfo': <String, Object>{
          'rtcToken': 'token-2',
          'expireTimeStamp': 1733500800,
          'uid': 67890,
        },
      };
    });

    final ChatRTCTokenInfo info =
        await ChatClient.getInstance.fetchRTCTokenInfo();

    expect(info.rtcToken, 'token-2');
    _expectOnlyCall(recordingClient, 'fetchRTCTokenInfo',
        <String, Object?>{'channelName': null});
  });

  test('fetchUsersByRtcUids sends the uid list and parses the user ID map',
      () async {
    installClient((manager, method, arguments) async {
      return <String, Object>{
        'fetchUsersByRtcUids': <String, Object>{
          '12345': 'user-a',
          '67890': 'user-b',
        },
      };
    });

    final Map<int, String> result =
        await ChatClient.getInstance.fetchUsersByRtcUids(<int>[12345, 67890]);

    expect(result, <int, String>{12345: 'user-a', 67890: 'user-b'});
    _expectOnlyCall(recordingClient, 'fetchUsersByRtcUids', <String, Object>{
      'rtcUids': <int>[12345, 67890]
    });
  });

  test('fetchRTCTokenInfo surfaces a native error', () async {
    installClient((manager, method, arguments) async {
      return <String, Object>{
        'error': <String, Object>{
          'code': 111,
          'description': 'operation unsupported',
        },
      };
    });

    await expectLater(
      ChatClient.getInstance.fetchRTCTokenInfo(),
      throwsA(isA<ChatError>().having((error) => error.code, 'code', 111)),
    );
  });
}

void _expectOnlyCall(
  RecordingClient recordingClient,
  String method,
  Map<String, Object?> arguments,
) {
  expect(recordingClient.calls, hasLength(1));
  final call = recordingClient.calls.single;
  expect(call.manager, 'client');
  expect(call.method, method);
  expect(call.arguments, arguments);
}
