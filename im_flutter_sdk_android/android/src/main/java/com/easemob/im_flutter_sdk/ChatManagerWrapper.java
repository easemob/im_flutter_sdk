package com.easemob.im_flutter_sdk;

import com.hyphenate.EMConversationListener;
import com.hyphenate.EMError;
import com.hyphenate.EMMessageListener;
import com.hyphenate.chat.EMClient;
import com.hyphenate.chat.*;
import com.hyphenate.chat.EMConversation.EMSearchDirection;
import com.hyphenate.chat.EMConversation.EMConversationType;

import com.hyphenate.chat.EMCursorResult;
import com.hyphenate.chat.EMMessage;
import com.hyphenate.exceptions.HyphenateException;

import java.util.ArrayList;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.HashMap;
import java.util.HashSet;
import java.util.Iterator;
import java.util.List;
import java.util.Map;
import java.util.Set;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.JSONMethodCodec;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;


public class ChatManagerWrapper extends Wrapper implements MethodCallHandler {

    private final MethodChannel messageChannel;
    private EMMessageListener messageListener;
    private EMConversationListener conversationListener;


    ChatManagerWrapper(FlutterPlugin.FlutterPluginBinding flutterPluginBinding, String channelName) {
        super(flutterPluginBinding, channelName);
        messageChannel = new MethodChannel(flutterPluginBinding.getBinaryMessenger(), "com.chat.im/chat_message", JSONMethodCodec.INSTANCE);
        registerEaseListener();
    }


    @Override
    public void onMethodCall(MethodCall call, Result result) {
        JSONObject params = (JSONObject) call.arguments;
        try {
            if (MethodKey.sendMessage.equals(call.method)) {
                sendMessage(params, call.method, result);
            } else if (MethodKey.resendMessage.equals(call.method)) {
                resendMessage(params, call.method, result);
            } else if (MethodKey.sendMessageReadReceipts.equals(call.method)) {
                sendMessageReadReceipts(params, call.method, result);
            } else if (MethodKey.clearConversationUnreadMessageCount.equals(call.method)) {
                clearConversationUnreadMessageCount(params, call.method, result);
            } else if (MethodKey.clearAllConversationUnreadMessageCount.equals(call.method)) {
                clearAllConversationUnreadMessageCount(params, call.method, result);
            } else if (MethodKey.getGroupMessageReadReceipts.equals(call.method)) {
                getGroupMessageReadReceipts(params, call.method, result);
            } else if (MethodKey.fetchGroupMessageReadReceipts.equals(call.method)) {
                fetchGroupMessageReadReceipts(params, call.method, result);
            } else if (MethodKey.recallMessage.equals(call.method)) {
                recallMessage(params, call.method, result);
            } else if (MethodKey.getConversation.equals(call.method)) {
                getConversation(params, call.method, result);
            } else if (MethodKey.getThreadConversation.equals(call.method)) {
                getThreadConversation(params, call.method, result);
            } else if (MethodKey.getUnreadMessageCount.equals(call.method)) {
                getUnreadMessageCount(params, call.method, result);
            } else if (MethodKey.updateChatMessage.equals(call.method)) {
                updateChatMessage(params, call.method, result);
            } else if (MethodKey.downloadAttachment.equals(call.method)) {
                downloadAttachment(params, call.method, result);
            } else if (MethodKey.downloadThumbnail.equals(call.method)) {
                downloadThumbnail(params, call.method, result);
            } else if (MethodKey.downloadMessageAttachmentInCombine.equals(call.method)) {
                downloadMessageAttachmentInCombine(params, call.method, result);
            } else if (MethodKey.downloadMessageThumbnailInCombine.equals(call.method)) {
                downloadMessageThumbnailInCombine(params, call.method, result);
            } else if (MethodKey.importMessages.equals(call.method)) {
                importMessages(params, call.method, result);
            } else if (MethodKey.loadAllConversations.equals(call.method)) {
                loadAllConversations(params, call.method, result);
            } else if (MethodKey.getConversationsFromDB.equals(call.method)) {
                getConversationsFromDB(params, call.method, result);
            } else if (MethodKey.deleteConversation.equals(call.method)) {
                deleteConversation(params, call.method, result);
            } else if (MethodKey.deleteConversations.equals(call.method)) {
                deleteConversations(params, call.method, result);
            } else if (MethodKey.fetchHistoryMessagesByOptions.equals(call.method)) {
                fetchHistoryMessagesByOptions(params, call.method, result);
            } else if (MethodKey.searchChatMsgFromDB.equals(call.method)) {
                searchChatMsgFromDB(params, call.method, result);
            } else if (MethodKey.getMessage.equals(call.method)) {
                getMessage(params, call.method, result);
            } else if (MethodKey.deleteRemoteConversation.equals(call.method)){
                deleteRemoteConversation(params, call.method, result);
            } else if (MethodKey.deleteMessagesBeforeTimestamp.equals(call.method)) {
                deleteMessagesBefore(params, call.method, result);
            } else if (MethodKey.translateMessage.equals(call.method)) {
                translateMessage(params, call.method, result);
            } else if (MethodKey.fetchSupportedLanguages.equals(call.method)) {
                fetchSupportedLanguages(params, call.method, result);
            } else if (MethodKey.addReaction.equals(call.method)) {
                addReaction(params, call.method, result);
            } else if (MethodKey.removeReaction.equals(call.method)) {
                removeReaction(params, call.method, result);
            } else if (MethodKey.fetchReactionList.equals(call.method)) {
                fetchReactionList(params, call.method, result);
            } else if (MethodKey.fetchReactionDetail.equals(call.method)) {
                fetchReactionDetail(params, call.method, result);
            } else if (MethodKey.addReactionV2.equals(call.method)) {
                addReactionV2(params, call.method, result);
            } else if (MethodKey.updateReactionV2.equals(call.method)) {
                updateReactionV2(params, call.method, result);
            } else if (MethodKey.removeReactionV2.equals(call.method)) {
                removeReactionV2(params, call.method, result);
            } else if (MethodKey.getReactionListV2.equals(call.method)) {
                getReactionListV2(params, call.method, result);
            } else if (MethodKey.getReactionLatestUsersV2.equals(call.method)) {
                getReactionLatestUsersV2(params, call.method, result);
            } else if (MethodKey.getReactionDetailV2.equals(call.method)) {
                getReactionDetailV2(params, call.method, result);
            } else if (MethodKey.getLocalReactionSummaryV2.equals(call.method)) {
                getLocalReactionSummaryV2(params, call.method, result);
            } else if (MethodKey.getLocalOwnReactionsV2.equals(call.method)) {
                getLocalOwnReactionsV2(params, call.method, result);
            } else if (MethodKey.getOwnReactionStateV2.equals(call.method)) {
                getOwnReactionStateV2(params, call.method, result);
            } else if (MethodKey.removeMessagesFromServerWithMsgIds.equals(call.method)) {
                removeMessagesFromServerWithMsgIds(params, call.method, result);
            } else if (MethodKey.removeMessagesFromServerWithTs.equals(call.method)) {
                removeMessagesFromServerWithTs(params, call.method, result);
            } else if (MethodKey.pinConversation.equals(call.method)) {
                pinConversation(params, call.method, result);
            } else if (MethodKey.modifyMessage.equals(call.method)) {
                modifyMessage(params, call.method, result);
            } else if (MethodKey.downloadAndParseCombineMessage.equals(call.method)) {
                downloadAndParseCombineMessage(params, call.method, result);
            }
            // 450
            else if (MethodKey.addRemoteAndLocalConversationsMark.equals(call.method)) {
                addRemoteAndLocalConversationsMark(params, call.method, result);
            }
            else if (MethodKey.deleteRemoteAndLocalConversationsMark.equals(call.method)) {
                deleteRemoteAndLocalConversationsMark(params, call.method, result);
            }
            else if (MethodKey.deleteAllMessageAndConversation.equals(call.method)) {
                deleteAllMessageAndConversation(params, call.method, result);
            }
            else if (MethodKey.pinMessage.equals(call.method)) {
                pinMessage(params, call.method, result);
            }
            else if (MethodKey.unpinMessage.equals(call.method)) {
                unpinMessage(params, call.method, result);
            }
            else if (MethodKey.fetchPinnedMessages.equals(call.method)) {
                fetchPinnedMessages(params, call.method, result);
            }
            // 481
            else if (MethodKey.searchMsgsByOptions.equals(call.method)) {
                searchMsgByOptions(params, call.method, result);
            }
            // 4.10
            else if (MethodKey.getMessageCount.equals(call.method)) {
                getMessageCount(params, call.method, result);
            }
            // 4.15.2
            else if (MethodKey.loadConversationMessagesWithKeyword.equals(call.method)) {
                loadConversationMessagesWithKeyword(params, call.method, result);
            }
            else if (MethodKey.loadMessagesWithIds.equals(call.method)) {
                loadMessagesWithIds(params, call.method, result);
            }
            // 4.24.0
            else if (MethodKey.searchMessagesFromServer.equals(call.method)) {
                searchMessagesFromServer(params, call.method, result);
            }
            // 4.22.0
            else if (MethodKey.downloadBigImage.equals(call.method)) {
                downloadBigImage(params, call.method, result);
            }
            else if (MethodKey.voiceMessageToText.equals(call.method)) {
                voiceMessageToText(params, call.method, result);
            }
            else if (MethodKey.voiceFileToText.equals(call.method)) {
                voiceFileToText(params, call.method, result);
            }
            else {
                super.onMethodCall(call, result);
            }
        } catch (JSONException e) {
            onInvalidParam(result, call.method, e);
        }
    }

    private void sendMessage(JSONObject params, String channelName, Result result) throws JSONException {
        final EMMessage msg = MessageHelper.fromJson(params);
        final String localId = msg.getMsgId();
        msg.setMessageStatusCallback(new EMWrapperCallBack(result, channelName, null) {
            @Override
            public void onSuccess() {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", MessageHelper.toJson(msg));
                    map.put("localId", localId);
                    messageChannel.invokeMethod(MethodKey.onMessageSuccess, map);
                });
            }

            @Override
            public void onProgress(int progress, String status) {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("progress", progress);
                    map.put("localId", localId);
                    messageChannel.invokeMethod(MethodKey.onMessageProgressUpdate, map);
                });
            }

            @Override
            public void onError(int code, String desc) {
                Map<String, Object> data = new HashMap<>();
                data.put("code", code);
                data.put("description", desc);
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", MessageHelper.toJson(msg));
                    map.put("localId", localId);
                    map.put("error", data);
                    messageChannel.invokeMethod(MethodKey.onMessageError, map);
                });
            }
        });
        asyncRunnable(() -> {
            EMClient.getInstance().chatManager().sendMessage(msg);
            onSuccess(result, channelName, MessageHelper.toJson(msg));
        });
    }

    private void resendMessage(JSONObject params, String channelName, Result result) throws JSONException {
        EMMessage tempMsg = MessageHelper.fromJson(params);
        EMMessage msg = EMClient.getInstance().chatManager().getMessage(tempMsg.getMsgId());
        if (msg == null) {
            msg = tempMsg;
        }
        msg.setStatus(EMMessage.Status.CREATE);
        EMMessage finalMsg = msg;
        final String localId = finalMsg.getMsgId();
        finalMsg.setMessageStatusCallback(new EMWrapperCallBack(result, channelName, null) {
            @Override
            public void onSuccess() {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", MessageHelper.toJson(finalMsg));
                    map.put("localId", localId);
                    messageChannel.invokeMethod(MethodKey.onMessageSuccess, map);
                });
            }

            @Override
            public void onProgress(int progress, String status) {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("progress", progress);
                    map.put("localId", localId);
                    messageChannel.invokeMethod(MethodKey.onMessageProgressUpdate, map);
                });
            }


            @Override
            public void onError(int code, String desc) {
                Map<String, Object> data = new HashMap<>();
                data.put("code", code);
                data.put("description", desc);
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", MessageHelper.toJson(finalMsg));
                    map.put("localId", localId);
                    map.put("error", data);
                    messageChannel.invokeMethod(MethodKey.onMessageError, map);
                });
            }
        });
        EMClient.getInstance().chatManager().sendMessage(finalMsg);
        asyncRunnable(() -> onSuccess(result, channelName, MessageHelper.toJson(finalMsg)));
    }

    // 5.0.0
    private void sendMessageReadReceipts(JSONObject params, String channelName, Result result) throws JSONException {
        List<EMMessage> messages = messagesFromIds(params.getJSONArray("msgIds"));
        EMClient.getInstance().chatManager().asyncSendMessageReadReceipts(
                messages, new EMWrapperCallBack(result, channelName, null));
    }

    // 5.0.0
    private void clearConversationUnreadMessageCount(JSONObject params, String channelName, Result result)
            throws JSONException {
        String conversationId = params.getString("conversationId");
        EMClient.getInstance().chatManager().asyncClearConversationUnreadMessageCount(
                conversationId, new EMWrapperCallBack(result, channelName, null));
    }

    // 5.0.0
    private void clearAllConversationUnreadMessageCount(JSONObject params, String channelName, Result result) {
        EMClient.getInstance().chatManager().asyncClearAllConversationUnreadMessageCount(
                new EMWrapperCallBack(result, channelName, null));
    }

    // 5.0.0
    private void getGroupMessageReadReceipts(JSONObject params, String channelName, Result result)
            throws JSONException {
        List<EMMessage> messages = messagesFromIds(params.getJSONArray("msgIds"));
        EMClient.getInstance().chatManager().asyncGetGroupMessageReadReceipts(
                messages, new EMValueWrapperCallBack<List<EMMessageReadReceipt>>(result, channelName) {
                    @Override
                    public void onSuccess(List<EMMessageReadReceipt> receipts) {
                        List<Map<String, Object>> data = new ArrayList<>();
                        for (EMMessageReadReceipt receipt : receipts) {
                            data.add(MessageReadReceiptHelper.toJson(receipt));
                        }
                        updateObject(data);
                    }
                });
    }

    // 5.0.0
    private void fetchGroupMessageReadReceipts(JSONObject params, String channelName, Result result)
            throws JSONException {
        String messageId = params.getString("messageId");
        params.getString("groupId");
        int pageSize = params.getInt("pageSize");
        String cursor = params.optString("cursor");
        EMClient.getInstance().chatManager().asyncFetchGroupMessageReadReceipts(
                messageId, pageSize, cursor,
                new EMValueWrapperCallBack<EMCursorResult<EMGroupReadReceipt>>(result, channelName) {
                    @Override
                    public void onSuccess(EMCursorResult<EMGroupReadReceipt> cursorResult) {
                        updateObject(CursorResultHelper.toJson(cursorResult));
                    }
                });
    }

    private List<EMMessage> messagesFromIds(JSONArray messageIds) throws JSONException {
        List<EMMessage> messages = new ArrayList<>();
        for (int i = 0; i < messageIds.length(); i++) {
            EMMessage message = EMClient.getInstance().chatManager().getMessage(messageIds.getString(i));
            if (message != null) {
                messages.add(message);
            }
        }
        return messages;
    }

    private void recallMessage(JSONObject params, String channelName, Result result) throws JSONException {
        String msgId = params.getString("msgId");
        String ext;
        if (params.has("ext")) {
            ext = params.getString("ext");
        } else {
            ext = null;
        }
        asyncRunnable(() -> {
            try {
                EMMessage msg = EMClient.getInstance().chatManager().getMessage(msgId);
                if (msg != null) {
                    EMClient.getInstance().chatManager().recallMessage(msg, ext);
                    onSuccess(result, channelName, true);
                }else {
                    onError(result, new HyphenateException(500, "The message was not found"));
                }
            } catch (HyphenateException e) {
                onError(result, e);
            }
        });
    }

    private void getMessage(JSONObject params, String channelName, Result result) throws JSONException {
        String msgId = params.getString("msgId");

        asyncRunnable(() -> {
            EMMessage msg = EMClient.getInstance().chatManager().getMessage(msgId);
            if(msg == null) {
                onSuccess(result, channelName, null);
            }else {
                onSuccess(result, channelName, MessageHelper.toJson(msg));
            }
        });
    }

    private void getConversation(JSONObject params, String channelName, Result result) throws JSONException {
        String conId = params.getString("convId");
        boolean createIfNeed = true;
        if (params.has("createIfNeed")) {
            createIfNeed = params.getBoolean("createIfNeed");
        }

        EMConversationType type = EnumTools.conversationTypeFromInt(params.getInt("type"));

        boolean finalCreateIfNeed = createIfNeed;
        asyncRunnable(() -> {
            EMConversation conversation = EMClient.getInstance().chatManager().getConversation(conId, type, finalCreateIfNeed, false);
            onSuccess(result, channelName, conversation != null ? ConversationHelper.toJson(conversation) : null);
        });
    }

    private void getThreadConversation(JSONObject params, String channelName, Result result) throws JSONException {
        String conId = params.getString("convId");
        asyncRunnable(() -> {
            EMConversation conversation = EMClient.getInstance().chatManager().getConversation(conId, EMConversationType.GroupChat, true, true);
            onSuccess(result, channelName, conversation != null ? ConversationHelper.toJson(conversation) : null);
        });
    }

    private void getUnreadMessageCount(JSONObject params, String channelName, Result result) throws JSONException {
        asyncRunnable(() -> {
            int count = EMClient.getInstance().chatManager().getUnreadMessageCount();
            onSuccess(result, channelName, count);
        });
    }

    private void removeMessagesFromServerWithMsgIds(JSONObject params, String channelName, Result result) throws JSONException {
        String conversationId = params.getString("convId");
        EMConversation.EMConversationType type = EnumTools.conversationTypeFromInt(params.getInt("type"));
        EMConversation conversation = EMClient.getInstance().chatManager().getConversation(conversationId, type, true);

        JSONArray jsonArray = params.getJSONArray("msgIds");

        ArrayList<String> msgIds = new ArrayList<>();
        for (int i = 0; i < jsonArray.length(); i++) {
            msgIds.add((String) jsonArray.get(i));
        }

        conversation.removeMessagesFromServer(msgIds, new EMWrapperCallBack(result, channelName, null));
    }

    private void removeMessagesFromServerWithTs(JSONObject params, String channelName, Result result) throws JSONException {
        String conversationId = params.getString("convId");
        EMConversation.EMConversationType type = EnumTools.conversationTypeFromInt(params.getInt("type"));
        EMConversation conversation = EMClient.getInstance().chatManager().getConversation(conversationId, type, true);
        long timestamp = 0;
        if(params.has("timestamp")) {
            timestamp = params.getLong("timestamp");
        }
        conversation.removeMessagesFromServer(timestamp, new EMWrapperCallBack(result, channelName, null));
    }

    private void updateChatMessage(JSONObject params, String channelName, Result result) throws JSONException {
        EMMessage msg = MessageHelper.fromJson(params.getJSONObject("message"));
        EMMessage dbMsg = EMClient.getInstance().chatManager().getMessage(msg.getMsgId());
        if(dbMsg == null) {
            onError(result, new HyphenateException(500, "The message is invalid."));
            return;
        }
        HelpTool.mergeMessage(msg, dbMsg);
        asyncRunnable(() -> {
            EMClient.getInstance().chatManager().updateMessage(dbMsg);
            onSuccess(result, channelName, MessageHelper.toJson(dbMsg));
        });
    }
    
    private void importMessages(JSONObject params, String channelName, Result result) throws JSONException {
        JSONArray ary = params.getJSONArray("messages");
        List<EMMessage> messages = new ArrayList<>();
        for (int i = 0; i < ary.length(); i++) {
            JSONObject obj = ary.getJSONObject(i);
            messages.add(MessageHelper.fromJson(obj));
        }

        asyncRunnable(() -> {
            EMClient.getInstance().chatManager().importMessages(messages);
            onSuccess(result, channelName, true);
        });
    }


    private void downloadMessageAttachmentInCombine(JSONObject params, String channelName, Result result) throws JSONException {
        final EMMessage msg = MessageHelper.fromJson(params.getJSONObject("message"));
        msg.setMessageStatusCallback(new EMWrapperCallBack(result, channelName, null) {
            @Override
            public void onSuccess() {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.SUCCESSED, msg, false));
                    map.put("localId", msg.getMsgId());
                    messageChannel.invokeMethod(MethodKey.onMessageSuccess, map);
                });
            }

            @Override
            public void onProgress(int progress, String status) {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("progress", progress);
                    map.put("localId", msg.getMsgId());
                    messageChannel.invokeMethod(MethodKey.onMessageProgressUpdate, map);
                });
            }

            @Override
            public void onError(int code, String desc) {
                Map<String, Object> data = new HashMap<>();
                data.put("code", code);
                data.put("description", desc);
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.FAILED, msg, false));
                    map.put("localId", msg.getMsgId());
                    map.put("error", data);
                    messageChannel.invokeMethod(MethodKey.onMessageError, map);
                });
            }
        });
        asyncRunnable(() -> {
            EMClient.getInstance().chatManager().downloadAttachment(msg, null);
            onSuccess(result, channelName, updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.DOWNLOADING, msg, false));
        });
    }

    private void downloadMessageThumbnailInCombine(JSONObject params, String channelName, Result result) throws JSONException {
        final EMMessage msg = MessageHelper.fromJson(params.getJSONObject("message"));
        msg.setMessageStatusCallback(new EMWrapperCallBack(result, channelName, null) {
            @Override
            public void onSuccess() {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.SUCCESSED, msg, true));
                    map.put("localId", msg.getMsgId());
                    messageChannel.invokeMethod(MethodKey.onMessageSuccess, map);
                });
            }

            @Override
            public void onProgress(int progress, String status) {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("progress", progress);
                    map.put("localId", msg.getMsgId());
                    messageChannel.invokeMethod(MethodKey.onMessageProgressUpdate, map);
                });
            }

            @Override
            public void onError(int code, String desc) {
                Map<String, Object> data = new HashMap<>();
                data.put("code", code);
                data.put("description", desc);
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.FAILED, msg, true));
                    map.put("localId", msg.getMsgId());
                    map.put("error", data);
                    messageChannel.invokeMethod(MethodKey.onMessageError, map);
                });
            }
        });
        asyncRunnable(() -> {
            EMClient.getInstance().chatManager().downloadThumbnail(msg, null);
            onSuccess(result, channelName, updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.DOWNLOADING, msg, true));
        });
    }
    private void downloadAttachment(JSONObject params, String channelName, Result result) throws JSONException {
        EMMessage tempMsg = MessageHelper.fromJson(params.getJSONObject("message"));
        final EMMessage msg = EMClient.getInstance().chatManager().getMessage(tempMsg.getMsgId());
        msg.setMessageStatusCallback(new EMWrapperCallBack(result, channelName, null) {
            @Override
            public void onSuccess() {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.SUCCESSED, msg, false));
                    map.put("localId", msg.getMsgId());
                    messageChannel.invokeMethod(MethodKey.onMessageSuccess, map);
                });
            }

            @Override
            public void onProgress(int progress, String status) {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("progress", progress);
                    map.put("localId", msg.getMsgId());
                    messageChannel.invokeMethod(MethodKey.onMessageProgressUpdate, map);
                });
            }

            @Override
            public void onError(int code, String desc) {
                Map<String, Object> data = new HashMap<>();
                data.put("code", code);
                data.put("description", desc);
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.FAILED, msg, false));
                    map.put("localId", msg.getMsgId());
                    map.put("error", data);
                    messageChannel.invokeMethod(MethodKey.onMessageError, map);
                });
            }
        });
        asyncRunnable(() -> {
            EMClient.getInstance().chatManager().downloadAttachment(msg, null);
            onSuccess(result, channelName, updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.DOWNLOADING, msg, false));
        });
    }

    private void downloadThumbnail(JSONObject params, String channelName, Result result) throws JSONException {
        EMMessage tempMsg = MessageHelper.fromJson(params.getJSONObject("message"));
        final EMMessage msg = EMClient.getInstance().chatManager().getMessage(tempMsg.getMsgId());
        msg.setMessageStatusCallback(new EMWrapperCallBack(result, channelName, null) {
            @Override
            public void onSuccess() {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.SUCCESSED, msg, true));
                    map.put("localId", msg.getMsgId());
                    messageChannel.invokeMethod(MethodKey.onMessageSuccess, map);
                });
            }

            @Override
            public void onProgress(int progress, String status) {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("progress", progress);
                    map.put("localId", msg.getMsgId());
                    messageChannel.invokeMethod(MethodKey.onMessageProgressUpdate, map);
                });
            }

            @Override
            public void onError(int code, String desc) {
                Map<String, Object> data = new HashMap<>();
                data.put("code", code);
                data.put("description", desc);
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.FAILED, msg, true));
                    map.put("localId", msg.getMsgId());
                    map.put("error", data);
                    messageChannel.invokeMethod(MethodKey.onMessageError, map);
                });
            }
        });
        asyncRunnable(() -> {
            EMClient.getInstance().chatManager().downloadThumbnail(msg, null);
            onSuccess(result, channelName, updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.DOWNLOADING, msg, true));
        });
    }

    private Map<String, Object> updateDownloadStatus(EMFileMessageBody.EMDownloadStatus downloadStatus, EMMessage msg, boolean isThumbnail) {
        boolean canUpdate = false;
        switch (msg.getType()) {
            case FILE:
            case VOICE: {
                if (isThumbnail) {
                    break;
                }
            }
            case IMAGE:
            case VIDEO:
            {
                canUpdate = true;
            }
            break;
            default:
                break;
        }
        if (canUpdate) {
            EMMessageBody body = msg.getBody();
            if (msg.getType() == EMMessage.Type.FILE) {
                EMFileMessageBody tmpBody = (EMFileMessageBody) body;
                tmpBody.setDownloadStatus(downloadStatus);
                body = tmpBody;
            }else if (msg.getType() == EMMessage.Type.VOICE) {
                EMVoiceMessageBody tmpBody = (EMVoiceMessageBody) body;
                tmpBody.setDownloadStatus(downloadStatus);
                body = tmpBody;
            }else if (msg.getType() == EMMessage.Type.IMAGE) {
                EMImageMessageBody tmpBody = (EMImageMessageBody) body;
                if (isThumbnail) {
                     tmpBody.setThumbnailDownloadStatus(downloadStatus);
                }else {
                    tmpBody.setDownloadStatus(downloadStatus);
                }

                body = tmpBody;
            }else if (msg.getType() == EMMessage.Type.VIDEO) {
                EMVideoMessageBody tmpBody = (EMVideoMessageBody) body;
                if (isThumbnail) {
                    tmpBody.setThumbnailDownloadStatus(downloadStatus);
                }else {
                    tmpBody.setDownloadStatus(downloadStatus);
                }

                body = tmpBody;
            }

            msg.setBody(body);
        }
        return MessageHelper.toJson(msg);
    }

    private void loadAllConversations(JSONObject params, String channelName, Result result) throws JSONException {
        // 5.1.0
        boolean isSort = params == null || params.optBoolean("isSort", true);
        asyncHeavyWorkRunnable(()->{
            if (EMClient.getInstance().getCurrentUser() == null || EMClient.getInstance().getCurrentUser().isEmpty()) {
                onSuccess(result, channelName, new ArrayList<>());
                return;
            }
            List<EMConversation> list = isSort
                    ? EMClient.getInstance().chatManager().getAllConversationsBySort()
                    : new ArrayList<>(EMClient.getInstance().chatManager().getAllConversations().values());
            List<Map> conversations = new ArrayList<>();
            for (EMConversation conversation : list) {
                conversations.add(ConversationHelper.toJson(conversation));
            }
            onSuccess(result, channelName, conversations);
        });
    }

    // 5.1.0
    private void getConversationsFromDB(JSONObject params, String channelName, Result result) throws JSONException {
        String cursor = params.has("cursor") && !params.isNull("cursor") ? params.getString("cursor") : null;
        int pageSize = params.getInt("pageSize");
        EMClient.getInstance().chatManager().asyncGetConversationsFromDB(
                cursor, pageSize,
                new EMValueWrapperCallBack<EMCursorResult<EMConversation>>(result, channelName) {
                    @Override
                    public void onSuccess(EMCursorResult<EMConversation> cursorResult) {
                        updateObject(CursorResultHelper.toJson(cursorResult));
                    }
                });
    }

    private void deleteConversation(JSONObject params, String channelName, Result result) throws JSONException {
        String conId = params.getString("convId");
        boolean isDelete = params.getBoolean("deleteMessages");
        asyncRunnable(() -> {
            boolean ret = EMClient.getInstance().chatManager().deleteConversation(conId, isDelete);
            onSuccess(result, channelName, ret);
        });
    }

    // 5.0.0
    private void deleteConversations(JSONObject params, String channelName, Result result) throws JSONException {
        JSONArray ids = params.getJSONArray("convIds");
        List<String> conversationIds = new ArrayList<>();
        for (int i = 0; i < ids.length(); i++) {
            conversationIds.add(ids.getString(i));
        }
        boolean deleteMessages = params.optBoolean("deleteMessages", true);
        EMClient.getInstance().chatManager().asyncDeleteConversations(conversationIds, deleteMessages, new EMWrapperCallBack(result, channelName, null));
    }

    private void fetchHistoryMessagesByOptions(JSONObject params, String channelName, Result result) throws JSONException {
        String conId = params.getString("convId");
        EMConversationType type = EnumTools.conversationTypeFromInt(params.getInt("type"));
        int pageSize = params.getInt("pageSize");
        String cursor = null;
        if (params.has("cursor")) {
             cursor = params.getString("cursor");
        }
        EMFetchMessageOption option = null;
        if (params.has("options")) {
            option = FetchHistoryOptionsHelper.fromJson(params.getJSONObject("options"));
        }

        EMValueWrapperCallBack<EMCursorResult<EMMessage>> callBack = new EMValueWrapperCallBack<EMCursorResult<EMMessage>>(result,
                channelName) {
            @Override
            public void onSuccess(EMCursorResult<EMMessage> result) {
                updateObject(CursorResultHelper.toJson(result));
            }
        };

        EMClient.getInstance().chatManager().asyncFetchHistoryMessages(conId, type, pageSize, cursor, option, callBack);
    }


    private void searchChatMsgFromDB(JSONObject params, String channelName, Result result) throws JSONException {
        String keywords = params.getString("keywords");
        long timestamp = params.getLong("timestamp");
        int count = params.getInt("count");
        String from;
        if(params.has("from")) {
            from = params.getString("from");
        }else {
            from = null;
        }
        EMSearchDirection direction = EnumTools.searchDirectionFromInt(params.getInt("direction"));
        EMConversation.EMMessageSearchScope scope;
        if(params.has("searchScope")) {
            scope = EMConversation.EMMessageSearchScope.values()[params.getInt("searchScope")];
        }else {
            scope = EMConversation.EMMessageSearchScope.ALL;
        }
        asyncRunnable(() -> {
            List<EMMessage> msgList = EMClient.getInstance().chatManager().searchMsgFromDB(keywords, timestamp, count,
                    from, direction, scope);
            List<Map> messages = new ArrayList<>();
            for (EMMessage msg : msgList) {
                messages.add(MessageHelper.toJson(msg));
            }
            onSuccess(result, channelName, messages);
        });
    }


    private void deleteRemoteConversation(JSONObject params, String channelName, Result result) throws JSONException {
        String conversationId = params.getString("convId");
        EMConversationType type = EnumTools.conversationTypeFromInt(params.getInt("conversationType"));
        boolean isDeleteRemoteMessage = params.getBoolean("isDeleteRemoteMessage");
        EMClient.getInstance().chatManager().deleteConversationFromServer(conversationId, type, isDeleteRemoteMessage, new EMWrapperCallBack(result, channelName, null));
    }

    private void deleteMessagesBefore(JSONObject params, String channelName, Result result) throws JSONException {
        long timestamp = params.getLong("timestamp");
        EMClient.getInstance().chatManager().deleteMessagesBeforeTimestamp(timestamp, new EMWrapperCallBack(result, channelName, null));
    }

    private void translateMessage(JSONObject params, String channelName, Result result) throws JSONException {
        EMMessage msg = MessageHelper.fromJson(params.getJSONObject("message"));
        List<String> list = new ArrayList<>();
        if (params.has("languages")){
            JSONArray array = params.getJSONArray("languages");
            for (int i = 0; i < array.length(); i++) {
                list.add(array.getString(i));
            }
        }

        EMMessage dbMsg = EMClient.getInstance().chatManager().getMessage(msg.getMsgId());
        if (dbMsg == null) {
            onError(result, new HyphenateException(500, "The message is invalid."));
            return;
        }
        EMClient.getInstance().chatManager().translateMessage(dbMsg, list, new EMValueWrapperCallBack<EMMessage>(result, channelName){
            @Override
            public void onSuccess(EMMessage object) {
                updateObject(MessageHelper.toJson(object));
            }
        });
    }

    private void fetchSupportedLanguages(JSONObject params, String channelName, Result result) throws JSONException {
        EMClient.getInstance().chatManager().fetchSupportLanguages(new EMValueWrapperCallBack<List<EMLanguage>>(result, channelName){
            @Override
            public void onSuccess(List<EMLanguage> object) {
                List<Map> list = new ArrayList<>();
                for (EMLanguage language : object) {
                    list.add(LanguageHelper.toJson(language));
                }
                updateObject(list);
            }
        });
    }

    private void addReaction(JSONObject params, String channelName, Result result) throws JSONException {
        String reaction = params.getString("reaction");
        String msgId = params.getString("msgId");
        EMClient.getInstance().chatManager().asyncAddReaction(msgId, reaction, new EMWrapperCallBack(result, channelName, null));
    }

    private void removeReaction(JSONObject params, String channelName, Result result) throws JSONException {
        String reaction = params.getString("reaction");
        String msgId = params.getString("msgId");
        EMClient.getInstance().chatManager().asyncRemoveReaction(msgId, reaction, new EMWrapperCallBack(result, channelName, null));
    }

    private void fetchReactionList(JSONObject params, String channelName, Result result) throws JSONException {
        List<String> msgIds = new ArrayList<>();
        JSONArray ja = params.getJSONArray("msgIds");
        for (int i = 0; i < ja.length(); i++) {
            msgIds.add(ja.getString(i));
        }
        String groupId = null;
        if (params.has("groupId")) {
            groupId = params.getString("groupId");
        }
        EMMessage.ChatType type;
        int iType = params.getInt("chatType");
        if (iType == 0) {
            type = EMMessage.ChatType.Chat;
        } else if(iType == 1) {
            type = EMMessage.ChatType.GroupChat;
        } else {
            type = EMMessage.ChatType.ChatRoom;
        }
        EMClient.getInstance().chatManager().asyncGetReactionList(msgIds, type, groupId, new EMValueWrapperCallBack<Map<String, List<EMMessageReaction>>>(result, channelName){
            @Override
            public void onSuccess(Map<String, List<EMMessageReaction>> object) {
                HashMap<String, List<Map<String, Object>>> map =  new HashMap<>();
                if (object != null) {
                    for (Map.Entry<String, List<EMMessageReaction>> entry: object.entrySet()) {
                        List<EMMessageReaction> list = entry.getValue();
                        ArrayList<Map<String, Object>> ary = new ArrayList<>();
                        for (int i = 0; i < list.size(); i++) {
                            ary.add(MessageReactionHelper.toJson(list.get(i)));
                        }
                        map.put(entry.getKey(), ary);
                    }
                }
                updateObject(map);
            }
        });
    }

    private void fetchReactionDetail(JSONObject params, String channelName, Result result) throws JSONException {
        String msgId = params.getString("msgId");
        String reaction = params.getString("reaction");
        String cursor = null;
        if (params.has("cursor")) {
            cursor = params.getString("cursor");
        }
        int pageSize = params.getInt("pageSize");
        EMClient.getInstance().chatManager().asyncGetReactionDetail(msgId, reaction, cursor, pageSize, new EMValueWrapperCallBack<EMCursorResult<EMMessageReaction>>(result, channelName) {
            @Override
            public void onSuccess(EMCursorResult<EMMessageReaction> object) {
                updateObject(CursorResultHelper.toJson(object));
            }
        });
    }

    // 5.3.0
    private void addReactionV2(JSONObject params, String channelName, Result result) throws JSONException {
        String messageId = params.optString("messageId");
        JSONObject inputJson = params.optJSONObject("input");
        EMReactionInputV2 input = new EMReactionInputV2(inputJson != null ? inputJson.optString("reaction") : "");
        if (inputJson != null) {
            if (inputJson.has("score") && !inputJson.isNull("score")) {
                input.setScore(inputJson.optInt("score", 1));
            }
            if (inputJson.has("ext") && !inputJson.isNull("ext")) {
                input.setExt(inputJson.optString("ext"));
            }
        }
        EMAddReactionOptionV2 option = null;
        JSONObject optionJson = params.optJSONObject("option");
        if (optionJson != null) {
            option = new EMAddReactionOptionV2();
            if (optionJson.has("enforceUnique")) {
                option.setEnforceUnique(optionJson.optBoolean("enforceUnique", false));
            }
            if (optionJson.has("offlinePush")) {
                option.setOfflinePush(optionJson.optBoolean("offlinePush", false));
            }
        }
        EMClient.getInstance().chatManager().asyncAddReactionV2(messageId, input, option,
                new EMWrapperCallBack(result, channelName, null));
    }

    private void updateReactionV2(JSONObject params, String channelName, Result result) throws JSONException {
        String messageId = params.optString("messageId");
        JSONObject updateJson = params.optJSONObject("update");
        EMReactionUpdateV2 update = new EMReactionUpdateV2(updateJson != null ? updateJson.optString("reaction") : "");
        if (updateJson != null) {
            if (updateJson.has("score") && !updateJson.isNull("score")) {
                update.setScore(updateJson.optInt("score"));
            }
            if (updateJson.has("ext") && !updateJson.isNull("ext")) {
                update.setExt(updateJson.optString("ext"));
            }
        }
        EMClient.getInstance().chatManager().asyncUpdateReactionV2(messageId, update,
                new EMValueWrapperCallBack<EMMessageReactionDetailV2>(result, channelName) {
                    @Override
                    public void onSuccess(EMMessageReactionDetailV2 object) {
                        updateObject(object == null ? null : MessageReactionDetailV2Helper.toJson(object));
                    }
                });
    }

    private void removeReactionV2(JSONObject params, String channelName, Result result) throws JSONException {
        String messageId = params.optString("messageId");
        String reaction = params.optString("reaction");
        EMClient.getInstance().chatManager().asyncRemoveReactionV2(messageId, reaction,
                new EMValueWrapperCallBack<EMMessageReactionDetailV2>(result, channelName) {
                    @Override
                    public void onSuccess(EMMessageReactionDetailV2 object) {
                        updateObject(object == null ? null : MessageReactionDetailV2Helper.toJson(object));
                    }
                });
    }

    private void getReactionListV2(JSONObject params, String channelName, Result result) throws JSONException {
        List<String> messageIds = new ArrayList<>();
        JSONArray ja = params.optJSONArray("messageIds");
        if (ja != null) {
            for (int i = 0; i < ja.length(); i++) {
                messageIds.add(ja.optString(i));
            }
        }
        EMClient.getInstance().chatManager().asyncGetReactionListV2(messageIds,
                new EMValueWrapperCallBack<Map<String, EMFetchReactionResultV2>>(result, channelName) {
                    @Override
                    public void onSuccess(Map<String, EMFetchReactionResultV2> object) {
                        HashMap<String, Map<String, Object>> map = new HashMap<>();
                        if (object != null) {
                            for (Map.Entry<String, EMFetchReactionResultV2> entry : object.entrySet()) {
                                if (entry.getValue() != null) {
                                    map.put(entry.getKey(), FetchReactionResultV2Helper.toJson(entry.getValue()));
                                }
                            }
                        }
                        updateObject(map);
                    }
                });
    }

    private void getReactionLatestUsersV2(JSONObject params, String channelName, Result result) throws JSONException {
        List<String> messageIds = new ArrayList<>();
        JSONArray ja = params.optJSONArray("messageIds");
        if (ja != null) {
            for (int i = 0; i < ja.length(); i++) {
                messageIds.add(ja.optString(i));
            }
        }
        EMClient.getInstance().chatManager().asyncGetReactionLatestUsersV2(messageIds,
                new EMValueWrapperCallBack<Map<String, EMFetchReactionLatestUsersResultV2>>(result, channelName) {
                    @Override
                    public void onSuccess(Map<String, EMFetchReactionLatestUsersResultV2> object) {
                        HashMap<String, Map<String, Object>> map = new HashMap<>();
                        if (object != null) {
                            for (Map.Entry<String, EMFetchReactionLatestUsersResultV2> entry : object.entrySet()) {
                                if (entry.getValue() != null) {
                                    map.put(entry.getKey(),
                                            FetchReactionLatestUsersResultV2Helper.toJson(entry.getValue()));
                                }
                            }
                        }
                        updateObject(map);
                    }
                });
    }

    private void getReactionDetailV2(JSONObject params, String channelName, Result result) throws JSONException {
        String messageId = params.optString("messageId");
        String reaction = null;
        if (params.has("reaction") && !params.isNull("reaction")) {
            reaction = params.optString("reaction");
        }
        String cursor = null;
        if (params.has("cursor") && !params.isNull("cursor")) {
            cursor = params.optString("cursor");
        }
        int pageSize = params.optInt("pageSize", 20);
        EMClient.getInstance().chatManager().asyncGetReactionDetailV2(messageId, reaction, cursor, pageSize,
                new EMValueWrapperCallBack<EMCursorResult<EMMessageReactionDetailV2>>(result, channelName) {
                    @Override
                    public void onSuccess(EMCursorResult<EMMessageReactionDetailV2> object) {
                        if (object == null) {
                            Map<String, Object> data = new HashMap<>();
                            data.put("cursor", "");
                            data.put("list", new ArrayList<>());
                            updateObject(data);
                            return;
                        }
                        updateObject(CursorResultHelper.toJson(object));
                    }
                });
    }

    private void getLocalReactionSummaryV2(JSONObject params, String channelName, Result result) throws JSONException {
        String messageId = params.optString("messageId");
        EMMessageReactionSummaryV2 summary =
                EMClient.getInstance().chatManager().getLocalReactionSummaryV2(messageId);
        onSuccess(result, channelName, summary == null ? null : MessageReactionSummaryV2Helper.toJson(summary));
    }

    private void getLocalOwnReactionsV2(JSONObject params, String channelName, Result result) throws JSONException {
        String messageId = params.optString("messageId");
        List<String> reactions = EMClient.getInstance().chatManager().getLocalOwnReactionsV2(messageId);
        onSuccess(result, channelName, reactions);
    }

    private void getOwnReactionStateV2(JSONObject params, String channelName, Result result) throws JSONException {
        String messageId = params.optString("messageId");
        String reaction = params.optString("reaction");
        EMOwnReactionStateV2 state =
                EMClient.getInstance().chatManager().getOwnReactionStateV2(messageId, reaction);
        onSuccess(result, channelName, state == null ? EMOwnReactionStateV2.UNKNOWN.ordinal() : state.ordinal());
    }

    private void pinConversation(JSONObject params, String channelName, Result result) throws JSONException {
        String convId = params.optString("convId");
        boolean isPinned = params.optBoolean("isPinned", false);
        EMClient.getInstance().chatManager().asyncPinConversation(convId, isPinned, new EMWrapperCallBack(result, channelName, null));
    }

    private void modifyMessage(JSONObject params, String channelName, Result result) throws JSONException {
        String msgId = params.optString("msgId");
        EMMessageBody body = (params.has("msgBody") && !params.isNull("msgBody"))
                ? MessageBodyHelper.fromJson(params.optJSONObject("msgBody"))
                : null;
        Map<String, Object> ext = null;
        if(params.has("attributes") && !params.isNull("attributes")) {
            ext = new HashMap<>();
            JSONObject data = params.getJSONObject("attributes");
            Iterator iterator = data.keys();
            while (iterator.hasNext()) {
                String key = iterator.next().toString();
                ext.put(key, data.get(key));
            }
        }

        EMClient.getInstance().chatManager().asyncModifyMessage(msgId, body, ext, new EMValueWrapperCallBack<EMMessage>(result, channelName) {
            @Override
            public void onSuccess(EMMessage object) {
                updateObject(MessageHelper.toJson(object));
            }
        });
    }
    private void downloadAndParseCombineMessage(JSONObject params, String channelName, Result result) throws JSONException {
        EMMessage msg =  MessageHelper.fromJson(params.optJSONObject("message"));
        EMClient.getInstance().chatManager().downloadAndParseCombineMessage(msg, new EMValueWrapperCallBack<List<EMMessage>>(result, channelName){
            @Override
            public void onSuccess(List<EMMessage> msgList) {
                List<Map> messages = new ArrayList<>();
                for(EMMessage msg: msgList) {
                    messages.add(MessageHelper.toJson(msg));
                }
                updateObject(messages);
            }
        });
    }

    // 450
    private void addRemoteAndLocalConversationsMark(JSONObject params, String channelName, Result result) throws JSONException {
        JSONArray jsonArray = params.getJSONArray("convIds");
        ArrayList<String> convIds = new ArrayList<>();
        for (int i = 0; i < jsonArray.length(); i++) {
            convIds.add((String) jsonArray.get(i));
        }
        EMConversation.EMMarkType mark = EMConversation.EMMarkType.values()[params.getInt("mark")];
        EMClient.getInstance().chatManager().asyncAddConversationMark(convIds,mark,  new EMWrapperCallBack(result, channelName, null));
    }

    private void deleteRemoteAndLocalConversationsMark(JSONObject params, String channelName, Result result) throws JSONException {
        JSONArray jsonArray = params.getJSONArray("convIds");
        ArrayList<String> convIds = new ArrayList<>();
        for (int i = 0; i < jsonArray.length(); i++) {
            convIds.add((String) jsonArray.get(i));
        }
        EMConversation.EMMarkType mark = EMConversation.EMMarkType.values()[params.getInt("mark")];
        EMClient.getInstance().chatManager().asyncRemoveConversationMark(convIds,mark,  new EMWrapperCallBack(result, channelName, null));
    }

    private void deleteAllMessageAndConversation(JSONObject params, String channelName, Result result) throws JSONException {
        boolean clearServerData = params.getBoolean("clearServerData");
        EMClient.getInstance().chatManager().asyncDeleteAllMsgsAndConversations(clearServerData, new EMWrapperCallBack(result, channelName,null));
    }

    private void pinMessage(JSONObject params, String channelName, Result result) throws JSONException {
        String msgId = params.getString("msgId");
        EMClient.getInstance().chatManager().asyncPinMessage(msgId, new EMWrapperCallBack(result, channelName, null));
    }

    private void unpinMessage(JSONObject params, String channelName, Result result) throws JSONException {
        String msgId = params.getString("msgId");
        EMClient.getInstance().chatManager().asyncUnPinMessage(msgId, new EMWrapperCallBack(result, channelName, null));
    }

    private void fetchPinnedMessages(JSONObject params, String channelName, Result result) throws JSONException {
        String convId = params.getString("convId");
        EMClient.getInstance().chatManager().asyncGetPinnedMessagesFromServer(convId, new EMValueWrapperCallBack<List<EMMessage>>(result, channelName){
            @Override
            public void onSuccess(List<EMMessage> msgList) {
                List<Map> messages = new ArrayList<>();
                for(EMMessage msg: msgList) {
                    messages.add(MessageHelper.toJson(msg));
                }
                updateObject(messages);
            }
        });
    }
    @Override
    public void unRegisterEaseListener() {
        EMClient.getInstance().chatManager().removeMessageListener(messageListener);
        EMClient.getInstance().chatManager().removeConversationListener(conversationListener);
    }

    private void registerEaseListener() {

        if (messageListener != null) {
            EMClient.getInstance().chatManager().removeMessageListener(messageListener);
        }

        messageListener = new EMMessageListener() {
            @Override
            public void onMessageReceived(List<EMMessage> messages) {
                ArrayList<Map<String, Object>> msgList = new ArrayList<>();
                for (EMMessage message : messages) {
                    msgList.add(MessageHelper.toJson(message));
                }
                post(() -> channel.invokeMethod(MethodKey.onMessagesReceived, msgList));
            }

            @Override
            public void onStreamMessageReceived(List<EMMessage> messages) {
                ArrayList<Map<String, Object>> msgList = new ArrayList<>();
                for (EMMessage message : messages) {
                    msgList.add(MessageHelper.toJson(message));
                }
                post(() -> channel.invokeMethod(MethodKey.onStreamMessagesReceived, msgList));
            }

            @Override
            public void onCmdMessageReceived(List<EMMessage> messages) {
                ArrayList<Map<String, Object>> msgList = new ArrayList<>();
                for (EMMessage message : messages) {
                    msgList.add(MessageHelper.toJson(message));
                }
                post(() -> channel.invokeMethod(MethodKey.onCmdMessagesReceived, msgList));
            }

            @Override
            public void onMessageReadReceipts(List<EMMessageReadReceipt> receipts) {
                List<Map<String, Object>> receiptList = new ArrayList<>();
                for (EMMessageReadReceipt receipt : receipts) {
                    receiptList.add(MessageReadReceiptHelper.toJson(receipt));
                }
                Map<String, Object> data = new HashMap<>();
                data.put("receipts", receiptList);
                post(() -> channel.invokeMethod(MethodKey.onMessageReadReceipts, data));
            }

            @Override
            public void onMessageRecalledWithExt(List<EMRecallMessageInfo> recallMessageInfo) {
                ArrayList<Map<String, Object>> infoList = new ArrayList<>();
                for (EMRecallMessageInfo info : recallMessageInfo) {
                    infoList.add(RecallMessageInfoHelper.toJson(info));
                }
                post(() -> channel.invokeMethod(MethodKey.onMessagesRecalledInfo, infoList));
            }

            @Override
            public void onMessageDelivered(List<EMMessage> messages) {
                ArrayList<Map<String, Object>> msgList = new ArrayList<>();
                for (EMMessage message : messages) {
                    msgList.add(MessageHelper.toJson(message));
                }
                post(() -> channel.invokeMethod(MethodKey.onMessagesDelivered, msgList));
            }

            @Override
            public void onReactionChanged(List<EMMessageReactionChange> messageReactionChangeList) {
                ArrayList<Map<String, Object>> list = new ArrayList<>();
                for (EMMessageReactionChange change : messageReactionChangeList) {
                    list.add(MessageReactionChangeHelper.toJson(change));
                }
                post(() -> channel.invokeMethod(MethodKey.onMessageReactionDidChange, list));
            }

            @Override
            public void onReactionChangedV2(List<EMMessageReactionChangeV2> changes) {
                ArrayList<Map<String, Object>> list = new ArrayList<>();
                for (EMMessageReactionChangeV2 change : changes) {
                    list.add(MessageReactionChangeV2Helper.toJson(change));
                }
                post(() -> channel.invokeMethod(MethodKey.onReactionChangedV2, list));
            }

            @Override
            public void onMessageContentChanged(EMMessage messageModified, String operatorId, long operationTime) {
                 Map msgMap = MessageHelper.toJson(messageModified);
                Map<String, Object> map = new HashMap<>();
                 map.put("message", msgMap);
                 map.put("operator", operatorId);
                 map.put("operationTime", operationTime);
                post(() -> channel.invokeMethod(MethodKey.onMessageContentChanged, map));
            }

            @Override
            public void onMessagePinChanged(String messageId, String conversationId, EMMessagePinInfo.PinOperation pinOperation, EMMessagePinInfo pinInfo) {
                Map<String, Object> map = new HashMap<>();
                map.put("msgId", messageId);
                map.put("convId", conversationId);
                map.put("pinOperation", pinOperation.ordinal());
                map.put("pinInfo", MessagePinInfoHelper.toJson(pinInfo));
                post(() -> channel.invokeMethod(MethodKey.onMessagePinChanged, map));
            }
        };

        if (conversationListener != null) {
            EMClient.getInstance().chatManager().removeConversationListener(conversationListener);
        }
        conversationListener = new EMConversationListener() {

            @Override
            public void onConversationUpdate() {
                Map<String, Object> data = new HashMap<>();
                post(() -> channel.invokeMethod(MethodKey.onConversationUpdate, data));
            }

        };

        EMClient.getInstance().chatManager().addMessageListener(messageListener);
        EMClient.getInstance().chatManager().addConversationListener(conversationListener);
    }

    // 481
    private void searchMsgByOptions(JSONObject params, String channelName, Result result) throws JSONException {

        JSONArray ja = params.getJSONArray("types");
        Set<EMMessage.Type> types = new HashSet<>();
        for (int i = 0; i < ja.length(); i++) {
            int iType = ja.getInt(i);
            types.add(EnumTools.messageBodyTypeFromInt(iType));
        }
        long ts = params.getLong("ts");
        int count = params.getInt("count");
        String from = params.optString("from");
        EMConversation.EMSearchDirection direction = null;
        if(params.has("direction")) {
            direction = EnumTools.searchDirectionFromInt(params.getInt("direction"));
        }
        List<EMMessage> msgList = EMClient.getInstance().chatManager().searchMsgFromDB(types, ts, count, from, direction);
        List<Map> messages = new ArrayList<>();
        for(EMMessage msg: msgList) {
            messages.add(MessageHelper.toJson(msg));
        }
        onSuccess(result, channelName, messages);
    }

    // 4.10
    private void getMessageCount(JSONObject params, String channelName, Result result) throws JSONException {
        EMClient.getInstance().chatManager().asyncGetMessageCount(new EMValueWrapperCallBack<Integer>(result, channelName){
            @Override
            public void onSuccess(Integer object) {
                updateObject(object);
            }
        } );
    }

    // 4.15.2
    private void loadConversationMessagesWithKeyword(JSONObject params, String channelName, Result result) throws JSONException {
        String keyword = null;
        if (params.has("keyword") && !params.isNull("keyword")) {
            keyword = params.getString("keyword");
        }
        long timestamp = params.getLong("timestamp");
        String sender = null;
        if (params.has("sender") && !params.isNull("sender")) {
            sender = params.getString("sender");
        }
        EMConversation.EMSearchDirection direction = EnumTools.searchDirectionFromInt(params.getInt("direction"));
        EMConversation.EMMessageSearchScope scope = EMConversation.EMMessageSearchScope.values()[params.getInt("scope")];

        EMClient.getInstance().chatManager().asyncLoadConversationMessagesWithKeyword(
            keyword, 
            timestamp, 
            sender, 
            direction, 
            scope,
            new EMValueWrapperCallBack<Map<String, List<String>>>(result, channelName) {
                @Override
                public void onSuccess(Map<String, List<String>> object) {
                    Map<String, Object> resultMap = new HashMap<>();
                    for (Map.Entry<String, List<String>> entry : object.entrySet()) {
                        resultMap.put(entry.getKey(), entry.getValue());
                    }
                    updateObject(resultMap);
                }
            }
        );
    }

    private void loadMessagesWithIds(JSONObject params, String channelName, Result result) throws JSONException {
        JSONArray jsonArray = params.getJSONArray("messageIds");
        ArrayList<String> messageIds = new ArrayList<>();
        for (int i = 0; i < jsonArray.length(); i++) {
            messageIds.add(jsonArray.getString(i));
        }
        String conversationId = params.getString("conversationId");

        EMClient.getInstance().chatManager().asyncLoadMessages(messageIds, conversationId, new EMValueWrapperCallBack<List<EMMessage>>(result, channelName) {
            @Override
            public void onSuccess(List<EMMessage> object) {
                List<Map> messages = new ArrayList<>();
                for (EMMessage msg : object) {
                    messages.add(MessageHelper.toJson(msg));
                }
                updateObject(messages);
            }
        });
    }

    // 4.24.0
    private void searchMessagesFromServer(JSONObject params, String channelName, Result result) throws JSONException {
        JSONObject optionJson = params.getJSONObject("option");
        EMMessageSearchOption option = new EMMessageSearchOption();
        if (optionJson.has("keywordList") && !optionJson.isNull("keywordList")) {
            List<String> keywordList = new ArrayList<>();
            JSONArray ja = optionJson.getJSONArray("keywordList");
            for (int i = 0; i < ja.length(); i++) {
                keywordList.add(ja.getString(i));
            }
            option.setKeywordList(keywordList);
        }
        if (optionJson.has("keywordMatchType")) {
            option.setKeywordMatchType(EMKeywordListMatchType.values()[optionJson.getInt("keywordMatchType")]);
        }
        if (optionJson.has("conversationId") && !optionJson.isNull("conversationId")) {
            option.setConversationId(optionJson.getString("conversationId"));
        }
        if (optionJson.has("msgTypes") && !optionJson.isNull("msgTypes")) {
            List<EMMessage.Type> msgTypes = new ArrayList<>();
            JSONArray ja = optionJson.getJSONArray("msgTypes");
            for (int i = 0; i < ja.length(); i++) {
                msgTypes.add(EMMessage.Type.values()[ja.getInt(i)]);
            }
            option.setMsgTypes(msgTypes);
        }
        if (optionJson.has("startTime") && !optionJson.isNull("startTime")
                && optionJson.has("endTime") && !optionJson.isNull("endTime")) {
            option.setStartTime(optionJson.getLong("startTime"));
            option.setEndTime(optionJson.getLong("endTime"));
        }
        if (optionJson.has("searchScope")) {
            option.setSearchScope(EMConversation.EMMessageSearchScope.values()[optionJson.getInt("searchScope")]);
        }
        int pageSize = params.getInt("pageSize");
        int pageNum = params.getInt("pageNum");

        EMClient.getInstance().chatManager().asyncSearchMessagesFromServer(option, pageSize, pageNum,
            new EMValueWrapperCallBack<EMPageResult<EMSearchServerMessageResult>>(result, channelName) {
                @Override
                public void onSuccess(EMPageResult<EMSearchServerMessageResult> object) {
                    updateObject(PageResultHelper.toJson(object));
                }
            });
    }

    // 4.22.0
    private void downloadBigImage(JSONObject params, String channelName, Result result) throws JSONException {
        EMMessage tempMsg = MessageHelper.fromJson(params.getJSONObject("message"));
        final EMMessage msg = EMClient.getInstance().chatManager().getMessage(tempMsg.getMsgId());
        msg.setMessageStatusCallback(new EMWrapperCallBack(result, channelName, null) {
            @Override
            public void onSuccess() {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.SUCCESSED, msg, false));
                    map.put("localId", msg.getMsgId());
                    messageChannel.invokeMethod(MethodKey.onMessageSuccess, map);
                });
            }

            @Override
            public void onProgress(int progress, String status) {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("progress", progress);
                    map.put("localId", msg.getMsgId());
                    messageChannel.invokeMethod(MethodKey.onMessageProgressUpdate, map);
                });
            }

            @Override
            public void onError(int code, String desc) {
                Map<String, Object> data = new HashMap<>();
                data.put("code", code);
                data.put("description", desc);
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.FAILED, msg, false));
                    map.put("localId", msg.getMsgId());
                    map.put("error", data);
                    messageChannel.invokeMethod(MethodKey.onMessageError, map);
                });
            }
        });
        asyncRunnable(() -> {
            EMClient.getInstance().chatManager().downloadBigImage(msg, null);
            onSuccess(result, channelName, updateDownloadStatus(EMFileMessageBody.EMDownloadStatus.DOWNLOADING, msg, false));
        });
    }

    // 4.22.0
    private void voiceMessageToText(JSONObject params, String channelName, Result result) throws JSONException {
        EMMessage tempMsg = MessageHelper.fromJson(params.getJSONObject("message"));
        final EMMessage msg = EMClient.getInstance().chatManager().getMessage(tempMsg.getMsgId());
        EMClient.getInstance().chatManager().voiceMessageToText(msg, new EMValueWrapperCallBack<String>(result, channelName) {
            @Override
            public void onSuccess(String object) {
                Map<String, Object> map = new HashMap<>();
                map.put("text", object);
                updateObject(map);
            }
        });
    }

    // 4.22.0
    private void voiceFileToText(JSONObject params, String channelName, Result result) throws JSONException {
        String filePath = params.getString("filePath");
        EMAudioParams audioParams = null;
        if (params.has("voiceParam") && !params.isNull("voiceParam")) {
            JSONObject voiceParam = params.getJSONObject("voiceParam");
            audioParams = new EMAudioParams();
            String format = voiceParam.optString("format");
            if ("pcm".equalsIgnoreCase(format)) {
                audioParams.setFormat(EMAudioParams.AudioFormat.PCM);
            } else if ("mp3".equalsIgnoreCase(format)) {
                audioParams.setFormat(EMAudioParams.AudioFormat.MP3);
            } else if ("amr".equalsIgnoreCase(format)) {
                audioParams.setFormat(EMAudioParams.AudioFormat.AMR);
            }
            audioParams.setSampleRate(voiceParam.optInt("sampleRate"));
            audioParams.setBitsPerSample(voiceParam.optInt("bitsPerSample"));
            audioParams.setChannels(voiceParam.optInt("channels"));
        }
        EMClient.getInstance().chatManager().voiceFileToText(filePath, audioParams, new EMValueWrapperCallBack<String>(result, channelName) {
            @Override
            public void onSuccess(String object) {
                Map<String, Object> map = new HashMap<>();
                map.put("text", object);
                updateObject(map);
            }
        });
    }

}
