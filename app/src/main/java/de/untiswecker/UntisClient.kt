package de.untiswecker

import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.time.LocalDate
import java.time.LocalTime

data class Lesson(val date: LocalDate, val start: LocalTime, val cancelled: Boolean)

class UntisException(message: String) : Exception(message)

/**
 * Minimaler Client für die WebUntis JSON-RPC-API.
 * Server z. B. "nessa.webuntis.com", Schule = Login-Name der Schule (steht im Login-Link als ?school=...).
 */
class UntisClient(server: String, school: String) {

    private val endpoint = "https://" +
        server.trim().removePrefix("https://").removePrefix("http://").substringBefore('/') +
        "/WebUntis/jsonrpc.do?school=" + URLEncoder.encode(school.trim(), "UTF-8")

    private var sessionId: String? = null

    /** Meldet sich an, lädt die Stunden im Zeitraum und meldet sich wieder ab. Blockierend – nicht im Main-Thread aufrufen! */
    fun fetchLessons(user: String, password: String, from: LocalDate, to: LocalDate): List<Lesson> {
        val auth = call(
            "authenticate",
            JSONObject().put("user", user).put("password", password).put("client", "UntisWecker")
        ) as? JSONObject ?: throw UntisException("Unerwartete Antwort beim Login")
        sessionId = auth.getString("sessionId")

        try {
            // Schüler-Konto: eigener Stundenplan (personType/personId), sonst Klasse (Typ 1)
            val personType = auth.optInt("personType")
            val personId = auth.optInt("personId")
            val (type, id) = if (personId > 0) personType to personId else 1 to auth.optInt("klasseId")

            val result = call(
                "getTimetable",
                JSONObject().put(
                    "options", JSONObject()
                        .put("element", JSONObject().put("id", id).put("type", type))
                        .put("startDate", from.toUntis())
                        .put("endDate", to.toUntis())
                )
            ) as? JSONArray ?: throw UntisException("Unerwartete Antwort beim Stundenplan")

            return (0 until result.length()).map { i ->
                val o = result.getJSONObject(i)
                val d = o.getInt("date")
                val t = o.getInt("startTime")
                Lesson(
                    date = LocalDate.of(d / 10000, d / 100 % 100, d % 100),
                    start = LocalTime.of(t / 100, t % 100),
                    cancelled = o.optString("code") == "cancelled"
                )
            }
        } finally {
            runCatching { call("logout", JSONObject()) }
        }
    }

    private fun call(method: String, params: JSONObject): Any? {
        val conn = URL(endpoint).openConnection() as HttpURLConnection
        conn.requestMethod = "POST"
        conn.doOutput = true
        conn.connectTimeout = 15_000
        conn.readTimeout = 20_000
        conn.setRequestProperty("Content-Type", "application/json")
        sessionId?.let { conn.setRequestProperty("Cookie", "JSESSIONID=$it") }

        val body = JSONObject().put("id", "1").put("method", method).put("params", params).put("jsonrpc", "2.0")
        conn.outputStream.use { it.write(body.toString().toByteArray()) }

        if (conn.responseCode !in 200..299) throw UntisException("HTTP ${conn.responseCode}")
        val json = JSONObject(conn.inputStream.bufferedReader().use { it.readText() })
        json.optJSONObject("error")?.let { err ->
            throw UntisException(
                when (err.optInt("code")) {
                    -8504 -> "Benutzername oder Passwort falsch"
                    -8500 -> "Schule nicht gefunden"
                    else -> err.optString("message", "Unbekannter Fehler")
                }
            )
        }
        return json.opt("result")
    }

    private fun LocalDate.toUntis() = year * 10000 + monthValue * 100 + dayOfMonth
}
