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

Some phone makers stop background apps anyway. If checks stop happening, see <https://dontkillmyapp.com>.

## Updates

**Settings → App update** installs the latest GitHub release. Pushing a change to `main` builds a new release automatically.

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
