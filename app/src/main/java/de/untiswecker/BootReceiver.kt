package de.untiswecker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Nach Neustart gehen Alarme verloren – hier neu setzen. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val next = AppSettings(context).nextAlarmMillis
        if (next > System.currentTimeMillis()) AlarmScheduler.schedule(context, next)
    }
}
