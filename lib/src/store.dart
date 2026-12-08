import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'models.dart';
import 'untis_client.dart';

/// Everything saved on the phone. The login key is kept in secure storage.
class Store {
  Store(this._prefs);
  final SharedPreferences _prefs;
  static const _secure = FlutterSecureStorage();

  /// Reloads, because the background check runs in a separate isolate.
  static Future<Store> open() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final store = Store(prefs);
    languageSetting = store.language;
    return store;
  }

  // ---------------------------------------------------------------- WebUntis

  Future<UntisCredentials?> credentials() async {
    final text = await _secure.read(key: 'untis');
    if (text == null) return null;
    return UntisCredentials.fromJson(jsonDecode(text) as Map<String, dynamic>);
  }

  Future<void> saveCredentials(UntisCredentials? value) async {
    if (value == null) {
      await _secure.delete(key: 'untis');
    } else {
      await _secure.write(key: 'untis', value: jsonEncode(value.toJson()));
    }
    for (final key in ['lessons', 'startTimes', 'lastSuccess', 'lastError']) {
      await _prefs.remove(key);
    }
  }

  List<Lesson> get lessons => [
    for (final j in jsonDecode(_prefs.getString('lessons') ?? '[]') as List)
      Lesson.fromJson(j as Map<String, dynamic>),
  ];

  List<int> get startTimes => [
    for (final s in _prefs.getStringList('startTimes') ?? const <String>[])
      int.parse(s),
  ];

  DateTime? get lastSuccess =>
      DateTime.tryParse(_prefs.getString('lastSuccess') ?? '');
  String? get lastError => _prefs.getString('lastError');

  Future<void> saveTimetable(Timetable t) async {
    await _prefs.setString(
      'lessons',
      jsonEncode([for (final l in t.lessons) l.toJson()]),
    );
    if (t.startTimes.isNotEmpty) {
      await _prefs.setStringList('startTimes', [
        for (final s in t.startTimes) '$s',
      ]);
    }
    await _prefs.setString('lastSuccess', DateTime.now().toIso8601String());
    await _prefs.remove('lastError');
  }

  Future<void> saveError(String message) =>
      _prefs.setString('lastError', message);

  String? get lastWarningDay => _prefs.getString('warnedOn');
  Future<void> setLastWarningDay(String v) => _prefs.setString('warnedOn', v);

  // ------------------------------------------------------------ Alarm times

  AlarmRules get rules {
    final map = jsonDecode(_prefs.getString('rules') ?? '{}') as Map;
    return {
      for (final e in map.entries)
        int.parse(e.key as String): (e.value as List).cast<int>(),
    };
  }

  Future<void> saveRules(AlarmRules rules) => _prefs.setString(
    'rules',
    jsonEncode({
      for (final e in rules.entries) '${e.key}': e.value.toList()..sort(),
    }),
  );

  bool get enabled => _prefs.getBool('enabled') ?? true;
  Future<void> setEnabled(bool v) => _prefs.setBool('enabled', v);

  /// Weekdays with alarms, 1 = Monday … 7 = Sunday.
  Set<int> get weekdays =>
      (_prefs.getStringList('weekdays') ?? ['1', '2', '3', '4', '5', '6', '7'])
          .map(int.parse)
          .toSet();
  Future<void> setWeekdays(Set<int> v) => _prefs.setStringList('weekdays', [
    for (final d in v.toList()..sort()) '$d',
  ]);

  /// No alarms up to and including this day (holidays).
  DateTime? get pausedUntil =>
      DateTime.tryParse(_prefs.getString('pausedUntil') ?? '');
  Future<void> setPausedUntil(DateTime? v) => v == null
      ? _prefs.remove('pausedUntil')
      : _prefs.setString('pausedUntil', v.toIso8601String());

  /// Ids of single planned alarms the user switched off.
  Set<int> get skipped =>
      (_prefs.getStringList('skipped') ?? const []).map(int.parse).toSet();
  Future<void> setSkipped(Set<int> v) =>
      _prefs.setStringList('skipped', [for (final id in v) '$id']);

  // ------------------------------------------------------------ Alarm sound

  AlarmStyle get style => AlarmStyle.fromJson(
    jsonDecode(_prefs.getString('style') ?? '{}') as Map<String, dynamic>,
  );
  Future<void> saveStyle(AlarmStyle v) =>
      _prefs.setString('style', jsonEncode(v.toJson()));

  /// Tells you when tomorrow's first lesson changes.
  bool get notifyChanges => _prefs.getBool('notifyChanges') ?? true;
  Future<void> setNotifyChanges(bool v) => _prefs.setBool('notifyChanges', v);

  // ------------------------------------------------------------- Appearance

  String get language => _prefs.getString('language') ?? 'system';
  Future<void> setLanguage(String v) {
    languageSetting = v;
    return _prefs.setString('language', v);
  }

  /// ARGB seed colour of the theme.
  int get themeColor => _prefs.getInt('themeColor') ?? 0xFFFF5722;
  Future<void> setThemeColor(int v) => _prefs.setInt('themeColor', v);

  /// 'system', 'light' or 'dark'.
  String get themeMode => _prefs.getString('themeMode') ?? 'system';
  Future<void> setThemeMode(String v) => _prefs.setString('themeMode', v);

  // ---------------------------------------------------------------- Updates

  bool get autoUpdateCheck => _prefs.getBool('autoUpdateCheck') ?? true;
  Future<void> setAutoUpdateCheck(bool v) =>
      _prefs.setBool('autoUpdateCheck', v);

  DateTime? get lastUpdateCheck =>
      DateTime.tryParse(_prefs.getString('lastUpdateCheck') ?? '');

  /// The newest release found, as saved by the last check.
  Map<String, dynamic>? get availableUpdate {
    final text = _prefs.getString('availableUpdate');
    return text == null ? null : jsonDecode(text) as Map<String, dynamic>;
  }

  Future<void> saveUpdateCheck(Map<String, dynamic>? update) async {
    await _prefs.setString('lastUpdateCheck', DateTime.now().toIso8601String());
    if (update == null) {
      await _prefs.remove('availableUpdate');
    } else {
      await _prefs.setString('availableUpdate', jsonEncode(update));
    }
  }

  String? get notifiedUpdate => _prefs.getString('notifiedUpdate');
  Future<void> setNotifiedUpdate(String v) =>
      _prefs.setString('notifiedUpdate', v);
}

/// How an alarm sounds and behaves.
class AlarmStyle {
  const AlarmStyle({
    this.sound = defaultSound,
    this.soundName = '',
    this.volume = 0.9,
    this.forceVolume = false,
    this.fadeSeconds = 15,
    this.vibrate = true,
    this.snoozeMinutes = 5,
    this.title = '',
  });

  /// [defaultSound], `asset:NAME` or `file:PATH` (PATH inside Documents).
  static const defaultSound = 'default';

  final String sound;

  /// Shown for phone sounds and own files.
  final String soundName;
  final double volume;

  /// Sets the phone's alarm volume while ringing.
  final bool forceVolume;
  final int fadeSeconds;
  final bool vibrate;

  /// 0 turns snoozing off.
  final int snoozeMinutes;

  /// Empty means "Untiswecker".
  final String title;

  String get displayTitle =>
      title.trim().isEmpty ? 'Untiswecker' : title.trim();

  AlarmStyle copyWith({
    String? sound,
    String? soundName,
    double? volume,
    bool? forceVolume,
    int? fadeSeconds,
    bool? vibrate,
    int? snoozeMinutes,
    String? title,
  }) => AlarmStyle(
    sound: sound ?? this.sound,
    soundName: soundName ?? this.soundName,
    volume: volume ?? this.volume,
    forceVolume: forceVolume ?? this.forceVolume,
    fadeSeconds: fadeSeconds ?? this.fadeSeconds,
    vibrate: vibrate ?? this.vibrate,
    snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
    title: title ?? this.title,
  );

  Map<String, dynamic> toJson() => {
    'sound': sound,
    'soundName': soundName,
    'volume': volume,
    'forceVolume': forceVolume,
    'fadeSeconds': fadeSeconds,
    'vibrate': vibrate,
    'snoozeMinutes': snoozeMinutes,
    'title': title,
  };

  factory AlarmStyle.fromJson(Map<String, dynamic> j) => AlarmStyle(
    sound: j['sound'] as String? ?? defaultSound,
    soundName: j['soundName'] as String? ?? '',
    volume: (j['volume'] as num?)?.toDouble() ?? 0.9,
    forceVolume: j['forceVolume'] as bool? ?? false,
    fadeSeconds: j['fadeSeconds'] as int? ?? 15,
    vibrate: j['vibrate'] as bool? ?? true,
    snoozeMinutes: j['snoozeMinutes'] as int? ?? 5,
    title: j['title'] as String? ?? '',
  );
}
