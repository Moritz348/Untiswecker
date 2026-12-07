package de.untiswecker

import android.content.Context
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.time.LocalDate
import java.time.ZoneId

object SyncManager {
    /** Holt den Stundenplan und stellt den Wecker. Gibt eine Statusmeldung zurück. */
    suspend fun sync(context: Context): String = withContext(Dispatchers.IO) {
        val s = AppSettings(context)
        try {
            val today = LocalDate.now()
            val lessons = UntisClient(s.server, s.school)
                .fetchLessons(s.username, s.password, today, today.plusDays(13))
            val next = AlarmPlanner.findNext(lessons, s.leadMinutes.toLong(), s.ignoreCancelled)
            if (next == null) {
                AlarmScheduler.cancel(context)
                "Keine Stunden in den nächsten 14 Tagen – kein Wecker gestellt."
            } else {
                AlarmScheduler.schedule(
                    context, next.alarmTime.atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
                )
                "Wecker: ${next.alarmTime} (erste Stunde ${next.firstLesson.toLocalTime()})"
            }
        } catch (e: Exception) {
            "Fehler: ${e.message}"
        }
    }
    // TODO: Regelmäßig im Hintergrund synchronisieren (WorkManager, z. B. alle 3 Stunden)
}
