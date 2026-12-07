package de.untiswecker

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

object AlarmScheduler {

    fun schedule(context: Context, atMillis: Long) {
        val am = context.getSystemService(AlarmManager::class.java)
        val fire = firePendingIntent(context)
        if (Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()) {
            val show = PendingIntent.getActivity(
                context, 1, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE
            )
            am.setAlarmClock(AlarmManager.AlarmClockInfo(atMillis, show), fire)
        } else {
            // TODO: Nutzer auf fehlende Berechtigung für exakte Wecker hinweisen
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, fire)
        }
        AppSettings(context).nextAlarmMillis = atMillis
    }

    fun cancel(context: Context) {
        context.getSystemService(AlarmManager::class.java).cancel(firePendingIntent(context))
        AppSettings(context).nextAlarmMillis = 0L
    }

    private fun firePendingIntent(context: Context) = PendingIntent.getBroadcast(
        context, 0, Intent(context, AlarmReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )
}
