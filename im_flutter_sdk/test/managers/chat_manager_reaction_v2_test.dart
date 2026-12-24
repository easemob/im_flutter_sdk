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
  });

  tearDown(() {
    Client.instance = originalClient;
  });

  void useResponder(MethodResponder responder) {
    recordingClient = RecordingClient(responder);
    Client.instance = recordingClient;
  }

  test('rejects unpaired surrogates before JSON encoding', () async {
    useResponder((manager, method, arguments) async => {method: null});
    final chat = ChatClient.getInstance.chatManager;
    final invalid =
        throwsA(isA<ChatError>().having((e) => e.code, 'code', 110));
    for (final value in ['\uD83D', '\uDC4D', 'a\uD83Db']) {
      await expectLater(
          chat.addReactionV2(
              messageId: 'm', input: ChatReactionInputV2(reaction: value)),
          invalid);
      await expectLater(
          chat.updateReactionV2(
              messageId: 'm',
              update: ChatReactionUpdateV2(reaction: value, score: 0)),
          invalid);
      await expectLater(
          chat.removeReactionV2(messageId: 'm', reaction: value), invalid);
      await expectLater(
          chat.fetchReactionDetailV2(messageId: 'm', reaction: value), invalid);
      await expectLater(
          chat.getOwnReactionStateV2(messageId: 'm', reaction: value), invalid);
    }
    expect(recordingClient.calls, isEmpty);
    await chat.addReactionV2(
        messageId: 'm',
        input: ChatReactionInputV2(reaction: '👍?👍', score: 0));
    expect(recordingClient.calls.single.arguments['input'],
        {'reaction': '👍?👍', 'score': 0});
  });

  test('rejects int32 overflow before native conversion', () async {
    useResponder((manager, method, arguments) async => {method: null});
    final chat = ChatClient.getInstance.chatManager;
    final invalid =
        throwsA(isA<ChatError>().having((e) => e.code, 'code', 110));
    for (final number in [-2147483649, 2147483648, 4294967297]) {
      await expectLater(
          chat.addReactionV2(
              messageId: 'm',
              input: ChatReactionInputV2(reaction: 'x', score: number)),
          invalid);
      await expectLater(
          chat.updateReactionV2(
              messageId: 'm',
              update: ChatReactionUpdateV2(reaction: 'x', score: number)),
          invalid);
      await expectLater(
          chat.fetchReactionDetailV2(messageId: 'm', pageSize: number),
          invalid);
    }
    expect(recordingClient.calls, isEmpty);
  });

  test('addReactionV2 sends input and optional option', () async {
    useResponder((manager, method, arguments) async => {method: null});
    await ChatClient.getInstance.chatManager.addReactionV2(
      messageId: 'm1',
      input: ChatReactionInputV2(reaction: 'like', score: 2, ext: 'e'),
      option: ChatAddReactionOptionV2(enforceUnique: true),
    );
    final call = recordingClient.calls.single;
    expect(call.manager, 'chat');
    expect(call.method, 'addReactionV2');
    expect(call.arguments, {
      'messageId': 'm1',
      'input': {'reaction': 'like', 'score': 2, 'ext': 'e'},
      'option': {'enforceUnique': true, 'offlinePush': false},
    });
  });

  test('addReactionV2 omits option when not provided', () async {
    useResponder((manager, method, arguments) async => {method: null});
    await ChatClient.getInstance.chatManager.addReactionV2(
      messageId: 'm1',
      input: ChatReactionInputV2(reaction: 'like'),
    );
    expect(recordingClient.calls.single.arguments, {
      'messageId': 'm1',
      'input': {'reaction': 'like', 'score': 1},
    });
  });

  test('updateReactionV2 parses the returned detail', () async {
    useResponder((manager, method, arguments) async => {
          'updateReactionV2': {
            'messageId': 'm1',
            'userId': 'me',
            'reaction': 'like',
            'score': 0,
            'ext': '',
            'createdAt': 1,
            'updatedAt': 2,
          },
        });
    final detail = await ChatClient.getInstance.chatManager.updateReactionV2(
      messageId: 'm1',
      update: ChatReactionUpdateV2(reaction: 'like', score: 0, ext: ''),
    );
    expect(recordingClient.calls.single.arguments, {
      'messageId': 'm1',
      'update': {'reaction': 'like', 'score': 0, 'ext': ''},
    });
    expect(detail.score, 0);
    expect(detail.userId, 'me');
  });

  test('removeReactionV2 returns null when the record did not exist', () async {
    useResponder(
        (manager, method, arguments) async => {'removeReactionV2': null});
    final removed = await ChatClient.getInstance.chatManager.removeReactionV2(
      messageId: 'm1',
      reaction: 'like',
    );
    expect(recordingClient.calls.single.arguments,
        {'messageId': 'm1', 'reaction': 'like'});
    expect(removed, isNull);
  });

  test('removeReactionV2 parses the removed record', () async {
    useResponder((manager, method, arguments) async => {
          'removeReactionV2': {'reaction': 'like', 'userId': 'me'},
        });
    final removed = await ChatClient.getInstance.chatManager.removeReactionV2(
      messageId: 'm1',
      reaction: 'like',
    );
    expect(removed!.reaction, 'like');
  });

  test('fetchReactionListV2 parses the map keyed by message ID', () async {
    useResponder((manager, method, arguments) async => {
          'getReactionListV2': {
            'm1': {
              'summary': {
                'messageId': 'm1',
                'reactions': [
                  {'reaction': 'like', 'count': 1},
                ],
              },
              'ownReactions': ['like'],
              'errorCode': 0,
            },
            'm2': {'errorCode': 1303, 'errorDescription': 'not enabled'},
          },
        });
    final result = await ChatClient.getInstance.chatManager.fetchReactionListV2(
      messageIds: ['m1', 'm2'],
    );
    expect(recordingClient.calls.single.method, 'getReactionListV2');
    expect(recordingClient.calls.single.arguments, {
      'messageIds': ['m1', 'm2'],
    });
    expect(result['m1']!.summary!.reactions.single.reaction, 'like');
    expect(result['m1']!.ownReactions, ['like']);
    expect(result['m2']!.errorCode, 1303);
    expect(result['m2']!.summary, isNull);
  });

  test('fetchReactionLatestUsersV2 parses nested latestUsers', () async {
    useResponder((manager, method, arguments) async => {
          'getReactionLatestUsersV2': {
            'm1': {
              'latestUsers': {
                'like': ['u1'],
              },
              'errorCode': 0,
            },
          },
        });
    final result =
        await ChatClient.getInstance.chatManager.fetchReactionLatestUsersV2(
      messageIds: ['m1'],
    );
    expect(recordingClient.calls.single.method, 'getReactionLatestUsersV2');
    expect(result['m1']!.latestUsers!['like'], ['u1']);
  });

  test('fetchReactionDetailV2 sends optional params and parses page', () async {
    useResponder((manager, method, arguments) async => {
          'getReactionDetailV2': {
            'cursor': '',
            'list': [
              {'messageId': 'm1', 'reaction': 'like', 'score': 1},
            ],
          },
        });
    final page = await ChatClient.getInstance.chatManager.fetchReactionDetailV2(
      messageId: 'm1',
      reaction: 'like',
      cursor: 'c1',
      pageSize: 10,
    );
    expect(recordingClient.calls.single.method, 'getReactionDetailV2');
    expect(recordingClient.calls.single.arguments, {
      'messageId': 'm1',
      'pageSize': 10,
      'reaction': 'like',
      'cursor': 'c1',
    });
    expect(page.cursor, '');
    expect(page.data.single.reaction, 'like');
  });

  test('fetchReactionDetailV2 defaults pageSize to 20 and omits nulls',
      () async {
    useResponder((manager, method, arguments) async => {
          'getReactionDetailV2': {'cursor': '', 'list': []},
        });
    await ChatClient.getInstance.chatManager.fetchReactionDetailV2(
      messageId: 'm1',
    );
    expect(recordingClient.calls.single.arguments, {
      'messageId': 'm1',
      'pageSize': 20,
    });
  });

  test('local read methods parse null and value results', () async {
    useResponder((manager, method, arguments) async {
      if (method == 'getLocalReactionSummaryV2') {
        return {'getLocalReactionSummaryV2': null};
      }
      if (method == 'getLocalOwnReactionsV2') {
        return {
          'getLocalOwnReactionsV2': ['like'],
        };
      }
      return {'getOwnReactionStateV2': 1};
    });
    final summary = await ChatClient.getInstance.chatManager
        .getLocalReactionSummaryV2(messageId: 'm1');
    expect(summary, isNull);

    final own = await ChatClient.getInstance.chatManager
        .getLocalOwnReactionsV2(messageId: 'm1');
    expect(own, ['like']);

    final state = await ChatClient.getInstance.chatManager
        .getOwnReactionStateV2(messageId: 'm1', reaction: 'like');
    expect(state, ChatOwnReactionStateV2.Added);
  });

  test('getOwnReactionStateV2 maps 0 and 2 and unknown values', () async {
    for (final entry in {
      0: ChatOwnReactionStateV2.Unknown,
      2: ChatOwnReactionStateV2.NotAdded,
      99: ChatOwnReactionStateV2.Unknown,
    }.entries) {
      useResponder((manager, method, arguments) async =>
          {'getOwnReactionStateV2': entry.key});
      final state = await ChatClient.getInstance.chatManager
          .getOwnReactionStateV2(messageId: 'm1', reaction: 'like');
      expect(state, entry.value);
    }
  });

  test('native error propagates as ChatError', () async {
    useResponder((manager, method, arguments) async => {
          'error': {'code': 1309, 'description': 'target not found'},
        });
    await expectLater(
      ChatClient.getInstance.chatManager.updateReactionV2(
        messageId: 'm1',
        update: ChatReactionUpdateV2(reaction: 'like', score: 1),
      ),
      throwsA(isA<ChatError>()
          .having((e) => e.code, 'code', 1309)
          .having((e) => e.description, 'description', 'target not found')),
    );
  });
}
