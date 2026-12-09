import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:im_flutter_sdk/im_flutter_sdk.dart';
import 'package:im_flutter_sdk_interface/im_flutter_sdk_interface.dart'
    show GroupChannel;

/// Replays the exact JSON payloads the iOS wrapper sends on the group event
/// channel and asserts the Dart handler receives them. Guards the nil-safe
/// reason values fixed for HIM-24586: the iOS wrapper now sends
/// `aReason ?: [NSNull null]`, which the JSON method channel delivers as
/// `null`, and the Dart handler must tolerate it instead of the native side
/// failing to construct the event dictionary at all.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
  late ChatGroupManager manager;
  final declined = <List<Object?>>[];
  final joinRequests = <List<Object?>>[];

  setUpAll(() {
    manager = ChatClient.getInstance.groupManager;
  });

  setUp(() {
    declined.clear();
    joinRequests.clear();
    manager.addEventHandler(
      'group-event-test',
      ChatGroupEventHandler(
        onInvitationDeclinedFromGroup: (groupId, invitee, reason) {
          declined.add(<Object?>[groupId, invitee, reason]);
        },
        onRequestToJoinReceivedFromGroup: (
          groupId,
          groupName,
          applicant,
          reason,
        ) {
          joinRequests.add(<Object?>[groupId, groupName, applicant, reason]);
        },
      ),
    );
  });

  tearDown(() {
    manager.removeEventHandler('group-event-test');
  });

  Future<void> sendGroupEvent(Map<String, Object?> args) async {
    messenger.handlePlatformMessage(
      GroupChannel.name,
      const JSONMethodCodec().encodeMethodCall(
        MethodCall('onGroupChanged', args),
      ),
      (_) {},
    );
    await pumpEventQueue();
  }

  test(
    'onInvitationDeclinedFromGroup delivers a null reason (decline without reason)',
    () async {
      await sendGroupEvent(<String, Object?>{
        'type': 'onGroupInvitationDeclined',
        'groupId': 'group-1',
        'invitee': 'user-b',
        'reason': null,
      });

      expect(declined, <List<Object?>>[
        <Object?>['group-1', 'user-b', null],
      ]);
    },
  );

  test('onInvitationDeclinedFromGroup passes a reason through', () async {
    await sendGroupEvent(<String, Object?>{
      'type': 'onGroupInvitationDeclined',
      'groupId': 'group-1',
      'invitee': 'user-b',
      'reason': 'busy',
    });

    expect(declined, <List<Object?>>[
      <Object?>['group-1', 'user-b', 'busy'],
    ]);
  });

  test(
    'onRequestToJoinReceivedFromGroup delivers a null reason (apply without reason)',
    () async {
      await sendGroupEvent(<String, Object?>{
        'type': 'onGroupRequestToJoinReceived',
        'groupId': 'group-2',
        'groupName': null,
        'applicant': 'user-c',
        'reason': null,
      });

      expect(joinRequests, <List<Object?>>[
        <Object?>['group-2', null, 'user-c', null],
      ]);
    },
  );
}
