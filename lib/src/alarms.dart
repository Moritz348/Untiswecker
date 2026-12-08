import 'dart:io';

import 'package:alarm/alarm.dart';
import 'package:intl/intl.dart';

import 'i18n.dart';
import 'planner.dart';
import 'sounds.dart';
import 'store.dart';

const testAlarmId = 1;

/// Ids 2 … 999 are snoozes started from the ring screen.
const _firstSnoozeId = 2;

/// Ids below this are not timetable alarms (test alarm and snoozes).
const _firstPlannedId = 1000;

AlarmSettings buildAlarm(int id, DateTime time, String body, AlarmStyle style) {
  final volume = style.volume.clamp(0.05, 1.0);
  final snooze = style.snoozeMinutes > 0 && Platform.isAndroid
      ? Duration(minutes: style.snoozeMinutes)
      : null;
  return AlarmSettings(
    id: id,
    dateTime: time,
    assetAudioPath: alarmAudioPath(style.sound),
    volumeSettings: style.fadeSeconds > 0
        ? VolumeSettings.fade(
            fadeDuration: Duration(seconds: style.fadeSeconds),
            volume: volume,
            volumeEnforced: style.forceVolume,
          )
        : VolumeSettings.fixed(
            volume: volume,
            volumeEnforced: style.forceVolume,
          ),
    notificationSettings: NotificationSettings(
      title: style.displayTitle,
      body: body,
      stopButton: tr('Stop', 'Stopp'),
      androidSnoozeButton: snooze == null
          ? null
          : '${tr('Snooze', 'Schlummern')} ${style.snoozeMinutes} min',
    ),
    androidSnoozeDuration: snooze,
    vibrate: style.vibrate,
    // A later alarm must ring even if an earlier one was never stopped.
    allowAlarmOverlap: true,
    androidStopAlarmOnTermination: false,
    warningNotificationOnKill: Platform.isIOS,
    // Lets a re-plan see whether anything about the alarm changed.
    payload: '$body|${style.toJson()}',
  );
}

String alarmBody(PlannedAlarm p) =>
    '${tr('First lesson', 'Erste Stunde')} '
    '${DateFormat.Hm().format(p.lessonStart)}'
    '${p.subject.isEmpty ? '' : ' · ${p.subject}'}';

/// Makes the phone's scheduled alarms match [planned].
Future<void> applyAlarms(List<PlannedAlarm> planned, AlarmStyle style) async {
  final now = DateTime.now();
  final existing = {for (final a in await Alarm.getAlarms()) a.id: a};
  final wanted = {for (final p in planned) p.id};

  for (final alarm in existing.values) {
    if (alarm.id < _firstPlannedId || wanted.contains(alarm.id)) continue;
    // Past alarms may be ringing right now, so they are left alone.
    if (!alarm.dateTime.isAfter(now)) continue;
    // A snooze from the notification moves the alarm away from the minute
    // its id stands for. It must still ring.
    if (PlannedAlarm.idForTime(alarm.dateTime) != alarm.id) continue;
    await Alarm.stop(alarm.id);
  }

  for (final p in planned) {
    final settings = buildAlarm(p.id, p.time, alarmBody(p), style);
    if (existing[p.id]?.payload == settings.payload) continue;
    await Alarm.set(alarmSettings: settings);
  }
}

Future<void> setTestAlarm(AlarmStyle style, {int seconds = 15}) => Alarm.set(
  alarmSettings: buildAlarm(
    testAlarmId,
    DateTime.now().add(Duration(seconds: seconds)),
    tr('Test alarm', 'Testwecker'),
    style,
  ),
);

/// Stops every ringing alarm and rings again in [minutes].
Future<DateTime> snoozeRinging(AlarmStyle style, int minutes) async {
  String body = tr('Snoozed', 'Geschlummert');
  for (final alarm in await Alarm.getAlarms()) {
    if (await Alarm.isRinging(alarm.id)) {
      body = alarm.notificationSettings.body;
      await Alarm.stop(alarm.id);
    }
  }
  final time = DateTime.now().add(Duration(minutes: minutes));
  final id =
      _firstSnoozeId +
      PlannedAlarm.idForTime(time) % (_firstPlannedId - _firstSnoozeId);
  await Alarm.set(alarmSettings: buildAlarm(id, time, body, style));
  return time;
}

Future<void> stopRinging() async {
  for (final alarm in await Alarm.getAlarms()) {
    if (await Alarm.isRinging(alarm.id)) await Alarm.stop(alarm.id);
  }
}

/// The alarm ringing now, if any.
Future<AlarmSettings?> ringingAlarm() async {
  for (final alarm in await Alarm.getAlarms()) {
    if (await Alarm.isRinging(alarm.id)) return alarm;
  }
  return null;
}
