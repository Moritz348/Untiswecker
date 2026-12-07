import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../alarms.dart';
import '../i18n.dart';
import '../store.dart';
import '../sync.dart';
import '../updater.dart';
import 'app.dart';
import 'setup.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String _version = '';
  String? _updateStatus;
  double? _progress;
  Update? _update;

  @override
  void initState() {
    super.initState();
    installedVersion().then((v) {
      if (mounted) setState(() => _version = v);
    });
  }

  Future<void> _checkOrInstall() async {
    final update = _update;
    try {
      if (update == null) {
        setState(() => _updateStatus = tr('Checking…', 'Prüfe…'));
        final found = await findUpdate();
        if (!mounted) return;
        setState(() {
          _update = found;
          _updateStatus = found == null
              ? tr('You are up to date.', 'Du bist auf dem neuesten Stand.')
              : '${found.version}: ${tr('tap to install', 'zum Installieren tippen')}';
        });
      } else {
        await installUpdate(update, (p) {
          if (mounted) setState(() => _progress = p);
        });
        if (mounted) setState(() => _progress = null);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _progress = null;
          _updateStatus = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Settings', 'Einstellungen'))),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(tr('Language', 'Sprache')),
            trailing: DropdownButton<String>(
              value: languageSetting,
              items: [
                DropdownMenuItem(
                  value: 'system',
                  child: Text(tr('Phone', 'Wie Handy')),
                ),
                const DropdownMenuItem(value: 'de', child: Text('Deutsch')),
                const DropdownMenuItem(value: 'en', child: Text('English')),
              ],
              onChanged: (v) async {
                await (await Store.open()).setLanguage(v!);
                if (context.mounted) UntisweckerApp.rebuild(context);
                await syncNow(fetch: false); // Updates the alarm texts.
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.alarm_on),
            title: Text(
              tr('Test alarm in 15 seconds', 'Testwecker in 15 Sekunden'),
            ),
            onTap: setTestAlarm,
          ),
          ListTile(
            leading: const Icon(Icons.qr_code),
            title: Text(tr('Connect WebUntis again', 'WebUntis neu verbinden')),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SetupPage()),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: Text(tr('Disconnect', 'Trennen')),
            onTap: () async {
              await (await Store.open()).saveCredentials(null);
              await syncNow(fetch: false);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
          // iOS only allows updates through the App Store or TestFlight.
          if (Platform.isAndroid)
            ListTile(
              leading: const Icon(Icons.system_update),
              title: Text(tr('App update', 'App-Update')),
              subtitle: _progress != null
                  ? LinearProgressIndicator(value: _progress)
                  : Text(
                      _updateStatus ?? '${tr('Version', 'Version')} $_version',
                    ),
              onTap: _progress == null ? _checkOrInstall : null,
            ),
        ],
      ),
    );
  }
}
