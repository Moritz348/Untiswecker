package de.untiswecker

import java.time.LocalDateTime

data class PlannedAlarm(val alarmTime: LocalDateTime, val firstLesson: LocalDateTime)

object AlarmPlanner {
    /** Nächster Weckzeitpunkt: erste Stunde des nächsten Schultags minus Vorlaufzeit, der noch in der Zukunft liegt. */
    fun findNext(
        lessons: List<Lesson>,
        leadMinutes: Long,
        ignoreCancelled: Boolean,
        now: LocalDateTime = LocalDateTime.now()
    ): PlannedAlarm? =
        lessons
            .filter { !(ignoreCancelled && it.cancelled) }
            .groupBy { it.date }
            .toSortedMap()
            .values
            .map { day -> day.minBy { it.start } }
            .map { first ->
                val start = first.date.atTime(first.start)
                PlannedAlarm(start.minusMinutes(leadMinutes), start)
            }
            .firstOrNull { it.alarmTime.isAfter(now) }
}
