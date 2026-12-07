import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'i18n.dart';

Future<void> showSyncWarning(String detail) async {
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );
  await plugin.show(
    id: 2,
    title: tr(
      'Timetable not checked for a day',
      'Stundenplan seit einem Tag nicht geprüft',
    ),
    body: tr(
      'Your alarms may be outdated. $detail',
      'Deine Wecker sind vielleicht veraltet. $detail',
    ),
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        'sync',
        tr('Timetable problems', 'Probleme mit dem Stundenplan'),
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(),
    ),
  );
}
