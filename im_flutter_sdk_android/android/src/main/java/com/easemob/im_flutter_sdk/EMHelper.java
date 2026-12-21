package com.easemob.im_flutter_sdk;

import android.content.Context;
import com.hyphenate.chat.EMChatRoom;
import com.hyphenate.chat.EMChatThread;
import com.hyphenate.chat.EMChatThreadEvent;
import com.hyphenate.chat.EMCmdMessageBody;
import com.hyphenate.chat.EMCombineMessageBody;
import com.hyphenate.chat.EMContact;
import com.hyphenate.chat.EMConversation;
import com.hyphenate.chat.EMConversationFilter;
import com.hyphenate.chat.EMCursorResult;
import com.hyphenate.chat.EMCustomMessageBody;
import com.hyphenate.chat.EMDeviceInfo;
import com.hyphenate.chat.EMFetchMessageOption;
import com.hyphenate.chat.EMFileMessageBody;
import com.hyphenate.chat.EMGroup;
import com.hyphenate.chat.EMGroupConfigs;
import com.hyphenate.chat.EMGroupInfo;
import com.hyphenate.chat.EMGroupMemberInfo;
import com.hyphenate.chat.EMGroupReadReceipt;
import com.hyphenate.chat.EMImageMessageBody;
import com.hyphenate.chat.EMLanguage;
import com.hyphenate.chat.EMLocationMessageBody;
import com.hyphenate.chat.EMMessage;
import com.hyphenate.chat.EMMessageReadReceipt;
import com.hyphenate.chat.EMMessage.Type;
import com.hyphenate.chat.EMMessageBody;
import com.hyphenate.chat.EMMessagePinInfo;
import com.hyphenate.chat.EMMessageReaction;
import com.hyphenate.chat.EMMessageReactionChange;
import com.hyphenate.chat.EMMessageReactionOperation;
// 5.3.0
import com.hyphenate.chat.EMFetchReactionLatestUsersResultV2;
import com.hyphenate.chat.EMFetchReactionResultV2;
import com.hyphenate.chat.EMMessageReactionChangeV2;
import com.hyphenate.chat.EMMessageReactionDetailV2;
import com.hyphenate.chat.EMMessageReactionOperationV2;
import com.hyphenate.chat.EMMessageReactionSummaryV2;
import com.hyphenate.chat.EMMessageReactionV2;
import com.hyphenate.chat.EMMucSharedFile;
import com.hyphenate.chat.EMNormalFileMessageBody;
import com.hyphenate.chat.EMOptions;
import com.hyphenate.chat.EMPageResult;
import com.hyphenate.chat.EMPresence;
import com.hyphenate.chat.EMPushConfigs;
import com.hyphenate.chat.EMPushManager;
import com.hyphenate.chat.EMRecallMessageInfo;
import com.hyphenate.chat.EMSearchServerMessageResult;
import com.hyphenate.chat.EMSenderInfo;
import com.hyphenate.chat.EMSilentModeParam;
import com.hyphenate.chat.EMSilentModeResult;
import com.hyphenate.chat.EMSilentModeTime;
import com.hyphenate.chat.EMStreamChunk;
import com.hyphenate.chat.EMTextMessageBody;
import com.hyphenate.chat.EMVideoMessageBody;
import com.hyphenate.chat.EMVoiceMessageBody;
import com.hyphenate.exceptions.HyphenateException;
import com.hyphenate.chat.EMUserInfo;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.Iterator;
import java.util.List;
import java.util.Map;

class OptionsHelper {

    static EMOptions fromJson(JSONObject json, Context context) throws JSONException {
        EMOptions options = new EMOptions();
        if(json.has("appKey")) {
            options.setAppKey(json.getString("appKey"));
        }else {
            options.setAppId(json.optString("appId"));
        }

        options.setSDKPlatform(EMOptions.EMSDKPlatform.EMSDKPlatformFlutter);

        options.setRequireDeliveryAck(json.getBoolean("requireDeliveryAck"));
        options.setSortMessageByServerTime(json.getBoolean("sortMessageByServerTime"));
        options.setAcceptInvitationAlways(json.getBoolean("acceptInvitationAlways"));
        options.setAutoAcceptGroupInvitation(json.getBoolean("autoAcceptGroupInvitation"));
        options.setDeleteMessagesAsExitGroup(json.getBoolean("deleteMessagesAsExitGroup"));
        options.setDeleteMessagesAsExitChatRoom(json.getBoolean("deleteMessagesAsExitChatRoom"));
        options.setAutoDownloadThumbnail(json.getBoolean("isAutoDownload"));
        options.allowChatroomOwnerLeave(json.getBoolean("isChatRoomOwnerLeaveAllowed"));
        options.setAutoTransferMessageAttachments(json.getBoolean("serverTransfer"));
        options.setAreaCode(areaCodeFromInt(json.getInt("areaCode")));
        options.setUsingHttpsOnly(json.getBoolean("usingHttpsOnly"));
        options.enableDNSConfig(json.getBoolean("enableDNSConfig"));
        // 5.2.0: effective only when DNS config is enabled; must stay outside
        // the !enableDNSConfig private-deployment block below.
        if (json.has("dohVendor") && !json.isNull("dohVendor")) {
            options.setDohVendor(json.getInt("dohVendor"));
        }
        options.setLoadEmptyConversations(json.optBoolean("loadEmptyConversations", false));
        // 5.1.0
        if (json.has("autoLoadConversations") && !json.isNull("autoLoadConversations")) {
            options.setAutoLoadAllConversations(json.getBoolean("autoLoadConversations"));
        }
        if (json.has("enableChatroomConversation") && !json.isNull("enableChatroomConversation")) {
            options.setEnableChatroomConversation(json.getBoolean("enableChatroomConversation"));
        }
        if (json.has("deviceName")) {
            options.setCustomDeviceName(json.optString("deviceName"));
        }
        if (json.has("osType")) {
            options.setCustomOSPlatform(json.optInt("osType"));
        }
        if (!json.getBoolean("enableDNSConfig")) {
            if (json.has("imPort")) {
                options.setImPort(json.getInt("imPort"));
            }
            if (json.has("imServer")) {
                options.setIMServer(json.getString("imServer"));
            }
            if (json.has("webSocketServer")) {
                options.setWebSocketServer(json.getString("webSocketServer"));
            }
            if (json.has("webSocketPort")) {
                options.setWebSocketPort(json.getInt("webSocketPort"));
            }
            if (json.has("restServer")) {
                options.setRestServer(json.getString("restServer"));
            }
            if (json.has("dnsUrl")){
                options.setDnsUrl(json.getString("dnsUrl"));
            }
        }

        // 450
        options.setEnableTLSConnection(json.optBoolean("enableTLS", false));
        options.setUseReplacedMessageContents(json.optBoolean("useReplacedMessageContents", false));
        options.setIncludeSendMessageInMessageListener(json.optBoolean("messagesReceiveCallbackIncludeSend", false));
        options.setRegardImportedMsgAsRead(json.optBoolean("regardImportMessagesAsRead", false));
        // 481
        if(json.has("loginExtensionInfo")) {
            options.setLoginCustomExt(json.getString("loginExtensionInfo"));
        }
        // 4.22.0
        if (json.has("enableUserInfo")) {
            options.setEnableUserInfo(json.getBoolean("enableUserInfo"));
        }
        // 5.0.0
        if (json.has("dataSyncType") && !json.isNull("dataSyncType")) {
            options.setDataSyncType(EMOptions.EMDataSyncType.fromNativeMask(json.getInt("dataSyncType")));
        }
        // 5.2.0
        if (json.has("disconnectNotifyThreshold") && !json.isNull("disconnectNotifyThreshold")) {
            options.setDisconnectNotifyThreshold(json.getInt("disconnectNotifyThreshold"));
        }
        // 5.3.0
        if (json.has("autoFetchReactionLatestUsers") && !json.isNull("autoFetchReactionLatestUsers")) {
            options.setAutoFetchReactionLatestUsers(json.getBoolean("autoFetchReactionLatestUsers"));
        }
        // 4.24.0
        if (json.has("ntpServers")) {
            List<String> ntpServers = new ArrayList<>();
            JSONArray ja = json.getJSONArray("ntpServers");
            for (int i = 0; i < ja.length(); i++) {
                ntpServers.add(ja.getString(i));
            }
            options.setNtpServers(ntpServers);
        }
        return options;

    }

    // 5.2.0
    static Map<String, Object> toJson(EMOptions options) {
        if (options == null) {
            return null;
        }
        Map<String, Object> data = new HashMap<>();
        data.put("appKey", options.getAppKey());
        data.put("appId", options.getAppId());
        data.put("requireDeliveryAck", options.getRequireDeliveryAck());
        data.put("sortMessageByServerTime", options.isSortMessageByServerTime());
        data.put("acceptInvitationAlways", options.getAcceptInvitationAlways());
        data.put("autoAcceptGroupInvitation", options.autoAcceptGroupInvitations());
        data.put("deleteMessagesAsExitGroup", options.deleteMessagesOnLeaveGroup());
        data.put("deleteMessagesAsExitChatRoom", options.deleteMessagesOnLeaveChatroom());
        data.put("isAutoDownload", options.getAutodownloadThumbnail());
        data.put("isChatRoomOwnerLeaveAllowed", options.canChatroomOwnerLeave());
        data.put("serverTransfer", options.getAutoTransferMessageAttachments());
        data.put("loadEmptyConversations", options.isLoadEmptyConversations());
        data.put("autoLoadConversations", options.isAutoLoadAllConversations());
        data.put("enableChatroomConversation", options.isEnableChatroomConversation());
        data.put("usingHttpsOnly", options.getUsingHttpsOnly());
        data.put("enableDNSConfig", options.getEnableDNSConfig());
        data.put("imPort", options.getImPort());
        data.put("imServer", options.getImServer());
        data.put("webSocketServer", options.getWebSocketServer());
        data.put("webSocketPort", options.getWebSocketPort());
        data.put("restServer", options.getRestServer());
        data.put("dnsUrl", options.getDnsUrl());
        data.put("areaCode", options.getAreaCode());
        data.put("dataSyncType", EMOptions.EMDataSyncType.toNativeMask(options.getDataSyncType()));
        data.put("deviceName", options.getCustomDeviceName());
        data.put("osType", options.getCustomOSPlatform());
        data.put("useReplacedMessageContents", options.isUseReplacedMessageContents());
        data.put("enableTLS", options.isEnableTLSConnection());
        data.put("messagesReceiveCallbackIncludeSend", options.isIncludeSendMessageInMessageListener());
        data.put("regardImportMessagesAsRead", options.regardImportedMsgAsRead());
        data.put("loginExtensionInfo", options.getLoginCustomExt());
        data.put("dohVendor", options.getDohVendor());
        data.put("enableUserInfo", options.isEnableUserInfo());
        data.put("ntpServers", options.getNtpServers());
        data.put("disconnectNotifyThreshold", options.getDisconnectNotifyThreshold());
        return data;
    }

    private static EMOptions.AreaCode areaCodeFromInt(int areaCode) {
        switch (areaCode) {
            case 1:
                return EMOptions.AreaCode.CN;
            case 2:
                return EMOptions.AreaCode.NA;
            case 4:
                return EMOptions.AreaCode.EU;
            case 8:
                return EMOptions.AreaCode.AS;
            case 16:
                return EMOptions.AreaCode.JP;
            case 32:
                return EMOptions.AreaCode.IN;
            case -1:
            default:
                return EMOptions.AreaCode.GLOB;
        }
    }
}


class GroupHelper {
    static Map<String, Object> toJson(EMGroup group) {
        Map<String, Object> data = new HashMap<>();
        CommonUtil.putObjectToMap(data, "groupId", group.getGroupId());
        CommonUtil.putObjectToMap(data, "name", group.getGroupName());
        CommonUtil.putObjectToMap(data, "avatarUrl", group.getGroupAvatar());
        CommonUtil.putObjectToMap(data, "desc", group.getDescription());
        CommonUtil.putObjectToMap(data, "owner", group.getOwner());
        CommonUtil.putObjectToMap(data, "announcement", group.getAnnouncement());
        CommonUtil.putObjectToMap(data, "memberCount", group.getMemberCount());
        CommonUtil.putObjectToMap(data, "memberList", group.getMembers());
        CommonUtil.putObjectToMap(data, "adminList", group.getAdminList());
        CommonUtil.putObjectToMap(data, "blockList", group.getBlackList());
        CommonUtil.putObjectToMap(data, "muteList", group.getMuteList());
        CommonUtil.putObjectToMap(data, "messageBlocked", group.isMsgBlocked());
        CommonUtil.putObjectToMap(data, "isDisabled", group.isDisabled());
        CommonUtil.putObjectToMap(data, "isAllMemberMuted", group.isAllMemberMuted());
        CommonUtil.putObjectToMap(data, "permissionType", EnumTools.groupPermissionTypeToInt(group.getGroupPermissionType()));
        CommonUtil.putObjectToMap(data, "maxUserCount", group.getMaxUserCount());
        CommonUtil.putObjectToMap(data, "isPublic", group.isPublic());
        CommonUtil.putObjectToMap(data, "isJoinApprovalRequired", group.isJoinApprovalRequired());
        CommonUtil.putObjectToMap(data, "isMemberAllowToInvite", group.isMemberAllowToInvite());
        CommonUtil.putObjectToMap(data, "ext", group.getExtension());
        CommonUtil.putObjectToMap(data, "configs", GroupConfigsHelper.toJson(group));
        return data;
    }
}

class GroupMemberInfoHelper {
    static Map<String, Object> toJson(EMGroupMemberInfo info) {
        Map<String, Object> data = new HashMap<>();
        // 4.22.0
        data.put("userId", info.getUserId());
        data.put("joinedTs", info.getJoinTime());
        data.put("role", EnumTools.groupPermissionTypeToInt(info.getRole()));
        data.put("namecard", info.getNamecard());
        data.put("nickname", info.getNickname());
        data.put("avatarUrl", info.getAvatarUrl());
        return data;
    }
}

class GroupInfoHelper {
    static Map<String, Object> toJson(EMGroupInfo group) {
        Map<String, Object> data = new HashMap<>();
        data.put("groupId", group.getGroupId());
        data.put("name", group.getGroupName());
        return data;
    }
}

class MucSharedFileHelper {
    static Map<String, Object> toJson(EMMucSharedFile file) {
        Map<String, Object> data = new HashMap<>();
        data.put("fileId", file.getFileId());
        data.put("name", file.getFileName());
        data.put("owner", file.getFileOwner());
        data.put("createTime", file.getFileUpdateTime());
        data.put("fileSize", file.getFileSize());

        return data;
    }
}

class GroupConfigsHelper {

    static EMGroupConfigs fromJson(JSONObject json) throws JSONException {
        EMGroupConfigs configs = new EMGroupConfigs();
        configs.maxUsers = json.optInt("maxCount", 200);
        configs.inviteNeedConfirm = json.optBoolean("inviteNeedConfirm", false);
        configs.extField = json.has("ext") && !json.isNull("ext") ? json.getString("ext") : null;
        configs.isPublic = json.optBoolean("isPublic", false);
        configs.joinApprovalRequired = json.optBoolean("joinApprovalRequired", false);
        configs.allowInvites = json.optBoolean("allowInvites", false);
        return configs;
    }

    static Map<String, Object> toJson(EMGroup group) {
        Map<String, Object> data = new HashMap<>();
        data.put("maxCount", group.getMaxUserCount());
        // 5.1.0
        data.put("inviteNeedConfirm", group.isInviteNeedConfirm());
        data.put("ext", group.getExtension());
        data.put("isPublic", group.isPublic());
        data.put("joinApprovalRequired", group.isJoinApprovalRequired());
        data.put("allowInvites", group.isMemberAllowToInvite());
        return data;
    }
}

class ContactHelper {
    static Map<String, Object> toJson(EMContact contact) {
        Map<String, Object> data = new HashMap<>();
        data.put("userId", contact.getUsername());
        String remark = contact.getRemark();
        if (remark != null) {
            data.put("remark", remark);
        }
        // 4.22.0
        EMUserInfo userInfo = contact.getUserInfo();
        if (userInfo != null) {
            data.put("userInfo", UserInfoHelper.toJson(userInfo));
        }
        data.put("addTimestamp", contact.getAddTimestamp());
        return data;
    }

    static EMContact fromJson(JSONObject json) {
        String userId = json.optString("userId");
        String remark = json.optString("remark");
        EMContact contact = new EMContact(userId);
        if (!remark.isEmpty()) {
            contact.setRemark(remark);
        }
        return contact;
    }
}

class ChatRoomHelper {

    // chatroom is always native -> flutter, no fromJson needed
    // static EMChatRoom fromJson(JSONObject json) throws JSONException {
    // EMChatRoom chatRoom = new EMChatRoom();
    // }

    static Map<String, Object> toJson(EMChatRoom chatRoom) {
        Map<String, Object> data = new HashMap<>();
        data.put("roomId", chatRoom.getId());
        data.put("name", chatRoom.getName());
        data.put("desc", chatRoom.getDescription());
        data.put("owner", chatRoom.getOwner());
        data.put("maxUsers", chatRoom.getMaxUsers());
        data.put("memberCount", chatRoom.getMemberCount());
        data.put("adminList", chatRoom.getAdminList());
        data.put("memberList", chatRoom.getMemberList());
        data.put("blockList", chatRoom.getBlacklist());
        data.put("muteList", chatRoom.getMuteList().keySet().toArray());
        data.put("isAllMemberMuted", chatRoom.isAllMemberMuted());
        data.put("announcement", chatRoom.getAnnouncement());
        data.put("permissionType", EnumTools.chatRoomPermissionTypeToInt(chatRoom.getChatRoomPermissionType()));
        data.put("createTimestamp", chatRoom.getCreateTimestamp());
        data.put("muteExpireTimestamp", chatRoom.getMuteExpireTimestamp());
        data.put("isInWhitelist", chatRoom.isInWhitelist());

        return data;
    }

}

class MessageHelper {
    static EMMessage fromJson(JSONObject json) throws JSONException {
        EMMessage message = null;

        JSONObject bodyJson = json.getJSONObject("body");
        EMMessageBody body = MessageBodyHelper.fromJson(bodyJson);
        EMMessage.Type type = EnumTools.messageBodyTypeFromInt(bodyJson.getInt("type"));
        EMMessage.Direct direct = EnumTools.messageDirectFromInt(json.getInt("direction"));
        // 5.2.0: "bodies" carries the complete ordered body list for multi-body messages.
        List<EMMessageBody> bodies = null;
        if (json.has("bodies")) {
            JSONArray bodiesJson = json.getJSONArray("bodies");
            bodies = new ArrayList<>();
            for (int i = 0; i < bodiesJson.length(); i++) {
                bodies.add(MessageBodyHelper.fromJson(bodiesJson.getJSONObject(i)));
            }
        }
        if (bodies != null && bodies.size() > 1) {
            // 5.2.0: create the message with the full ordered bodies; the remaining fields
            // are applied by the shared flow below, same as the single-body path.
            message = EMMessage.createMultiBodySendMessage(json.getString("to"), bodies);
        }
        else if (direct == EMMessage.Direct.SEND) {
            switch (type) {
                case TXT: {
                    message = EMMessage.createSendMessage(Type.TXT);
                }
                    break;
                case IMAGE: {
                    message = EMMessage.createSendMessage(Type.IMAGE);
                }
                    break;
                case LOCATION: {
                    message = EMMessage.createSendMessage(Type.LOCATION);
                }
                    break;
                case VIDEO: {
                    message = EMMessage.createSendMessage(Type.VIDEO);
                }
                    break;
                case VOICE: {
                    message = EMMessage.createSendMessage(Type.VOICE);
                }
                    break;
                case FILE: {
                    message = EMMessage.createSendMessage(Type.FILE);
                }
                    break;
                case CMD: {
                    message = EMMessage.createSendMessage(Type.CMD);
                }
                    break;
                case CUSTOM: {
                    message = EMMessage.createSendMessage(Type.CUSTOM);
                }
                    break;
                case COMBINE: {
                    message = EMMessage.createSendMessage(Type.COMBINE);
                }
            }

            if (message != null) {
                message.setDirection(EMMessage.Direct.SEND);
            }
        } else {
            switch (type) {
                case TXT: {
                    message = EMMessage.createReceiveMessage(Type.TXT);
                    break;
                }
                case IMAGE: {
                    message = EMMessage.createReceiveMessage(Type.IMAGE);
                    break;
                }

                case LOCATION: {
                    message = EMMessage.createReceiveMessage(Type.LOCATION);
                    break;
                }

                case VIDEO: {
                    message = EMMessage.createReceiveMessage(Type.VIDEO);
                    break;
                }

                case VOICE: {
                    message = EMMessage.createReceiveMessage(Type.VOICE);
                    break;
                }
                case FILE: {
                    message = EMMessage.createReceiveMessage(Type.FILE);
                    message.addBody(MessageBodyHelper.fileBodyFromJson(bodyJson));
                    break;
                }
                case CMD: {
                    message = EMMessage.createReceiveMessage(Type.CMD);
                    break;
                }
                case CUSTOM: {
                    message = EMMessage.createReceiveMessage(Type.CUSTOM);
                    break;
                }

                case COMBINE: {
                    message = EMMessage.createReceiveMessage(Type.COMBINE);
                    break;
                }
            }
            if (message != null) {
                message.setDirection(EMMessage.Direct.RECEIVE);
            }
        }
        // 5.2.0: the multi-body path already carries its bodies; setBody applies to the
        // single-body path only.
        if (bodies == null || bodies.size() <= 1) {
            message.setBody(body);
        }
        if (json.has("to")) {
            message.setTo(json.getString("to"));
        }

        if (json.has("from")) {
            message.setFrom(json.getString("from"));
        }
        // message.setDeliverAcked(json.getBoolean("hasDeliverAck"));
        if (json.has("isNeedReadReceipt")) {
            message.setIsNeedReadReceipt(json.getBoolean("isNeedReadReceipt"));
        }

        message.setIsChatThreadMessage(json.getBoolean("isThread"));

        message.deliverOnlineOnly(json.getBoolean("deliverOnlineOnly"));

        message.setLocalTime(json.getLong("localTime"));
        if (json.has("serverTime")){
            message.setMsgTime(json.getLong("serverTime"));
        }

        message.setStatus(EnumTools.messageStatusFromInt(json.getInt("status")));
        if (json.has("chatroomMessagePriority")) {
            int intPriority = json.getInt("chatroomMessagePriority");
            if (intPriority == 0) {
                message.setPriority(EMMessage.EMChatRoomMessagePriority.PriorityHigh);
            }else if (intPriority == 1) {
                message.setPriority(EMMessage.EMChatRoomMessagePriority.PriorityNormal);
            }else if (intPriority == 2) {
                message.setPriority(EMMessage.EMChatRoomMessagePriority.PriorityLow);
            }
        }
        message.setChatType(EnumTools.chatTypeFromInt(json.getInt("chatType")));
        if (json.has("msgId")){
            message.setMsgId(json.getString("msgId"));
        }

        if(json.has("attributes")){
            JSONObject data = json.getJSONObject("attributes");
            Iterator iterator = data.keys();
            while (iterator.hasNext()) {
                String key = iterator.next().toString();
                Object result = data.get(key);
                if (result.getClass().getSimpleName().equals("Integer")) {
                    message.setAttribute(key, (Integer) result);
                } else if (result.getClass().getSimpleName().equals("Boolean")) {
                    message.setAttribute(key, (Boolean) result);
                } else if (result.getClass().getSimpleName().equals("Long")) {
                    message.setAttribute(key, (Long) result);
                } else if (result.getClass().getSimpleName().equals("JSONObject")) {
                    message.setAttribute(key, (JSONObject) result);
                } else if (result.getClass().getSimpleName().equals("JSONArray")) {
                    message.setAttribute(key, (JSONArray) result);
                } else {
                    message.setAttribute(key, data.getString(key));
                }
            }
        }

        if (json.has("receiverList")) {
            ArrayList<String> receiverList = new ArrayList<>();
            JSONArray ja = json.getJSONArray("receiverList");
            for (int i = 0; i < ja.length(); i++) {
                receiverList.add((String) ja.get(i));
            }
            message.setReceiverList(receiverList);
        }

        // 4.24.0
        if (json.has("webhookEnv")) {
            message.setWebhookEnv(json.getString("webhookEnv"));
        }

        return message;
    }

    static Map<String, Object> toJson(EMMessage message) {
        Map<String, Object> data = new HashMap<>();
        switch (message.getType()) {
            case TXT: {
                data.put("body", MessageBodyHelper.textBodyToJson((EMTextMessageBody) message.getBody()));
            }
                break;
            case IMAGE: {
                data.put("body", MessageBodyHelper.imageBodyToJson((EMImageMessageBody) message.getBody()));
            }
                break;
            case LOCATION: {
                data.put("body", MessageBodyHelper.localBodyToJson((EMLocationMessageBody) message.getBody()));
            }
                break;
            case CMD: {
                data.put("body", MessageBodyHelper.cmdBodyToJson((EMCmdMessageBody) message.getBody()));
            }
                break;
            case CUSTOM: {
                data.put("body", MessageBodyHelper.customBodyToJson((EMCustomMessageBody) message.getBody()));
            }
                break;
            case FILE: {
                data.put("body", MessageBodyHelper.fileBodyToJson((EMNormalFileMessageBody) message.getBody()));
            }
                break;
            case VIDEO: {
                data.put("body", MessageBodyHelper.videoBodyToJson((EMVideoMessageBody) message.getBody()));
            }
                break;
            case VOICE: {
                data.put("body", MessageBodyHelper.voiceBodyToJson((EMVoiceMessageBody) message.getBody()));
            }
                break;
            case COMBINE:{
                data.put("body", MessageBodyHelper.combineBodyToJson((EMCombineMessageBody) message.getBody()));
            }
                break;
            // 5.2.0: a multi-body message still exposes its first body through "body".
            case MULTIBODY: {
                data.put("body", SearchServerMessageResultHelper.bodyToJson(message.getBody()));
            }
                break;
        }

        // 5.2.0: emit the complete ordered body list next to "body" (the first body above).
        List<Map<String, Object>> bodiesData = new ArrayList<>();
        for (EMMessageBody msgBody : message.getBodies()) {
            bodiesData.add(SearchServerMessageResultHelper.bodyToJson(msgBody));
        }
        data.put("bodies", bodiesData);

        if (message.ext().size() > 0 && null != message.ext()) {
            data.put("attributes", message.ext());
        }
        data.put("from", message.getFrom());
        data.put("to", message.getTo());
        data.put("isPeerRead", message.isPeerRead());
        data.put("hasDeliverAck", message.isDelivered());
        data.put("localTime", message.localTime());
        data.put("serverTime", message.getMsgTime());
        data.put("status", EnumTools.messageStatusToInt(message.status()));
        data.put("chatType", EnumTools.chatTypeToInt(message.getChatType()));
        data.put("direction", EnumTools.messageDirectToInt(message.direct()));
        data.put("convId", message.conversationId());
        data.put("msgId", message.getMsgId());
        data.put("isRead", message.isRead());
        data.put("isNeedReadReceipt", message.isNeedReadReceipt());
        data.put("groupReadReceiptCount", message.readReceiptCount());
        data.put("onlineState", message.isOnlineState());
        data.put("broadcast", message.isBroadcast());
        data.put("isContentReplaced", message.isContentReplaced());

        // 4.24.0
        data.put("webhookEnv", message.getWebhookEnv());

        data.put("isThread", message.isChatThreadMessage());

        // 4.22.0
        EMSenderInfo senderInfo = message.getSenderInfo();
        if (senderInfo != null) {
            Map<String, Object> senderInfoData = new HashMap<>();
            senderInfoData.put("userId", senderInfo.getUserId());
            senderInfoData.put("nickname", senderInfo.getNickname());
            senderInfoData.put("avatarUrl", senderInfo.getAvatar());
            senderInfoData.put("remark", senderInfo.getRemark());
            senderInfoData.put("groupNameCard", senderInfo.getNamecard());
            data.put("senderInfo", senderInfoData);
        }

        EMStreamChunk streamChunk = message.getStreamChunk();
        if (streamChunk != null) {
            Map<String, Object> streamChunkData = new HashMap<>();
            streamChunkData.put("status", streamStatusToInt(streamChunk.getStatus()));
            streamChunkData.put("errorCode", streamChunk.getErrorCode());
            streamChunkData.put("finishReason", streamChunk.getFinishReason());
            streamChunkData.put("text", streamChunk.getText() != null ? streamChunk.getText() : "");
            String customType = streamChunk.getCustomType();
            if (customType != null && !customType.isEmpty()) {
                streamChunkData.put("customType", customType);
            }
            data.put("streamChunk", streamChunkData);
        }

        return data;
    }

    private static int streamStatusToInt(EMMessage.EMStreamStatus status) {
        switch (status) {
            case START:
                return 0;
            case START_AND_COMPLETE:
                return 1;
            case PROGRESS:
                return 2;
            case COMPLETE:
                return 3;
            case ERROR:
                return 4;
            default:
                return 3;
        }
    }
}

class GroupReadReceiptHelper {
    static Map<String, Object> toJson(EMGroupReadReceipt receipt) {
        Map<String, Object> data = new HashMap<>();
        data.put("msgId", receipt.getMsgId());
        data.put("ack_id", receipt.getAckId());
        data.put("from", receipt.getFrom() == null ? null : GroupMemberInfoHelper.toJson(receipt.getFrom()));
        data.put("count", receipt.getCount());
        data.put("timestamp", receipt.getTimestamp());
        return data;
    }
}

class MessageReadReceiptHelper {
    static Map<String, Object> toJson(EMMessageReadReceipt receipt) {
        Map<String, Object> data = new HashMap<>();
        data.put("messageId", receipt.getMessageId());
        data.put("conversationId", receipt.getConversationId());
        data.put("isPeerReceipt", receipt.isPeerReceipt());
        data.put("readCount", receipt.getReadCount());
        return data;
    }
}


 class MessageBodyHelper {

     public static EMMessageBody fromJson(JSONObject bodyJson) throws JSONException {
         EMMessage.Type type = EnumTools.messageBodyTypeFromInt(bodyJson.getInt("type"));
         EMMessageBody ret = null;
         switch (type) {
             case TXT: {
                 ret = MessageBodyHelper.textBodyFromJson(bodyJson);
             }
             break;
             case IMAGE: {
                 ret = MessageBodyHelper.imageBodyFromJson(bodyJson);
             }
             break;
             case LOCATION: {
                 ret = MessageBodyHelper.localBodyFromJson(bodyJson);
             }
             break;
             case VIDEO: {
                 ret = MessageBodyHelper.videoBodyFromJson(bodyJson);
             }
             break;
             case VOICE: {
                 ret = MessageBodyHelper.voiceBodyFromJson(bodyJson);
             }
             break;
             case FILE: {
                 ret = MessageBodyHelper.fileBodyFromJson(bodyJson);
             }
             break;
             case CMD: {
                 ret = MessageBodyHelper.cmdBodyFromJson(bodyJson);
             }
             break;
             case CUSTOM: {
                 ret = MessageBodyHelper.customBodyFromJson(bodyJson);
             }
             break;
             case COMBINE: {
                 ret = MessageBodyHelper.combineBodyFromJson(bodyJson);
             }
         }
         return ret;
     }

    static Map<String, Object> getParentMap(EMMessageBody body){
        Map<String, Object> data = new HashMap<>();
        if (body.operatorId() != null && body.operatorId().length() > 0) {
            data.put("operatorId", body.operatorId());
        }
        if (body.operationTime() != 0) {
            data.put("operatorTime", body.operationTime());
        }

        if (body.operationCount() != 0) {
            data.put("operatorCount", body.operationCount());
        }
        return data;
    }

     public static EMTextMessageBody textBodyFromJson(JSONObject json) throws JSONException {
        String content = json.getString("content");
        List<String> list = new ArrayList<>();
        if (json.has("targetLanguages")) {
            JSONArray ja = json.getJSONArray("targetLanguages");
            for (int i = 0; i < ja.length(); i++) {
                list.add(ja.getString(i));
            }
        }
        EMTextMessageBody body = new EMTextMessageBody(content);
        body.setTargetLanguages(list);
        return body;
    }

    static Map<String, Object> textBodyToJson(EMTextMessageBody body) {
        Map<String, Object> data = getParentMap(body);
        data.put("content", body.getMessage());
        data.put("type", EnumTools.messageBodyTypeToInt(Type.TXT));
        if (body.getTargetLanguages() != null) {
            data.put("targetLanguages", body.getTargetLanguages());
        }
        if (body.getTranslations() != null) {
            HashMap<String, String> map = new HashMap<>();
            List<EMTextMessageBody.EMTranslationInfo> list = body.getTranslations();
            for (int i = 0; i < list.size(); ++i) {
                String key = list.get(i).languageCode;
                String value = list.get(i).translationText;
                map.put(key, value);
            }
            data.put("translations", map);
        }
        return data;
    }

    static EMLocationMessageBody localBodyFromJson(JSONObject json) throws JSONException {
        double latitude = json.getDouble("latitude");
        double longitude = json.getDouble("longitude");
        String address = null;
        String buildingName = null;
        if (json.has("address")){
            address = json.getString("address");
        }

        if (json.has("buildingName")){
            buildingName = json.getString("buildingName");
        }

        EMLocationMessageBody body = new EMLocationMessageBody(address, latitude, longitude, buildingName);

        return body;
    }

    static Map<String, Object> localBodyToJson(EMLocationMessageBody body) {
        Map<String, Object> data = getParentMap(body);
        data.put("latitude", body.getLatitude());
        data.put("longitude", body.getLongitude());
        data.put("buildingName", body.getBuildingName());
        data.put("address", body.getAddress());
        data.put("type", EnumTools.messageBodyTypeToInt(Type.LOCATION));
        return data;
    }

    static EMCmdMessageBody cmdBodyFromJson(JSONObject json) throws JSONException {
        String action = json.getString("action");
        boolean deliverOnlineOnly = json.getBoolean("deliverOnlineOnly");

        EMCmdMessageBody body = new EMCmdMessageBody(action);
        body.deliverOnlineOnly(deliverOnlineOnly);

        return body;
    }

    static Map<String, Object> cmdBodyToJson(EMCmdMessageBody body) {
        Map<String, Object> data = getParentMap(body);
        data.put("deliverOnlineOnly", body.isDeliverOnlineOnly());
        data.put("action", body.action());
        data.put("type", EnumTools.messageBodyTypeToInt(Type.CMD));
        return data;
    }

    static EMCustomMessageBody customBodyFromJson(JSONObject json) throws JSONException {
        String event = json.getString("event");
        EMCustomMessageBody body = new EMCustomMessageBody(event);

        if (json.has("params") && json.get("params") != JSONObject.NULL) {
        JSONObject jsonObject = json.getJSONObject("params");
        Map<String, String> params = new HashMap<>();
        Iterator iterator = jsonObject.keys();
        while (iterator.hasNext()) {
            String key = iterator.next().toString();
            params.put(key, jsonObject.getString(key));
        }
        body.setParams(params);
        }
        return body;
    }

    static Map<String, Object> customBodyToJson(EMCustomMessageBody body) {
        Map<String, Object> data = getParentMap(body);
        data.put("event", body.event());
        data.put("params", body.getParams());
        data.put("type", EnumTools.messageBodyTypeToInt(Type.CUSTOM));
        return data;
    }

    static EMFileMessageBody fileBodyFromJson(JSONObject json) throws JSONException {
        String localPath = json.getString("localPath");
        File file = new File(localPath);

        EMNormalFileMessageBody body = new EMNormalFileMessageBody(file);
        if (json.has("displayName")){
            body.setFileName(json.getString("displayName"));
        }
        if (json.has("remotePath")){
            body.setRemoteUrl(json.getString("remotePath"));
        }
        if (json.has("secret")){
            body.setSecret(json.getString("secret"));
        }
        body.setDownloadStatus(EnumTools.downloadStatusFromInt(json.getInt("fileStatus")));
        if (json.has("fileSize")){
            body.setFileLength(json.getInt("fileSize"));
        }

        return body;
    }

    static Map<String, Object> fileBodyToJson(EMNormalFileMessageBody body) {
        Map<String, Object> data = getParentMap(body);
        data.put("localPath", body.getLocalUrl());
        data.put("fileSize", body.getFileSize());
        data.put("displayName", body.getFileName());
        data.put("remotePath", body.getRemoteUrl());
        data.put("secret", body.getSecret());
        data.put("fileStatus", EnumTools.downloadStatusToInt(body.downloadStatus()));
        data.put("type", EnumTools.messageBodyTypeToInt(Type.FILE));
        return data;
    }

    static EMImageMessageBody imageBodyFromJson(JSONObject json) throws JSONException {
        String localPath = json.getString("localPath");
        File file = new File(localPath);

        EMImageMessageBody body = new EMImageMessageBody(file);
        if (json.has("displayName")){
            body.setFileName(json.getString("displayName"));
        }
        if (json.has("remotePath")){
            body.setRemoteUrl(json.getString("remotePath"));
        }
        if (json.has("secret")){
            body.setSecret(json.getString("secret"));
        }
        if (json.has("thumbnailLocalPath")) {
            body.setThumbnailLocalPath(json.getString("thumbnailLocalPath"));
        }
        if (json.has("thumbnailRemotePath")){
            body.setThumbnailUrl(json.getString("thumbnailRemotePath"));
        }
        if(json.has("thumbnailStatus")) {
            body.setThumbnailDownloadStatus(EnumTools.downloadStatusFromInt(json.getInt("thumbnailStatus")));
        }
        if (json.has("fileSize")){
            body.setFileLength(json.getInt("fileSize"));
        }
        if (json.has("width") && json.has("height")){
            int width = json.getInt("width");
            int height = json.getInt("height");
            //body.setThumbnailSize(width, height);
            body.setSize(width, height);
        }
        if (json.has("sendOriginalImage")){
            body.setSendOriginalImage(json.getBoolean("sendOriginalImage"));
        }
        if(json.has("isGif")) {
            body.setGif(json.getBoolean("isGif"));
        }

        if (json.has("fileStatus")){
            body.setDownloadStatus(EnumTools.downloadStatusFromInt(json.getInt("fileStatus")));
        }

        return body;
    }

    static Map<String, Object> imageBodyToJson(EMImageMessageBody body) {
        Map<String, Object> data = getParentMap(body);
        data.put("localPath", body.getLocalUrl());
        data.put("displayName", body.getFileName());
        data.put("remotePath", body.getRemoteUrl());
        data.put("secret", body.getSecret());
        data.put("fileStatus", EnumTools.downloadStatusToInt(body.downloadStatus()));
        data.put("thumbnailLocalPath", body.thumbnailLocalPath());
        data.put("thumbnailRemotePath", body.getThumbnailUrl());
        data.put("thumbnailStatus", EnumTools.downloadStatusToInt(body.thumbnailDownloadStatus()));
        data.put("height", body.getHeight());
        data.put("width", body.getWidth());
        // 4.22.0
        data.put("sendOriginalImage", body.isOriginalImage());
        data.put("bigImageLocalPath", body.getBigImageLocalUrl());
        data.put("bigImageRemotePath", body.getBigImageRemoteUrl());
        data.put("bigImageDownloadStatus", EnumTools.downloadStatusToInt(body.getBigImageDownloadStatus()));
        data.put("fileSize", body.getFileSize());
        data.put("type", EnumTools.messageBodyTypeToInt(Type.IMAGE));
        data.put("isGif", body.isGif());
        return data;
    }

    static EMVideoMessageBody videoBodyFromJson(JSONObject json) throws JSONException {
        String localPath = json.getString("localPath");
        int duration = json.getInt("duration");
        EMVideoMessageBody body = new EMVideoMessageBody(localPath, null, duration, 0);

        if (json.has("thumbnailRemotePath")){
            body.setThumbnailUrl(json.getString("thumbnailRemotePath"));
        }
        if (json.has("thumbnailLocalPath")) {
            body.setLocalThumb(json.getString("thumbnailLocalPath"));
        }
        if (json.has("thumbnailSecret")){
            body.setThumbnailSecret(json.getString("thumbnailSecret"));
        }
        if(json.has("thumbnailStatus")) {
            body.setThumbnailDownloadStatus(EnumTools.downloadStatusFromInt(json.getInt("thumbnailStatus")));
        }
        if (json.has("displayName")){
            body.setFileName(json.getString("displayName"));
        }
        if (json.has("remotePath")){
            body.setRemoteUrl(json.getString("remotePath"));
        }
        if (json.has("secret")){
            body.setSecret(json.getString("secret"));
        }
        if (json.has("fileSize")){
            body.setVideoFileLength(json.getInt("fileSize"));
        }

        if(json.has("fileStatus")){
            body.setDownloadStatus(EnumTools.downloadStatusFromInt(json.getInt("fileStatus")));
        }

        if (json.has("width") && json.has("height")){
            int width = json.getInt("width");
            int height = json.getInt("height");
            body.setThumbnailSize(width, height);
        }


        return body;
    }

    static Map<String, Object> videoBodyToJson(EMVideoMessageBody body) {
        Map<String, Object> data = getParentMap(body);
        data.put("localPath", body.getLocalUrl());
        data.put("thumbnailLocalPath", body.getLocalThumb());
        data.put("duration", body.getDuration());
        data.put("thumbnailRemotePath", body.getThumbnailUrl());
        data.put("thumbnailSecret", body.getThumbnailSecret());
        data.put("thumbnailStatus", EnumTools.downloadStatusToInt(body.thumbnailDownloadStatus()));
        data.put("displayName", body.getFileName());
        data.put("height", body.getThumbnailHeight());
        data.put("width", body.getThumbnailWidth());
        data.put("remotePath", body.getRemoteUrl());
        data.put("fileStatus", EnumTools.downloadStatusToInt(body.downloadStatus()));
        data.put("secret", body.getSecret());
        data.put("fileSize", body.getVideoFileLength());
        data.put("type", EnumTools.messageBodyTypeToInt(Type.VIDEO));

        return data;
    }

    static EMVoiceMessageBody voiceBodyFromJson(JSONObject json) throws JSONException {
        String localPath = json.getString("localPath");
        File file = new File(localPath);
        int duration = json.getInt("duration");
        EMVoiceMessageBody body = new EMVoiceMessageBody(file, duration);
        body.setDownloadStatus(EnumTools.downloadStatusFromInt(json.getInt("fileStatus")));
        if (json.has("displayName")){
            body.setFileName(json.getString("displayName"));
        }
        if (json.has("secret")){
            body.setSecret(json.getString("secret"));
        }
        if (json.has("remotePath")){
            body.setRemoteUrl(json.getString("remotePath"));
        }
        if (json.has("fileSize")){
            body.setFileLength(json.getLong("fileSize"));
        }

        return body;
    }

    static Map<String, Object> voiceBodyToJson(EMVoiceMessageBody body) {
        Map<String, Object> data = getParentMap(body);
        data.put("localPath", body.getLocalUrl());
        data.put("duration", body.getLength());
        data.put("displayName", body.getFileName());
        data.put("remotePath", body.getRemoteUrl());
        data.put("fileStatus", EnumTools.downloadStatusToInt(body.downloadStatus()));
        data.put("secret", body.getSecret());
        data.put("type", EnumTools.messageBodyTypeToInt(Type.VOICE));
        data.put("fileSize", body.getFileSize());
        // 4.22.0
        data.put("text", body.getText());
        return data;
    }

     static EMCombineMessageBody combineBodyFromJson(JSONObject json) throws JSONException {
         String title = json.optString("title");
         String summary = json.optString("summary");
         String compatibleText = json.optString("compatibleText");
         String localPath = json.optString("localPath");
         String remotePath = json.optString("remotePath");
         String secret = json.optString("secret");
         List<String> msgIds = new ArrayList<>();
         if (json.has("messageList")){
             JSONArray array = json.getJSONArray("messageList");
             for (int i = 0; i < array.length(); i++) {
                 msgIds.add(array.getString(i));
             }
         }

         EMCombineMessageBody ret = new EMCombineMessageBody();
         ret.setTitle(title);
         ret.setSummary(summary);
         ret.setCompatibleText(compatibleText);
         ret.setLocalUrl(localPath);
         ret.setRemoteUrl(remotePath);
         ret.setSecret(secret);
         ret.setMessageList(msgIds);
         ret.setDownloadStatus(EnumTools.downloadStatusFromInt(json.getInt("fileStatus")));

         return ret;
     }
    static Map<String, Object> combineBodyToJson(EMCombineMessageBody body) {
        Map<String, Object> data = getParentMap(body);
        if (body.getTitle() != null) {
            data.put("title", body.getTitle());
        }

        if (body.getSummary() != null) {
            data.put("summary", body.getSummary());
        }

        if (body.getCompatibleText() != null) {
            data.put("compatibleText", body.getCompatibleText());
        }

        if (body.getLocalUrl() != null) {
            data.put("localPath", body.getLocalUrl());
        }

        if (body.getRemoteUrl() != null) {
            data.put("remotePath", body.getRemoteUrl());
        }

        if (body.getSecret() != null) {
            data.put("secret", body.getSecret());
        }

        data.put("fileStatus", EnumTools.downloadStatusToInt(body.downloadStatus()));
        data.put("type", EnumTools.messageBodyTypeToInt(Type.COMBINE));

        return data;
    }
}

class ConversationHelper {

    static Map<String, Object> toJson(EMConversation conversation) {
        Map<String, Object> data = new HashMap<>();
        data.put("convId", conversation.conversationId());
        data.put("name", conversation.getConversationName());
        data.put("avatar", conversation.getConversationAvatar());
        data.put("type", EnumTools.conversationTypeToInt(conversation.getType()));
        data.put("isThread", conversation.isChatThread());
        data.put("isPinned", conversation.isPinned());
        data.put("pinnedTime", conversation.getPinnedTime());
        if(conversation.marks() != null) {
            JSONArray ja = new JSONArray();
            for (EMConversation.EMMarkType type: conversation.marks()) {
                ja.put(type.ordinal());
            }
            data.put("marks", ja);
        }
        try {
            data.put("ext", jsonStringToMap(conversation.getExtField()));
        } catch (JSONException e) {

        } finally {
            // Not returned here; always read the latest value from native on each access
//            data.put("unreadCount", conversation.getUnreadMsgCount());
//            data.put("latestMessage", EMMessageHelper.toJson(conversation.getLastMessage()));
//            data.put("lastReceivedMessage", EMMessageHelper.toJson(conversation.getLatestMessageFromOthers()));
            return data;
        }
    }

    private static Map<String, Object> jsonStringToMap(String content) throws JSONException {
        if (content == null)
            return null;
        content = content.trim();
        Map<String, Object> result = new HashMap<>();
        try {
            if (content.charAt(0) == '[') {
                JSONArray jsonArray = new JSONArray(content);
                for (int i = 0; i < jsonArray.length(); i++) {
                    Object value = jsonArray.get(i);
                    if (value instanceof JSONArray || value instanceof JSONObject) {
                        result.put(i + "", jsonStringToMap(value.toString().trim()));
                    } else {
                        result.put(i + "", jsonArray.getString(i));
                    }
                }
            } else if (content.charAt(0) == '{') {
                JSONObject jsonObject = new JSONObject(content);
                Iterator<String> iterator = jsonObject.keys();
                while (iterator.hasNext()) {
                    String key = iterator.next();
                    Object value = jsonObject.get(key);
                    if (value instanceof JSONArray || value instanceof JSONObject) {
                        result.put(key, jsonStringToMap(value.toString().trim()));
                    } else {
                        result.put(key, value.toString().trim());
                    }
                }
            } else {
                throw new JSONException("");
            }
        } catch (JSONException e) {
            throw new JSONException("");
        }
        return result;
    }
}

class DeviceInfoHelper {

    static Map<String, Object> toJson(EMDeviceInfo device) {
        Map<String, Object> data = new HashMap<>();
        data.put("resource", device.getResource());
        data.put("deviceUUID", device.getDeviceUUID());
        data.put("deviceName", device.getDeviceName());

        return data;
    }
}

class CursorResultHelper {

    static Map<String, Object> toJson(EMCursorResult result) {
        Map<String, Object> data = new HashMap<>();
        data.put("cursor", result.getCursor());
        List<Object> jsonList = new ArrayList<>();
        if (result.getData() != null){
            List list = (List) result.getData();
            for (Object obj : list) {
                if (obj instanceof EMMessage) {
                    jsonList.add(MessageHelper.toJson((EMMessage) obj));
                }

                if (obj instanceof EMGroup) {
                    jsonList.add(GroupHelper.toJson((EMGroup) obj));
                }

                if (obj instanceof EMChatRoom) {
                    jsonList.add(ChatRoomHelper.toJson((EMChatRoom) obj));
                }

                if (obj instanceof EMGroupReadReceipt) {
                    jsonList.add(GroupReadReceiptHelper.toJson((EMGroupReadReceipt) obj));
                }

                if (obj instanceof String) {
                    jsonList.add(obj);
                }

                if (obj instanceof EMGroupInfo) {
                    jsonList.add(GroupInfoHelper.toJson((EMGroupInfo) obj));
                }

                if (obj instanceof EMMessageReaction) {
                    jsonList.add(MessageReactionHelper.toJson((EMMessageReaction) obj));
                }

                // 5.3.0
                if (obj instanceof EMMessageReactionDetailV2) {
                    jsonList.add(MessageReactionDetailV2Helper.toJson((EMMessageReactionDetailV2) obj));
                }

                if (obj instanceof EMChatThread) {
                    jsonList.add(ChatThreadHelper.toJson((EMChatThread) obj));
                }

                if (obj instanceof EMConversation) {
                    jsonList.add(ConversationHelper.toJson((EMConversation) obj));
                }

                if (obj instanceof EMContact) {
                    jsonList.add(ContactHelper.toJson((EMContact) obj));
                }

                if (obj instanceof EMGroupMemberInfo) {
                    jsonList.add(GroupMemberInfoHelper.toJson((EMGroupMemberInfo) obj));
                }
            }
        }
        data.put("list", jsonList);

        return data;
    }
}

class PageResultHelper {

    static Map<String, Object> toJson(EMPageResult result) {
        Map<String, Object> data = new HashMap<>();
        data.put("count", result.getPageCount());
        List<Map> jsonList = new ArrayList<>();
        if (result.getData() != null){
            List list = (List) result.getData();
            for (Object obj : list) {
                if (obj instanceof EMMessage) {
                    jsonList.add(MessageHelper.toJson((EMMessage) obj));
                }

                if (obj instanceof EMGroup) {
                    jsonList.add(GroupHelper.toJson((EMGroup) obj));
                }

                if (obj instanceof EMChatRoom) {
                    jsonList.add(ChatRoomHelper.toJson((EMChatRoom) obj));
                }

                // 4.24.0
                if (obj instanceof EMSearchServerMessageResult) {
                    jsonList.add(SearchServerMessageResultHelper.toJson((EMSearchServerMessageResult) obj));
                }
            }
        }
        data.put("list", jsonList);
        return data;
    }
}

// 4.24.0
class SearchServerMessageResultHelper {

    static Map<String, Object> toJson(EMSearchServerMessageResult result) {
        Map<String, Object> data = new HashMap<>();
        data.put("msgId", result.getMessageId());
        EMMessageBody body = result.getBody();
        if (body != null) {
            Map<String, Object> bodyData = bodyToJson(body);
            if (bodyData != null) {
                data.put("body", bodyData);
            }
        }
        if (result.getExt() != null) {
            data.put("attributes", result.getExt());
        }
        data.put("from", result.getFrom());
        data.put("to", result.getTo());
        data.put("convId", result.getConversationId());
        data.put("chatType", EnumTools.chatTypeToInt(result.getChatType()));
        data.put("timestamp", result.getTimestamp());
        if (result.getHighlightTexts() != null) {
            data.put("highlightTexts", result.getHighlightTexts());
        }
        return data;
    }

    static Map<String, Object> bodyToJson(EMMessageBody body) {
        if (body instanceof EMTextMessageBody) {
            return MessageBodyHelper.textBodyToJson((EMTextMessageBody) body);
        }
        if (body instanceof EMImageMessageBody) {
            return MessageBodyHelper.imageBodyToJson((EMImageMessageBody) body);
        }
        if (body instanceof EMLocationMessageBody) {
            return MessageBodyHelper.localBodyToJson((EMLocationMessageBody) body);
        }
        if (body instanceof EMVideoMessageBody) {
            return MessageBodyHelper.videoBodyToJson((EMVideoMessageBody) body);
        }
        if (body instanceof EMVoiceMessageBody) {
            return MessageBodyHelper.voiceBodyToJson((EMVoiceMessageBody) body);
        }
        if (body instanceof EMNormalFileMessageBody) {
            return MessageBodyHelper.fileBodyToJson((EMNormalFileMessageBody) body);
        }
        if (body instanceof EMCmdMessageBody) {
            return MessageBodyHelper.cmdBodyToJson((EMCmdMessageBody) body);
        }
        if (body instanceof EMCustomMessageBody) {
            return MessageBodyHelper.customBodyToJson((EMCustomMessageBody) body);
        }
        if (body instanceof EMCombineMessageBody) {
            return MessageBodyHelper.combineBodyToJson((EMCombineMessageBody) body);
        }
        return null;
    }
}

class ErrorHelper {
    static Map<String, Object> toJson(int errorCode, String desc) {
        Map<String, Object> data = new HashMap<>();
        data.put("code", errorCode);
        data.put("description", desc);
        return data;
    }
}

class PushConfigsHelper {
    static Map<String, Object> toJson(EMPushConfigs pushConfigs) {
        Map<String, Object> data = new HashMap<>();
        data.put("pushStyle", pushConfigs.getDisplayStyle() != EMPushManager.DisplayStyle.SimpleBanner);
        data.put("displayName", pushConfigs.getDisplayNickname());
        return data;
    }
}

class HyphenateExceptionHelper {
    static Map<String, Object> toJson(HyphenateException e) {
        Map<String, Object> data = new HashMap<>();
        data.put("code", e.getErrorCode());
        data.put("description", e.getDescription());
        return data;
    }
}

class UserInfoHelper {
    static EMUserInfo fromJson(JSONObject obj) throws JSONException {
        EMUserInfo userInfo = new EMUserInfo();
        if (obj.has("nickName")){
            userInfo.setNickname(obj.getString("nickName"));
        }
        if (obj.has("avatarUrl")){
            userInfo.setAvatarUrl(obj.optString("avatarUrl"));
        }
        if (obj.has("mail")){
            userInfo.setEmail(obj.optString("mail"));
        }
        if (obj.has("phone")){
            userInfo.setPhoneNumber(obj.optString("phone"));
        }
        if (obj.has("gender")){
            userInfo.setGender(obj.getInt("gender"));
        }
        if (obj.has("sign")){
            userInfo.setSignature(obj.optString("sign"));
        }
        if (obj.has("birth")){
            userInfo.setBirth(obj.getString("birth"));
        }
        if (obj.has("ext")){
            userInfo.setExt(obj.getString("ext"));
        }

        return userInfo;
    }

    static Map<String, Object> toJson(EMUserInfo userInfo) {
        Map<String, Object> data = new HashMap<>();
        data.put("userId", userInfo.getUserId());
        data.put("nickName", userInfo.getNickname());
        data.put("avatarUrl", userInfo.getAvatarUrl());
        data.put("mail", userInfo.getEmail());
        data.put("phone", userInfo.getPhoneNumber());
        data.put("gender", userInfo.getGender());
        data.put("sign", userInfo.getSignature());
        data.put("birth", userInfo.getBirth());
        data.put("ext", userInfo.getExt());

        return data;
    }
}

class PresenceHelper {

    static Map<String, Object> toJson(EMPresence presence) {
        Map<String, Object> data = new HashMap<>();
        data.put("publisher", presence.getPublisher());
        data.put("statusDescription", presence.getExt());
        data.put("lastTime", presence.getLatestTime());
        data.put("expiryTime", presence.getExpiryTime());
        Map<String, Integer> statusList = new HashMap<String, Integer>(presence.getStatusList());
        data.put("statusDetails", statusList);
        return data;
    }

}

class LanguageHelper {
    static Map<String, Object> toJson(EMLanguage language) {
        Map<String, Object> data = new HashMap<>();
        data.put("code", language.LanguageCode);
        data.put("name", language.LanguageName);
        data.put("nativeName", language.LanguageLocalName);
        return data;
    }
}

class MessageReactionHelper {
    static Map<String, Object> toJson(EMMessageReaction reaction) {
        Map<String, Object> data = new HashMap<>();
        data.put("reaction", reaction.getReaction());
        data.put("count", reaction.getUserCount());
        data.put("isAddedBySelf", reaction.isAddedBySelf());
        data.put("userList", reaction.getUserList());
        return data;
    }
}

class MessageReactionChangeHelper {
    static Map<String, Object> toJson(EMMessageReactionChange change) {
        Map<String, Object> data = new HashMap<>();
        data.put("convId", change.getConversionID());
        data.put("msgId", change.getMessageId());
        ArrayList<Map<String, Object>> reactions = new ArrayList<>();
        for (int i = 0; i < change.getMessageReactionList().size(); i++) {
            reactions.add(MessageReactionHelper.toJson(change.getMessageReactionList().get(i)));
        }
        data.put("reactions", reactions);

        ArrayList<Map<String, Object>> operations = new ArrayList<>();
        for (int i = 0; i < change.getOperations().size(); i++) {
            operations.add(MessageReactionOperationHelper.toJson(change.getOperations().get(i)));
        }
        data.put("operations", operations);

        return data;
    }
}

class MessageReactionOperationHelper {
    static Map<String, Object> toJson(EMMessageReactionOperation operation) {
        Map<String, Object> data = new HashMap<>();
        data.put("userId", operation.getUserId());
        data.put("reaction", operation.getReaction());
        data.put("operate", EnumTools.reactionOperationToInt(operation.getOperation()));
        return data;
    }
}

// 5.3.0
class MessageReactionDetailV2Helper {
    static Map<String, Object> toJson(EMMessageReactionDetailV2 detail) {
        Map<String, Object> data = new HashMap<>();
        data.put("messageId", detail.getMessageId());
        data.put("userId", detail.getUserId());
        data.put("reaction", detail.getReaction());
        data.put("score", detail.getScore());
        data.put("ext", detail.getExt());
        data.put("createdAt", detail.getCreatedAt());
        data.put("updatedAt", detail.getUpdatedAt());
        return data;
    }
}

class MessageReactionV2Helper {
    static Map<String, Object> toJson(EMMessageReactionV2 reaction) {
        Map<String, Object> data = new HashMap<>();
        data.put("reaction", reaction.getReaction());
        data.put("count", reaction.getCount());
        data.put("scoreSum", reaction.getScoreSum());
        data.put("firstReactionAt", reaction.getFirstReactionAt());
        data.put("lastReactionAt", reaction.getLastReactionAt());
        data.put("latestUsers", reaction.getLatestUsers());
        return data;
    }
}

class MessageReactionSummaryV2Helper {
    static Map<String, Object> toJson(EMMessageReactionSummaryV2 summary) {
        Map<String, Object> data = new HashMap<>();
        data.put("messageId", summary.getMessageId());
        ArrayList<Map<String, Object>> reactions = new ArrayList<>();
        if (summary.getReactions() != null) {
            for (EMMessageReactionV2 reaction : summary.getReactions()) {
                if (reaction != null) {
                    reactions.add(MessageReactionV2Helper.toJson(reaction));
                }
            }
        }
        data.put("reactions", reactions);
        return data;
    }
}

class MessageReactionOperationV2Helper {
    static Map<String, Object> toJson(EMMessageReactionOperationV2 operation) {
        Map<String, Object> data = new HashMap<>();
        data.put("operation", operation.getOperation().ordinal());
        data.put("detail", MessageReactionDetailV2Helper.toJson(operation.getDetail()));
        return data;
    }
}

class MessageReactionChangeV2Helper {
    static Map<String, Object> toJson(EMMessageReactionChangeV2 change) {
        Map<String, Object> data = new HashMap<>();
        data.put("messageId", change.getMessageId());
        data.put("conversationType", change.getConversationType().ordinal());
        data.put("conversationId", change.getConversationId());
        data.put("summary", MessageReactionSummaryV2Helper.toJson(change.getSummary()));
        data.put("ownReactions", change.getOwnReactions());
        data.put("changedReactions", change.getChangedReactions());
        List<EMMessageReactionOperationV2> operations = change.getOperations();
        if (operations == null) {
            data.put("operations", null);
        } else {
            ArrayList<Map<String, Object>> list = new ArrayList<>();
            for (EMMessageReactionOperationV2 operation : operations) {
                if (operation != null) {
                    list.add(MessageReactionOperationV2Helper.toJson(operation));
                }
            }
            data.put("operations", list);
        }
        return data;
    }
}

class FetchReactionResultV2Helper {
    static Map<String, Object> toJson(EMFetchReactionResultV2 result) {
        Map<String, Object> data = new HashMap<>();
        data.put("summary", result.getSummary() == null ? null
                : MessageReactionSummaryV2Helper.toJson(result.getSummary()));
        data.put("ownReactions", result.getOwnReactions());
        data.put("errorCode", result.getErrorCode());
        data.put("errorDescription", result.getErrorDescription());
        return data;
    }
}

class FetchReactionLatestUsersResultV2Helper {
    static Map<String, Object> toJson(EMFetchReactionLatestUsersResultV2 result) {
        Map<String, Object> data = new HashMap<>();
        data.put("latestUsers", result.getLatestUsers());
        data.put("errorCode", result.getErrorCode());
        data.put("errorDescription", result.getErrorDescription());
        return data;
    }
}

class ChatThreadHelper {
    static Map<String, Object> toJson(EMChatThread thread) {
        Map<String, Object> data = new HashMap<>();
        data.put("threadId", thread.getChatThreadId());
        if (thread.getChatThreadName() != null) {
            data.put("threadName", thread.getChatThreadName());
        }
        data.put("owner", thread.getOwner());
        data.put("msgId", thread.getMessageId());
        data.put("parentId", thread.getParentId());
        data.put("memberCount", thread.getMemberCount());
        data.put("messageCount", thread.getMessageCount());
        data.put("createAt", thread.getCreateAt());
        if (thread.getLastMessage() != null && thread.getLastMessage().getMsgId().length() > 0) {
            data.put("lastMessage", MessageHelper.toJson(thread.getLastMessage()));
        }
        return data;
    }
}

class ChatThreadEventHelper {
    static Map<String, Object> toJson(EMChatThreadEvent event) {
        Map<String, Object> data = new HashMap<>();
        data.put("type", EnumTools.threadOperationToInt(event.getType()));
        data.put("from", event.getFrom());
        if (event.getChatThread() != null) {
            data.put("thread", ChatThreadHelper.toJson(event.getChatThread()));
        }
        return data;
    }
}


class SilentModeParamHelper {
    static EMSilentModeParam fromJson(JSONObject obj) throws JSONException {
        EMSilentModeParam.EMSilentModeParamType type = EnumTools.silentModeParamTypeFromInt(obj.getInt("paramType"));
        EMSilentModeParam param = new EMSilentModeParam(type);
        if (obj.has("startTime") && obj.has("endTime")) {
            EMSilentModeTime startTime = SilentModeTimeHelper.fromJson(obj.getJSONObject("startTime"));
            EMSilentModeTime endTime = SilentModeTimeHelper.fromJson(obj.getJSONObject("endTime"));
            param.setSilentModeInterval(startTime, endTime);
        }

        if (obj.has("remindType")) {
            param.setRemindType(EnumTools.remindTypeFromInt(obj.getInt("remindType")));
        }

        if (obj.has("duration")) {
            int duration = obj.getInt("duration");
            param.setSilentModeDuration(duration);
        }
        return param;
    }
}

class SilentModeTimeHelper {
    static EMSilentModeTime fromJson(JSONObject obj) throws JSONException {
        int hour = obj.getInt("hour");
        int minute = obj.getInt("minute");
        EMSilentModeTime modeTime = new EMSilentModeTime(hour, minute);
        return modeTime;
    }

    static Map<String, Object> toJson(EMSilentModeTime modeTime) {
        Map<String, Object> data = new HashMap<>();
        data.put("hour", modeTime.getHour());
        data.put("minute", modeTime.getMinute());
        return data;
    }
}

class SilentModeResultHelper {
    static Map<String, Object> toJson(EMSilentModeResult modeResult) {
        Map<String, Object> data = new HashMap<>();
        data.put("expireTs", modeResult.getExpireTimestamp());
        if (modeResult.getConversationId() != null) {
            data.put("convId", modeResult.getConversationId());
        }
        if (modeResult.getConversationType() != null) {
            data.put("conversationType", EnumTools.conversationTypeToInt(modeResult.getConversationType()));
        }
        if (modeResult.getSilentModeStartTime() != null) {
            data.put("startTime", SilentModeTimeHelper.toJson(modeResult.getSilentModeStartTime()));
        }
        if (modeResult.getSilentModeEndTime() != null) {
            data.put("endTime", SilentModeTimeHelper.toJson(modeResult.getSilentModeEndTime()));
        }if (modeResult.getRemindType() != null) {
            data.put("remindType", EnumTools.remindTypeToInt(modeResult.getRemindType()));
        }

        return data;
    }
}

class FetchHistoryOptionsHelper {
    static EMFetchMessageOption fromJson(JSONObject json) throws JSONException {
        EMFetchMessageOption options = new EMFetchMessageOption();
        EMConversation.EMSearchDirection direction = EnumTools.searchDirectionFromInt(json.optInt("direction"));
        options.setDirection(direction);
        options.setIsSave(json.getBoolean("needSave"));
        options.setStartTime(json.getLong("startTs"));
        options.setEndTime(json.getLong("endTs"));
        // 5.0.0: the single sender key "from" was dropped from FetchMessageOptions
        // in Dart, and the native setFrom is deprecated in favor of setFromIds.
        if(json.has("senders")) {
            List<String> list = new ArrayList<>();
            JSONArray array = json.getJSONArray("senders");
            for (int i = 0; i < array.length(); i++) {
                String sender = array.getString(i);
                list.add(sender);
            }
            if (list.size() > 0) {
                options.setFromIds(list);
            }
        }
        if (json.has("msgTypes")){
            List<EMMessage.Type> list = new ArrayList<>();
            JSONArray array = json.getJSONArray("msgTypes");
            for (int i = 0; i < array.length(); i++) {
                Type type = EnumTools.messageBodyTypeFromInt(array.getInt(i));
                list.add(type);
            }
            if (list.size() > 0) {
                options.setMsgTypes(list);
            }
        }

        return options;
    }
}

// 450
class MessagePinInfoHelper {
    static Map<String, Object> toJson(EMMessagePinInfo info) {
        Map<String, Object> data = new HashMap<>();
        data.put("pinTime", info.pinTime());
        data.put("operatorId", info.operatorId());
        return data;
    }
}

class ConversationFilterHelper {
    static EMConversationFilter fromJson(JSONObject json) throws JSONException {
        EMConversation.EMMarkType markType = EMConversation.EMMarkType.values()[json.getInt("mark")];
        int pageSize = json.getInt("pageSize");
        EMConversationFilter filter = new EMConversationFilter(markType, pageSize);
        return filter;
    }

    static String cursor(JSONObject json) throws JSONException {
        if(json.has("cursor")){
            return  json.getString("cursor");
        }else {
            return null;
        }
    }

    static Boolean pinned(JSONObject json) throws JSONException {
        if(json.has("pinned")) {
            return json.getBoolean("pinned");
        }
        else {
            return false;
        }
    }

    static Boolean hasMark(JSONObject json) throws JSONException {
        return json.has("mark");
    }

    static int pageSize(JSONObject json) throws  JSONException {
        if(json.has("pageSize")) {
            return json.getInt("pageSize");
        }else {
            return 0;
        }
    }
}

 class RecallMessageInfoHelper {
    static Map<String, Object> toJson(EMRecallMessageInfo info) {
        Map<String, Object> data = new HashMap<>();
        data.put("recallMsgId", info.getRecallMessageId());
        data.put("recallBy", info.getRecallBy());
        if(info.getExt() != null) {
            data.put("ext", info.getExt());
        }
        if(info.getRecallMessage() != null) {
            data.put("msg", MessageHelper.toJson(info.getRecallMessage()));
        }

        // 4.10
        if(info.getConversationId() != null) {
            data.put("convId", info.getConversationId());
        }
        return data;
    }
 }
