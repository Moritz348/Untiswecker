import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:otp/otp.dart';

import 'models.dart';

/// Login data from the WebUntis "Data access" QR code.
class UntisCredentials {
  const UntisCredentials({
    required this.server,
    required this.school,
    required this.user,
    required this.key,
  });

  final String server;
  final String school;
  final String user;
  final String key;

  /// Returns null if [text] is not an Untis QR code.
  static UntisCredentials? fromQr(String text) {
    final uri = Uri.tryParse(text.trim());
    if (uri == null || uri.scheme != 'untis') return null;
    final q = uri.queryParameters;
    return create(
      server: q['url'] ?? '',
      school: q['school'] ?? '',
      user: q['user'] ?? '',
      key: q['key'] ?? '',
    );
  }

  /// Cleans up typed input. Returns null if a field is missing.
  static UntisCredentials? create({
    required String server,
    required String school,
    required String user,
    required String key,
  }) {
    var host = server.trim();
    if (host.contains('://')) host = Uri.tryParse(host)?.host ?? '';
    host = host.split('/').first;
    final cleanKey = key.replaceAll(' ', '').toUpperCase();
    if (host.isEmpty ||
        school.trim().isEmpty ||
        user.trim().isEmpty ||
        cleanKey.isEmpty) {
      return null;
    }
    return UntisCredentials(
      server: host,
      school: school.trim(),
      user: user.trim(),
      key: cleanKey,
    );
  }

  Map<String, String> toJson() =>
      {'server': server, 'school': school, 'user': user, 'key': key};

  factory UntisCredentials.fromJson(Map<String, dynamic> j) =>
      UntisCredentials(
        server: j['server'] as String,
        school: j['school'] as String,
        user: j['user'] as String,
        key: j['key'] as String,
      );
}

class UntisException implements Exception {
  UntisException(this.message);
  final String message;
  @override
  String toString() => message;
}

class Timetable {
  const Timetable(this.lessons, this.startTimes);
  final List<Lesson> lessons;

  /// Lesson start times of the school's time grid.
  final List<int> startTimes;
}

/// Read-only WebUntis client. It only logs in, reads and logs out.
class UntisClient {
  UntisClient(this.credentials, {http.Client? client})
      : _http = client ?? http.Client();

  final UntisCredentials credentials;
  final http.Client _http;
  static const _timeout = Duration(seconds: 25);
  static const _appId = 'Untiswecker';
  final _cookies = <String, String>{};

  Uri _uri(String path, Map<String, String> query) =>
      Uri.https(credentials.server, '/WebUntis/$path', query);

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'X-Requested-With': 'XMLHttpRequest',
        if (_cookies.isNotEmpty)
          'Cookie':
              _cookies.entries.map((e) => '${e.key}=${e.value}').join('; '),
      };

  Future<({dynamic result, http.Response response})> _rpc(
    String path,
    Map<String, String> query,
    String method,
    Object params,
  ) async {
    final response = await _http
        .post(
          _uri(path, query),
          headers: _headers,
          body: jsonEncode({
            'id': _appId,
            'method': method,
            'params': params,
            'jsonrpc': '2.0',
          }),
        )
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw UntisException('$method: HTTP ${response.statusCode}');
    }
    final body = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
    final error = body['error'];
    if (error != null) {
      throw UntisException('$method: ${error['message']} (${error['code']})');
    }
    return (result: body['result'], response: response);
  }

  Future<({int id, int type})> _login() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final otp = OTP.generateTOTPCodeString(
      credentials.key,
      now,
      algorithm: Algorithm.SHA1,
      isGoogle: true,
    );
    final login = await _rpc(
      'jsonrpc_intern.do',
      {'m': 'getUserData2017', 'school': credentials.school, 'v': 'i2.2'},
      'getUserData2017',
      [
        {
          'auth': {
            'clientTime': now,
            'user': credentials.user,
            'otp': int.parse(otp),
          },
        },
      ],
    );
    final session = RegExp(r'JSESSIONID=([^;,\s]+)')
        .firstMatch(login.response.headers['set-cookie'] ?? '')
        ?.group(1);
    if (session == null) throw UntisException('Login: no session');
    _cookies['JSESSIONID'] = session;
    _cookies['schoolname'] =
        '_${base64Encode(utf8.encode(credentials.school))}';

    const types = {'CLASS': 1, 'TEACHER': 2, 'STUDENT': 5};
    final result = login.result;
    final userData = result is Map ? result['userData'] : null;
    if (userData is Map) {
      final id = userData['elemId'];
      final type = types[userData['elemType']];
      if (id is int && id > 0 && type != null) return (id: id, type: type);
    }
    return _elementFromConfig();
  }

  Future<({int id, int type})> _elementFromConfig() async {
    final response = await _http
        .get(_uri('api/app/config', {}), headers: _headers)
        .timeout(_timeout);
    if (response.statusCode == 200) {
      final body = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
      final user = body['data']?['loginServiceConfig']?['user'];
      final id = user?['personId'];
      if (id is int && id > 0) {
        for (final person in (user['persons'] as List? ?? const [])) {
          if (person['id'] == id) return (id: id, type: person['type'] as int);
        }
        return (id: id, type: 5);
      }
    }
    throw UntisException('No timetable found for this account');
  }

  Future<Timetable> fetch(DateTime from, DateTime to) async {
    try {
      final element = await _login();
      final query = {'school': credentials.school};
      int day(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

      final timetable = await _rpc('jsonrpc.do', query, 'getTimetable', {
        'options': {
          'element': {'id': element.id, 'type': element.type},
          'startDate': day(from),
          'endDate': day(to),
          'subjectFields': ['id', 'name', 'longname'],
        },
      });
      final lessons = parseLessons(timetable.result as List);

      var startTimes = <int>[];
      try {
        final grid = await _rpc('jsonrpc.do', query, 'getTimegridUnits', {});
        startTimes = parseStartTimes(grid.result as List);
      } on UntisException {
        // Some accounts may not read the time grid; it is only a suggestion.
      }

      try {
        await _rpc('jsonrpc.do', query, 'logout', {});
      } catch (_) {}
      return Timetable(lessons, startTimes);
    } finally {
      _http.close();
    }
  }

  /// Untis writes 07:50 as the number 750.
  static int _minutes(Object? time) {
    final value = time as int;
    return (value ~/ 100) * 60 + value % 100;
  }

  static List<Lesson> parseLessons(List<dynamic> raw) => [
        for (final entry in raw)
          () {
            final date = entry['date'] as int;
            final subjects = entry['su'] as List? ?? const [];
            final subject = subjects.isEmpty
                ? (entry['lstext'] as String? ?? '')
                : (subjects.first['longname'] ??
                    subjects.first['name'] ??
                    '') as String;
            return Lesson(
              date: DateTime(date ~/ 10000, date ~/ 100 % 100, date % 100),
              startMinutes: _minutes(entry['startTime']),
              subject: subject,
              cancelled: entry['code'] == 'cancelled',
            );
          }(),
      ];

  static List<int> parseStartTimes(List<dynamic> days) => {
        for (final day in days)
          for (final unit in day['timeUnits'] as List)
            _minutes(unit['startTime']),
      }.toList()
        ..sort();
}
