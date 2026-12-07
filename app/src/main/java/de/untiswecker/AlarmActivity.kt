package de.untiswecker

import android.media.Ringtone
import android.media.RingtoneManager
import android.os.Bundle
import android.widget.Button
import androidx.appcompat.app.AppCompatActivity

/** Klingel-Bildschirm. TODO: Schlummern-Funktion, Lautstärke/Vibration. */
class AlarmActivity : AppCompatActivity() {
    private var ringtone: Ringtone? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_alarm)
        ringtone = RingtoneManager.getRingtone(this, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM))
        ringtone?.play()
        findViewById<Button>(R.id.btnStop).setOnClickListener { finish() }
    }

    override fun onDestroy() {
        ringtone?.stop()
        super.onDestroy()
    }
}
