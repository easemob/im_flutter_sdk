# 03 — Implementation Notes (5.2.2)

## What was done

1. **Branch flow**: merged `5.2.0` into `5.x` (97a4459f; conflicts in pubspecs/CHANGELOGs/podspec/dailylog resolved by taking the 5.2.0 side — it is a superset in every conflicted file) and created branch `5.2.2` from `5.x` (worktree `.worktree/5.2.2`).
2. **Version bump 5.2.0 → 5.2.2**: four `pubspec.yaml` versions, the main package's exact `im_flutter_sdk_ios` / `im_flutter_sdk_android` deps, podspec `s.version` + `HyphenateChat` dep, `Package.swift` `exact`, Android `hyphenate-chat:5.2.2`. See `02-contract.md` for the full table.
3. **Restored `fetchChatRoomMuteListFromServer`** via `git revert --no-commit 5794f188` (the 5.2.0 hide commit), excluding `dailylog/` (append-only, kept HEAD versions). Restored: Dart API + bilingual doc, method keys on all three ends, Android wrapper route, unit tests (`test/managers/chat_room_manager_test.dart`), workbench registry entry, CI device case FL-ROOM-004 extension, and the single case `workbench/single/cases/him_24589.json`.
4. **New iOS wrapper route** in `ChatroomManagerWrapper.m` bridging native `fetchChatroomMuteListFromServerWithId:pageNumber:pageSize:completion:` (native 5.2.2, HIM-24590), following the `getChatroomMuteListFromServer` pattern in the same file and the dictionary-returning pattern of `GroupManagerWrapper.getGroupMuteListFromServer`. iOS no longer answers 111.
5. **Semantics aligned to mute expiration timestamp (ms)** per user decision (see unmatched item 1 in `01-api-diff.md`): Dart bilingual doc, Android wrapper comment, workbench case/registry/case comments, unit test wording. Version annotations on the restored code moved from `5.2.0` to `5.2.2` since the API first ships in 5.2.2.
6. **CHANGELOGs**: the revert restored the old 5.2.0 entries describing the hidden/Android-only state; those lines were removed from the 5.2.0 sections and a new `## 5.2.2` section was written in all four packages (main: new API + inherited native fixes; android/ios: dep bump + own changes; interface: version sync).

## ⚠️ items

- ⚠️ Android native doc still calls the mute-list value a "duration" while iOS and the shared core data make it an expiration timestamp; Flutter documents "expiration timestamp" on both platforms (user decision). Native doc alignment is left to the native owners.
- ⚠️ Pre-existing inconsistency fixed: on the 5.2.0 branch the main package's exact wrapper deps were still `5.1.0`; now `5.2.2` per Version Number Rules.
- ⚠️ iOS `getGroupMuteListFromServerWithId` (native 5.2.2) now returns nil instead of an empty dict on failure paths; the wrapper branches on the error first, so Dart behavior is unchanged — no wrapper change needed.

## ❌ items

None.
