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
  int get id => time.millisecondsSinceEpoch ~/ 60000;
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
  return (
    times: [for (final t in rules[base]!) t + shift],
    usedFallback: true,
  );
}

List<PlannedAlarm> planAlarms({
  required Iterable<Lesson> lessons,
  required AlarmRules rules,
  required DateTime now,
  int horizonDays = 7,
}) {
  final end = DateTime(now.year, now.month, now.day + horizonDays + 1);
  final result = <int, PlannedAlarm>{};
  for (final first in firstLessons(lessons)) {
    final day = first.date;
    if (!day.isBefore(end)) continue;
    final choice = timesFor(rules, first.startMinutes);
    for (final minutes in choice.times) {
      final time = DateTime(day.year, day.month, day.day, 0, minutes);
      if (!time.isAfter(now)) continue;
      final alarm = PlannedAlarm(
        time: time,
        lessonStart:
            DateTime(day.year, day.month, day.day, 0, first.startMinutes),
        subject: first.subject,
        usedFallback: choice.usedFallback,
      );
      result[alarm.id] = alarm;
    }
  }
  return result.values.toList()..sort((a, b) => a.time.compareTo(b.time));
}
