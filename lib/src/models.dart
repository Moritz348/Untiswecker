/// One timetable entry. Times are school-local wall-clock time.
class Lesson {
  const Lesson({
    required this.date,
    required this.startMinutes,
    this.subject = '',
    this.cancelled = false,
  });

  /// Midnight of the lesson's day.
  final DateTime date;

  /// Minutes after midnight.
  final int startMinutes;
  final String subject;
  final bool cancelled;

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'start': startMinutes,
    'subject': subject,
    'cancelled': cancelled,
  };

  factory Lesson.fromJson(Map<String, dynamic> j) => Lesson(
    date: DateTime.parse(j['date'] as String),
    startMinutes: j['start'] as int,
    subject: j['subject'] as String? ?? '',
    cancelled: j['cancelled'] as bool? ?? false,
  );
}

/// Lesson start time (minutes after midnight) -> exact alarm times.
typedef AlarmRules = Map<int, List<int>>;

String formatMinutes(int minutes) {
  final m = minutes % (24 * 60);
  return '${(m ~/ 60).toString().padLeft(2, '0')}:'
      '${(m % 60).toString().padLeft(2, '0')}';
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
