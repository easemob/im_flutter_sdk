package com.easemob.im_flutter_sdk;


import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import com.hyphenate.EMError;
import com.hyphenate.chat.EMClient;
import com.hyphenate.chat.EMUserInfo;
import com.hyphenate.chat.EMUserInfoManagerListener;
import com.hyphenate.exceptions.HyphenateException;


import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;


public class UserInfoManagerWrapper extends Wrapper implements MethodCallHandler {

    private EMUserInfoManagerListener userInfoManagerListener;

    UserInfoManagerWrapper(FlutterPlugin.FlutterPluginBinding flutterPluginBinding, String channelName) {
        super(flutterPluginBinding, channelName);
        registerEaseListener();
    }

    @Override
    public void onMethodCall(MethodCall call, Result result) {
        JSONObject param = (JSONObject) call.arguments;
        try {
            if (MethodKey.updateOwnUserInfo.equals(call.method)) {
                updateOwnUserInfo(param, call.method, result);
            }else if (MethodKey.fetchUserInfoById.equals(call.method)) {
                fetchUserInfoByUserId(param, call.method, result);
            // 4.22.0
            }else if (MethodKey.subscribeUsersInfo.equals(call.method)) {
                subscribeUsersInfo(param, call.method, result);
            }else if (MethodKey.unsubscribeUsersInfo.equals(call.method)) {
                unsubscribeUsersInfo(param, call.method, result);
            }else if (MethodKey.fetchSubscribedUsers.equals(call.method)) {
                fetchSubscribedUsers(param, call.method, result);
            }else if (MethodKey.getLocalUserInfoByIds.equals(call.method)) {
                getLocalUserInfoByIds(param, call.method, result);
            } else {
                super.onMethodCall(call, result);
            }
        } catch (JSONException e) {
            onInvalidParam(result, call.method, e);
        }
    }

    private void updateOwnUserInfo(JSONObject params, String channelName, Result result) throws JSONException {
        String username = EMClient.getInstance().getCurrentUser();
        if (username == null) {
            HyphenateException e = new HyphenateException(EMError.USER_NOT_LOGIN,"User not login");
            onError(result, e);
            return;
        }

        EMUserInfo userInfo = UserInfoHelper.fromJson(params);
        userInfo.setUserId(username);
        asyncRunnable(() -> {

            EMValueWrapperCallBack<String> callBack = new EMValueWrapperCallBack<String>(result, channelName){
                @Override
                public void onSuccess(final String object) {
                    updateObject(UserInfoHelper.toJson(userInfo));
                }

                @Override
                public void onError(final int code, final String desc) {
                    super.onError(code, desc);
                }
            };

            EMClient.getInstance().userInfoManager().updateOwnInfo(userInfo, callBack);
        });

    }


    private void fetchUserInfoByUserId(JSONObject params, String channelName, Result result) throws JSONException {
        JSONArray userIdArray = params.getJSONArray("userIds");
        String[] userIds = new String[userIdArray.length()];
        for (int i = 0; i < userIdArray.length(); i++) {
            userIds[i] = (String) userIdArray.get(i);
        }

        asyncRunnable(()->{
            EMValueWrapperCallBack<Map<String,EMUserInfo>> callBack = new EMValueWrapperCallBack<Map<String,EMUserInfo>>(result, channelName) {
                @Override
                public void onSuccess(Map<String,EMUserInfo> object) {
                    final Map<String,Map> rMap = generateMapFromMap(object);
                    updateObject(rMap);
                }
            };

            EMClient.getInstance().userInfoManager().fetchUserInfoByUserId(userIds, callBack);
        });
    }
    

    // Build the response map
     Map<String,Map> generateMapFromMap(Map<String, EMUserInfo> aMap){
        Map<String,Map> resultMap = new HashMap<>();

        for(Map.Entry<String, EMUserInfo> entry : aMap.entrySet()){
            String mapKey = entry.getKey();
            EMUserInfo mapValue = entry.getValue();
            resultMap.put(mapKey, UserInfoHelper.toJson(mapValue));
        }
        return resultMap;
    }


    // 4.22.0
    private void subscribeUsersInfo(JSONObject params, String channelName, Result result) throws JSONException {
        JSONArray userIdArray = params.getJSONArray("userIds");
        String[] userIds = new String[userIdArray.length()];
        for (int i = 0; i < userIdArray.length(); i++) {
            userIds[i] = (String) userIdArray.get(i);
        }

        EMClient.getInstance().userInfoManager().subscribeUsersInfo(userIds, new EMWrapperCallBack(result, channelName, null));
    }

    // 4.22.0
    private void unsubscribeUsersInfo(JSONObject params, String channelName, Result result) throws JSONException {
        JSONArray userIdArray = params.getJSONArray("userIds");
        String[] userIds = new String[userIdArray.length()];
        for (int i = 0; i < userIdArray.length(); i++) {
            userIds[i] = (String) userIdArray.get(i);
        }

        EMClient.getInstance().userInfoManager().unsubscribeUsersInfo(userIds, new EMWrapperCallBack(result, channelName, null));
    }

    // 4.22.0
    private void fetchSubscribedUsers(JSONObject params, String channelName, Result result) throws JSONException {
        EMClient.getInstance().userInfoManager().fetchSubscribedUsers(new EMValueWrapperCallBack<List<EMUserInfo>>(result, channelName) {
            @Override
            public void onSuccess(List<EMUserInfo> object) {
                List<Map> users = new ArrayList<>();
                for (EMUserInfo userInfo : object) {
                    users.add(UserInfoHelper.toJson(userInfo));
                }
                Map<String, Object> map = new HashMap<>();
                map.put("users", users);
                updateObject(map);
            }
        });
    }

    // 4.22.0
    private void getLocalUserInfoByIds(JSONObject params, String channelName, Result result) throws JSONException {
        JSONArray userIdArray = params.getJSONArray("userIds");
        String[] userIds = new String[userIdArray.length()];
        for (int i = 0; i < userIdArray.length(); i++) {
            userIds[i] = (String) userIdArray.get(i);
        }

        EMClient.getInstance().userInfoManager().getUserInfoWithUserIds(userIds, new EMValueWrapperCallBack<Map<String, EMUserInfo>>(result, channelName) {
            @Override
            public void onSuccess(Map<String, EMUserInfo> object) {
                final Map<String,Map> rMap = generateMapFromMap(object);
                updateObject(rMap);
            }
        });
    }

    // 4.22.0
    private void registerEaseListener() {
        if (userInfoManagerListener != null) {
            EMClient.getInstance().userInfoManager().removeUserInfoManagerListener(userInfoManagerListener);
        }

        userInfoManagerListener = new EMUserInfoManagerListener() {
            @Override
            public void onSelfUserInfoUpdate(EMUserInfo userInfo) {
                ListenerHandle.getInstance().addHandle(
                        ()-> {
                            Map<String, Object> data = new HashMap<>();
                            data.put("type", "onSelfUserInfoUpdate");
                            data.put("userInfo", UserInfoHelper.toJson(userInfo));
                            post(() -> channel.invokeMethod(MethodKey.onUserInfoChanged, data));
                        }
                );
            }

            @Override
            public void onUserInfoUpdate(List<EMUserInfo> userInfoList) {
                ListenerHandle.getInstance().addHandle(
                        ()-> {
                            List<Map> userInfos = new ArrayList<>();
                            for (EMUserInfo userInfo : userInfoList) {
                                userInfos.add(UserInfoHelper.toJson(userInfo));
                            }
                            Map<String, Object> data = new HashMap<>();
                            data.put("type", "onUserInfoUpdate");
                            data.put("userInfos", userInfos);
                            post(() -> channel.invokeMethod(MethodKey.onUserInfoChanged, data));
                        }
                );
            }
        };

        EMClient.getInstance().userInfoManager().addUserInfoManagerListener(userInfoManagerListener);
    }

    @Override
    public void unRegisterEaseListener() {
        EMClient.getInstance().userInfoManager().removeUserInfoManagerListener(userInfoManagerListener);
    }


}

