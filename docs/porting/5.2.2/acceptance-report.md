# Acceptance Report — Flutter 5.2.2 port (im official line)

Branch: `5.2.2` (worktree `im_flutter_sdk/.worktree/5.2.2`), created from `5.x` after merging `5.2.0` (97a4459f).
Change list: see [`01-api-diff.md`](01-api-diff.md). Native 5.2.2 is unreleased, so native builds/device runs are excluded by user decision; **code is staged but NOT committed** (no hooks in this harness — discipline enforced manually per the skill).

| id | iOS native | Android native | Dart API | Android wrapper | iOS wrapper | docs/CHANGELOG | status |
|---|---|---|---|---|---|---|---|
| `room_fetch_mute_list_expire` | ✅ `fetchChatroomMuteListFromServerWithId:pageNumber:pageSize:completion:` (new in 5.2.2, HIM-24590) | ✅ `asyncFetchChatRoomMuteList` (shipped 5.2.1) | ✅ restored + semantics updated to expiration timestamp | ✅ restored route, full map passthrough | ✅ new route added (ChatroomManagerWrapper.m) | ✅ 5.2.2 sections in all four packages | verified (unit/contract) |
| `presence_fetch_subscribed_members_param_type` | ✅ NSUInteger→NSInteger | — | ✅ no change needed | ✅ | ✅ | noted | inherited |
| `group_namecard_nil_on_deleted` | ✅ HIM-24170 | — | ✅ inherits via bump | ✅ | ✅ | ✅ CHANGELOG | inherited |
| `group_spec_error_on_dissolved` | ✅ HIM-24572 | — | ✅ inherits via bump | ✅ | ✅ | ✅ CHANGELOG | inherited |
| `group_mute_list_nil_on_failure` | ✅ nil on failure paths | — | ✅ wrapper branches on error first, unchanged behavior | ✅ | ✅ | — | inherited |
| `chat_image_send_prepare_refactor` | ✅ HIM-24569 | — | ✅ inherits via bump | ✅ | ✅ | ✅ CHANGELOG | inherited |
| `client_is_auto_login_removed` | — | ✅ deprecated, always false | ✅ no Flutter auto-login API exists | ✅ | ✅ | ✅ CHANGELOG | inherited |
| `push_token_reupload` | — | ✅ re-uploads unchanged token | ✅ | ✅ | ✅ | ✅ CHANGELOG | inherited |
| `version_bump` | ✅ 5.2.2 | ✅ 5.2.2 | ✅ 4 pubspecs + deps | ✅ gradle 5.2.2 | ✅ podspec + SPM 5.2.2 | ✅ | verified |

## Unmatched list (carried from 01-api-diff.md)

1. ⚠️ Mute-list value semantics: Android native doc says "duration", iOS native doc and the shared core data say "expiration timestamp". **User decided**: Flutter documents "mute expiration timestamp in milliseconds" on both platforms. Native doc alignment left to native owners.
2. ⚠️ Pre-existing: on the 5.2.0 branch the main package's exact wrapper deps stayed `5.1.0`; corrected to `5.2.2` per Version Number Rules.
3. ⚠️ Gate false positive: `porting_guard.sh gate` flags `1.0.0+1` vs `5.2.2` pubspec mismatch because its `maxdepth 2` scan includes the two app manifests (`workbench`, `im_flutter_sdk/example`); the four federated packages are all `5.2.2`. Recorded per the gate's justification escape hatch. Suggest the gate exclude app manifests (known-issue candidate).

## Problem list

- Merge artifact fixed during verification: `native-case-mapping.json` duplicated `FL-APP-002/003` entries (old `example/` location vs new `../workbench/` location) — removed the stale copies; `ci/run_quality.sh` then passed (exit 0, 104/104).

## Decisions pending for the user

- Whether to run device cases (`workbench` FL-ROOM-004, single `him_24589.json`) after native 5.2.2 ships — recommended follow-up, currently blocked by unpublished native artifacts.
- Whether to file the gate's app-manifest false positive as a known issue in the skill.

Verification details: [`04-verification.md`](04-verification.md). Implementation notes: [`03-implementation.md`](03-implementation.md).
