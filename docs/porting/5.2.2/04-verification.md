# 04 — Verification (5.2.2)

Native 5.2.2 is unreleased on both platforms (Android `dev_5.2.2`, iOS `dev_5.2.2`), so Gradle/Pod/SPM dependency resolution and all native builds and device runs are out of scope by user decision. Everything that does not depend on the native artifacts was verified.

## Contract spot-check (grep, verbatim)

- Method key `fetchChatRoomMuteListFromServer` identical on all three ends:
  - `im_flutter_sdk/lib/src/internal/chat_method_keys.dart:178-179`
  - `im_flutter_sdk_android/.../MethodKey.java:159`
  - `im_flutter_sdk_ios/.../MethodKeys.h:182`
- Request keys `roomId` / `pageNum` / `pageSize` read by both wrappers (Android `ChatRoomManagerWrapper.fetchChatRoomMuteListFromServer`, iOS `ChatroomManagerWrapper` new route).
- iOS selector matches the native 5.2.2 header byte-for-byte: wrapper `ChatroomManagerWrapper.m:338` calls `fetchChatroomMuteListFromServerWithId:pageNumber:pageSize:completion:`; native header `easemob/dev_5.2.2 IEMChatroomManager.h:532` declares the same selector with completion `(NSDictionary<NSString *,NSNumber *> *aDict, EMError *aError)`.
- Return structure: both wrappers pass the map through `wrapperCallBack` / `ExtSdkWrapper.onSuccess` under the channel-name key; Dart reads `result[ChatMethodKeys.fetchChatRoomMuteListFromServer]` and builds `Map<String, int>` from String keys + int values.

## ci/run_quality.sh (twice)

- First run: exit 1 — case-mapping check reported duplicate `FL-APP-002`/`FL-APP-003` entries pointing at `example/integration_test/...`. Root cause: the merge of `5.2.0` into `5.x` auto-combined both variants of `native-case-mapping.json` (old `example/` location vs new `../workbench/` location). Fixed by removing the two stale `example/` entries; also accepted the `dart format` line-wrapping changes it flagged (4 files; the merge-commit `HEAD^` baseline pulled previously-unchecked files into the format check).
- Second run: **exit 0 — 104/104 unit tests passed**; format, `flutter analyze --fatal-infos` on all five packages, case mapping, contracts and version checks all green. Report: `artifacts/ci/20261209143925/unit/test-quality/summary.md`.

## porting_guard gate (manual, raw output)

```
$ echo '{}' | bash .agents/skills/platform-sdk-porting-v2/hooks/porting_guard.sh gate flutter <worktree>
{"decision": "block", "reason": "平版门禁检查未过（修复后再收尾；确认为合理差异时，说明理由后可结束）：各包 pubspec 版本不一致: 1.0.0+1 5.2.2；"}
```

Justified difference (per the gate's own escape hatch): the scan's `maxdepth 2` includes the two app manifests — `workbench/pubspec.yaml` (`1.0.0+1`) and `im_flutter_sdk/example/pubspec.yaml` (`1.0.0`) — which are apps, not the federated packages. The four federated package pubspecs are all `5.2.2` (verified with `grep '^version:'` over all four). Native dependency versions were cross-checked manually: Android gradle `hyphenate-chat:5.2.2`, podspec `HyphenateChat` `5.2.2` + `s.version` `5.2.2`, `Package.swift` `exact: "5.2.2"` — all on the 5.2 major.minor line.

## Not verified (by design)

- Android Gradle build and iOS Pod/SPM resolution: native 5.2.2 artifacts unpublished.
- Device runs (`workbench` FL-ROOM-004, single case `him_24589.json`): require the native SDKs; to run after native 5.2.2 ships. The case and its assertions are restored and updated (positive expiration timestamp on both platforms).
- iOS wrapper clang syntax check against local pods: local Pods carry HyphenateChat 5.2.0 headers, which lack the new selector; the selector was instead verified byte-for-byte against the native `dev_5.2.2` header (above).
