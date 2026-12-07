package de.untiswecker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Wird vom AlarmManager zur Weckzeit aufgerufen. */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // TODO: Benachrichtigung mit Alarm-Ton (USAGE_ALARM) + FullScreenIntent auf AlarmActivity
        //       statt direktem Activity-Start (wird ab Android 10 im Hintergrund blockiert).
        context.startActivity(
            Intent(context, AlarmActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
        // TODO: Danach direkt den Wecker für den nächsten Schultag planen (SyncManager)
    }
}
