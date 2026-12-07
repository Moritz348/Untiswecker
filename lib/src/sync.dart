import 'alarms.dart';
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

Future<void> _sync(bool fetch) async {
  final store = await Store.open();
  final credentials = await store.credentials();
  final now = DateTime.now();

  if (fetch && credentials != null) {
    try {
      final timetable = await UntisClient(credentials).fetch(
        DateTime(now.year, now.month, now.day),
        DateTime(now.year, now.month, now.day + 13),
      );
      await store.saveTimetable(timetable);
    } catch (e) {
      await store.saveError('$e');
    }
  }

  await applyAlarms(
    credentials != null && store.enabled
        ? planAlarms(lessons: store.lessons, rules: store.rules, now: now)
        : const [],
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
