import 'package:flutter_test/flutter_test.dart';
import 'package:im_flutter_sdk/im_flutter_sdk.dart';

void main() {
  group('ChatReactionInputV2', () {
    test('defaults score to 1 and omits null ext', () {
      final input = ChatReactionInputV2(reaction: 'like');
      expect(input.score, 1);
      expect(input.toJson(), {'reaction': 'like', 'score': 1});
    });

    test('serializes explicit score and ext', () {
      final input = ChatReactionInputV2(reaction: 'like', score: 0, ext: '');
      expect(input.toJson(), {'reaction': 'like', 'score': 0, 'ext': ''});
    });
  });

  group('ChatReactionUpdateV2', () {
    test('omits unset score and ext', () {
      final update = ChatReactionUpdateV2(reaction: 'like');
      expect(update.toJson(), {'reaction': 'like'});
    });

    test('keeps zero score and empty ext', () {
      final update = ChatReactionUpdateV2(reaction: 'like', score: 0, ext: '');
      expect(update.toJson(), {'reaction': 'like', 'score': 0, 'ext': ''});
    });
  });

  test('ChatAddReactionOptionV2 defaults and serialization', () {
    final option = ChatAddReactionOptionV2();
    expect(option.toJson(), {'enforceUnique': false, 'offlinePush': false});
    final enabled =
        ChatAddReactionOptionV2(enforceUnique: true, offlinePush: true);
    expect(enabled.toJson(), {'enforceUnique': true, 'offlinePush': true});
  });

  test('ChatMessageReactionDetailV2 parses and round-trips', () {
    final detail = ChatMessageReactionDetailV2.fromJson({
      'messageId': 'm1',
      'userId': 'u1',
      'reaction': 'like',
      'score': 3,
      'ext': 'ext',
      'createdAt': 10,
      'updatedAt': 20,
    });
    expect(detail.messageId, 'm1');
    expect(detail.score, 3);
    expect(detail.ext, 'ext');
    expect(detail.toJson()['updatedAt'], 20);
  });

  test('ChatMessageReactionV2 keeps latestUsers null semantics', () {
    final unknown = ChatMessageReactionV2.fromJson({
      'reaction': 'like',
      'count': 2,
      'scoreSum': 4,
      'firstReactionAt': 1,
      'lastReactionAt': 2,
    });
    expect(unknown.latestUsers, isNull);
    expect(unknown.toJson().containsKey('latestUsers'), isFalse);

    final known = ChatMessageReactionV2.fromJson({
      'reaction': 'like',
      'count': 2,
      'scoreSum': 4,
      'firstReactionAt': 1,
      'lastReactionAt': 2,
      'latestUsers': ['u1', 'u2'],
    });
    expect(known.latestUsers, ['u1', 'u2']);
    expect(known.toJson()['latestUsers'], ['u1', 'u2']);
  });

  test('ChatMessageReactionSummaryV2 finds a reaction by identifier', () {
    final summary = ChatMessageReactionSummaryV2.fromJson({
      'messageId': 'm1',
      'reactions': [
        {'reaction': 'like', 'count': 1},
        {'reaction': 'love', 'count': 2},
      ],
    });
    expect(summary.reaction('love')?.count, 2);
    expect(summary.reaction('missing'), isNull);
  });

  test('ChatMessageReactionChangeV2 parses nullable fields and enums', () {
    final change = ChatMessageReactionChangeV2.fromJson({
      'messageId': 'm1',
      'conversationType': 1,
      'conversationId': 'g1',
      'summary': {'messageId': 'm1', 'reactions': []},
      'ownReactions': ['like'],
      'changedReactions': ['like'],
      'operations': [
        {
          'operation': 2,
          'detail': {'reaction': 'like', 'userId': 'u1'},
        },
      ],
    });
    expect(change.conversationType, ChatType.GroupChat);
    expect(change.ownReactions, ['like']);
    expect(change.operations!.single.operation,
        ChatReactionOperationTypeV2.Remove);

    final minimal = ChatMessageReactionChangeV2.fromJson({
      'messageId': 'm2',
      'conversationType': 0,
      'conversationId': 'u2',
      'summary': {'messageId': 'm2', 'reactions': []},
      'changedReactions': [],
    });
    expect(minimal.ownReactions, isNull);
    expect(minimal.operations, isNull);
    expect(minimal.changedReactions, isEmpty);
    expect(minimal.toJson().containsKey('ownReactions'), isFalse);
    expect(minimal.toJson().containsKey('operations'), isFalse);
  });

  test('ChatFetchReactionResultV2 distinguishes per-message failure', () {
    final ok = ChatFetchReactionResultV2.fromJson({
      'summary': {'messageId': 'm1', 'reactions': []},
      'ownReactions': [],
      'errorCode': 0,
    });
    expect(ok.summary, isNotNull);
    expect(ok.ownReactions, isEmpty);
    expect(ok.errorCode, 0);
    expect(ok.errorDescription, isNull);

    final failed = ChatFetchReactionResultV2.fromJson({
      'errorCode': 1303,
      'errorDescription': 'not enabled',
    });
    expect(failed.summary, isNull);
    expect(failed.ownReactions, isNull);
    expect(failed.errorCode, 1303);
    expect(failed.errorDescription, 'not enabled');
  });

  test('ChatFetchReactionLatestUsersResultV2 parses nested map', () {
    final ok = ChatFetchReactionLatestUsersResultV2.fromJson({
      'latestUsers': {
        'like': ['u1', 'u2'],
        'love': [],
      },
      'errorCode': 0,
    });
    expect(ok.latestUsers!['like'], ['u1', 'u2']);
    expect(ok.latestUsers!['love'], isEmpty);

    final failed = ChatFetchReactionLatestUsersResultV2.fromJson({
      'errorCode': 1303,
      'errorDescription': 'not enabled',
    });
    expect(failed.latestUsers, isNull);
    expect(failed.errorCode, 1303);
  });
}
