package com.easemob.im_flutter_sdk;

import java.util.ArrayList;

import java.util.Map;
import java.util.HashMap;
import java.util.List;


import androidx.annotation.NonNull;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;

import android.content.Context;

import com.hyphenate.EMConnectionListener;
import com.hyphenate.EMError;
import com.hyphenate.EMMultiDeviceListener;
import com.hyphenate.chat.EMClient;
import com.hyphenate.chat.EMConnectionState;
import com.hyphenate.chat.EMConversation;
import com.hyphenate.chat.EMLoginExtensionInfo;
import com.hyphenate.chat.EMOptions;
import com.hyphenate.chat.EMRTCTokenInfo;
import com.hyphenate.chat.EMDeviceInfo;
import com.hyphenate.exceptions.HyphenateException;
import com.hyphenate.util.DeviceUuidFactory;


import org.json.JSONException;
import org.json.JSONArray;
import org.json.JSONObject;


public class ClientWrapper extends Wrapper implements MethodCallHandler {

    private ChatManagerWrapper chatManagerWrapper;
    private GroupManagerWrapper groupManagerWrapper;
    private ChatRoomManagerWrapper chatRoomManagerWrapper;
    private PushManagerWrapper pushManagerWrapper;
    private PresenceManagerWrapper presenceManagerWrapper;
    private ChatThreadManagerWrapper chatThreadManagerWrapper;
    private ContactManagerWrapper contactManagerWrapper;
    private UserInfoManagerWrapper userInfoManagerWrapper;
    private ConversationWrapper conversationWrapper;
    private MessageWrapper messageWrapper;
    public ProgressManager progressManager;
    private EMMultiDeviceListener multiDeviceListener;
    private EMConnectionListener connectionListener;

    private EMOptions options;

    ClientWrapper(FlutterPlugin.FlutterPluginBinding flutterPluginBinding, String channelName) {
        super(flutterPluginBinding, channelName);
    }

    public void sendDataToFlutter(final Map data) {
        if (data == null) {
            return;
        }
        post(()-> channel.invokeMethod(MethodKey.onSendDataToFlutter, data));
    }

    @Override
    public void onMethodCall(MethodCall call, @NonNull Result result) {

        JSONObject param = (JSONObject)call.arguments;
        try {
            if (MethodKey.init.equals(call.method)) {
                init(param, call.method, result);
            }
            else if (MethodKey.login.equals(call.method))
            {
                login(param, call.method, result);
            }
            else if (MethodKey.logout.equals(call.method))
            {
                logout(param, call.method, result);
            }
            else if (MethodKey.changeAppKey.equals(call.method))
            {
                changeAppKey(param, call.method, result);
            }
            else if (MethodKey.compressLogs.equals(call.method))
            {
                compressLogs(param, call.method, result);
            }
            else if (MethodKey.getLoggedInDevicesFromServer.equals(call.method))
            {
                getLoggedInDevicesFromServer(param, call.method, result);
            }
            else if (MethodKey.kickDevice.equals(call.method))
            {
                kickDevice(param, call.method, result);
            }
            else if (MethodKey.kickAllDevices.equals(call.method))
            {
                kickAllDevices(param, call.method, result);
            }
            else if (MethodKey.getCurrentUser.equals(call.method))
            {
                getCurrentUser(param, call.method, result);
            }
            else if (MethodKey.getToken.equals(call.method))
            {
                getToken(param, call.method, result);
            }
            else if (MethodKey.getCurrentDeviceId.equals(call.method))
            {
                getCurrentDeviceId(param, call.method, result);
            }
            else if (MethodKey.isConnected.equals(call.method)) {
                isConnected(param, call.method, result);
            }
            // 5.2.0
            else if (MethodKey.getConnectionState.equals(call.method)) {
                getConnectionState(param, call.method, result);
            }
            else if (MethodKey.fetchRTCTokenInfo.equals(call.method)) {
                fetchRTCTokenInfo(param, call.method, result);
            }
            else if (MethodKey.fetchUsersByRtcUids.equals(call.method)) {
                fetchUsersByRtcUids(param, call.method, result);
            }
            else if (MethodKey.renewToken.equals(call.method)){
                renewToken(param, call.method, result);
            } else if (MethodKey.startCallback.equals(call.method)) {
                startCallback(param, call.method, result);
            }
            // 481
            else if (MethodKey.updateUsingHttpsOnlySetting.equals(call.method)) {
                updateUsingHttpsOnlySetting(param, call.method, result);
            }
            else if (MethodKey.updateLoginExtensionInfo.equals(call.method)) {
                updateLoginExtensionInfo(param, call.method, result);
            }
            else if (MethodKey.updateDeleteMessagesWhenLeaveGroupSetting.equals(call.method)) {
                updateDeleteMessagesWhenLeaveGroupSetting(param, call.method, result);
            }
            else if (MethodKey.updateDeleteMessageWhenLeaveRoomSetting.equals(call.method)) {
                updateDeleteMessageWhenLeaveRoomSetting(param, call.method, result);
            }
            else if (MethodKey.updateRoomOwnerCanLeaveSetting.equals(call.method)) {
                updateRoomOwnerCanLeaveSetting(param, call.method, result);
            }
            else if (MethodKey.updateAutoAcceptGroupInvitationSetting.equals(call.method)) {
                updateAutoAcceptGroupInvitationSetting(param, call.method, result);
            }
            else if (MethodKey.acceptInvitationAlways.equals(call.method)) {
                acceptInvitationAlways(param, call.method, result);
            }
            else if (MethodKey.updateAutoDownloadAttachmentThumbnailSetting.equals(call.method)) {
                updateAutoDownloadAttachmentThumbnailSetting(param, call.method, result);
            }
            else if (MethodKey.updateDeliveryAckSetting.equals(call.method)) {
                updateDeliveryAckSetting(param, call.method, result);
            }
            else if (MethodKey.updateSortMessageByServerTimeSetting.equals(call.method)) {
                updateSortMessageByServerTimeSetting(param, call.method, result);
            }
            else if (MethodKey.updateMessagesReceiveCallbackIncludeSendSetting.equals(call.method)) {
                updateMessagesReceiveCallbackIncludeSendSetting(param, call.method, result);
            }
            else if (MethodKey.updateRegradeMessagesSetting.equals(call.method)) {
                updateRegradeMessagesSetting(param, call.method, result);
            }
            else if (MethodKey.changeAppId.equals(call.method)) {
                changeAppId(param, call.method, result);
            }
            else  {
                super.onMethodCall(call, result);
            }

        }catch (JSONException e) {
            onInvalidParam(result, call.method, e);
        }
    }


    private void login(JSONObject param, String channelName, Result result) throws JSONException {
        String username = param.getString("userId");
        String token = param.getString("token");
        EMWrapperCallBack callBack = new EMWrapperCallBack(result, channelName, null) {
            @Override
            public void onSuccess() {
                post(() -> {
                    object = EMClient.getInstance().getCurrentUser();
                    super.onSuccess();
                });
            }
        };

        EMClient.getInstance().loginWithToken(username, token, callBack);
    }


    private void logout(JSONObject param, String channelName, Result result) throws JSONException {
        boolean unbindToken = param.getBoolean("unbindToken");
        EMClient.getInstance().logout(unbindToken, new EMWrapperCallBack(result, channelName, null){
            @Override
            public void onSuccess() {
                ListenerHandle.getInstance().clearHandle();
                object = true;
                super.onSuccess();
            }
        });
    }

    private void changeAppKey(JSONObject param, String channelName, Result result) throws JSONException{
        String appKey = param.getString("appKey");
        asyncRunnable(()-> {
            try {
                EMClient.getInstance().changeAppkey(appKey);
                onSuccess(result, channelName, true);
            } catch (HyphenateException e) {
                onError(result, e);
            }
        });
    }

    private void getCurrentUser(JSONObject param, String channelName, Result result) throws JSONException {
        asyncRunnable(()-> onSuccess(result, channelName, EMClient.getInstance().getCurrentUser()));
    }

    private void getToken(JSONObject param, String channelName, Result result) throws JSONException
    {
        asyncRunnable(()-> onSuccess(result, channelName, EMClient.getInstance().getAccessToken()));
    }

    private void getCurrentDeviceId(JSONObject param, String channelName, Result result) throws JSONException {
        asyncRunnable(()->{
            // Build the Map manually to work around EMDeviceInfo read-only property issues
            Map<String, Object> deviceInfo = new HashMap<>();
            deviceInfo.put("deviceName", "");
            deviceInfo.put("resource", "");

            Context context = EMClient.getInstance().getContext();

            String deviceUuid = "";
            if (context != null) {
                try {
                    DeviceUuidFactory factory = new DeviceUuidFactory(context);
                    deviceUuid = factory.getDeviceUuid().toString();
                } catch (Exception e) {
                    // Use an empty string when the fetch fails
                }
            }

            deviceInfo.put("deviceUUID", deviceUuid);

            onSuccess(result, channelName, deviceInfo);
        });
    }

    private void isConnected(JSONObject param, String channelName, Result result) throws JSONException{
        asyncRunnable(()-> onSuccess(result, channelName, EMClient.getInstance().isConnected()));
    }

    // 5.2.0
    private void getConnectionState(JSONObject param, String channelName, Result result) throws JSONException{
        asyncRunnable(()-> onSuccess(result, channelName, connectionStateToInt(EMClient.getInstance().getConnectionState())));
    }
    private void fetchRTCTokenInfo(JSONObject param, String channelName, Result result) throws JSONException{
        String channel = null;
        if (param.has("channelName") && !param.isNull("channelName")) {
            channel = param.getString("channelName");
        }
        String finalChannel = channel;
        asyncRunnable(()-> EMClient.getInstance().asyncGetRTCTokenInfoWithChannelName(finalChannel,
                new EMValueWrapperCallBack<EMRTCTokenInfo>(result, channelName) {
                    @Override
                    public void onSuccess(EMRTCTokenInfo info) {
                        Map<String, Object> data = new HashMap<>();
                        data.put("rtcToken", info.getRtcToken());
                        data.put("expireTimeStamp", info.getExpireTimeStamp());
                        data.put("uid", info.getUid());
                        updateObject(data);
                    }
                }));
    }

    private void fetchUsersByRtcUids(JSONObject param, String channelName, Result result) throws JSONException{
        JSONArray idsArray = param.getJSONArray("rtcUids");
        List<Integer> ids = new ArrayList<>();
        for (int i = 0; i < idsArray.length(); i++) {
            ids.add(idsArray.getInt(i));
        }
        asyncRunnable(()-> EMClient.getInstance().asyncGetUserIdsWithRTCUids(ids,
                new EMValueWrapperCallBack<Map<Integer, String>>(result, channelName) {
                    @Override
                    public void onSuccess(Map<Integer, String> users) {
                        Map<String, String> data = new HashMap<>();
                        for (Map.Entry<Integer, String> entry : users.entrySet()) {
                            data.put(String.valueOf(entry.getKey()), entry.getValue());
                        }
                        updateObject(data);
                    }
                }));
    }


    // 5.2.0: the channel values (connected=0, disconnected=1, connecting=2) are ordered
    // differently from the native EMConnectionState ordinals, so map them explicitly.
    private static int connectionStateToInt(EMConnectionState state) {
        switch (state) {
            case CONNECTED:
                return 0;
            case CONNECTING:
                return 2;
            case DISCONNECTED:
            default:
                return 1;
        }
    }

    private void compressLogs(JSONObject param, String channelName, Result result) throws JSONException {
        asyncRunnable(()->{
            try {
                String path = EMClient.getInstance().compressLogs();
                onSuccess(result, channelName, path);
            } catch (HyphenateException e) {
                onError(result, e);
            }
        });
    }

    private void kickDevice(JSONObject param, String channelName, Result result) throws JSONException {

        String username = param.getString("userId");
        String token = param.getString("token");
        String resource = param.getString("resource");
        asyncRunnable(()->{
            try {
                EMClient.getInstance().kickDeviceWithToken(username, token, resource);
                onSuccess(result, channelName, true);
            } catch (HyphenateException e) {
                onError(result, e);
            }
        });
    }

    private void kickAllDevices(JSONObject param, String channelName, Result result) throws JSONException {
        String username = param.getString("userId");
        String token = param.getString("token");
        asyncRunnable(()->{
            try {
                EMClient.getInstance().kickAllDevicesWithToken(username, token);
                onSuccess(result, channelName, true);
            } catch (HyphenateException e) {
                onError(result, e);
            }
        });
    }

    private void init(JSONObject param, String channelName, Result result) throws JSONException {
        if (options != null) {
            onSuccess(result, channelName, null);
            return;
        }
        options = OptionsHelper.fromJson(param, this.context);
        EMClient.getInstance().init(this.context, options);
        EMClient.getInstance().setDebugMode(param.getBoolean("debugModel"));

        bindingManagers();
        registerEaseListener();

        onSuccess(result, channelName, null);

    }

    private void renewToken(JSONObject param, String channelName, Result result) throws JSONException {
        String token = param.getString("token");
        EMClient.getInstance().renewToken(token, new EMWrapperCallBack(result, channelName,null));
    }

    private void getLoggedInDevicesFromServer(JSONObject param, String channelName, Result result) throws JSONException {
        String username = param.getString("userId");
        String token = param.getString("token");
        EMClient.getInstance().fetchLoggedInDevicesFromServerWithToken(username, token,
                new EMValueWrapperCallBack<List<EMDeviceInfo>>(result, channelName) {
                    @Override
                    public void onSuccess(List<EMDeviceInfo> devices) {
                        List<Map> jsonList = new ArrayList<>();
                        for (EMDeviceInfo info : devices) {
                            jsonList.add(DeviceInfoHelper.toJson(info));
                        }
                        updateObject(jsonList);
                    }
                });
    }

    private void startCallback(JSONObject param, String channelName, Result result) {
        ListenerHandle.getInstance().startCallback();
        onSuccess(result, channelName, null);
    }

    private void bindingManagers() {
        chatManagerWrapper = new ChatManagerWrapper(binging, "chat_manager");
        contactManagerWrapper = new ContactManagerWrapper(binging, "chat_contact_manager");
        chatRoomManagerWrapper = new ChatRoomManagerWrapper(binging, "chat_room_manager");
        groupManagerWrapper = new GroupManagerWrapper(binging, "chat_group_manager");
        groupManagerWrapper.clientWrapper = this;
        conversationWrapper = new ConversationWrapper(binging, "chat_conversation");
        pushManagerWrapper = new PushManagerWrapper(binging, "chat_push_manager");
        userInfoManagerWrapper = new UserInfoManagerWrapper(binging, "chat_userInfo_manager");
        presenceManagerWrapper = new PresenceManagerWrapper(binging, "chat_presence_manager");
        messageWrapper = new MessageWrapper(binging, "chat_message");
        chatThreadManagerWrapper = new ChatThreadManagerWrapper(binging, "chat_thread_manager");
        progressManager = new ProgressManager(binging, "file_progress_manager");
    }

    private void clearAllListener() {
        if (chatManagerWrapper != null) chatManagerWrapper.unRegisterEaseListener();
        if (contactManagerWrapper != null) contactManagerWrapper.unRegisterEaseListener();
        if (chatRoomManagerWrapper != null) chatRoomManagerWrapper.unRegisterEaseListener();
        if (groupManagerWrapper != null) groupManagerWrapper.unRegisterEaseListener();
        if (conversationWrapper != null) conversationWrapper.unRegisterEaseListener();
        if (pushManagerWrapper != null) pushManagerWrapper.unRegisterEaseListener();
        if (userInfoManagerWrapper != null) userInfoManagerWrapper.unRegisterEaseListener();
        if (presenceManagerWrapper != null) presenceManagerWrapper.unRegisterEaseListener();
        if (messageWrapper != null) messageWrapper.unRegisterEaseListener();
        if (chatThreadManagerWrapper != null) chatThreadManagerWrapper.unRegisterEaseListener();
        if (progressManager != null) progressManager.unRegisterEaseListener();
    }

    @Override
    public void unRegisterEaseListener() {
        EMClient.getInstance().removeConnectionListener(connectionListener);
        EMClient.getInstance().removeMultiDeviceListener(multiDeviceListener);
        clearAllListener();
    }


    private void registerEaseListener() {

        if (multiDeviceListener != null) {
            EMClient.getInstance().removeMultiDeviceListener(multiDeviceListener);
        }


        multiDeviceListener = new EMMultiDeviceListener() {
            @Override
            public void onContactEvent(int event, String target, String ext) {
                Map<String, Object> data = new HashMap<>();
                data.put("event", event);
                data.put("target", target);
                data.put("ext", ext);
                post(()-> channel.invokeMethod(MethodKey.onMultiDeviceContactEvent, data));
            }

            @Override
            public void onGroupEvent(int event, String target, List<String> userNames) {
                Map<String, Object> data = new HashMap<>();
                data.put("event", event);
                data.put("target", target);
                data.put("userIds", userNames);
                post(()-> channel.invokeMethod(MethodKey.onMultiDeviceGroupEvent, data));
            }

            public void onChatThreadEvent(int event, String target, List<String> usernames) {
                Map<String, Object> data = new HashMap<>();
                data.put("event", event);
                data.put("target", target);
                data.put("userIds", usernames);
                post(()-> channel.invokeMethod(MethodKey.onMultiDeviceThreadEvent, data));
            }

            @Override
            public void onMessageRemoved(String conversationId, String deviceId) {
                Map<String, Object> data = new HashMap<>();
                data.put("convId", conversationId);
                data.put("deviceId", deviceId);
                post(()-> channel.invokeMethod(MethodKey.onMultiDeviceRemoveMessagesEvent, data));
            }

            @Override
            public void onConversationEvent(int event, String conversationId, EMConversation.EMConversationType type) {
                Map<String, Object> data = new HashMap<>();
                data.put("event", event);
                data.put("convId", conversationId);
                data.put("convType", EnumTools.conversationTypeToInt(type));
                post(()-> channel.invokeMethod(MethodKey.onMultiDevicesConversationEvent, data));
            }
        };

        if (connectionListener != null) {
            EMClient.getInstance().removeConnectionListener(connectionListener);
        }

        connectionListener = new EMConnectionListener() {
            @Override
            public void onConnected() {
                Map<String, Object> data = new HashMap<>();
                data.put("connected", Boolean.TRUE);
                post(()-> channel.invokeMethod(MethodKey.onConnected, data));
            }

            @Override
            public void onDisconnected(int errorCode) {
                if (errorCode == EMError.USER_LOGIN_ANOTHER_DEVICE) {
                    // 206 is emitted by onLogout(int, EMLoginExtensionInfo) below, which carries the device info.
                    return;
                }
                if (isLogoutErrorCode(errorCode)) {
                    ListenerHandle.getInstance().clearHandle();
                }
                Map<String, Object> data = new HashMap<>();
                data.put("errorCode", Integer.valueOf(errorCode));
                post(() -> channel.invokeMethod(MethodKey.onDisconnected, data));
            }

            @Override
            public void onTokenExpired() {
                post(()-> channel.invokeMethod(MethodKey.onTokenDidExpire, null));
            }

            @Override
            public void onTokenWillExpire() {
                post(()-> channel.invokeMethod(MethodKey.onTokenWillExpire, null));
            }

            @Override
            public void onLogout(int errorCode, EMLoginExtensionInfo info) {
                // The platform reports every forced logout through onDisconnected(int) as well,
                // so only 206 is emitted here, to merge its device information into that event.
                if (errorCode != EMError.USER_LOGIN_ANOTHER_DEVICE) {
                    return;
                }
                ListenerHandle.getInstance().clearHandle();
                Map<String, Object> data = new HashMap<>();
                data.put("errorCode", Integer.valueOf(errorCode));
                if (info != null) {
                    data.put("deviceName", info.getDeviceInfo());
                    data.put("ext", info.getDeviceExt());
                }
                post(() -> channel.invokeMethod(MethodKey.onDisconnected, data));
            }
            @Override
            public void onOfflineMessageSyncStart() {
                post(()-> channel.invokeMethod(MethodKey.onOfflineMessageSyncStart, null));
            }
            @Override
            public void onOfflineMessageSyncFinish() {
                post(()-> channel.invokeMethod(MethodKey.onOfflineMessageSyncFinish, null));
            }

            @Override
            public void onDataSyncStart(EMOptions.EMDataSyncType type) {
                Map<String, Object> data = new HashMap<>();
                data.put("type", type.getValue());
                post(() -> channel.invokeMethod(MethodKey.onDataSyncStart, data));
            }

            @Override
            public void onDataSyncFinish(EMOptions.EMDataSyncType type, int errorCode) {
                Map<String, Object> data = new HashMap<>();
                data.put("type", type.getValue());
                if (errorCode != EMError.EM_NO_ERROR) {
                    data.put("error", ErrorHelper.toJson(errorCode, ""));
                }
                post(() -> channel.invokeMethod(MethodKey.onDataSyncFinish, data));
            }

            @Override
            public void onDatabaseOpened(String username) {
                Map<String, Object> data = new HashMap<>();
                data.put("username", username);
                data.put("error", null);
                post(() -> channel.invokeMethod(MethodKey.onDatabaseOpened, data));
            }

        };

        EMClient.getInstance().addConnectionListener(connectionListener);
        EMClient.getInstance().addMultiDeviceListener(multiDeviceListener);
    }

    // 481
    private void updateUsingHttpsOnlySetting(JSONObject param, String channelName, Result result) throws JSONException {
        boolean usingHttpsOnly = param.getBoolean("usingHttpsOnly");
        EMClient.getInstance().getOptions().setUsingHttpsOnly(usingHttpsOnly);
        asyncRunnable(()->onSuccess(result, channelName, null));
    }
    private void updateLoginExtensionInfo(JSONObject param, String channelName, Result result) throws JSONException {
        String extension = param.optString("extension");
        EMClient.getInstance().getOptions().setLoginCustomExt(extension);
        asyncRunnable(()-> onSuccess(result, channelName, null));
    }
    private void updateDeleteMessagesWhenLeaveGroupSetting(JSONObject param, String channelName, Result result) throws JSONException {
        boolean deleteMessagesWhenLeaveGroup = param.getBoolean("deleteMessagesWhenLeaveGroup");
        EMClient.getInstance().getOptions().setDeleteMessagesAsExitGroup(deleteMessagesWhenLeaveGroup);
        asyncRunnable(()-> onSuccess(result, channelName, null));
    }
    private void updateDeleteMessageWhenLeaveRoomSetting(JSONObject param, String channelName, Result result) throws JSONException {
        boolean deleteMessageWhenLeaveRoom = param.getBoolean("deleteMessageWhenLeaveRoom");
        EMClient.getInstance().getOptions().setDeleteMessagesAsExitChatRoom(deleteMessageWhenLeaveRoom);
        asyncRunnable(()-> onSuccess(result, channelName, null));
    }
    private void updateRoomOwnerCanLeaveSetting(JSONObject param, String channelName, Result result) throws JSONException {
        boolean roomOwnerCanLeave = param.getBoolean("roomOwnerCanLeave");
        EMClient.getInstance().getOptions().allowChatroomOwnerLeave(roomOwnerCanLeave);
        asyncRunnable(()-> onSuccess(result, channelName, null));
    }
    private void updateAutoAcceptGroupInvitationSetting(JSONObject param, String channelName, Result result) throws JSONException {
        boolean autoAcceptGroupInvitation = param.getBoolean("autoAcceptGroupInvitation");
        EMClient.getInstance().getOptions().setAutoAcceptGroupInvitation(autoAcceptGroupInvitation);
        asyncRunnable(()-> onSuccess(result, channelName, null));
    }
    private void acceptInvitationAlways(JSONObject param, String channelName, Result result) throws JSONException {
        boolean acceptInvitationAlways = param.getBoolean("acceptInvitationAlways");
        // Set friend invitation auto-accept option instead of group invitation option (HIM-24706).
        EMClient.getInstance().getOptions().setAcceptInvitationAlways(acceptInvitationAlways);
        asyncRunnable(()-> onSuccess(result, channelName, null));
    }

    private void updateAutoDownloadAttachmentThumbnailSetting(JSONObject param, String channelName, Result result) throws JSONException {
        boolean autoDownloadThumbnail = param.getBoolean("autoDownloadThumbnail");
        EMClient.getInstance().getOptions().setAutoDownloadThumbnail(autoDownloadThumbnail);
        asyncRunnable(()-> onSuccess(result, channelName, null));
    }
    private void updateDeliveryAckSetting(JSONObject param, String channelName, Result result) throws JSONException {
        boolean requireDeliveryAck = param.getBoolean("requireDeliveryAck");
        EMClient.getInstance().getOptions().setRequireDeliveryAck(requireDeliveryAck);
        asyncRunnable(()-> onSuccess(result, channelName, null));
    }
    private void updateSortMessageByServerTimeSetting(JSONObject param, String channelName, Result result) throws JSONException {
        boolean sortMessageByServerTime = param.getBoolean("sortMessageByServerTime");
        EMClient.getInstance().getOptions().setSortMessageByServerTime(sortMessageByServerTime);
        asyncRunnable(()-> onSuccess(result, channelName, null));
    }
    private void updateMessagesReceiveCallbackIncludeSendSetting(JSONObject param, String channelName, Result result) throws JSONException {
        boolean includeSend = param.getBoolean("includeSend");
        EMClient.getInstance().getOptions().setIncludeSendMessageInMessageListener(includeSend);
        asyncRunnable(()-> onSuccess(result, channelName, null));
    }

    private void updateRegradeMessagesSetting(JSONObject param, String channelName, Result result) throws JSONException {
        boolean isRead = param.getBoolean("isRead");
        EMClient.getInstance().getOptions().setRegardImportedMsgAsRead(isRead);
        asyncRunnable(()-> onSuccess(result, channelName, null));
    }

    private void changeAppId(JSONObject param, String channelName, Result result) throws JSONException {
        String appId = param.getString("appId");
        asyncRunnable(()-> {
            try {
                EMClient.getInstance().changeAppId(appId);
                onSuccess(result, channelName, true);
            } catch (HyphenateException e) {
                onError(result, e);
            }
        });
    }

    // 5.0.0
    // The reasons that mean the user has been logged out, so the pending listener callbacks
    // are dropped. See docs/spec/2026-09-21-connection-event-normalization-spec.md.
    private static boolean isLogoutErrorCode(int errorCode) {
        return errorCode == EMError.USER_LOGIN_ANOTHER_DEVICE
                || errorCode == EMError.USER_REMOVED
                || errorCode == EMError.USER_BIND_ANOTHER_DEVICE
                || errorCode == EMError.USER_LOGIN_TOO_MANY_DEVICES
                || errorCode == EMError.USER_KICKED_BY_CHANGE_PASSWORD
                || errorCode == EMError.USER_KICKED_BY_OTHER_DEVICE
                || errorCode == EMError.USER_DEVICE_CHANGED
                || errorCode == EMError.APP_ACTIVE_NUMBER_REACH_LIMITATION
                || errorCode == EMError.SERVER_SERVICE_RESTRICTED
                || errorCode == EMError.INVALID_TOKEN
                || errorCode == EMError.INVALID_PARAM
                || errorCode == EMError.USER_NOT_FOUND
                || errorCode == EMError.SERVER_GET_DNSLIST_FAILED;
    }
}

