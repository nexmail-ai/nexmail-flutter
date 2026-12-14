/// App push through nexmail.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A push that was tapped.
@immutable
class NexmailNotification {
  const NexmailNotification({this.messageId, this.url, this.data = const {}});

  /// Null for a push sent without one, such as a test.
  final String? messageId;

  /// Where a tap should go, exactly as it was sent.
  final String? url;

  /// The `data` it was sent with.
  final Map<String, Object?> data;
}

/// Something to fix in the app or its setup. Being offline is not one: the SDK
/// tries again by itself.
@immutable
class NexmailError {
  const NexmailError(this.code, {this.event, this.reason});

  /// `invalid_app_key`, `secret_key_in_app`, `invalid_user_id`,
  /// `invalid_signature`, `invalid_properties`, `event_refused`,
  /// `firebase_not_set_up`, `no_push_token` or `refused`.
  final String code;

  /// The event that was refused.
  final String? event;

  /// Why nexmail refused it.
  final String? reason;

  @override
  String toString() => ['NexmailError: $code', ?event, ?reason].join(', ');
}

/// App push through nexmail. Call [initialize] at each start, before `runApp`.
abstract final class Nexmail {
  static const _channel = MethodChannel('ai.nexmail/push');
  static void Function(NexmailNotification)? _onOpened;
  static void Function(NexmailError)? _onError;

  /// [appKey] is the app key from your push settings (nxa_...). It is public.
  /// [clearsBadge] is whether opening the app clears the number on its icon (iOS).
  static Future<void> initialize(String appKey, {bool clearsBadge = true}) {
    _channel.setMethodCallHandler(_receive);
    return _channel.invokeMethod('initialize', {'appKey': appKey, 'clearsBadge': clearsBadge});
  }

  /// Says who uses the app, by your own user ID. Call it after sign-in and at
  /// each start while someone is signed in.
  ///
  /// [signature] is the hex HMAC-SHA256 of the user ID, made on your server with
  /// the app's signing secret. Never make it in the app. With an [email], it must
  /// be of the user ID, a newline and the email.
  static Future<void> login(String userId, {String? signature, String? email}) =>
      _channel.invokeMethod('login', {'userId': userId, 'signature': signature, 'email': email});

  /// Call it when they sign out: their pushes stop coming to this phone.
  static Future<void> logout() => _channel.invokeMethod('logout');

  /// What you know about whoever uses the app. Properties merge into what is
  /// already there, and a null removes one. Call it as often as you like: only a
  /// change is sent.
  static Future<void> identify({
    String? firstName,
    String? lastName,
    Map<String, Object?> properties = const {},
  }) => _send('identify', {'firstName': firstName, 'lastName': lastName}, properties);

  /// Records something the person did, which can start a flow. It is kept until
  /// it has been sent, and what is done before anyone signs in goes to whoever
  /// signs in next. Send orders from your server, where they cannot be made up.
  static Future<void> track(
    String name, {
    Map<String, Object?> properties = const {},
    double? value,
  }) => _send('track', {'name': name, 'value': value}, properties);

  /// Asks to show notifications, and says whether they are allowed. The phone
  /// shows its question once; after that this is what the person chose.
  static Future<bool> requestPermission() async =>
      await _channel.invokeMethod<bool>('requestPermission') ?? false;

  /// Runs when a push is tapped. A tap that started the app waits until this is
  /// set, so set it once your app can go somewhere. Null stops it.
  static Future<void> onOpened(void Function(NexmailNotification)? handler) {
    _channel.setMethodCallHandler(_receive);
    _onOpened = handler;
    return _channel.invokeMethod('listen', handler != null);
  }

  /// Runs when something needs fixing. Set it before [initialize].
  static void onError(void Function(NexmailError)? handler) => _onError = handler;

  static Future<void> _send(
    String method,
    Map<String, Object?> arguments,
    Map<String, Object?> properties,
  ) async {
    final Object? plain;
    try {
      plain = _plain(properties);
    } on ArgumentError {
      _onError?.call(const NexmailError('invalid_properties'));
      return;
    }
    await _channel.invokeMethod(method, {...arguments, 'properties': plain});
  }

  /// What the channel can carry and JSON can hold.
  static Object? _plain(Object? value) => switch (value) {
    null || bool() || num() || String() => value,
    DateTime() => value.toUtc().toIso8601String(),
    Map() => {
      for (final MapEntry(:key, :value) in value.entries)
        key is String ? key : throw ArgumentError.value(key): _plain(value),
    },
    Iterable() => [for (final item in value) _plain(item)],
    _ => throw ArgumentError.value(value),
  };

  static Future<void> _receive(MethodCall call) async {
    final arguments = (call.arguments as Map).cast<String, Object?>();
    switch (call.method) {
      case 'opened':
        _onOpened?.call(
          NexmailNotification(
            messageId: arguments['messageId'] as String?,
            url: arguments['url'] as String?,
            data: jsonDecode(arguments['data'] as String? ?? '{}') as Map<String, Object?>,
          ),
        );
      case 'error':
        _onError?.call(
          NexmailError(
            arguments['code']! as String,
            event: arguments['event'] as String?,
            reason: arguments['reason'] as String?,
          ),
        );
    }
  }
}
