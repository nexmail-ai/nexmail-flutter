import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexmail_push/nexmail_push.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ai.nexmail/push');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'requestPermission' ? true : null;
    });
  });

  Future<void> fromPhone(String method, Map<String, Object?> arguments) =>
      messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall(method, arguments)),
        null,
      );

  test('passes a login on', () async {
    await Nexmail.login('u1', signature: 's', email: 'a@x.test');
    expect(calls.single.method, 'login');
    expect(calls.single.arguments, {'userId': 'u1', 'signature': 's', 'email': 'a@x.test'});
    expect(await Nexmail.requestPermission(), isTrue);
  });

  test('sends properties as JSON can hold them', () async {
    await Nexmail.track(
      'A',
      properties: {
        'at': DateTime.utc(2027, 1, 15, 8),
        'list': {1, null},
        'in': {'x': true},
      },
      value: 2.5,
    );
    expect(calls.single.arguments, {
      'name': 'A',
      'value': 2.5,
      'properties': {
        'at': '2027-01-15T08:00:00.000Z',
        'list': [1, null],
        'in': {'x': true},
      },
    });
  });

  test('reports properties JSON cannot hold, and sends nothing', () async {
    final errors = <String>[];
    Nexmail.onError((e) => errors.add(e.code));
    await Nexmail.track('A', properties: {'x': Object()});
    await Nexmail.identify(
      properties: {
        'x': {1: 2},
      },
    );
    expect(errors, ['invalid_properties', 'invalid_properties']);
    expect(calls, isEmpty);
  });

  test('hands over a tap and an error', () async {
    NexmailNotification? tap;
    NexmailError? error;
    Nexmail.onError((e) => error = e);
    await Nexmail.onOpened((n) => tap = n);
    expect(calls.single.arguments, true);
    await fromPhone('opened', {'messageId': 'm1', 'url': '/a', 'data': '{"n":{"b":1}}'});
    expect((tap!.messageId, tap!.url), ('m1', '/a'));
    expect(tap!.data, {
      'n': {'b': 1},
    });
    await fromPhone('error', {
      'code': 'event_refused',
      'event': 'Placed Order',
      'reason': 'refused_metric',
    });
    expect('$error', 'NexmailError: event_refused, Placed Order, refused_metric');
  });
}
