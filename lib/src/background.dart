import 'dart:io';
import 'dart:ui';

import 'package:alarm/alarm.dart';
import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import 'sync.dart';
import 'updater.dart';

const _checkId = 42;
const _taskName = 'com.moritz348.untiswecker.check';

/// Every 15 minutes in the early morning, otherwise every 30.
Duration checkInterval(DateTime now) => now.hour >= 4 && now.hour < 9
    ? const Duration(minutes: 15)
    : const Duration(minutes: 30);

Future<void> _runInBackground() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await Alarm.init();
  await syncNow();
  await checkForUpdateInBackground();
}

/// Android: exact wake-up that also fires while the phone sleeps.
@pragma('vm:entry-point')
Future<void> androidCheck() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  // Plan the next check first, so a crash below cannot end the chain.
  await _scheduleNext();
  await _runInBackground();
}

/// Backup on Android, and the way to check on iOS.
@pragma('vm:entry-point')
void workDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    await _runInBackground();
    return true;
  });
}

Future<void> _scheduleNext() => AndroidAlarmManager.oneShot(
  checkInterval(DateTime.now()),
  _checkId,
  androidCheck,
  exact: true,
  allowWhileIdle: true,
  wakeup: true,
  rescheduleOnReboot: true,
);

Future<void> startBackgroundChecks() async {
  if (Platform.isAndroid) {
    await AndroidAlarmManager.initialize();
    await _scheduleNext();
  }
  await Workmanager().initialize(workDispatcher);
  await Workmanager().registerPeriodicTask(
    _taskName,
    _taskName,
    frequency: const Duration(hours: 1),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
}
