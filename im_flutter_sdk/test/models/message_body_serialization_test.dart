import 'package:flutter_test/flutter_test.dart';
import 'package:im_flutter_sdk/im_flutter_sdk.dart';

void main() {
  group('CombineMessageBody JSON contract', () {
    test('fromJson reads messageList and compatibleText sent by native', () {
      final decoded = CombineMessageBody.fromJson(map: <String, dynamic>{
        'type': MessageType.COMBINE.index,
        'title': 'chat history',
        'summary': 'a summary',
        'compatibleText': 'upgrade to view',
        'messageList': <String>['m1', 'm2'],
      });

      final json = decoded.toJson();
      expect(json['messageList'], <String>['m1', 'm2']);
      expect(json['compatibleText'], 'upgrade to view');
    });

    test('fromJson keeps optional fields absent when they are not sent', () {
      final decoded = CombineMessageBody.fromJson(map: <String, dynamic>{});

      expect(decoded.toJson().containsKey('messageList'), isFalse);
      expect(decoded.toJson().containsKey('compatibleText'), isFalse);
    });

    test('message round trip keeps the combined body payload', () {
      final message = ChatMessage.createCombineSendMessage(
        targetId: 'receiver',
        title: 'chat history',
        summary: 'a summary',
        compatibleText: 'upgrade to view',
        msgIds: <String>['m1', 'm2'],
      );

      final decoded = ChatMessage.fromJson(message.toJson());

      final body = decoded.body as CombineMessageBody;
      expect(body.title, 'chat history');
      expect(body.toJson()['messageList'], <String>['m1', 'm2']);
      expect(body.toJson()['compatibleText'], 'upgrade to view');
    });
  });

  group('ChatImageMessageBody JSON contract', () {
    test('round trip preserves the big image fields', () {
      final body = ChatImageMessageBody(localPath: '/tmp/photo.png')
        ..bigImageLocalPath = '/tmp/photo_big.png'
        ..bigImageRemotePath = 'https://example.com/photo_big.png'
        ..bigImageDownloadStatus = DownloadStatus.SUCCESS;

      final decoded = ChatImageMessageBody.fromJson(map: body.toJson());

      expect(decoded.bigImageLocalPath, '/tmp/photo_big.png');
      expect(decoded.bigImageRemotePath, 'https://example.com/photo_big.png');
      expect(decoded.bigImageDownloadStatus, DownloadStatus.SUCCESS);
    });

    test('toJson omits the big image status when it is unknown', () {
      final body = ChatImageMessageBody(localPath: '/tmp/photo.png');

      expect(body.toJson().containsKey('bigImageDownloadStatus'), isFalse);
    });

    test('round trip preserves sendOriginalImage', () {
      final body = ChatImageMessageBody(localPath: '/tmp/photo.png')
        ..sendOriginalImage = true;

      final decoded = ChatImageMessageBody.fromJson(map: body.toJson());

      expect(decoded.sendOriginalImage, isTrue);
    });
  });
}
