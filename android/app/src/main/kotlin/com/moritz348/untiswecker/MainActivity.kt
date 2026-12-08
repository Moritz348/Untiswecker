package com.moritz348.untiswecker

import android.media.AudioAttributes
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var preview: Ringtone? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "untiswecker/sounds")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "list" -> result.success(listSounds())
                        "copy" -> {
                            copySound(
                                Uri.parse(call.argument<String>("uri")!!),
                                File(call.argument<String>("path")!!),
                            )
                            result.success(null)
                        }
                        "play" -> {
                            play(call.argument<String>("uri"))
                            result.success(null)
                        }
                        "stop" -> {
                            stopPreview()
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("sound", e.message, null)
                }
            }
    }

    override fun onDestroy() {
        stopPreview()
        super.onDestroy()
    }

    /** Alarm tones first, then ringtones, each sorted by the phone. */
    private fun listSounds(): List<Map<String, String>> {
        val sounds = mutableListOf<Map<String, String>>()
        val seen = mutableSetOf<String>()
        for ((type, kind) in listOf(
            RingtoneManager.TYPE_ALARM to "alarm",
            RingtoneManager.TYPE_RINGTONE to "ringtone",
        )) {
            val manager = RingtoneManager(this)
            manager.setType(type)
            val cursor = manager.cursor
            while (cursor.moveToNext()) {
                val uri = manager.getRingtoneUri(cursor.position).toString()
                if (!seen.add(uri)) continue
                val title = cursor.getString(RingtoneManager.TITLE_COLUMN_INDEX)
                sounds.add(mapOf("title" to title, "uri" to uri, "kind" to kind))
            }
        }
        return sounds
    }

    private fun copySound(uri: Uri, target: File) {
        target.parentFile?.mkdirs()
        val input = contentResolver.openInputStream(uri)
            ?: throw IllegalStateException("Cannot open $uri")
        input.use { source -> target.outputStream().use { source.copyTo(it) } }
    }

    private fun play(uri: String?) {
        stopPreview()
        val sound = uri?.let { Uri.parse(it) }
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
        preview = RingtoneManager.getRingtone(this, sound)?.apply {
            audioAttributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            play()
        }
    }

    private fun stopPreview() {
        preview?.stop()
        preview = null
    }
}
