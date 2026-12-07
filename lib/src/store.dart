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

  String get language => _prefs.getString('language') ?? 'system';
  Future<void> setLanguage(String v) {
    languageSetting = v;
    return _prefs.setString('language', v);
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
      await _prefs.setStringList(
        'startTimes',
        [for (final s in t.startTimes) '$s'],
      );
    }
    await _prefs.setString('lastSuccess', DateTime.now().toIso8601String());
    await _prefs.remove('lastError');
  }

  Future<void> saveError(String message) =>
      _prefs.setString('lastError', message);

  String? get lastWarningDay => _prefs.getString('warnedOn');
  Future<void> setLastWarningDay(String v) => _prefs.setString('warnedOn', v);
}
