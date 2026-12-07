import 'dart:io';

import 'package:alarm/alarm.dart';
import 'package:intl/intl.dart';

import 'i18n.dart';
import 'planner.dart';

const testAlarmId = 1;

/// Ids below this are not timetable alarms (the test alarm).
const _firstPlannedId = 1000;

AlarmSettings _settings(int id, DateTime time, String title, String body) =>
    AlarmSettings(
      id: id,
      dateTime: time,
      // No assetAudioPath: the phone's default alarm sound is used.
      volumeSettings: VolumeSettings.fade(
        fadeDuration: const Duration(seconds: 15),
        volume: 0.9,
      ),
      notificationSettings: NotificationSettings(
        title: title,
        body: body,
        stopButton: tr('Stop', 'Stopp'),
      ),
      // A later alarm must ring even if an earlier one was never stopped.
      allowAlarmOverlap: true,
      androidStopAlarmOnTermination: false,
      warningNotificationOnKill: Platform.isIOS,
    );

/// Makes the phone's scheduled alarms match [planned].
Future<void> applyAlarms(List<PlannedAlarm> planned) async {
  final now = DateTime.now();
  final existing = {for (final a in await Alarm.getAlarms()) a.id: a};
  final wanted = {for (final p in planned) p.id};

  for (final alarm in existing.values) {
    // Past alarms may be ringing right now, so they are left alone.
    if (alarm.id >= _firstPlannedId &&
        !wanted.contains(alarm.id) &&
        alarm.dateTime.isAfter(now)) {
      await Alarm.stop(alarm.id);
    }
  }

  for (final p in planned) {
    final body = '${tr('First lesson', 'Erste Stunde')} '
        '${DateFormat.Hm().format(p.lessonStart)}'
        '${p.subject.isEmpty ? '' : ' · ${p.subject}'}';
    final old = existing[p.id];
    if (old != null && old.notificationSettings.body == body) continue;
    await Alarm.set(alarmSettings: _settings(p.id, p.time, 'Untiswecker', body));
  }
}

Future<void> setTestAlarm() => Alarm.set(
      alarmSettings: _settings(
        testAlarmId,
        DateTime.now().add(const Duration(seconds: 15)),
        'Untiswecker',
        tr('Test alarm', 'Testwecker'),
      ),
    );
