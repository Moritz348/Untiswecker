import 'package:alarm/alarm.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../background.dart';
import '../i18n.dart';
import '../models.dart';
import '../planner.dart';
import '../store.dart';
import '../sync.dart';
import 'rules.dart';
import 'settings.dart';
import 'setup.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  Store? _store;
  bool _loggedIn = false;
  bool _busy = false;
  List<AlarmSettings> _alarms = [];
  List<Permission> _missing = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _start() async {
    await _load();
    await [Permission.notification, Permission.scheduleExactAlarm].request();
    await startBackgroundChecks();
    await _refresh();
  }

  Future<void> _load() async {
    final store = await Store.open();
    final loggedIn = await store.credentials() != null;
    final alarms = await Alarm.getAlarms()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    final missing = <Permission>[
      for (final p in [
        Permission.notification,
        Permission.scheduleExactAlarm,
        Permission.ignoreBatteryOptimizations,
      ])
        if (!await p.isGranted) p,
    ];
    if (!mounted) return;
    setState(() {
      _store = store;
      _loggedIn = loggedIn;
      _alarms = alarms.where((a) => a.dateTime.isAfter(DateTime.now())).toList();
      _missing = missing;
    });
  }

  Future<void> _refresh({bool fetch = true}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await syncNow(fetch: fetch);
    } catch (e) {
      await (await Store.open()).saveError('$e');
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    await _refresh();
  }

  String _day(DateTime d) =>
      DateFormat.MMMEd(isGerman ? 'de' : 'en').format(d);

  @override
  Widget build(BuildContext context) {
    final store = _store;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Untiswecker'),
        actions: [
          IconButton(
            tooltip: tr('Settings', 'Einstellungen'),
            icon: const Icon(Icons.settings),
            onPressed: () => _open(const SettingsPage()),
          ),
        ],
      ),
      floatingActionButton: _loggedIn
          ? FloatingActionButton.extended(
              onPressed: () => _open(const RulesPage()),
              icon: const Icon(Icons.alarm_add),
              label: Text(tr('Alarm times', 'Weckzeiten')),
            )
          : null,
      body: store == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
                children: _content(store),
              ),
            ),
    );
  }

  List<Widget> _content(Store store) {
    if (!_loggedIn) {
      return [
        const SizedBox(height: 80),
        const Icon(Icons.alarm, size: 96),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () => _open(const SetupPage()),
          icon: const Icon(Icons.qr_code_scanner),
          label: Text(tr('Connect WebUntis', 'WebUntis verbinden')),
        ),
      ];
    }

    final hasRules = store.rules.values.any((t) => t.isNotEmpty);
    final last = store.lastSuccess;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final upcoming = firstLessons(store.lessons)
        .where((l) => !l.date.isBefore(today))
        .take(7);

    return [
      if (_busy) const LinearProgressIndicator(),
      if (_missing.isNotEmpty)
        _warning(
          tr(
            'Permissions are missing. Without them alarms or night checks may fail.',
            'Berechtigungen fehlen. Ohne sie können Wecker oder Prüfungen in der Nacht ausfallen.',
          ),
          tr('Allow', 'Erlauben'),
          () async {
            for (final p in _missing) {
              await p.request();
            }
            await _load();
          },
        ),
      if (!hasRules)
        _warning(
          tr(
            'No alarm times yet, so nothing will ring.',
            'Noch keine Weckzeiten, es klingelt nichts.',
          ),
          tr('Add', 'Hinzufügen'),
          () => _open(const RulesPage()),
        ),
      if (store.lastError != null)
        _warning(
          '${tr('Last check failed', 'Letzte Prüfung fehlgeschlagen')}: ${store.lastError}',
          tr('Retry', 'Nochmal'),
          _refresh,
        ),
      SwitchListTile(
        title: Text(tr('Alarms on', 'Wecker an')),
        subtitle: Text(
          last == null
              ? tr('Not checked yet', 'Noch nicht geprüft')
              : '${tr('Last checked', 'Zuletzt geprüft')}: ${_day(last)} ${DateFormat.Hm().format(last)}',
        ),
        value: store.enabled,
        onChanged: (v) async {
          await store.setEnabled(v);
          await _refresh(fetch: false);
        },
      ),
      _heading(tr('Next alarms', 'Nächste Wecker')),
      if (_alarms.isEmpty)
        ListTile(title: Text(tr('None planned', 'Keine geplant'))),
      for (final a in _alarms)
        ListTile(
          leading: const Icon(Icons.alarm),
          title: Text(
            '${DateFormat.Hm().format(a.dateTime)}  ${_day(a.dateTime)}',
          ),
          subtitle: Text(a.notificationSettings.body),
        ),
      _heading(tr('First lessons', 'Erste Stunden')),
      if (upcoming.isEmpty)
        ListTile(
          title: Text(tr('No lessons found', 'Kein Unterricht gefunden')),
        ),
      for (final l in upcoming)
        ListTile(
          leading: const Icon(Icons.school),
          title: Text('${formatMinutes(l.startMinutes)}  ${_day(l.date)}'),
          subtitle: Text(l.subject),
          trailing:
              hasRules && timesFor(store.rules, l.startMinutes).usedFallback
                  ? Text(tr('fallback', 'Ersatz'))
                  : null,
        ),
    ];
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );

  Widget _warning(String text, String action, VoidCallback onPressed) => Card(
        color: Theme.of(context).colorScheme.errorContainer,
        child: ListTile(
          title: Text(text),
          trailing: TextButton(onPressed: onPressed, child: Text(action)),
        ),
      );
}
