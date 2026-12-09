# 01 — Native Public API Diff (5.2.0 → 5.2.2)

Target: Flutter `5.2.2` (im official line, branch `5.2.2`).
Baselines: iOS tag `5.2.0` → branch `easemob/dev_5.2.2` (d36986418, native 5.2.2 unreleased, user-designated branch diff);
Android tag `SDK_5.2.1` → branch `easemob/dev_5.2.2` (bb7d0118; `SDK_5.2.0→SDK_5.2.1` is a VERSION-only bump, so the diff equals `SDK_5.2.0→dev_5.2.2`).

## Change list

| id | type | area | iOS source signature | Android source signature | decision | status |
|---|---|---|---|---|---|---|
| `room_fetch_mute_list_expire` | new_api | room | `- (void)fetchChatroomMuteListFromServerWithId:(NSString *)aChatroomId pageNumber:(NSInteger)aPageNum pageSize:(NSInteger)aPageSize completion:(void (^)(NSDictionary<NSString *, NSNumber *> *aDict, EMError *aError))aCompletionBlock` (+ sync variant) | `public void asyncFetchChatRoomMuteList(String chatRoomId, int pageNum, int pageSize, EMValueCallBack<Map<String, Long>> callBack)` (already shipped in 5.2.1) | include | pending |
| `presence_fetch_subscribed_members_param_type` | signature | presence | `fetchSubscribedMembersWithPageNum:(NSInteger)pageNum pageSize:(NSInteger)pageSize` (was `NSUInteger`) | unchanged | skip (wrapper passes ints both ways; no Dart-visible change) | implemented (no-op) |
| `group_namecard_nil_on_deleted` | behavior | group | `getGroupNamecardWithGroupId:userId:` now returns nil when the namecard is unset/deleted (HIM-24170); doc updated | (aligned behavior on Android side per native notes) | skip (native fix flows through dependency bump; no wrapper change) | implemented (inherited) |
| `group_spec_error_on_dissolved` | behavior | group | `getGroupSpecificationFromServerWithId` now reports the error for a dissolved group instead of returning nil silently (HIM-24572) | — | skip (inherited via bump) | implemented (inherited) |
| `group_mute_list_nil_on_failure` | behavior | group | `getGroupMuteListFromServerWithId` returns nil (not an empty dict) on failure paths (HIM-24590 review fix) | unchanged | skip (wrapper already branches on error; nil dict only occurs with an error) | implemented (inherited) |
| `chat_image_send_prepare_refactor` | behavior | chat | `_prepareBodyBeforeSend` rework: per-body work directory for all attachments, no in-place compression move, `localPath`/`remotePath` big-image getter overrides removed (HIM-24569, 796897040) | — | skip (native internal fix; no public signature change) | implemented (inherited) |
| `client_is_auto_login_removed` | behavior | client | — | `isAutoLogin()` deprecated, always returns `false` (auto-login removed in 5.x) | skip (Flutter exposes no auto-login API; nothing to port) | implemented (inherited) |
| `push_token_reupload` | behavior | push | — | unchanged push token is now re-uploaded on every login (no auto-login skip) | skip (native internal change) | implemented (inherited) |
| `version_bump` | meta | — | 5.2.0 → 5.2.2 | `VERSION` 5.2.1 → 5.2.2 | include (dependency bump) | pending |

## Unmatched list

1. **Mute list value semantics**: Android native doc says the `Long` value is the mute *duration* in ms; the new iOS API doc says it is the mute *expiration timestamp* in ms. Both ends pass the same core value (`easemob::EMMucMuteList`, `uint64_t`) through without conversion, so runtime data is identical — only the documentation differs. **User decision: Flutter documents it as the mute expiration timestamp in milliseconds**, matching the iOS native contract and the core data; the Android doc wording discrepancy is recorded here and left for the native owners.
2. No deleted APIs, no renames, no new listeners/models in this range.
