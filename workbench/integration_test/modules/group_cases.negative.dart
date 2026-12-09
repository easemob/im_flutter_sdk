import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:im_flutter_sdk/im_flutter_sdk.dart';

import '../support/ci_test.dart';
import '../support/rest_fixture.dart';

void registerLoggedOutGroupNegativeCases({required ChatClient client}) {
  final manager = client.groupManager;
  // Test: Call createGroup with valid group parameters while logged out.
  // Expected: ChatError 201 (not logged in); unexpected creation fails the case
  // and registers an attempt to destroy the returned group.
  ciTestWidgets('FL-GROUP-003 negative rejects group creation while logged out',
      (_) async {
    expect(await client.getCurrentUserId(), isNull);
    await expectCiError(() async {
      final created = await manager.createGroup(
        groupName: 'ci_negative_${DateTime.now().microsecondsSinceEpoch}',
        configs: ChatGroupConfigs(maxCount: 100),
      );
      // An unexpected success still fails the assertion. Retain its ID and
      // attempt cleanup instead of silently leaking the created resource.
      debugPrint(
          'CI FL-GROUP-003 unexpected created group: ${created.groupId}');
      addTearDown(() => manager.destroyGroup(created.groupId));
      return created;
    }, 201);
  });

  final cases = <(String, String, Future<Object?> Function())>[
    // Test: Fetch remote group detail with a nonempty ID while logged out.
    // Expected: ChatError 201 for authentication, regardless of group existence.
    (
      'FL-GROUP-004',
      'fetchGroupInfoFromServer',
      () => manager.fetchGroupInfoFromServer('123456789012345')
    ),
    // Test: Call destroyGroup with a nonempty ID while logged out.
    // Expected: ChatError 201 (not logged in).
    (
      'FL-GROUP-005',
      'destroyGroup',
      () => manager.destroyGroup('123456789012345')
    ),
  ];
  for (final (id, name, operation) in cases) {
    ciTestWidgets('$id negative rejects $name while logged out', (_) async {
      expect(await client.getCurrentUserId(), isNull);
      await expectCiError(operation, 201);
    });
  }
}

void registerGroupNegativeCases({
  required ChatClient client,
  required CiRestFixture rest,
}) {
  final cases = <(String, String, Future<Object?> Function())>[
    // Test: Fetch remote group detail with an empty ID while logged in.
    // Expected: ChatError 600 (invalid group ID).
    (
      'FL-GROUP-006',
      'fetchGroupInfoFromServer',
      () => client.groupManager.fetchGroupInfoFromServer('')
    ),
    // Test: Call destroyGroup with an empty ID while logged in.
    // Expected: ChatError 600 (invalid group ID).
    (
      'FL-GROUP-007',
      'destroyGroup',
      () => client.groupManager.destroyGroup('')
    ),
  ];
  for (final (id, name, operation) in cases) {
    ciTestWidgets('$id negative rejects an empty group ID in $name', (_) async {
      expect(await client.getCurrentUserId(), isNotNull);
      await expectCiError(operation, 600);
    });
  }

  // Test: Read the local cache for a group that never existed and for a group
  // this case creates and then destroys through the SDK.
  // Expected: All three reads return null on both platforms; the read between
  // creation and destruction returns the group. Regression for HIM-24584,
  // where the iOS wrapper answered a shell ChatGroup holding only the ID.
  // Cleanup reclaims this case's group if execution fails before destruction.
  ciTestWidgets(
      'FL-GROUP-029 negative reads missing and destroyed local groups as null',
      (_) async {
    expect(await client.getCurrentUserId(), isNotNull);
    final manager = client.groupManager;
    debugPrint('CI FL-GROUP-029 verify: missing local group reads as null');
    expect(await manager.getGroupWithId('123456789012345'), isNull);

    String? groupId;
    addTearDown(() async {
      if (groupId != null && await rest.group(groupId) != null) {
        debugPrint('CI FL-GROUP-029 cleanup: deleting owned group $groupId');
        await rest.deleteGroup(groupId!);
        await rest.verifyGroupAbsent(groupId!);
      }
    });
    final created = await manager.createGroup(
      groupName: 'ci_FL-GROUP-029_${DateTime.now().microsecondsSinceEpoch}',
      configs: ChatGroupConfigs(maxCount: 100),
    );
    final createdId = created.groupId;
    groupId = createdId;
    expect(await manager.getGroupWithId(createdId), isNotNull);
    debugPrint('CI FL-GROUP-029 verify: destroy $createdId and read local');
    await manager.destroyGroup(createdId);
    await rest.verifyGroupAbsent(createdId);
    expect(await manager.getGroupWithId(createdId), isNull);
    debugPrint('CI FL-GROUP-029 verify passed');
  });
}
