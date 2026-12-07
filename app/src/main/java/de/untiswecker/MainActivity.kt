package de.untiswecker

import android.os.Bundle
import android.widget.Button
import android.widget.EditText
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.launch

class MainActivity : AppCompatActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)
        val s = AppSettings(this)

        val server = findViewById<EditText>(R.id.inputServer)
        val school = findViewById<EditText>(R.id.inputSchool)
        val user = findViewById<EditText>(R.id.inputUser)
        val password = findViewById<EditText>(R.id.inputPassword)
        val lead = findViewById<EditText>(R.id.inputLead)
        val status = findViewById<TextView>(R.id.statusText)

        server.setText(s.server); school.setText(s.school); user.setText(s.username)
        password.setText(s.password); lead.setText(s.leadMinutes.toString())

        // TODO: Berechtigungen anfragen (POST_NOTIFICATIONS, exakte Wecker, Vollbild-Benachrichtigung)
        findViewById<Button>(R.id.btnSave).setOnClickListener {
            s.server = server.text.toString().trim()
            s.school = school.text.toString().trim()
            s.username = user.text.toString().trim()
            s.password = password.text.toString()
            s.leadMinutes = lead.text.toString().toIntOrNull() ?: 60
            status.text = getString(R.string.syncing)
            lifecycleScope.launch { status.text = SyncManager.sync(this@MainActivity) }
        }
    }
}
