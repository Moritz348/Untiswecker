package de.untiswecker

import android.content.Context

/**
 * Einstellungen. TODO: Passwort verschlüsselt speichern (z. B. EncryptedSharedPreferences).
 */
class AppSettings(context: Context) {
    private val prefs = context.getSharedPreferences("settings", Context.MODE_PRIVATE)

    var server: String
        get() = prefs.getString("server", "") ?: ""
        set(v) = prefs.edit().putString("server", v).apply()
    var school: String
        get() = prefs.getString("school", "") ?: ""
        set(v) = prefs.edit().putString("school", v).apply()
    var username: String
        get() = prefs.getString("username", "") ?: ""
        set(v) = prefs.edit().putString("username", v).apply()
    var password: String
        get() = prefs.getString("password", "") ?: ""
        set(v) = prefs.edit().putString("password", v).apply()
    var leadMinutes: Int
        get() = prefs.getInt("leadMinutes", 60)
        set(v) = prefs.edit().putInt("leadMinutes", v).apply()
    var ignoreCancelled: Boolean
        get() = prefs.getBoolean("ignoreCancelled", true)
        set(v) = prefs.edit().putBoolean("ignoreCancelled", v).apply()
    var nextAlarmMillis: Long
        get() = prefs.getLong("nextAlarm", 0L)
        set(v) = prefs.edit().putLong("nextAlarm", v).apply()
}
