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

import java.util.Collections;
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
            } else if (MethodKey.ackMessageRead.equals(call.method)) {
                ackMessageRead(params, call.method, result);
            } else if (MethodKey.ackGroupMessageRead.equals(call.method)) {
                ackGroupMessageRead(params, call.method, result);
            } else if (MethodKey.ackConversationRead.equals(call.method)) {
                ackConversationRead(params, call.method, result);
            } else if (MethodKey.recallMessage.equals(call.method)) {
                recallMessage(params, call.method, result);
            } else if (MethodKey.getConversation.equals(call.method)) {
                getConversation(params, call.method, result);
            } else if (MethodKey.getThreadConversation.equals(call.method)) {
                getThreadConversation(params, call.method, result);
            } else if (MethodKey.markAllChatMsgAsRead.equals(call.method)) {
                markAllChatMsgAsRead(params, call.method, result);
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
            } else if (MethodKey.getConversationsFromServer.equals(call.method)) {
                getConversationsFromServer(params, call.method, result);
            } else if (MethodKey.deleteConversation.equals(call.method)) {
                deleteConversation(params, call.method, result);
            } else if (MethodKey.fetchHistoryMessages.equals(call.method)) {
                fetchHistoryMessages(params, call.method, result);
            } else if (MethodKey.fetchHistoryMessagesByOptions.equals(call.method)) {
                fetchHistoryMessagesByOptions(params, call.method, result);
            } else if (MethodKey.searchChatMsgFromDB.equals(call.method)) {
                searchChatMsgFromDB(params, call.method, result);
            } else if (MethodKey.getMessage.equals(call.method)) {
                getMessage(params, call.method, result);
            } else if (MethodKey.asyncFetchGroupAcks.equals(call.method)){
                asyncFetchGroupMessageAckFromServer(params, call.method, result);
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
            } else if (MethodKey.fetchReactionDetailBatch.equals(call.method)) {
                fetchReactionDetailBatch(params, call.method, result);
            } else if (MethodKey.fetchReactionDetail.equals(call.method)) {
                fetchReactionDetail(params, call.method, result);
            } else if (MethodKey.reportMessage.equals(call.method)) {
                reportMessage(params, call.method, result);
            } else if (MethodKey.fetchConversationsFromServerWithPage.equals(call.method)) {
                getConversationsFromServerWithPage(params, call.method, result);
            } else if (MethodKey.removeMessagesFromServerWithMsgIds.equals(call.method)) {
                removeMessagesFromServerWithMsgIds(params, call.method, result);
            } else if (MethodKey.removeMessagesFromServerWithTs.equals(call.method)) {
                removeMessagesFromServerWithTs(params, call.method, result);
            } else if (MethodKey.getConversationsFromServerWithCursor.equals(call.method)) {
                getConversationsFromServerWithCursor(params, call.method, result);
            } else if (MethodKey.getPinnedConversationsFromServerWithCursor.equals(call.method)) {
                getPinnedConversationsFromServerWithCursor(params, call.method, result);
            } else if (MethodKey.getConversationsFromDBWithCursor.equals(call.method)) {
                getConversationsFromDBWithCursor(params, call.method, result);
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
            else if (MethodKey.fetchConversationsByOptions.equals(call.method)) {
                fetchConversationsByOptions(params, call.method, result);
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
        } catch (JSONException ignored) {
            super.onMethodCall(call, result);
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
                    map.put("message", MessageHelper.toJson(msg, params));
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
                    map.put("message", MessageHelper.toJson(msg, params));
                    map.put("localId", localId);
                    map.put("error", data);
                    messageChannel.invokeMethod(MethodKey.onMessageError, map);
                });
            }
        });
        asyncRunnable(() -> {
            EMClient.getInstance().chatManager().sendMessage(msg);
            onSuccess(result, channelName, MessageHelper.toJson(msg, params));
        });
    }

    private void resendMessage(JSONObject params, String channelName, Result result) throws JSONException {
        EMMessage tempMsg = MessageHelper.fromJson(params);
        EMMessage msg = EMClient.getInstance().chatManager().getMessage(tempMsg.getMsgId());
        if (msg == null) {
            msg = tempMsg;
        } else {
            MessageHelper.applyControls(msg, params);
        }
        msg.setStatus(EMMessage.Status.CREATE);
        EMMessage finalMsg = msg;
        final String localId = finalMsg.getMsgId();
        finalMsg.setMessageStatusCallback(new EMWrapperCallBack(result, channelName, null) {
            @Override
            public void onSuccess() {
                post(() -> {
                    Map<String, Object> map = new HashMap<>();
                    map.put("message", MessageHelper.toJson(finalMsg, params));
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
                    map.put("message", MessageHelper.toJson(finalMsg, params));
                    map.put("localId", localId);
                    map.put("error", data);
                    messageChannel.invokeMethod(MethodKey.onMessageError, map);
                });
            }
        });
        EMClient.getInstance().chatManager().sendMessage(msg);
        asyncRunnable(() -> onSuccess(result, channelName, MessageHelper.toJson(finalMsg, params)));
    }

    private void ackMessageRead(JSONObject params, String channelName, Result result) throws JSONException {
        String msgId = params.getString("msgId");
        String to = params.getString("to");

        asyncRunnable(() -> {
            try {
                EMClient.getInstance().chatManager().ackMessageRead(to, msgId);
                onSuccess(result, channelName, true);
            } catch (HyphenateException e) {
                onError(result, e);
            }
        });
    }

    private void ackGroupMessageRead(JSONObject params, String channelName, Result result) throws JSONException {
        String msgId = params.getString("msgId");
        String to = params.getString("group_id");
        String content = null;
        if(params.has("content")) {
            content = params.getString("content");
        }
        String finalContent = content;
        asyncRunnable(()->{
            try {
                EMClient.getInstance().chatManager().ackGroupMessageRead(to, msgId, finalContent);
                onSuccess(result, channelName, true);
            } catch (HyphenateException e) {
                onError(result, e);
            }
        });
    }

    private void ackConversationRead(JSONObject params, String channelName, Result result) throws JSONException {
        String conversationId = params.getString("convId");
        asyncRunnable(() -> {
            try {
                EMClient.getInstance().chatManager().ackConversationRead(conversationId);
                onSuccess(result, channelName, true);
            } catch (HyphenateException e) {
                onError(result, e);
            }
        });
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

    private void markAllChatMsgAsRead(JSONObject params, String channelName, Result result) throws JSONException {
        asyncRunnable(() -> {
            boolean ret = EMClient.getInstance().chatManager().markAllConversationsAsRead();
            onSuccess(result, channelName, ret);
        });
    }

    private void getUnreadMessageCount(JSONObject params, String channelName, Result result) throws JSONException {
        asyncRunnable(() -> {
            int count = EMClient.getInstance().chatManager().getUnreadMessageCount();
            onSuccess(result, channelName, count);
        });
    }

    private void getConversationsFromServerWithPage(JSONObject params, String channelName, Result result) throws JSONException {
        int pageNum = params.getInt("pageNum");
        int pageSize = params.getInt("pageSize");
        EMValueWrapperCallBack<Map<String, EMConversation>> callBack = new EMValueWrapperCallBack<Map<String, EMConversation>>(result,
                channelName) {
            @Override
            public void onSuccess(Map<String, EMConversation> object) {
                ArrayList<EMConversation>list = new ArrayList<>(object.values());
                asyncRunnable(() -> {
                    boolean retry;
                    List<Map> conversations = new ArrayList<>();
                    do{
                        try{
                            retry = false;
                            Collections.sort(list, (o1, o2) -> {
                                if (o1 == null && o2 == null) {
                                    return 0;
                                }
                                if (o1.getLastMessage() == null) {
                                    return 1;
                                }

                                if (o2.getLastMessage() == null) {
                                    return -1;
                                }

                                if (o1.getLastMessage().getMsgTime() == o2.getLastMessage().getMsgTime()) {
                                    return 0;
                                }

                                return o2.getLastMessage().getMsgTime() - o1.getLastMessage().getMsgTime() > 0 ? 1 : -1;
                            });
                            for (EMConversation conversation : list) {
                                conversations.add(ConversationHelper.toJson(conversation));
                            }

                        }catch(IllegalArgumentException e) {
                            retry = true;
                        }
                    }while (retry);
                    updateObject(conversations);
                });
            }
        };
        EMClient.getInstance().chatManager().asyncFetchConversationsFromServer(pageNum, pageSize, callBack);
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
            EMClient.getInstance().chatManager().downloadAttachment(msg);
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
            EMClient.getInstance().chatManager().downloadThumbnail(msg);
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
            EMClient.getInstance().chatManager().downloadAttachment(msg);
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
            EMClient.getInstance().chatManager().downloadThumbnail(msg);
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
        asyncHeavyWorkRunnable(()->{
            if (EMClient.getInstance().getCurrentUser() == null || EMClient.getInstance().getCurrentUser().isEmpty()) {
                onSuccess(result, channelName, new ArrayList<>());
                return;
            }
            List<EMConversation> list = EMClient.getInstance().chatManager().getAllConversationsBySort();
            List<Map> conversations = new ArrayList<>();
            for (EMConversation conversation : list) {
                conversations.add(ConversationHelper.toJson(conversation));
            }
            onSuccess(result, channelName, conversations);
        });
    }

    private void getConversationsFromServer(JSONObject params, String channelName, Result result) throws JSONException {
        asyncRunnable(() -> {
            try {
                List<EMConversation> list = new ArrayList<>(
                        EMClient.getInstance().chatManager().fetchConversationsFromServer().values());
                Collections.sort(list, (o1, o2) -> {
                    if (o1.getLastMessage() == null) {
                        return 1;
                    }

                    if (o2.getLastMessage() == null) {
                        return -1;
                    }

                    if (o1.getLastMessage().getMsgTime() == o2.getLastMessage().getMsgTime()) {
                        return 0;
                    }

                    return o2.getLastMessage().getMsgTime() - o1.getLastMessage().getMsgTime() > 0 ? 1 : -1;
                });
                List<Map> conversations = new ArrayList<>();
                for (EMConversation conversation : list) {
                    conversations.add(ConversationHelper.toJson(conversation));
                }
                onSuccess(result, channelName, conversations);
            } catch (HyphenateException e) {
                onError(result, e);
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

    private void fetchHistoryMessages(JSONObject params, String channelName, Result result) throws JSONException {
        String conId = params.getString("convId");
        EMConversationType type = EnumTools.conversationTypeFromInt(params.getInt("type"));
        int pageSize = params.getInt("pageSize");
        String startMsgId = params.getString("startMsgId");
        EMSearchDirection direction = EnumTools.searchDirectionFromInt(params.optInt("direction"));
        asyncRunnable(() -> {
            try {
                EMCursorResult<EMMessage> cursorResult = EMClient.getInstance().chatManager().fetchHistoryMessages(conId,
                        type, pageSize, startMsgId, direction);
                onSuccess(result, channelName, CursorResultHelper.toJson(cursorResult));
            } catch (HyphenateException e) {
                onError(result, e);
            }
        });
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


    private void asyncFetchGroupMessageAckFromServer(JSONObject params, String channelName, Result result) throws JSONException {
        String msgId = params.getString("msgId");
        String ackId = null;
        if (params.has("ack_id")){
            ackId = params.getString("ack_id");
        }
        int pageSize = params.getInt("pageSize");

        EMValueWrapperCallBack<EMCursorResult<EMGroupReadAck>> callBack = new EMValueWrapperCallBack<EMCursorResult<EMGroupReadAck>>(result,
                channelName) {
            @Override
            public void onSuccess(EMCursorResult<EMGroupReadAck> result) {
                updateObject(CursorResultHelper.toJson(result));
            }
        };

        EMClient.getInstance().chatManager().asyncFetchGroupReadAcks(msgId, pageSize, ackId, callBack);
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

    // 4.27.0
    private void fetchReactionDetailBatch(JSONObject params, String channelName, Result result) {
        Object msgId = params.opt("msgId");
        Object limit = params.opt("limit");
        if (!(msgId instanceof String) || ((String) msgId).matches("[\\p{Z}\\t-\\r\\u0085\\uFEFF]*")
                || !(limit instanceof Integer) || (int) limit < 1 || (int) limit > 50) {
            onError(result, new HyphenateException(EMError.INVALID_PARAM, "Invalid message ID or limit."));
            return;
        }
        EMClient.getInstance().chatManager().asyncGetReactionDetailBatch((String) msgId, (int) limit,
                new EMValueWrapperCallBack<List<EMMessageReaction>>(result, channelName) {
                    @Override
                    public void onSuccess(List<EMMessageReaction> reactions) {
                        if (reactions == null) {
                            onError(EMError.GENERAL_ERROR, "Missing reaction list.");
                            return;
                        }
                        List<Map<String, Object>> list = new ArrayList<>();
                        for (EMMessageReaction reaction : reactions) {
                            list.add(MessageReactionHelper.toJson(reaction));
                        }
                        updateObject(list);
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

    private void reportMessage(JSONObject params, String channelName, Result result) throws JSONException {
        String msgId = params.getString("msgId");
        String tag = params.getString("tag");
        String reason = params.getString("reason");
        EMClient.getInstance().chatManager().asyncReportMessage(msgId, tag, reason, new EMWrapperCallBack(result, channelName, true));
    }

    private void getConversationsFromServerWithCursor(JSONObject params, String channelName, Result result) throws JSONException {
        String cursor = params.optString("cursor");
        int pageSize = params.optInt("pageSize");
        EMClient.getInstance().chatManager().asyncFetchConversationsFromServer(pageSize, cursor, new EMValueWrapperCallBack<EMCursorResult<EMConversation>>(result, channelName){
            @Override
            public void onSuccess(EMCursorResult<EMConversation> object) {
                super.updateObject(CursorResultHelper.toJson(object));
            }
        });
    }
    private void getPinnedConversationsFromServerWithCursor(JSONObject params, String channelName, Result result) throws JSONException {
        String cursor = params.optString("cursor");
        int pageSize = params.optInt("pageSize");
        EMClient.getInstance().chatManager().asyncFetchPinnedConversationsFromServer(pageSize, cursor, new EMValueWrapperCallBack<EMCursorResult<EMConversation>>(result, channelName){
            @Override
            public void onSuccess(EMCursorResult<EMConversation> object) {
                super.updateObject(CursorResultHelper.toJson(object));
            }
        });
    }
    // 4.25.0
    private void getConversationsFromDBWithCursor(JSONObject params, String channelName, Result result) throws JSONException {
        String cursor = params.optString("cursor");
        int pageSize = params.optInt("pageSize");
        EMClient.getInstance().chatManager().asyncGetConversationsFromDB(cursor, pageSize, new EMValueWrapperCallBack<EMCursorResult<EMConversation>>(result, channelName){
            @Override
            public void onSuccess(EMCursorResult<EMConversation> object) {
                super.updateObject(CursorResultHelper.toJson(object));
            }
        });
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
        Map<String, Object> ext = new HashMap<>();
        if(params.has("attributes")) {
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

    private void fetchConversationsByOptions(JSONObject params, String channelName, Result result) throws JSONException {
        String cursor = ConversationFilterHelper.cursor(params);
        Boolean isPinned = ConversationFilterHelper.pinned(params);
        Boolean isMark = ConversationFilterHelper.hasMark(params);
        int pageSize = ConversationFilterHelper.pageSize(params);
        if(isPinned) {
            EMClient.getInstance().chatManager().asyncFetchPinnedConversationsFromServer(pageSize, cursor, new EMValueWrapperCallBack<EMCursorResult<EMConversation>>(result, channelName){
                @Override
                public void onSuccess(EMCursorResult<EMConversation> object) {
                    super.updateObject(CursorResultHelper.toJson(object));
                }
            });
            return;
        }

        if(isMark){
            EMConversationFilter filter = ConversationFilterHelper.fromJson(params);
            EMClient.getInstance().chatManager().asyncGetConversationsFromServerWithCursor(cursor, filter, new EMValueWrapperCallBack<EMCursorResult<EMConversation>>(result, channelName){
                @Override
                public void onSuccess(EMCursorResult<EMConversation> object) {
                    super.updateObject(CursorResultHelper.toJson(object));
                }
            });
            return;
        }

        EMClient.getInstance().chatManager().asyncFetchConversationsFromServer(pageSize, cursor, new EMValueWrapperCallBack<EMCursorResult<EMConversation>>(result, channelName){
            @Override
            public void onSuccess(EMCursorResult<EMConversation> object) {
                super.updateObject(CursorResultHelper.toJson(object));
            }
        });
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
            public void onMessageRead(List<EMMessage> messages) {
                ArrayList<Map<String, Object>> msgList = new ArrayList<>();
                for (EMMessage message : messages) {
                    msgList.add(MessageHelper.toJson(message));
                    post(() -> messageChannel.invokeMethod(MethodKey.onMessageReadAck,
                            MessageHelper.toJson(message)));
                }

                post(() -> channel.invokeMethod(MethodKey.onMessagesRead, msgList));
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
                    post(() -> messageChannel.invokeMethod(MethodKey.onMessageDeliveryAck,
                            MessageHelper.toJson(message)));
                }
                post(() -> channel.invokeMethod(MethodKey.onMessagesDelivered, msgList));
            }

            @Override
            public void onMessageRecalled(List<EMMessage> messages) {
                ArrayList<Map<String, Object>> msgList = new ArrayList<>();
                for (EMMessage message : messages) {
                    msgList.add(MessageHelper.toJson(message));
                }
                post(() -> channel.invokeMethod(MethodKey.onMessagesRecalled, msgList));
            }

            @Override
            public void onGroupMessageRead(List<EMGroupReadAck> var1) {
                ArrayList<Map<String, Object>> msgList = new ArrayList<>();
                for (EMGroupReadAck ack : var1) {
                    msgList.add(GroupAckHelper.toJson(ack));
                }
                post(() -> channel.invokeMethod(MethodKey.onGroupMessageRead, msgList));
            }

            @Override
            public void onReadAckForGroupMessageUpdated() {
                post(() -> channel.invokeMethod(MethodKey.onReadAckForGroupMessageUpdated, null));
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

            @Override
            public void onConversationRead(String from, String to) {
                Map<String, Object> data = new HashMap<>();
                data.put("from", from);
                data.put("to", to);
                post(() -> channel.invokeMethod(MethodKey.onConversationHasRead, data));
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
