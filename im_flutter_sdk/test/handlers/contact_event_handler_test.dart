import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:im_flutter_sdk/im_flutter_sdk.dart';
import 'package:im_flutter_sdk_interface/im_flutter_sdk_interface.dart'
    show ContactChannel;

/// Replays the JSON payload the iOS wrapper sends on the contact event
/// channel and asserts the Dart handler receives it. Guards the nil-safe
/// reason fixed alongside HIM-24586: friendRequestDidReceiveFromUser now
/// sends `aMessage ?: [NSNull null]`, which the JSON method channel delivers
/// as `null` when the invitee sends no friend request message.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
  late ChatContactManager manager;
  final invited = <List<Object?>>[];

  setUpAll(() {
    manager = ChatClient.getInstance.contactManager;
  });

  setUp(() {
    invited.clear();
    manager.addEventHandler(
      'contact-event-test',
      ChatContactEventHandler(
        onContactInvited: (userId, reason) {
          invited.add(<Object?>[userId, reason]);
        },
      ),
    );
  });

  tearDown(() {
    manager.removeEventHandler('contact-event-test');
  });

  Future<void> sendContactEvent(Map<String, Object?> args) async {
    messenger.handlePlatformMessage(
      ContactChannel.name,
      const JSONMethodCodec().encodeMethodCall(
        MethodCall('onContactChanged', args),
      ),
      (_) {},
    );
    await pumpEventQueue();
  }

  test('onContactInvited delivers a null reason (invite without message)',
      () async {
    await sendContactEvent(<String, Object?>{
      'type': 'onContactInvited',
      'userId': 'user-b',
      'reason': null,
    });

    expect(invited, <List<Object?>>[
      <Object?>['user-b', null],
    ]);
  });
}
