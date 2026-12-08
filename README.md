# Untiswecker

Alarms that follow your WebUntis timetable. The app only reads from WebUntis.

## Using the app

1. Install `untiswecker.apk` from the latest [release](https://github.com/Moritz348/Untiswecker/releases/latest).
2. Allow notifications, exact alarms and "ignore battery optimisation".
3. Connect WebUntis: on a computer, open your WebUntis profile, go to **Data access**, show the QR code and scan it. This works with school SSO accounts, if the school allows app access.
4. Under **Alarm times**, pick a lesson start (for example 07:50) and add as many exact ring times as you want.
5. Run **Settings → Test alarm** once.

How alarms are chosen:

- Only the first lesson of a day that is not cancelled counts. Days without lessons have no alarm.
- A start time without its own ring times uses those of your earliest configured start. If the lesson begins even earlier, they all move earlier by the difference.
- Alarms are planned 7 days ahead.
- The timetable is checked every 30 minutes, and every 15 minutes between 04:00 and 09:00. If checking fails, the alarms from the last successful check stay, and you are notified after 24 hours.

## Customising

Everything is under **Settings**:

- **Sound:** the phone's default alarm, five built-in tones, any alarm or ring tone on the phone, or your own audio file. Tap ▶ to listen first.
- **Volume, fade-in, vibration, "always this loud"** (rings even if the phone is turned down).
- **Snooze:** off or 3–15 minutes, from the ring screen or the notification.
- **Alarm title** shown while ringing.
- **Days:** choose the weekdays that get alarms.
- **Holiday pause:** no alarms up to a date you pick.
- **Change notices:** a notification when today's or tomorrow's first lesson moves or is cancelled, with the new alarm time.
- **Appearance:** language, light/dark theme and colour.

On the home screen, tap a coming alarm to skip just that one. Tap it again to bring it back.

Some phone makers stop background apps anyway. If checks stop happening, see <https://dontkillmyapp.com>.

## Updates

The app looks for a new GitHub release when it opens and a few times a day in the background. When there is one, you get a notification and a banner on the home screen. Tap it to see what changed and install it. The first time, Android asks you to allow "Install unknown apps" for Untiswecker. Your alarms and settings stay. You can also check by hand under **Settings → App**, or turn automatic checks off there.

Pushing a change to `main` builds a new release (`v1.1.<run>`) automatically. Its notes list the commit messages since the last release, and the app shows them before installing.

Once, add two secrets under *Repository → Settings → Secrets and variables → Actions*:

| Secret | Value |
| --- | --- |
| `KEYSTORE_BASE64` | content of `KEYSTORE_BASE64.txt` |
| `KEYSTORE_PASSWORD` | content of `KEYSTORE_PASSWORD.txt` |

Both files are in your local `untiswecker-signing` folder. **Back that folder up.** Android only installs an update signed with the same key. Never commit it.

## Development

```
flutter test
flutter build apk --release
```

## iOS (not yet built or tested)

The Dart code is shared. On a Mac you still need to:

- follow the [`alarm` iOS setup](https://github.com/gdelataillade/alarm/blob/main/help/INSTALL-IOS.md) for `AppDelegate.swift` (the `Info.plist` keys are already there),
- register the task `com.moritz348.untiswecker.check` as described by [`workmanager`](https://pub.dev/packages/workmanager),
- enable the permissions used by [`permission_handler`](https://pub.dev/packages/permission_handler) in the Podfile.

iOS limits apply: background checks run only when iOS decides, alarms do not ring if the app is swiped away, and updates must come through TestFlight or the App Store.
