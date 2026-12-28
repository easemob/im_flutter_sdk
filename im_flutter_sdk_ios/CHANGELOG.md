## 5.3.0

- Removed the legacy TCP host and port from iOS option serialization and initialization (HIM-24066).

## 5.2.2

- Upgraded both CocoaPods and SPM native dependencies to 5.2.2.
- Added the `fetchChatRoomMuteListFromServer` method channel, bridging the new native `fetchChatroomMuteListFromServerWithId:pageNumber:pageSize:completion:` which returns muted member IDs with their mute expiration timestamps in milliseconds (HIM-24590).
- Native SDK 5.2.2: fixed `getGroupNamecardWithGroupId:userId:` returning a stale namecard after it is unset or deleted — it now returns nil (HIM-24170).
- Native SDK 5.2.2: fixed `getGroupSpecificationFromServerWithId` silently returning nil without an error for a dissolved group (HIM-24572).
- Native SDK 5.2.2: reworked image message send preparation — attachments are staged per body under a per-message work directory, and image compression no longer moves the caller's file (HIM-24569).

## 5.2.0

- Upgraded both CocoaPods and SPM native dependencies to 5.2.0.
- Added the `getConnectionState` method channel, mapping the native `EMConnectionState` explicitly to the Dart `ChatConnectionState` indexes.
- Mapped the `disconnectNotifyThreshold` option during initialization.
- Added the `fetchRTCTokenInfo` and `fetchUsersByRtcUids` method channels, bridging `getRTCTokenWithChannel:completion:` and `getUserIdByRTCUIds:completion:` (HIM-24603).
- iOS: fixed `fetchUsersByRtcUids` crashing the app — the wrapper passed the native `NSDictionary<NSNumber *, NSString *>` to the channel straight through, and the JSON method codec rejects non-string keys; the RTC UIDs are now converted to string keys like Android (HIM-24603).
- Message serialization now round-trips the ordered `bodies` list; multi-body messages are created with `initWithConversationID:bodies:ext:`.
- Fixed `GroupManagerWrapper.getGroupWithId` building a shell group through `[EMGroup groupWithId:]`; it now looks up the local joined groups and answers nil when the group is absent, so Dart returns `null` (HIM-24584).
- Fixed the `onGroupInvitationReceived` event writing the invite message under the `message` key while Dart reads `reason`, so the invitation reason was always lost; it now writes `reason` (null-safe) like Android (HIM-24586).
- Fixed the `onGroupAutoAcceptInvitation` event writing the invite message under the `message` key while Dart reads `inviteMessage`; it now writes `inviteMessage` (null-safe) like Android (HIM-24586).
- Fixed `EMImageMessageBody` deserialization setting only the legacy `compressionRatio` and never the 5.x `isOriginalImage`, so a Dart `sendOriginalImage: true` was silently dropped and read back as `false`; the wrapper now sets `isOriginalImage` like Android (HIM-24592).
- Fixed the chat room announcement event writing the chat room ID under the `groupId` key while Dart reads `roomId`, throwing a `TypeError` that swallowed the whole `onRoomAnnouncementChanged` event; it now writes `roomId` like every other chat room event (HIM-24593).
## 5.1.0+1
- The `Wrapper` fallback for unhandled methods now answers with `EMErrorOperationUnsupported` (111) instead of `FlutterMethodNotImplemented`.
- `UserInfoManagerWrapper` now routes unknown methods to that fallback; previously such calls on the user info channel were never answered.

## 5.1.0
- Upgraded both CocoaPods and SPM native dependencies to 5.1.0.
- Added local conversation pagination and initialization mappings for `autoLoadConversations` and `enableChatroomConversation`.
- `loadAllConversations` forwards `isSort` to the native conversation API, defaulting to sorting.
- Fixed group serialization omitting the top-level `ext` field, causing Dart `ChatGroup.extension` to return null even when group extension data existed.
- Instantiated `ProgressManager` in `ClientIOS` so native group shared file download events on the `file_progress_manager` channel reach Dart.
- Fixed `deleteContact` inverting the `keepConversation` behavior: the flag was passed straight to the native `isDeleteConversation` parameter, so conversations were deleted when they should have been retained and vice versa; the value is now negated to match the Dart contract.

## 5.0.0
- Upgraded the iOS native SDK dependency to 5.0.0, keeping CocoaPods and SPM consistent;
- Added the PushKit (VoIP push) route: `bindPushKitToken` calls `registerPushKitToken:completion:` and `unbindPushKitToken` calls `unRegisterPushKitTokenWithCompletion:`;
- `OptionsHelper` maps the certificate names as initialization options again: `apnsCertName` and `pushKitCertName` are read from the init payload and written to `EMOptions` (and returned by `toJson`), instead of being assigned while binding a token;
- `bindDeviceToken` no longer writes `options.apnsCertName` at runtime, and it ignores the `notifierName` sent by Dart;
- Adapted to Token login, data sync, batch read receipts, and the group configuration rework;
- Adapted to per-conversation delegates and the removals in native 5.0.0;
- Fixed an issue where paged group read receipt fetches did not return `totalCount`;
- Consolidated disconnection events into `onDisconnected`: each disconnection delegate is mapped to a platform reason code and dispatched uniformly, and force-logout callbacks now pass the reason code through as-is (including the active-number-limit case);
- Removed `activeNumbersReachLimitation`, which no longer exists in 5.0.0, and the unused `LoginExtensionInfoHelper`;
- The muted list in chat room info now uses the native 5.0.0 `muteMembers` (a user ID list) instead of the deprecated `muteList`; the external JSON structure is unchanged;
- Batch read receipts are no longer pre-validated by the wrapper: messageIds that cannot be resolved to local messages are skipped instead of failing the whole batch with 500; whether they are accepted is determined by the native SDK (110 when the whole batch cannot be resolved);
- Removed the unreachable `from` assignment in server-side history fetch options: Dart now only sends `senders`, and the native `from` is deprecated in favor of `fromIds`;
- Added the native implementation of `deleteConversations` for batch local conversation deletion: conversations are resolved one by one via `getConversationWithConvId`, non-existent IDs are skipped, and `deleteConversations:isDeleteMessages:completion:` is called;
- Fixed a crash in the `onRequestToJoinDeclined` event when the event dictionary was constructed with nil `reason`/`decliner`; the event now always carries `decliner` (an empty string when nil);
- Removed the listenerless per-message `onMessageDeliveryAck` emission, the dead `messagesDidRecall:` delegate method, and the related constants;
- Removed the unreachable `sender` fallback in conversation keyword search (`loadMsgWithKeywords`): Dart now only sends `senders`;
- Removed the image message body `thumbnailSecret` pass-through (removed in RN as well; the video body keeps it);
- Fixed the video message body toJson key mistakenly written as `thumbnailSecretKey`; it is now `thumbnailSecret` to align with Dart/Android (the native property name is unchanged);
- Removed the dead wrapper routes that no Dart code can reach: `uploadLog`, `removeMsgFromServerWithTimeStamp`, `getAllChatRooms`, `getImPushConfig`, the legacy `updateAPNsPushToken`/`updateFCMPushToken`/`reportPushAction` push routes, `updateOwnUserInfoWithType`, and `fetchUserInfoByIdWithType`, together with the unreachable `pushConfig` read/write in `OptionsHelper`;

## 4.24.0
- Upgraded the iOS native SDK dependency to 4.24.1;
- Added the native implementation of server-side message search;

## 4.22.0
- Upgraded the iOS native SDK dependency to 4.22.1;
- Added native implementations for new APIs including original (full-size) image download, speech-to-text, group business cards, contact sync, and user attribute subscription;

## 4.19.2
- Added iOS Swift Package Manager integration support;

## 4.19.1

## 4.19.0
- Upgraded the iOS native SDK dependency to 4.19.1;
- Added support for receiving stream messages;

## 4.18.0
- Upgraded the iOS native SDK dependency to 4.18.1;
- Added secure DNS resolution (DoH) at the underlying layer to improve connectivity;

## 4.17.0
- Upgraded the iOS native SDK dependency to 4.17.1;
- The long connection now supports the WebSocket protocol;
- Private deployments can now switch between TCP and WebSocket for the underlying link;

## 4.16.0
- Upgraded the iOS native SDK dependency to 4.16.2;
- Added the `loadMessagesWithIds` API;
- Fixed an issue where the `EEMChatEventHandler#onMessageContentChanged` callback did not return the modification when a message other than text or custom was modified;
- Fixed an issue where fetching roaming messages with saving disabled (`FetchMessageOptions#needSave` set to false) still created a new local conversation;
- Fixed an issue where members still fetched group or chat room details from the server after the group or chat room was destroyed;
- Fixed an issue where updating group attributes affected the group avatar;
- Updated the `AOSL` library to 1.3.0;
- Added support for setting IPv6-format REST addresses in private deployments;

## 4.15.2
- Fixed a crash when `fetchReactionDetail` fetched a non-existent reaction;
- Added the `getCurrentDeviceId` API;
- Added the `loadConversationMessagesWithKeyword` API;

## 4.15.1

## 4.15.0

## 4.13.0+1

- Fixed a crash when the `announcement` was empty in the `onAnnouncementChangedFromChatRoom` callback.
- Fixed a crash when the `announcement` was empty in the `onAnnouncementChangedFromGroup` callback.

## 4.13.0

* Updated the native SDK to 4.13.0
