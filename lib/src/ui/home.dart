import 'dart:async';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../background.dart';
import '../i18n.dart';
import '../models.dart';
import '../planner.dart';
import '../store.dart';
import '../sync.dart';
import '../updater.dart';
import 'rules.dart';
import 'settings.dart';
import 'setup.dart';
import 'update.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  Store? _store;
  bool _loggedIn = false;
  bool _busy = false;
  List<PlannedAlarm> _planned = [];
  Set<int> _skipped = {};
  List<Permission> _missing = [];
  Update? _update;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Keeps the countdown current.
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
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
    unawaited(_checkUpdate());
    await _refresh();
  }

  Future<void> _checkUpdate() async {
    final store = await Store.open();
    if (!Platform.isAndroid || !store.autoUpdateCheck) return;
    try {
      final update = await findUpdate();
      if (mounted) setState(() => _update = update);
    } catch (_) {
      // No connection: try again next time.
    }
  }

  Future<void> _load() async {
    final store = await Store.open();
    final loggedIn = await store.credentials() != null;
    final update = Platform.isAndroid ? await savedUpdate(store) : null;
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
      _planned = planFor(store, DateTime.now());
      _skipped = store.skipped;
      _missing = missing;
      _update = update;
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
    await _refresh(fetch: false);
  }

  Future<void> _toggleSkip(PlannedAlarm alarm) async {
    final store = _store!;
    final skipped = store.skipped;
    if (!skipped.remove(alarm.id)) skipped.add(alarm.id);
    await store.setSkipped(skipped);
    await _refresh(fetch: false);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            skipped.contains(alarm.id)
                ? '${DateFormat.Hm().format(alarm.time)} ${tr('will not ring', 'klingelt nicht')}'
                : '${DateFormat.Hm().format(alarm.time)} ${tr('will ring again', 'klingelt wieder')}',
          ),
        ),
      );
  }

  String _day(DateTime d) {
    final now = DateTime.now();
    if (sameDay(d, now)) return tr('Today', 'Heute');
    if (sameDay(d, DateTime(now.year, now.month, now.day + 1))) {
      return tr('Tomorrow', 'Morgen');
    }
    return DateFormat.MMMEd(isGerman ? 'de' : 'en').format(d);
  }

  String _countdown(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60;
    if (h >= 24) {
      return tr(
        'in ${d.inDays} d ${h % 24} h',
        'in ${d.inDays} T ${h % 24} Std',
      );
    }
    if (h > 0) return tr('in $h h $m min', 'in $h Std $m Min');
    return tr('in $m min', 'in $m Min');
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Untiswecker'),
        actions: [
          IconButton(
            tooltip: tr('Check timetable', 'Stundenplan prüfen'),
            icon: const Icon(Icons.refresh),
            onPressed: _busy ? null : _refresh,
          ),
          IconButton(
            tooltip: tr('Settings', 'Einstellungen'),
            icon: Badge(
              isLabelVisible: _update != null,
              child: const Icon(Icons.settings),
            ),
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
    final update = _update;
    final updateBanner = update == null
        ? null
        : Card(
            color: Theme.of(context).colorScheme.tertiaryContainer,
            child: ListTile(
              leading: const Icon(Icons.system_update),
              title: Text(tr('Update available', 'Update verfügbar')),
              subtitle: Text(
                '${update.version} · ${tr('tap to see what is new', 'tippe für die Neuerungen')}',
              ),
              onTap: () => showUpdateSheet(context, update),
            ),
          );

    if (!_loggedIn) {
      return [
        ?updateBanner,
        const SizedBox(height: 80),
        const Icon(Icons.alarm, size: 96),
        const SizedBox(height: 16),
        Text(
          tr(
            'Alarms that follow your timetable.',
            'Wecker, die deinem Stundenplan folgen.',
          ),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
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
    final paused = store.pausedUntil;
    final isPaused = paused != null && !paused.isBefore(today);
    final active = store.enabled
        ? _planned.where((p) => !_skipped.contains(p.id)).toList()
        : <PlannedAlarm>[];

    return [
      if (_busy) const LinearProgressIndicator(),
      ?updateBanner,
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
      if (isPaused)
        Card(
          child: ListTile(
            leading: const Icon(Icons.beach_access),
            title: Text(
              '${tr('Paused until', 'Pausiert bis')} '
              '${DateFormat.MMMEd(isGerman ? 'de' : 'en').format(paused)}',
            ),
            trailing: TextButton(
              onPressed: () async {
                await store.setPausedUntil(null);
                await _refresh(fetch: false);
              },
              child: Text(tr('Resume', 'Fortsetzen')),
            ),
          ),
        ),
      _nextAlarmCard(active.isEmpty ? null : active.first),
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
      _heading(
        tr('Coming alarms', 'Kommende Wecker'),
        tr('Tap one to skip it', 'Tippe einen an, um ihn auszulassen'),
      ),
      if (_planned.isEmpty)
        ListTile(title: Text(tr('None planned', 'Keine geplant'))),
      for (final a in _planned) _alarmTile(a, store.enabled),
      _heading(tr('First lessons', 'Erste Stunden')),
      if (upcoming.isEmpty)
        ListTile(
          title: Text(tr('No lessons found', 'Kein Unterricht gefunden')),
        ),
      for (final l in upcoming)
        ListTile(
          leading: const Icon(Icons.school),
          title: Text('${formatMinutes(l.startMinutes)}  ${_day(l.date)}'),
          subtitle: l.subject.isEmpty ? null : Text(l.subject),
          trailing:
              hasRules && timesFor(store.rules, l.startMinutes).usedFallback
              ? Text(tr('fallback', 'Ersatz'))
              : null,
        ),
    ];
  }

  Widget _nextAlarmCard(PlannedAlarm? next) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      color: scheme.primaryContainer,
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: next == null
            ? Row(
                children: [
                  Icon(
                    Icons.alarm_off,
                    size: 40,
                    color: scheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      tr(
                        'No alarm in the next 7 days',
                        'Kein Wecker in den nächsten 7 Tagen',
                      ),
                      style: text.titleMedium?.copyWith(
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Next alarm', 'Nächster Wecker'),
                    style: text.labelLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        DateFormat.Hm().format(next.time),
                        style: text.displayMedium?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${_day(next.time)}\n'
                          '${_countdown(next.time.difference(DateTime.now()))}',
                          style: text.titleMedium?.copyWith(
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${tr('First lesson', 'Erste Stunde')} '
                    '${DateFormat.Hm().format(next.lessonStart)}'
                    '${next.subject.isEmpty ? '' : ' · ${next.subject}'}',
                    style: text.bodyLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _alarmTile(PlannedAlarm a, bool enabled) {
    final skipped = _skipped.contains(a.id);
    final off = skipped || !enabled;
    final style = off
        ? TextStyle(
            decoration: TextDecoration.lineThrough,
            color: Theme.of(context).disabledColor,
          )
        : null;
    return ListTile(
      leading: Icon(skipped ? Icons.alarm_off : Icons.alarm),
      title: Text(
        '${DateFormat.Hm().format(a.time)}  ${_day(a.time)}',
        style: style,
      ),
      subtitle: Text(
        '${tr('First lesson', 'Erste Stunde')} ${DateFormat.Hm().format(a.lessonStart)}'
        '${a.subject.isEmpty ? '' : ' · ${a.subject}'}'
        '${skipped ? ' · ${tr('skipped', 'ausgelassen')}' : ''}',
      ),
      onTap: enabled ? () => _toggleSkip(a) : null,
    );
  }

  Widget _heading(String text, [String? hint]) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: Theme.of(context).textTheme.titleMedium),
        if (hint != null)
          Text(hint, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );

  Widget _warning(String text, String action, VoidCallback onPressed) => Card(
    color: Theme.of(context).colorScheme.errorContainer,
    child: ListTile(
      title: Text(text),
      trailing: TextButton(onPressed: onPressed, child: Text(action)),
    ),
  );
}
