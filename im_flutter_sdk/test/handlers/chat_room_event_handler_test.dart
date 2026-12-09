import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:im_flutter_sdk/im_flutter_sdk.dart';
import 'package:im_flutter_sdk_interface/im_flutter_sdk_interface.dart'
    show ChatRoomChannel;

/// Replays the exact JSON payload the iOS/Android wrappers send on the chat
/// room event channel and asserts the Dart handler receives it. Guards against
/// key mismatches such as the wrapper writing the room ID under `groupId`
/// while Dart reads `roomId` (HIM-24593).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
  late ChatRoomManager manager;
  late List<String> roomIds;
  late List<String?> announcements;

  setUpAll(() {
    manager = ChatClient.getInstance.chatRoomManager;
  });

  setUp(() {
    roomIds = <String>[];
    announcements = <String?>[];
    manager.addEventHandler(
      'chat-room-event-test',
      ChatRoomEventHandler(
        onAnnouncementChangedFromChatRoom: (roomId, announcement) {
          roomIds.add(roomId);
          announcements.add(announcement);
        },
      ),
    );
  });

  tearDown(() {
    manager.removeEventHandler('chat-room-event-test');
  });

  Future<void> sendRoomEvent(Map<String, Object?> args) async {
    messenger.handlePlatformMessage(
      ChatRoomChannel.name,
      const JSONMethodCodec().encodeMethodCall(
        MethodCall('onChatRoomChanged', args),
      ),
      (_) {},
    );
    await pumpEventQueue();
  }

  test('onRoomAnnouncementChanged delivers roomId and announcement', () async {
    await sendRoomEvent(<String, Object?>{
      'type': 'onRoomAnnouncementChanged',
      'roomId': 'room-1',
      'announcement': 'hello room',
    });

    expect(roomIds, <String>['room-1']);
    expect(announcements, <String?>['hello room']);
  });

  test('onRoomAnnouncementChanged keeps an empty announcement', () async {
    await sendRoomEvent(<String, Object?>{
      'type': 'onRoomAnnouncementChanged',
      'roomId': 'room-1',
      'announcement': '',
    });

    expect(roomIds, <String>['room-1']);
    expect(announcements, <String?>['']);
  });
}
