# 02 — Cross-end Contract (5.2.2)

Scope: only `room_fetch_mute_list_expire` ships as a new Flutter API; every other diff item is inherited through the native dependency bump (see `01-api-diff.md`).

## fetchChatRoomMuteListFromServer

- Method-channel key: `fetchChatRoomMuteListFromServer` — identical byte-for-byte on Dart (`chat_method_keys.dart`), Android (`MethodKey.java`), iOS (`MethodKeys.h`).
- Dart: `ChatRoomManager.fetchChatRoomMuteListFromServer(String roomId, {int pageNum = 1, int pageSize = 200})` → `Future<Map<String, int>>`.
- Request JSON keys: `roomId` (String), `pageNum` (int), `pageSize` (int). Android reads `pageNum`/`pageSize`; the existing iOS mute-list route reads `pageNum`/`pageSize` too — the new iOS route keeps the same keys.
- Success payload: wrapper answers `{ "fetchChatRoomMuteListFromServer": { "<memberId>": <expireTimestampMs> } }`. Key = muted member ID; value = **mute expiration timestamp in milliseconds** (user decision, aligned with the iOS native contract and the shared core data; Android native doc wording "duration" differs — recorded in the unmatched list).
- Empty list → empty map (Android answers an empty map; iOS answers an empty dict on success). Dart returns an empty `Map<String, int>`.
- Error: native error codes pass straight through via `wrapperCallBack` / `ExtSdkWrapper.onError`; Dart surfaces them as `ChatError`. No filtering or defaulting in the wrappers.
- iOS wrapper: routes to the new native `-[EMChatroomManager fetchChatroomMuteListFromServerWithId:pageNumber:pageSize:completion:]` (added in native 5.2.2, HIM-24590). Android wrapper: existing route to `asyncFetchChatRoomMuteList` returning the full map (restored from commit `3c70a6e0`).
- Both platforms ship the route; the previous iOS 111 (operation unsupported) stance is dropped.

## Version sync (bump to 5.2.2, done in this stage)

| location | value |
|---|---|
| 4 `pubspec.yaml` `version:` | `5.2.2` |
| `im_flutter_sdk/pubspec.yaml` deps `im_flutter_sdk_ios` / `im_flutter_sdk_android` | exact `5.2.2` (pre-existing state on 5.2.0 branch was `5.1.0`; corrected per Version Number Rules) |
| `im_flutter_sdk_ios.podspec` `s.version` | `5.2.2` |
| `im_flutter_sdk_ios.podspec` `HyphenateChat` dep | `5.2.2` |
| `Package.swift` `HyphenateChat_iOS` | `exact: "5.2.2"` |
| `im_flutter_sdk_android/android/build.gradle` | `io.hyphenate:hyphenate-chat:5.2.2` |

`tool/ci/check_versions.dart` covers the four pubspecs + podspec; native deps are cross-checked manually in the verification stage.

## Hooks

This harness has no compatible hook mechanism; per the skill, the gate (`hooks/porting_guard.sh gate`) runs manually at every stage boundary and its raw output is appended to each stage artifact.
