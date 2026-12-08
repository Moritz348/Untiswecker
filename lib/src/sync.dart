import 'package:intl/intl.dart';

import 'alarms.dart';
import 'i18n.dart';
import 'models.dart';
import 'notify.dart';
import 'planner.dart';
import 'store.dart';
import 'untis_client.dart';

Future<void> _queue = Future.value();

/// Reads the timetable and updates the alarms. Calls run one after another.
///
/// If reading fails, the alarms are planned from the last successful read.
Future<void> syncNow({bool fetch = true}) {
  final run = _queue.then((_) => _sync(fetch));
  _queue = run.catchError((_) {});
  return run;
}

/// Every alarm of the coming week, skipped ones included, as the user set
/// them up.
List<PlannedAlarm> planFor(Store store, DateTime now) => planAlarms(
  lessons: store.lessons,
  rules: store.rules,
  now: now,
  weekdays: store.weekdays,
  pausedUntil: store.pausedUntil,
);

Future<void> _sync(bool fetch) async {
  final store = await Store.open();
  final credentials = await store.credentials();
  final now = DateTime.now();

  if (fetch && credentials != null) {
    final before = store.lessons;
    try {
      final timetable = await UntisClient(credentials).fetch(
        DateTime(now.year, now.month, now.day),
        DateTime(now.year, now.month, now.day + 13),
      );
      await store.saveTimetable(timetable);
      if (store.enabled && store.notifyChanges) {
        await _announceChanges(store, before, timetable.lessons, now);
      }
    } catch (e) {
      await store.saveError('$e');
    }
  }

  // Forget skips of alarms that are over.
  final skipped = store.skipped;
  final planned = planFor(store, now);
  final stillPlanned = {for (final p in planned) p.id};
  if (skipped.any((id) => !stillPlanned.contains(id))) {
    await store.setSkipped(skipped.intersection(stillPlanned));
  }

  await applyAlarms(
    credentials != null && store.enabled
        ? [
            for (final p in planned)
              if (!skipped.contains(p.id)) p,
          ]
        : const [],
    store.style,
  );

  final last = store.lastSuccess;
  final today = '${now.year}-${now.month}-${now.day}';
  if (store.enabled &&
      store.lastError != null &&
      last != null &&
      now.difference(last) > const Duration(hours: 24) &&
      store.lastWarningDay != today) {
    await store.setLastWarningDay(today);
    await showSyncWarning(store.lastError!);
  }
}

Future<void> _announceChanges(
  Store store,
  List<Lesson> before,
  List<Lesson> after,
  DateTime now,
) async {
  for (final change in firstLessonChanges(
    before: before,
    after: after,
    now: now,
  )) {
    final day = change.day;
    if (!dayIsActive(
      day,
      weekdays: store.weekdays,
      pausedUntil: store.pausedUntil,
    )) {
      continue;
    }
    final isToday = sameDay(day, now);
    final when = isToday ? tr('Today', 'Heute') : tr('Tomorrow', 'Morgen');
    final was = change.before;
    final next = change.after;
    final title = next == null
        ? tr('$when: no lessons', '$when: kein Unterricht')
        : was == null
        ? tr('$when: lessons after all', '$when: doch Unterricht')
        : next.startMinutes > was.startMinutes
        ? tr('$when: sleep longer!', '$when: länger schlafen!')
        : tr('$when: school starts earlier', '$when: Schule beginnt früher');
    final parts = <String>[
      if (next != null)
        '${tr('First lesson', 'Erste Stunde')} ${formatMinutes(next.startMinutes)}'
            '${next.subject.isEmpty ? '' : ' · ${next.subject}'}',
      if (was != null)
        '(${tr('was', 'vorher')} ${formatMinutes(was.startMinutes)})',
    ];
    final alarms = planFor(store, now)
        .where((p) => sameDay(p.time, day) && !store.skipped.contains(p.id))
        .map((p) => DateFormat.Hm().format(p.time))
        .toList();
    parts.add(
      alarms.isEmpty
          ? tr('No alarm.', 'Kein Wecker.')
          : '${tr('Alarm', 'Wecker')}: ${alarms.join(', ')}',
    );
    await showLessonChange(title, parts.join(' '));
  }
}
