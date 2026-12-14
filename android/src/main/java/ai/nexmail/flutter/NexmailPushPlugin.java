package ai.nexmail.flutter;

import ai.nexmail.push.Nexmail;
import ai.nexmail.push.NexmailError;
import android.app.Activity;
import android.content.Context;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import java.util.Collections;
import java.util.HashMap;
import java.util.Map;
import kotlin.Unit;

/**
 * Passes calls between Dart and the Android SDK. In Java, so it builds whatever
 * Kotlin the app uses.
 */
public final class NexmailPushPlugin
    implements FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler {
  private MethodChannel channel;
  private Context context;
  @Nullable private Activity activity;

  /** An app can run other engines in the background; only this one's end matters. */
  private boolean listens;

  @Override
  public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
    context = binding.getApplicationContext();
    channel = new MethodChannel(binding.getBinaryMessenger(), "ai.nexmail/push");
    channel.setMethodCallHandler(this);
  }

  @Override
  public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
    channel.setMethodCallHandler(null);
    // A tap from here on waits for the next engine.
    if (listens) listen(false);
  }

  @Override
  public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
    switch (call.method) {
      case "initialize":
        Nexmail.onError(
            error -> {
              channel.invokeMethod("error", describe(error));
              return Unit.INSTANCE;
            });
        Nexmail.initialize(context, text(call, "appKey"));
        break;
      case "login":
        Nexmail.login(text(call, "userId"), call.argument("signature"), call.argument("email"));
        break;
      case "logout":
        Nexmail.logout();
        break;
      case "identify":
        Nexmail.identify(call.argument("firstName"), call.argument("lastName"), properties(call));
        break;
      case "track":
        Nexmail.track(text(call, "name"), properties(call), call.argument("value"));
        break;
      case "listen":
        listen(Boolean.TRUE.equals(call.arguments));
        break;
      case "requestPermission":
        Nexmail.requestPermission(
            activity != null ? activity : context,
            allowed -> {
              result.success(allowed);
              return Unit.INSTANCE;
            });
        return;
      default:
        result.notImplemented();
        return;
    }
    result.success(null);
  }

  private void listen(boolean on) {
    listens = on;
    if (!on) {
      Nexmail.onOpened(null);
      return;
    }
    Nexmail.onOpened(
        notification -> {
          Map<String, Object> tap = new HashMap<>();
          tap.put("messageId", notification.getMessageId());
          tap.put("url", notification.getUrl());
          tap.put("data", notification.getData().toString());
          channel.invokeMethod("opened", tap);
          return Unit.INSTANCE;
        });
  }

  private static String text(MethodCall call, String name) {
    String value = call.argument(name);
    return value == null ? "" : value;
  }

  private static Map<String, Object> properties(MethodCall call) {
    Map<String, Object> value = call.argument("properties");
    return value == null ? Collections.emptyMap() : value;
  }

  private static Map<String, Object> describe(NexmailError error) {
    Map<String, Object> out = new HashMap<>();
    if (error instanceof NexmailError.EventRefused) {
      out.put("code", "event_refused");
      out.put("event", ((NexmailError.EventRefused) error).getName());
      out.put("reason", ((NexmailError.EventRefused) error).getCode());
    } else if (error instanceof NexmailError.Refused) {
      out.put("code", "refused");
      out.put("reason", ((NexmailError.Refused) error).getCode());
    } else {
      out.put("code", code(error));
    }
    return out;
  }

  private static String code(NexmailError error) {
    if (error instanceof NexmailError.InvalidAppKey) return "invalid_app_key";
    if (error instanceof NexmailError.SecretKeyInApp) return "secret_key_in_app";
    if (error instanceof NexmailError.InvalidUserId) return "invalid_user_id";
    if (error instanceof NexmailError.InvalidSignature) return "invalid_signature";
    if (error instanceof NexmailError.InvalidProperties) return "invalid_properties";
    if (error instanceof NexmailError.FirebaseNotSetUp) return "firebase_not_set_up";
    return "no_push_token";
  }

  @Override
  public void onAttachedToActivity(@NonNull ActivityPluginBinding binding) {
    activity = binding.getActivity();
  }

  @Override
  public void onDetachedFromActivity() {
    activity = null;
  }

  @Override
  public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding binding) {
    onAttachedToActivity(binding);
  }

  @Override
  public void onDetachedFromActivityForConfigChanges() {
    onDetachedFromActivity();
  }
}
