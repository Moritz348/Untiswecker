import 'dart:io';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../alarms.dart';
import '../i18n.dart';
import '../sounds.dart';
import '../store.dart';
import '../sync.dart';
import '../updater.dart';
import 'app.dart';
import 'setup.dart';
import 'sound.dart';
import 'update.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Store? _store;
  late AlarmStyle _style;
  String _version = '';
  String? _updateStatus;
  bool _checking = false;
  Update? _update;

  @override
  void initState() {
    super.initState();
    _load();
    installedVersion().then((v) {
      if (mounted) setState(() => _version = v);
    });
  }

  Future<void> _load() async {
    final store = await Store.open();
    final update = Platform.isAndroid ? await savedUpdate(store) : null;
    if (!mounted) return;
    setState(() {
      _store = store;
      _style = store.style;
      _update = update;
    });
  }

  Future<void> _saveStyle(AlarmStyle style) async {
    setState(() => _style = style);
    await _store!.saveStyle(style);
    await syncNow(fetch: false); // Re-plans the alarms with the new style.
  }

  Future<void> _checkUpdate() async {
    setState(() {
      _checking = true;
      _updateStatus = tr('Checking…', 'Prüfe…');
    });
    try {
      final found = await findUpdate();
      if (!mounted) return;
      setState(() {
        _update = found;
        _updateStatus = found == null
            ? tr('You are up to date.', 'Du bist auf dem neuesten Stand.')
            : null;
      });
      if (found != null) await showUpdateSheet(context, found);
    } catch (e) {
      if (mounted) setState(() => _updateStatus = '$e');
    }
    if (mounted) setState(() => _checking = false);
  }

  Future<void> _editTitle() async {
    final controller = TextEditingController(text: _style.title);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Alarm title', 'Weckertitel')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(hintText: 'Untiswecker'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('Cancel', 'Abbrechen')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(tr('Save', 'Speichern')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null) await _saveStyle(_style.copyWith(title: result));
  }

  Future<void> _pickPause() async {
    final store = _store!;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      helpText: tr(
        'No alarms up to and including',
        'Keine Wecker bis einschließlich',
      ),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 1, now.month, now.day),
      initialDate: store.pausedUntil ?? DateTime(now.year, now.month, now.day),
    );
    if (picked == null) return;
    await store.setPausedUntil(picked);
    await syncNow(fetch: false);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Settings', 'Einstellungen'))),
      body: store == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                ..._alarmSection(),
                ..._scheduleSection(store),
                ..._appearanceSection(store),
                ..._accountSection(),
                ..._appSection(store),
              ],
            ),
    );
  }

  List<Widget> _alarmSection() => [
    _Header(tr('Alarm', 'Wecker')),
    ListTile(
      leading: const Icon(Icons.music_note),
      title: Text(tr('Sound', 'Klingelton')),
      subtitle: Text(soundLabel(_style)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final style = await Navigator.of(context).push<AlarmStyle>(
          MaterialPageRoute(builder: (_) => SoundPage(style: _style)),
        );
        if (style != null) await _saveStyle(style);
      },
    ),
    ListTile(
      leading: const Icon(Icons.volume_up),
      title: Text(tr('Volume', 'Lautstärke')),
      subtitle: Slider(
        value: _style.volume,
        min: 0.1,
        divisions: 9,
        label: '${(_style.volume * 100).round()} %',
        onChanged: (v) => setState(() => _style = _style.copyWith(volume: v)),
        onChangeEnd: (v) => _saveStyle(_style.copyWith(volume: v)),
      ),
    ),
    SwitchListTile(
      secondary: const Icon(Icons.speaker_phone),
      title: Text(tr('Always this loud', 'Immer so laut')),
      subtitle: Text(
        tr(
          'Rings at this volume even if the phone is turned down.',
          'Klingelt so laut, auch wenn das Handy leiser gestellt ist.',
        ),
      ),
      value: _style.forceVolume,
      onChanged: (v) => _saveStyle(_style.copyWith(forceVolume: v)),
    ),
    ListTile(
      leading: const Icon(Icons.trending_up),
      title: Text(tr('Get louder slowly', 'Langsam lauter werden')),
      trailing: DropdownButton<int>(
        value: _style.fadeSeconds,
        items: [
          for (final s in const [0, 10, 15, 30, 60, 120])
            DropdownMenuItem(
              value: s,
              child: Text(
                s == 0
                    ? tr('Off', 'Aus')
                    : s < 60
                    ? '$s s'
                    : '${s ~/ 60} min',
              ),
            ),
        ],
        onChanged: (v) => _saveStyle(_style.copyWith(fadeSeconds: v)),
      ),
    ),
    SwitchListTile(
      secondary: const Icon(Icons.vibration),
      title: Text(tr('Vibrate', 'Vibrieren')),
      value: _style.vibrate,
      onChanged: (v) => _saveStyle(_style.copyWith(vibrate: v)),
    ),
    ListTile(
      leading: const Icon(Icons.snooze),
      title: Text(tr('Snooze', 'Schlummern')),
      trailing: DropdownButton<int>(
        value: _style.snoozeMinutes,
        items: [
          for (final m in const [0, 3, 5, 9, 10, 15])
            DropdownMenuItem(
              value: m,
              child: Text(m == 0 ? tr('Off', 'Aus') : '$m min'),
            ),
        ],
        onChanged: (v) => _saveStyle(_style.copyWith(snoozeMinutes: v)),
      ),
    ),
    ListTile(
      leading: const Icon(Icons.title),
      title: Text(tr('Alarm title', 'Weckertitel')),
      subtitle: Text(_style.displayTitle),
      onTap: _editTitle,
    ),
    ListTile(
      leading: const Icon(Icons.alarm_on),
      title: Text(tr('Test alarm in 15 seconds', 'Testwecker in 15 Sekunden')),
      onTap: () async {
        await setTestAlarm(_style);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'Rings in 15 seconds. You can lock the phone.',
                'Klingelt in 15 Sekunden. Du kannst das Handy sperren.',
              ),
            ),
          ),
        );
      },
    ),
  ];

  List<Widget> _scheduleSection(Store store) {
    final weekdays = store.weekdays;
    final locale = isGerman ? 'de' : 'en';
    // 2024-01-01 was a Monday.
    String dayName(int d) => DateFormat.E(locale).format(DateTime(2024, 1, d));
    final paused = store.pausedUntil;
    final now = DateTime.now();
    final isPaused =
        paused != null &&
        !paused.isBefore(DateTime(now.year, now.month, now.day));
    return [
      _Header(tr('Days', 'Tage')),
      ListTile(
        leading: const Icon(Icons.date_range),
        title: Text(tr('Ring on these days', 'An diesen Tagen klingeln')),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var d = 1; d <= 7; d++)
                FilterChip(
                  label: Text(dayName(d)),
                  selected: weekdays.contains(d),
                  showCheckmark: false,
                  onSelected: (on) async {
                    final next = {...weekdays};
                    on ? next.add(d) : next.remove(d);
                    await store.setWeekdays(next);
                    await syncNow(fetch: false);
                    setState(() {});
                  },
                ),
            ],
          ),
        ),
      ),
      ListTile(
        leading: const Icon(Icons.beach_access),
        title: Text(tr('Holiday pause', 'Ferienpause')),
        subtitle: Text(
          isPaused
              ? '${tr('No alarms until', 'Keine Wecker bis')} '
                    '${DateFormat.yMMMEd(locale).format(paused)}'
              : tr('Off', 'Aus'),
        ),
        onTap: _pickPause,
        trailing: isPaused
            ? IconButton(
                tooltip: tr('Resume', 'Fortsetzen'),
                icon: const Icon(Icons.close),
                onPressed: () async {
                  await store.setPausedUntil(null);
                  await syncNow(fetch: false);
                  setState(() {});
                },
              )
            : null,
      ),
      SwitchListTile(
        secondary: const Icon(Icons.notifications_active),
        title: Text(tr('Tell me about changes', 'Über Änderungen informieren')),
        subtitle: Text(
          tr(
            'A notice when today\'s or tomorrow\'s first lesson moves or is cancelled.',
            'Eine Nachricht, wenn die erste Stunde heute oder morgen verschoben wird oder ausfällt.',
          ),
        ),
        value: store.notifyChanges,
        onChanged: (v) async {
          await store.setNotifyChanges(v);
          setState(() {});
        },
      ),
    ];
  }

  List<Widget> _appearanceSection(Store store) => [
    _Header(tr('Appearance', 'Aussehen')),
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
          await store.setLanguage(v!);
          if (mounted) await UntisweckerApp.rebuild(context);
          await syncNow(fetch: false); // Updates the alarm texts.
        },
      ),
    ),
    ListTile(
      leading: const Icon(Icons.dark_mode),
      title: Text(tr('Theme', 'Design')),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'system', label: Text(tr('Auto', 'Auto'))),
            ButtonSegment(value: 'light', label: Text(tr('Light', 'Hell'))),
            ButtonSegment(value: 'dark', label: Text(tr('Dark', 'Dunkel'))),
          ],
          selected: {store.themeMode},
          onSelectionChanged: (s) async {
            await store.setThemeMode(s.first);
            if (mounted) await UntisweckerApp.rebuild(context);
          },
        ),
      ),
    ),
    ListTile(
      leading: const Icon(Icons.palette),
      title: Text(tr('Colour', 'Farbe')),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final c in themeColors)
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () async {
                  await store.setThemeColor(c);
                  if (mounted) await UntisweckerApp.rebuild(context);
                },
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: Color(c),
                  child: store.themeColor == c
                      ? const Icon(Icons.check, color: Colors.white)
                      : null,
                ),
              ),
          ],
        ),
      ),
    ),
  ];

  List<Widget> _accountSection() => [
    _Header('WebUntis'),
    ListTile(
      leading: const Icon(Icons.qr_code),
      title: Text(tr('Connect WebUntis again', 'WebUntis neu verbinden')),
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => const SetupPage())),
    ),
    ListTile(
      leading: const Icon(Icons.logout),
      title: Text(tr('Disconnect', 'Trennen')),
      onTap: () async {
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(tr('Disconnect WebUntis?', 'WebUntis trennen?')),
            content: Text(
              tr(
                'All timetable alarms are removed. Your alarm times stay.',
                'Alle Stundenplan-Wecker werden entfernt. Deine Weckzeiten bleiben.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(tr('Cancel', 'Abbrechen')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(tr('Disconnect', 'Trennen')),
              ),
            ],
          ),
        );
        if (ok != true) return;
        await _store!.saveCredentials(null);
        await syncNow(fetch: false);
        if (mounted) Navigator.of(context).pop();
      },
    ),
  ];

  List<Widget> _appSection(Store store) {
    // iOS only allows updates through the App Store or TestFlight.
    if (!Platform.isAndroid) {
      return [
        _Header(tr('App', 'App')),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: Text('${tr('Version', 'Version')} $_version'),
        ),
      ];
    }
    final update = _update;
    return [
      _Header(tr('App', 'App')),
      ListTile(
        leading: Badge(
          isLabelVisible: update != null,
          child: const Icon(Icons.system_update),
        ),
        title: Text(
          update == null
              ? tr('Check for updates', 'Nach Updates suchen')
              : '${tr('Install update', 'Update installieren')} ${update.version}',
        ),
        subtitle: _checking
            ? const LinearProgressIndicator()
            : Text(
                _updateStatus ?? '${tr('Installed', 'Installiert')}: $_version',
              ),
        onTap: _checking
            ? null
            : update == null
            ? _checkUpdate
            : () => showUpdateSheet(context, update),
      ),
      SwitchListTile(
        secondary: const Icon(Icons.update),
        title: Text(
          tr(
            'Check for updates automatically',
            'Automatisch nach Updates suchen',
          ),
        ),
        subtitle: Text(
          tr(
            'Checks a few times a day and tells you when a new version is out.',
            'Prüft ein paar Mal am Tag und sagt dir, wenn es eine neue Version gibt.',
          ),
        ),
        value: store.autoUpdateCheck,
        onChanged: (v) async {
          await store.setAutoUpdateCheck(v);
          setState(() {});
        },
      ),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    ),
  );
}
