import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:untiswecker/src/models.dart';
import 'package:untiswecker/src/planner.dart';
import 'package:untiswecker/src/store.dart';
import 'package:untiswecker/src/untis_client.dart';
import 'package:untiswecker/src/updater.dart';

Lesson lesson(int day, int start, {bool cancelled = false}) => Lesson(
  date: DateTime(2026, 12, day),
  startMinutes: start,
  cancelled: cancelled,
);

int hm(int h, int m) => h * 60 + m;

void main() {
  final now = DateTime(2026, 12, 7, 20);
  final rules = {
    hm(7, 50): [hm(6, 0), hm(6, 15)],
    hm(9, 40): [hm(8, 0)],
  };

  List<DateTime> plan(List<Lesson> lessons, [AlarmRules? r]) => [
    for (final a in planAlarms(lessons: lessons, rules: r ?? rules, now: now))
      a.time,
  ];

  test('uses the alarm times of the first lesson', () {
    expect(plan([lesson(8, hm(9, 40)), lesson(8, hm(7, 50))]), [
      DateTime(2026, 12, 8, 6, 0),
      DateTime(2026, 12, 8, 6, 15),
    ]);
  });

  test('a cancelled first lesson moves the alarm', () {
    expect(
      plan([lesson(8, hm(7, 50), cancelled: true), lesson(8, hm(9, 40))]),
      [DateTime(2026, 12, 8, 8, 0)],
    );
  });

  test('unknown later start uses the earliest rule unchanged', () {
    expect(plan([lesson(8, hm(11, 30))]).first, DateTime(2026, 12, 8, 6, 0));
  });

  test('unknown earlier start shifts the alarms earlier', () {
    expect(plan([lesson(8, hm(7, 0))]), [
      DateTime(2026, 12, 8, 5, 10),
      DateTime(2026, 12, 8, 5, 25),
    ]);
  });

  test('no past alarms, no rules, nothing beyond a week', () {
    expect(plan([lesson(7, hm(7, 50))]), isEmpty);
    expect(plan([lesson(8, hm(7, 50))], {}), isEmpty);
    expect(plan([lesson(20, hm(7, 50))]), isEmpty);
  });

  test('reads the QR code', () {
    final c = UntisCredentials.fromQr(
      'untis://setschool?url=abc.webuntis.com&school=My+School&user=max&key=ABCD2345&schoolNumber=1',
    )!;
    expect(
      [c.server, c.school, c.user, c.key],
      ['abc.webuntis.com', 'My School', 'max', 'ABCD2345'],
    );
    expect(UntisCredentials.fromQr('https://example.com'), isNull);
  });

  test('logs in with the key and only reads', () async {
    final methods = <String>[];
    final client = MockClient((request) async {
      final body = jsonDecode(request.body) as Map;
      final method = body['method'] as String;
      methods.add(method);
      Object? result = {};
      if (method == 'getUserData2017') {
        result = {
          'userData': {'elemId': 7, 'elemType': 'STUDENT'},
        };
      } else {
        expect(request.headers['Cookie'], contains('JSESSIONID=abc'));
      }
      if (method == 'getTimetable') {
        result = [
          {
            'date': 20261208,
            'startTime': 750,
            'su': [
              {'name': 'M', 'longname': 'Mathe'},
            ],
          },
          {'date': 20261209, 'startTime': 940, 'code': 'cancelled'},
        ];
      }
      if (method == 'getTimegridUnits') {
        result = [
          {
            'day': 2,
            'timeUnits': [
              {'startTime': 750},
            ],
          },
        ];
      }
      return http.Response(
        jsonEncode({'result': result}),
        200,
        headers: {'set-cookie': 'JSESSIONID=abc; Path=/WebUntis'},
      );
    });
    const credentials = UntisCredentials(
      server: 'abc.webuntis.com',
      school: 's',
      user: 'u',
      key: 'JBSWY3DPEHPK3PXP',
    );
    final t = await UntisClient(
      credentials,
      client: client,
    ).fetch(DateTime(2026, 12, 7), DateTime(2026, 12, 20));
    expect(t.lessons.first.startMinutes, hm(7, 50));
    expect(t.lessons.first.subject, 'Mathe');
    expect(t.lessons.last.cancelled, isTrue);
    expect(t.startTimes, [hm(7, 50)]);
    expect(methods, [
      'getUserData2017',
      'getTimetable',
      'getTimegridUnits',
      'logout',
    ]);
  });

  test('compares versions', () {
    expect(isNewer('v1.0.10', '1.0.9'), isTrue);
    expect(isNewer('v1.0.0', '1.0.0'), isFalse);
  });

  test('skips weekdays that are switched off and paused days', () {
    // 2026-12-08 is a Tuesday, 2026-12-09 a Wednesday.
    final lessons = [lesson(8, hm(7, 50)), lesson(9, hm(7, 50))];
    List<int> days({Set<int>? weekdays, DateTime? pausedUntil}) => [
      for (final a in planAlarms(
        lessons: lessons,
        rules: rules,
        now: now,
        weekdays: weekdays ?? const {1, 2, 3, 4, 5, 6, 7},
        pausedUntil: pausedUntil,
      ))
        a.time.day,
    ];
    expect(days(), [8, 8, 9, 9]);
    expect(days(weekdays: {3}), [9, 9]);
    expect(days(pausedUntil: DateTime(2026, 12, 8)), [9, 9]);
    expect(days(pausedUntil: DateTime(2026, 12, 9, 13)), isEmpty);
  });

  test('notices when tomorrow\'s first lesson moves or is cancelled', () {
    final before = [lesson(8, hm(7, 50)), lesson(8, hm(9, 40))];
    final moved = firstLessonChanges(
      before: before,
      after: [lesson(8, hm(7, 50), cancelled: true), lesson(8, hm(9, 40))],
      now: now,
    );
    expect(moved.single.before!.startMinutes, hm(7, 50));
    expect(moved.single.after!.startMinutes, hm(9, 40));

    final gone = firstLessonChanges(
      before: before,
      after: [
        lesson(8, hm(7, 50), cancelled: true),
        lesson(8, hm(9, 40), cancelled: true),
      ],
      now: now,
    );
    expect(gone.single.after, isNull);

    expect(firstLessonChanges(before: before, after: before, now: now), isEmpty);
    // Days the old timetable did not contain are not changes.
    expect(
      firstLessonChanges(before: [], after: before, now: now),
      isEmpty,
    );
  });

  test('alarm style survives saving', () {
    const style = AlarmStyle(
      sound: 'asset:chime',
      volume: 0.5,
      fadeSeconds: 0,
      vibrate: false,
      snoozeMinutes: 9,
      title: 'Aufstehen',
    );
    final back = AlarmStyle.fromJson(style.toJson());
    expect(back.toJson(), style.toJson());
    expect(AlarmStyle.fromJson({}).displayTitle, 'Untiswecker');
  });

  test('reads a GitHub release', () {
    final release = {
      'tag_name': 'v1.1.5',
      'body': '- New sounds',
      'assets': [
        {'name': 'notes.txt', 'browser_download_url': 'https://x/notes.txt'},
        {
          'name': 'untiswecker.apk',
          'browser_download_url': 'https://x/untiswecker.apk',
          'size': 1234,
        },
      ],
    };
    final update = parseRelease(release, '1.0.2')!;
    expect(update.version, 'v1.1.5');
    expect(update.url.toString(), 'https://x/untiswecker.apk');
    expect(update.notes, '- New sounds');
    expect(update.size, 1234);
    expect(Update.fromJson(update.toJson()).url, update.url);
    expect(parseRelease(release, '1.1.5'), isNull);
  });
}
