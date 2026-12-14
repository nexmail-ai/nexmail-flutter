import 'package:flutter/material.dart';
import 'package:nexmail_push/nexmail_push.dart';

// flutter run --dart-define=NEXMAIL_APP_KEY=nxa_...
const appKey = String.fromEnvironment('NEXMAIL_APP_KEY');

final log = ValueNotifier<List<String>>([]);
void say(String line) => log.value = [line, ...log.value];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Nexmail.onError((error) => say('$error'));
  await Nexmail.initialize(appKey);
  runApp(const ExampleApp());
}

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  final userId = TextEditingController(text: 'user-1');
  // Your server makes this. It is typed here only because the example has no server.
  final signature = TextEditingController();

  @override
  void initState() {
    super.initState();
    Nexmail.onOpened((push) => say('Opened ${push.url} ${push.data}'));
  }

  @override
  Widget build(BuildContext context) {
    final actions = <String, VoidCallback>{
      'Ask permission': () async => say('Allowed: ${await Nexmail.requestPermission()}'),
      'Log in': () => Nexmail.login(userId.text, signature: signature.text),
      'Identify': () => Nexmail.identify(firstName: 'Ana', properties: {'plan': 'pro'}),
      'Track': () => Nexmail.track('Example Tapped', properties: {'at': DateTime.now()}),
      'Log out': Nexmail.logout,
    };
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('nexmail push')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: userId,
              decoration: const InputDecoration(labelText: 'User ID'),
            ),
            TextField(
              controller: signature,
              decoration: const InputDecoration(labelText: 'Signature'),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final MapEntry(:key, :value) in actions.entries)
                  FilledButton(onPressed: value, child: Text(key)),
              ],
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder(
              valueListenable: log,
              builder: (_, lines, _) => Column(
                crossAxisAlignment: .start,
                children: [for (final line in lines) Text(line)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
