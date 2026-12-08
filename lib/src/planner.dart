import 'models.dart';

class PlannedAlarm {
  const PlannedAlarm({
    required this.time,
    required this.lessonStart,
    required this.subject,
    required this.usedFallback,
  });

  final DateTime time;
  final DateTime lessonStart;
  final String subject;
  final bool usedFallback;

  /// Stable per minute, so re-planning never creates duplicates.
  int get id => idForTime(time);

  static int idForTime(DateTime time) => time.millisecondsSinceEpoch ~/ 60000;
}

/// The first lesson that actually takes place on each day, oldest day first.
List<Lesson> firstLessons(Iterable<Lesson> lessons) {
  final byDay = <DateTime, Lesson>{};
  for (final lesson in lessons) {
    if (lesson.cancelled) continue;
    final current = byDay[lesson.date];
    if (current == null || lesson.startMinutes < current.startMinutes) {
      byDay[lesson.date] = lesson;
    }
  }
  return byDay.values.toList()..sort((a, b) => a.date.compareTo(b.date));
}

/// The alarm times for a day whose first lesson starts at [startMinutes].
///
/// A start time without its own alarms uses those of the earliest configured
/// start time. If the lesson begins even earlier than that, all of them move
/// earlier by the difference so none of them is too late.
({List<int> times, bool usedFallback}) timesFor(
  AlarmRules rules,
  int startMinutes,
) {
  final own = rules[startMinutes];
  if (own != null && own.isNotEmpty) return (times: own, usedFallback: false);

  final configured = rules.keys.where((k) => rules[k]!.isNotEmpty).toList()
    ..sort();
  if (configured.isEmpty) return (times: const [], usedFallback: true);

  final base = configured.first;
  final shift = startMinutes < base ? startMinutes - base : 0;
  return (times: [for (final t in rules[base]!) t + shift], usedFallback: true);
}

/// Whether a school day gets alarms at all.
bool dayIsActive(
  DateTime day, {
  Set<int> weekdays = const {1, 2, 3, 4, 5, 6, 7},
  DateTime? pausedUntil,
}) {
  if (!weekdays.contains(day.weekday)) return false;
  if (pausedUntil != null) {
    final end = DateTime(pausedUntil.year, pausedUntil.month, pausedUntil.day);
    if (!day.isAfter(end)) return false;
  }
  return true;
}

/// All alarms of the next [horizonDays] days. Skipped alarms are included;
/// the caller decides what to do with them.
List<PlannedAlarm> planAlarms({
  required Iterable<Lesson> lessons,
  required AlarmRules rules,
  required DateTime now,
  int horizonDays = 7,
  Set<int> weekdays = const {1, 2, 3, 4, 5, 6, 7},
  DateTime? pausedUntil,
}) {
  final end = DateTime(now.year, now.month, now.day + horizonDays + 1);
  final result = <int, PlannedAlarm>{};
  for (final first in firstLessons(lessons)) {
    final day = first.date;
    if (!day.isBefore(end)) continue;
    if (!dayIsActive(day, weekdays: weekdays, pausedUntil: pausedUntil)) {
      continue;
    }
    final choice = timesFor(rules, first.startMinutes);
    for (final minutes in choice.times) {
      final time = DateTime(day.year, day.month, day.day, 0, minutes);
      if (!time.isAfter(now)) continue;
      final alarm = PlannedAlarm(
        time: time,
        lessonStart: DateTime(
          day.year,
          day.month,
          day.day,
          0,
          first.startMinutes,
        ),
        subject: first.subject,
        usedFallback: choice.usedFallback,
      );
      result[alarm.id] = alarm;
    }
  }
  return result.values.toList()..sort((a, b) => a.time.compareTo(b.time));
}

/// A day whose first lesson moved after the timetable was read again.
class FirstLessonChange {
  const FirstLessonChange(this.day, this.before, this.after);
  final DateTime day;

  /// The first lesson, null when the day had none that takes place.
  final Lesson? before;
  final Lesson? after;
}

/// Compares the first lessons of today (if it has not begun yet) and
/// tomorrow between two reads of the timetable.
List<FirstLessonChange> firstLessonChanges({
  required Iterable<Lesson> before,
  required Iterable<Lesson> after,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final oldFirst = {for (final l in firstLessons(before)) l.date: l};
  final newFirst = {for (final l in firstLessons(after)) l.date: l};
  // A day the old read knew nothing about is not a change.
  final knownDays = {for (final l in before) l.date};
  final changes = <FirstLessonChange>[];
  for (final day in [today, DateTime(now.year, now.month, now.day + 1)]) {
    if (!knownDays.contains(day)) continue;
    final a = oldFirst[day], b = newFirst[day];
    if (a?.startMinutes == b?.startMinutes) continue;
    final nowMinutes = now.hour * 60 + now.minute;
    if (day == today && a != null && a.startMinutes <= nowMinutes) continue;
    changes.add(FirstLessonChange(day, a, b));
  }
  return changes;
}
