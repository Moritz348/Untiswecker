# Untis-Wecker

Android-App, die sich mit WebUntis verbindet, den Beginn der ersten Stunde des nächsten
Schultags ermittelt und davor (mit einstellbarer Vorlaufzeit) einen Wecker stellt.

**Status: Grundgerüst.** Offene Punkte sind im Code als `TODO` markiert.

## Aufbau (`app/src/main/java/de/untiswecker`)

| Datei | Aufgabe |
|---|---|
| `UntisClient.kt` | WebUntis JSON-RPC: Login, Stundenplan laden, Logout |
| `AlarmPlanner.kt` | Ermittelt aus den Stunden den nächsten Weckzeitpunkt |
| `AlarmScheduler.kt` | Setzt/löscht den Wecker über `AlarmManager.setAlarmClock` |
| `SyncManager.kt` | Verbindet alles: laden → planen → Wecker stellen |
| `AlarmReceiver.kt` | Wird zur Weckzeit ausgelöst |
| `AlarmActivity.kt` | Klingel-Bildschirm |
| `BootReceiver.kt` | Stellt den Wecker nach Neustart wieder her |
| `AppSettings.kt` | Einstellungen (Server, Schule, Login, Vorlaufzeit) |
| `MainActivity.kt` | Eingabemaske + „Speichern & Synchronisieren“ |

## Server & Schule finden

Im Browser bei WebUntis anmelden; der Link sieht z. B. so aus:
`https://nessa.webuntis.com/WebUntis/?school=meine-schule`
→ Server = `nessa.webuntis.com`, Schule = `meine-schule`.

## Offene TODOs

- Klingeln per Benachrichtigung mit Full-Screen-Intent (Hintergrund-Activity-Starts sind ab Android 10 blockiert)
- Laufzeit-Berechtigungen anfragen (Benachrichtigungen, exakte Wecker)
- Hintergrund-Synchronisierung mit WorkManager
- Passwort verschlüsselt speichern
- Schlummern-Funktion

## Bauen

In Android Studio öffnen und starten – oder per GitHub Actions (`.github/workflows/build.yml`),
die APK liegt dann als Artefakt am Workflow-Lauf.
