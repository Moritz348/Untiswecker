package com.moritz348.untiswecker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.gdelataillade.alarm.alarm.BootReceiver
import dev.fluttercommunity.plus.androidalarmmanager.RebootBroadcastReceiver

/**
 * Android drops all scheduled alarms when an app is updated. This restores
 * them the same way the plugins do after a reboot.
 */
class UpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        val boot = Intent(Intent.ACTION_BOOT_COMPLETED)
        BootReceiver().onReceive(context, boot)
        RebootBroadcastReceiver().onReceive(context, boot)
    }
}
