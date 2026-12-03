package com.easemob.im_flutter_sdk;

import android.content.Context;

import com.hyphenate.EMError;
import com.hyphenate.exceptions.HyphenateException;

import org.json.JSONException;

import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.JSONMethodCodec;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;


public class Wrapper implements MethodChannel.MethodCallHandler {

  private static final String CHANNEL_PREFIX = "com.chat.im/";

  private static final int CPU_COUNT = Runtime.getRuntime().availableProcessors();
  private final ExecutorService cachedThreadPool = Executors.newFixedThreadPool(CPU_COUNT + 1);
  private final ExecutorService heavyWorkCachedThreadPool = Executors.newFixedThreadPool(CPU_COUNT + 1);

  public Wrapper(FlutterPlugin.FlutterPluginBinding flutterPluginBinding, String channelName) {
    this.context = flutterPluginBinding.getApplicationContext();
    this.binging = flutterPluginBinding;
    this.channel = new MethodChannel(flutterPluginBinding.getBinaryMessenger(), CHANNEL_PREFIX + channelName, JSONMethodCodec.INSTANCE);
    channel.setMethodCallHandler(this);
  }

  public Context context;
  public FlutterPlugin.FlutterPluginBinding binging;
  public MethodChannel channel;


  public void post(Runnable runnable) {
    ImFlutterSdkPlugin.handler.post(runnable);
  }

  public void asyncRunnable(Runnable runnable) {
    cachedThreadPool.execute(runnable);
  }

  public void asyncHeavyWorkRunnable(Runnable runnable) {
    heavyWorkCachedThreadPool.execute(runnable);
  }

  public void onSuccess(MethodChannel.Result result, String channelName, Object object) {
    post(()-> {
      Map<String, Object> data = new HashMap<>();
      if (object != null) {
        data.put(channelName, object);
      }
      result.success(data);
    });
  }

  public void unRegisterEaseListener() {}

  public void onError(MethodChannel.Result result, HyphenateException e) {
    post(()-> {
      Map<String, Object> data = new HashMap<>();
        data.put("error", HyphenateExceptionHelper.toJson(e));
        result.success(data);
    });
  }

  // 5.1.0+1: reports a request whose arguments cannot be parsed as INVALID_PARAM,
  // instead of falling through to notImplemented (which surfaced on the Dart
  // side as a missing method) or never answering the call.
  public void onInvalidParam(MethodChannel.Result result, String method, JSONException e) {
    onError(result, new HyphenateException(EMError.INVALID_PARAM,
        "Invalid parameters for " + method + ": " + e.getMessage()));
  }

  // 5.1.0+1: a method this platform does not implement answers with
  // OPERATION_UNSUPPORTED (111). Every platform implementation follows this
  // contract, so Dart receives a ChatError instead of MissingPluginException.
  @Override
  public void onMethodCall(MethodCall call, MethodChannel.Result result) {
    onError(result, new HyphenateException(EMError.OPERATION_UNSUPPORTED,
        "The method " + call.method + " is not supported on Android"));
  }
}
