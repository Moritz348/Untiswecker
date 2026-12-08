import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'i18n.dart';

const _syncId = 2, _changeId = 3, _updateId = 4;

Future<void> _show(
  int id,
  String channel,
  String channelName,
  String title,
  String body,
) async {
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );
  await plugin.show(
    id: id,
    title: title,
    body: body,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        channelName,
        importance: Importance.high,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(body),
      ),
      iOS: const DarwinNotificationDetails(),
    ),
  );
}

Future<void> showSyncWarning(String detail) => _show(
  _syncId,
  'sync',
  tr('Timetable problems', 'Probleme mit dem Stundenplan'),
  tr(
    'Timetable not checked for a day',
    'Stundenplan seit einem Tag nicht geprüft',
  ),
  tr(
    'Your alarms may be outdated. $detail',
    'Deine Wecker sind vielleicht veraltet. $detail',
  ),
);

Future<void> showLessonChange(String title, String body) => _show(
  _changeId,
  'changes',
  tr('Timetable changes', 'Stundenplanänderungen'),
  title,
  body,
);

Future<void> showUpdateAvailable(String version) => _show(
  _updateId,
  'update',
  tr('App updates', 'App-Updates'),
  tr('Update available', 'Update verfügbar'),
  tr(
    'Untiswecker $version is ready. Open the app to install it.',
    'Untiswecker $version ist bereit. Öffne die App, um es zu installieren.',
  ),
);
