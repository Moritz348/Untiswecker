import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../i18n.dart';
import '../store.dart';
import '../untis_client.dart';

class SetupPage extends StatefulWidget {
  const SetupPage({super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  final _server = TextEditingController();
  final _school = TextEditingController();
  final _user = TextEditingController();
  final _key = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_server, _school, _user, _key]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _scan() async {
    final result = await Navigator.of(context).push<UntisCredentials>(
      MaterialPageRoute(builder: (_) => const _ScanPage()),
    );
    if (result == null) return;
    _server.text = result.server;
    _school.text = result.school;
    _user.text = result.user;
    _key.text = result.key;
    await _connect();
  }

  Future<void> _connect() async {
    final credentials = UntisCredentials.create(
      server: _server.text,
      school: _school.text,
      user: _user.text,
      key: _key.text,
    );
    if (credentials == null) {
      setState(
        () => _error =
            tr('Fill in all four fields.', 'Fülle alle vier Felder aus.'),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final now = DateTime.now();
      final timetable = await UntisClient(credentials)
          .fetch(now, now.add(const Duration(days: 13)));
      final store = await Store.open();
      await store.saveCredentials(credentials);
      await store.saveTimetable(timetable);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController c, String label) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: TextField(
            controller: c,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: label,
              border: const OutlineInputBorder(),
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(tr('Connect WebUntis', 'WebUntis verbinden'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            tr(
              'On a computer, open WebUntis and log in with your school account. Go to your profile, "Data access", and show the QR code. Then scan it here.',
              'Öffne WebUntis am Computer und melde dich mit deinem Schulkonto an. Gehe zu deinem Profil, „Freigaben“, und lass den QR-Code anzeigen. Scanne ihn dann hier.',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _scan,
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(tr('Scan QR code', 'QR-Code scannen')),
          ),
          const SizedBox(height: 16),
          Text(
            tr(
              'Or type the data shown next to it:',
              'Oder tippe die Daten daneben ab:',
            ),
          ),
          field(_server, 'Server (xyz.webuntis.com)'),
          field(_school, tr('School', 'Schule')),
          field(_user, tr('User', 'Benutzer')),
          field(_key, tr('Key', 'Schlüssel')),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 16),
          if (_busy)
            const Center(child: CircularProgressIndicator())
          else
            OutlinedButton(
              onPressed: _connect,
              child: Text(tr('Connect', 'Verbinden')),
            ),
        ],
      ),
    );
  }
}

class _ScanPage extends StatefulWidget {
  const _ScanPage();

  @override
  State<_ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<_ScanPage> {
  bool _done = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Scan QR code', 'QR-Code scannen'))),
        body: MobileScanner(
          onDetect: (capture) {
            if (_done) return;
            for (final code in capture.barcodes) {
              final credentials = UntisCredentials.fromQr(code.rawValue ?? '');
              if (credentials != null) {
                _done = true;
                Navigator.of(context).pop(credentials);
                return;
              }
            }
          },
        ),
      );
}
