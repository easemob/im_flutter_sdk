package com.easemob.im_flutter_sdk;

public class MethodKey {
    /// EMClient methods
    static final String init = "init";
    static final String login = "login";
    static final String renewToken = "renewToken";
    static final String logout = "logout";
    static final String changeAppKey = "changeAppKey";

    static final String compressLogs = "compressLogs";
    static final String kickDevice = "kickDevice";
    static final String kickAllDevices = "kickAllDevices";
    static final String getLoggedInDevicesFromServer = "getLoggedInDevicesFromServer";

    static final String getToken = "getToken";
    static final String getCurrentUser = "getCurrentUser";
    static final String getCurrentDeviceId = "getCurrentDeviceId";
    static final String isConnected = "isConnected";
    // 5.2.0
    static final String getConnectionState = "getConnectionState";
    static final String fetchRTCTokenInfo = "fetchRTCTokenInfo";
    static final String fetchUsersByRtcUids = "fetchUsersByRtcUids";

    static final String onConnected = "onConnected";
    static final String onDisconnected = "onDisconnected";
    static final String onMultiDeviceGroupEvent = "onMultiDeviceGroupEvent";
    static final String onMultiDeviceContactEvent = "onMultiDeviceContactEvent";
    static final String onMultiDeviceThreadEvent = "onMultiDeviceThreadEvent";
    static final String onMultiDeviceRemoveMessagesEvent = "onMultiDeviceRemoveMessagesEvent";
    static final String onMultiDevicesConversationEvent = "onMultiDevicesConversationEvent";
    static final String onSendDataToFlutter = "onSendDataToFlutter";
    static final String onTokenWillExpire = "onTokenWillExpire";
    static final String onTokenDidExpire = "onTokenDidExpire";
    // 5.0.0
    static final String onDataSyncStart = "onDataSyncStart";
    static final String onDataSyncFinish = "onDataSyncFinish";
    static final String onDatabaseOpened = "onDatabaseOpened";

    /// EMContactManager methods
    static final String addContact = "addContact";
    static final String deleteContact = "deleteContact";
    static final String getAllContactsFromDB = "getAllContactsFromDB";
    static final String addUserToBlockList = "addUserToBlockList";
    static final String removeUserFromBlockList = "removeUserFromBlockList";
    static final String getBlockListFromServer = "getBlockListFromServer";
    static final String getBlockListFromDB = "getBlockListFromDB";
    static final String acceptInvitation = "acceptInvitation";
    static final String declineInvitation = "declineInvitation";
    static final String getSelfIdsOnOtherPlatform = "getSelfIdsOnOtherPlatform";
    static final String getAllContacts = "getAllContacts";
    static final String setContactRemark = "setContactRemark";
    static final String getContact = "getContact";
    static final String onContactChanged = "onContactChanged";

    /// EMChatManager methods
    static final String sendMessage = "sendMessage";
    static final String resendMessage = "resendMessage";
    // 5.0.0
    static final String sendMessageReadReceipts = "sendMessageReadReceipts";
    static final String clearConversationUnreadMessageCount = "clearConversationUnreadMessageCount";
    static final String clearAllConversationUnreadMessageCount = "clearAllConversationUnreadMessageCount";
    static final String getGroupMessageReadReceipts = "getGroupMessageReadReceipts";
    static final String fetchGroupMessageReadReceipts = "fetchGroupMessageReadReceipts";
    static final String recallMessage = "recallMessage";
    static final String getConversation = "getConversation";
    static final String getThreadConversation = "getThreadConversation";
    static final String getUnreadMessageCount = "getUnreadMessageCount";
    static final String updateChatMessage = "updateChatMessage";
    static final String downloadAttachment = "downloadAttachment";
    static final String downloadThumbnail = "downloadThumbnail";
    static final String downloadMessageAttachmentInCombine = "downloadMessageAttachmentInCombine";
    static final String downloadMessageThumbnailInCombine = "downloadMessageThumbnailInCombine";
    static final String importMessages = "importMessages";
    static final String loadAllConversations = "loadAllConversations";
    // 5.1.0
    static final String getConversationsFromDB = "getConversationsFromDB";
    static final String deleteConversation = "deleteConversation";
    // 5.0.0
    static final String deleteConversations = "deleteConversations";
    static final String fetchHistoryMessagesByOptions = "fetchHistoryMessagesByOptions";
    static final String searchChatMsgFromDB = "searchChatMsgFromDB";
    static final String getMessage = "getMessage";
    static final String deleteRemoteConversation = "deleteRemoteConversation";
    static final String deleteMessagesBeforeTimestamp = "deleteMessagesBeforeTimestamp";

    static final String translateMessage = "translateMessage";
    static final String fetchSupportedLanguages = "fetchSupportLanguages";

    static final String addReaction = "addReaction";
    static final String removeReaction = "removeReaction";
    static final String fetchReactionList = "fetchReactionList";
    static final String fetchReactionDetail = "fetchReactionDetail";
    // 5.3.0
    static final String addReactionV2 = "addReactionV2";
    static final String updateReactionV2 = "updateReactionV2";
    static final String removeReactionV2 = "removeReactionV2";
    static final String getReactionListV2 = "getReactionListV2";
    static final String getReactionLatestUsersV2 = "getReactionLatestUsersV2";
    static final String getReactionDetailV2 = "getReactionDetailV2";
    static final String getLocalReactionSummaryV2 = "getLocalReactionSummaryV2";
    static final String getLocalOwnReactionsV2 = "getLocalOwnReactionsV2";
    static final String getOwnReactionStateV2 = "getOwnReactionStateV2";
    static final String removeMessagesFromServerWithMsgIds = "removeMessagesFromServerWithMsgIds";
    static final String removeMessagesFromServerWithTs = "removeMessagesFromServerWithTs";

    static final String pinConversation = "pinConversation";
    static final String modifyMessage = "modifyMessage";
    static final String downloadAndParseCombineMessage = "downloadAndParseCombineMessage";
    /// EMChatManager listener
    static final String onMessagesReceived = "onMessagesReceived";
    static final String onStreamMessagesReceived = "onStreamMessagesReceived";
    static final String onCmdMessagesReceived = "onCmdMessagesReceived";
    // 5.0.0
    static final String onMessageReadReceipts = "onMessageReadReceipts";
    static final String onMessagesDelivered = "onMessagesDelivered";

    static final String onConversationUpdate = "onConversationUpdate";

    static final String onMessageReactionDidChange = "messageReactionDidChange";
    // 5.3.0
    static final String onReactionChangedV2 = "onReactionChangedV2";
    static final String onMessageContentChanged = "onMessageContentChanged";


    /// EMMessage listener
    static final String onMessageProgressUpdate = "onMessageProgressUpdate";
    static final String onMessageError = "onMessageError";
    static final String onMessageSuccess = "onMessageSuccess";

    /// EMConversation
    static final String getUnreadMsgCount = "getUnreadMsgCount";
    static final String syncConversationExt = "syncConversationExt";
    static final String removeMessage = "removeMessage";
    static final String deleteMessageByIds = "deleteMessageByIds";
    static final String getLatestMessage = "getLatestMessage";
    static final String getLatestMessageFromOthers = "getLatestMessageFromOthers";
    static final String clearAllMessages = "clearAllMessages";

    static final String deleteMessagesWithTs = "deleteMessagesWithTs";
    static final String insertMessage = "insertMessage";
    static final String appendMessage = "appendMessage";
    static final String updateConversationMessage = "updateConversationMessage";
    static final String loadMsgWithId = "loadMsgWithId";
    static final String loadMsgWithStartId = "loadMsgWithStartId";
    static final String loadMsgWithKeywords = "loadMsgWithKeywords";
    static final String loadMsgWithMsgType = "loadMsgWithMsgType";
    static final String loadMsgWithTime = "loadMsgWithTime";
    static final String messageCount = "messageCount";

    // EMMessage method
    static final String getReactionList = "getReactionList";
    static final String getChatThread = "chatThread";

    // EMChatRoomManager
    static final String joinChatRoom = "joinChatRoom";
    static final String leaveChatRoom = "leaveChatRoom";
    static final String fetchPublicChatRoomsFromServer = "fetchPublicChatRoomsFromServer";
    static final String fetchChatRoomInfoFromServer = "fetchChatRoomInfoFromServer";
    static final String getChatRoom = "getChatRoom";
    static final String changeChatRoomSubject = "changeChatRoomSubject";
    static final String changeChatRoomDescription = "changeChatRoomDescription";
    static final String fetchChatRoomMembers = "fetchChatRoomMembers";
    static final String muteChatRoomMembers = "muteChatRoomMembers";
    static final String unMuteChatRoomMembers = "unMuteChatRoomMembers";
    static final String changeChatRoomOwner = "changeChatRoomOwner";
    static final String addChatRoomAdmin = "addChatRoomAdmin";
    static final String removeChatRoomAdmin = "removeChatRoomAdmin";
    static final String fetchChatRoomMuteList = "fetchChatRoomMuteList";
    // 5.2.2
    static final String fetchChatRoomMuteListFromServer = "fetchChatRoomMuteListFromServer";
    static final String removeChatRoomMembers = "removeChatRoomMembers";
    static final String blockChatRoomMembers = "blockChatRoomMembers";
    static final String unBlockChatRoomMembers = "unBlockChatRoomMembers";
    static final String fetchChatRoomBlockList = "fetchChatRoomBlockList";
    static final String updateChatRoomAnnouncement = "updateChatRoomAnnouncement";
    static final String fetchChatRoomAnnouncement = "fetchChatRoomAnnouncement";

    static final String addMembersToChatRoomWhiteList = "addMembersToChatRoomWhiteList";
    static final String removeMembersFromChatRoomWhiteList = "removeMembersFromChatRoomWhiteList";
    static final String fetchChatRoomWhiteListFromServer = "fetchChatRoomWhiteListFromServer";
    static final String isMemberInChatRoomWhiteListFromServer = "isMemberInChatRoomWhiteListFromServer";

    static final String muteAllChatRoomMembers = "muteAllChatRoomMembers";
    static final String unMuteAllChatRoomMembers = "unMuteAllChatRoomMembers";
    static final String fetchChatRoomAttributes = "fetchChatRoomAttributes";
    static final String setChatRoomAttributes = "setChatRoomAttributes";
    static final String removeChatRoomAttributes = "removeChatRoomAttributes";

    // EMChatRoomManagerListener
    static final String chatRoomChange = "onChatRoomChanged";

    /// EMGroupManager
    static final String getGroupWithId = "getGroupWithId";
    static final String getJoinedGroups = "getJoinedGroups";
    static final String createGroup = "createGroup";
    // 5.0.0
    static final String updateGroupConfigs = "updateGroupConfigs";
    static final String getGroupSpecificationFromServer = "getGroupSpecificationFromServer";
    static final String getGroupMemberListFromServer = "getGroupMemberListFromServer";
    static final String getGroupBlockListFromServer = "getGroupBlockListFromServer";
    static final String getGroupMuteListFromServer = "getGroupMuteListFromServer";
    static final String getGroupWhiteListFromServer = "getGroupWhiteListFromServer";
    static final String isMemberInWhiteListFromServer = "isMemberInWhiteListFromServer";
    static final String getGroupFileListFromServer = "getGroupFileListFromServer";
    static final String getGroupAnnouncementFromServer = "getGroupAnnouncementFromServer";
    static final String addMembers = "addMembers";
    static final String inviterUser = "inviterUser";
    static final String removeMembers = "removeMembers";
    static final String blockMembers = "blockMembers";
    static final String unblockMembers = "unblockMembers";
    static final String updateGroupSubject = "updateGroupSubject";
    static final String updateDescription = "updateDescription";
    static final String leaveGroup = "leaveGroup";
    static final String destroyGroup = "destroyGroup";
    static final String blockGroup = "blockGroup";
    static final String unblockGroup = "unblockGroup";
    static final String updateGroupOwner = "updateGroupOwner";
    static final String addAdmin = "addAdmin";
    static final String removeAdmin = "removeAdmin";
    static final String muteMembers = "muteMembers";
    static final String unMuteMembers = "unMuteMembers";
    static final String muteAllMembers = "muteAllMembers";
    static final String unMuteAllMembers = "unMuteAllMembers";
    static final String addWhiteList = "addWhiteList";
    static final String removeWhiteList = "removeWhiteList";
    static final String uploadGroupSharedFile = "uploadGroupSharedFile";
    static final String downloadGroupSharedFile = "downloadGroupSharedFile";
    static final String removeGroupSharedFile = "removeGroupSharedFile";
    static final String updateGroupAnnouncement = "updateGroupAnnouncement";
    static final String updateGroupExt = "updateGroupExt";
    static final String joinPublicGroup = "joinPublicGroup";
    static final String requestToJoinPublicGroup = "requestToJoinPublicGroup";
    static final String acceptJoinApplication = "acceptJoinApplication";
    static final String declineJoinApplication = "declineJoinApplication";
    static final String acceptInvitationFromGroup = "acceptInvitationFromGroup";
    static final String declineInvitationFromGroup = "declineInvitationFromGroup";
    static final String setMemberAttributesFromGroup = "setMemberAttributesFromGroup";
    static final String removeMemberAttributesFromGroup = "removeMemberAttributesFromGroup";
    static final String fetchMemberAttributesFromGroup = "fetchMemberAttributesFromGroup";
    static final String fetchMembersAttributesFromGroup = "fetchMembersAttributesFromGroup";
    static final String fetchJoinedGroupCount = "fetchJoinedGroupCount";

    /// EMGroupManagerListener
    static final String onGroupChanged = "onGroupChanged";

    /// EMPushManager
    static final String getImPushConfigFromServer = "getImPushConfigFromServer";
    static final String updateImPushStyle = "updateImPushStyle";
    static final String updatePushNickname = "updatePushNickname";
    static final String setConversationSilentMode = "setConversationSilentMode";
    static final String removeConversationSilentMode = "removeConversationSilentMode";
    static final String fetchConversationSilentMode = "fetchConversationSilentMode";
    static final String setSilentModeForAll = "setSilentModeForAll";
    static final String fetchSilentModeForAll = "fetchSilentModeForAll";
    static final String fetchSilentModeForConversations = "fetchSilentModeForConversations";
    static final String setPreferredNotificationLanguage = "setPreferredNotificationLanguage";
    static final String fetchPreferredNotificationLanguage = "fetchPreferredNotificationLanguage";
    static final String setPushTemplate = "setPushTemplate";
    static final String getPushTemplate = "getPushTemplate";

    /// EMUserInfoManager 
    static final String updateOwnUserInfo = "updateOwnUserInfo";
    static final String fetchUserInfoById = "fetchUserInfoById";

    /// EMPresenceManager methods
    static final String presenceWithDescription = "publishPresenceWithDescription";
    static final String presenceSubscribe = "presenceSubscribe";
    static final String presenceUnsubscribe = "presenceUnsubscribe";
    static final String fetchSubscribedMembersWithPageNum = "fetchSubscribedMembersWithPageNum";
    static final String fetchPresenceStatus = "fetchPresenceStatus";

    /// EMPresenceManagerListener
    static final String onPresenceStatusChanged = "onPresenceStatusChanged";

    /// EMChatThreadManager methods
    static final String fetchChatThreadDetail = "fetchChatThreadDetail";
    static final String fetchJoinedChatThreads = "fetchJoinedChatThreads";
    static final String fetchChatThreadsWithParentId = "fetchChatThreadsWithParentId";
    static final String fetchJoinedChatThreadsWithParentId = "fetchJoinedChatThreadsWithParentId";
    static final String fetchChatThreadMember = "fetchChatThreadMember";
    static final String fetchLastMessageWithChatThreads = "fetchLastMessageWithChatThreads";
    static final String removeMemberFromChatThread = "removeMemberFromChatThread";
    static final String updateChatThreadSubject = "updateChatThreadSubject";
    static final String createChatThread = "createChatThread";
    static final String joinChatThread = "joinChatThread";
    static final String leaveChatThread = "leaveChatThread";
    static final String destroyChatThread = "destroyChatThread";

    // EMChatThreadManagerListener
    static final String onChatThreadCreate = "onChatThreadCreate";
    static final String onChatThreadUpdate = "onChatThreadUpdate";
    static final String onChatThreadDestroy = "onChatThreadDestroy";
    static final String onUserKickOutOfChatThread = "onUserKickOutOfChatThread";


    /// HandleAction
    static final String startCallback = "startCallback";


    /// 450
    static final String getPinInfo = "getPinInfo";
    static final String pinnedMessages = "pinnedMessages";
    static final String onMessagePinChanged = "onMessagePinChanged";
    static final String addRemoteAndLocalConversationsMark = "addRemoteAndLocalConversationsMark";
    static final String deleteRemoteAndLocalConversationsMark = "deleteRemoteAndLocalConversationsMark";
    static final String deleteAllMessageAndConversation = "deleteAllMessageAndConversation";
    static final String pinMessage = "pinMessage";
    static final String unpinMessage = "unpinMessage";
    static final String fetchPinnedMessages = "fetchPinnedMessages";

    // 460
    static final String onMessagesRecalledInfo = "onMessagesRecalledInfo";
    // 481
    static final String conversationRemindType = "conversationRemindType";
    static final String conversationSearchMsgsByOptions = "conversationSearchMsgsByOptions";
    static final String conversationGetLocalMessageCount = "conversationGetLocalMessageCount";

    static final String conversationDeleteServerMessageWithIds = "conversationDeleteServerMessageWithIds";
    static final String conversationDeleteServerMessageWithTime = "conversationDeleteServerMessageWithTime";
    static final String searchMsgsByOptions = "searchMsgsByOptions";
    static final String syncSilentModels = "syncSilentModels";
    static final String clearAllGroupsFromDB = "clearAllGroupsFromDB";
    static final String updateUsingHttpsOnlySetting =
            "updateUsingHttpsOnlySetting";
    static final String updateLoginExtensionInfo = "updateLoginExtensionInfo";
    static final String updateDeleteMessagesWhenLeaveGroupSetting =
            "updateDeleteMessagesWhenLeaveGroupSetting";
    static final String updateDeleteMessageWhenLeaveRoomSetting =
            "updateDeleteMessageWhenLeaveRoomSetting";
    static final String updateRoomOwnerCanLeaveSetting =
            "updateRoomOwnerCanLeaveSetting";
    static final String updateAutoAcceptGroupInvitationSetting =
            "updateAutoAcceptGroupInvitationSetting";
    static final String acceptInvitationAlways = "acceptInvitationAlways";
    static final String updateAutoDownloadAttachmentThumbnailSetting =
            "updateAutoDownloadAttachmentThumbnailSetting";
    static final String updateDeliveryAckSetting = "updateDeliveryAckSetting";
    static final String updateSortMessageByServerTimeSetting =
            "updateSortMessageByServerTimeSetting";
    static final String updateMessagesReceiveCallbackIncludeSendSetting =
            "updateMessagesReceiveCallbackIncludeSendSetting";
    static final String updateRegradeMessagesSetting =
            "updateRegradeMessagesSetting";

    static final String bindDeviceToken = "bindDeviceToken";

    // 5.0.0
    // PushKit is an iOS-only capability: the Android SDK has no PushKit API. The routes below
    // exist to keep the cross-end method key contract aligned and report an explicit error.
    static final String bindPushKitToken = "bindPushKitToken";
    static final String unbindPushKitToken = "unbindPushKitToken";

    // 4.10
    static final String onOfflineMessageSyncStart = "onOfflineMessageSyncStart";
    static final String onOfflineMessageSyncFinish = "onOfflineMessageSyncFinish";
    static final String getMessageCount = "getMessageCount";
    static final String isMemberInGroupMuteList = "isMemberInGroupMuteList";

    // shengwang
    static final String changeAppId = "changeAppId";

    // 4.12.1
    static final String isMemberInChatRoomMuteList = "isMemberInChatRoomMuteList";

    // 4.14.0
    static final String fetchGroupMembersInfo = "fetchGroupMembersInfo";

    static final String updateGroupAvatar = "updateGroupAvatar";

    // 4.15.2
    static final String loadConversationMessagesWithKeyword = "loadConversationMessagesWithKeyword";
    static final String loadMessagesWithIds = "loadMessagesWithIds";

    // 4.22.0
    static final String downloadBigImage = "downloadBigImage";
    static final String voiceMessageToText = "voiceMessageToText";
    static final String voiceFileToText = "voiceFileToText";
    static final String updateGroupNamecard = "updateGroupNamecard";
    static final String getGroupNamecard = "getGroupNamecard";
    static final String subscribeUsersInfo = "subscribeUsersInfo";
    static final String unsubscribeUsersInfo = "unsubscribeUsersInfo";
    static final String fetchSubscribedUsers = "fetchSubscribedUsers";
    static final String getLocalUserInfoByIds = "getLocalUserInfoByIds";
    static final String onUserInfoChanged = "onUserInfoChanged";

    // 4.24.0
    static final String searchMessagesFromServer = "searchMessagesFromServer";
}
