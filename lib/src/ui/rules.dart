import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../models.dart';
import '../store.dart';
import '../sync.dart';

/// For every lesson start time: the exact times the phone should ring.
class RulesPage extends StatefulWidget {
  const RulesPage({super.key});

  @override
  State<RulesPage> createState() => _RulesPageState();
}

class _RulesPageState extends State<RulesPage> {
  Store? _store;
  AlarmRules _rules = {};

  /// Start times shown on screen, including those without alarms yet.
  final _starts = <int>{};

  @override
  void initState() {
    super.initState();
    Store.open().then((store) {
      if (!mounted) return;
      setState(() {
        _store = store;
        _rules = store.rules;
        _starts
          ..addAll(_rules.keys)
          ..addAll([
            for (final l in store.lessons)
              if (!l.cancelled) l.startMinutes,
          ]);
      });
    });
  }

  Future<void> _save() async {
    _rules.removeWhere((_, times) => times.isEmpty);
    setState(() {});
    await _store!.saveRules(_rules);
    await syncNow(fetch: false);
  }

  Future<int?> _pickTime(int initial, String help) async {
    final picked = await showTimePicker(
      context: context,
      helpText: help,
      initialTime: TimeOfDay(hour: initial ~/ 60 % 24, minute: initial % 60),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    return picked == null ? null : picked.hour * 60 + picked.minute;
  }

  Future<void> _addAlarm(int start, [int? replacing]) async {
    final times = [...?_rules[start]];
    final suggestion = times.isEmpty ? start - 60 : times.last + 5;
    final time = await _pickTime(
      replacing ?? suggestion.clamp(0, 1439),
      '${tr('Ring when school starts at', 'Klingeln bei Schulbeginn um')} ${formatMinutes(start)}',
    );
    if (time == null) return;
    times.remove(replacing);
    if (!times.contains(time)) times.add(time);
    _rules[start] = times..sort();
    await _save();
  }

  Future<void> _addStart() async {
    final start = await _pickTime(
      8 * 60,
      tr('Lesson start time', 'Beginn der Stunde'),
    );
    if (start != null) setState(() => _starts.add(start));
  }

  @override
  Widget build(BuildContext context) {
    final starts = _starts.toList()..sort();
    final suggestions = (_store?.startTimes ?? const <int>[])
        .where((s) => !_starts.contains(s))
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(tr('Alarm times', 'Weckzeiten'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            tr(
              'Choose the exact ring times for each first-lesson start. A start without its own times uses those of your earliest one.',
              'Wähle für jeden Schulbeginn die genauen Weckzeiten. Ein Beginn ohne eigene Zeiten nutzt die deines frühesten.',
            ),
          ),
          const SizedBox(height: 8),
          for (final start in starts)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${tr('Starts', 'Beginn')} ${formatMinutes(start)}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final time in _rules[start] ?? const <int>[])
                          InputChip(
                            label: Text(formatMinutes(time)),
                            onPressed: () => _addAlarm(start, time),
                            onDeleted: () {
                              _rules[start]!.remove(time);
                              _save();
                            },
                          ),
                        ActionChip(
                          avatar: const Icon(Icons.add),
                          label: Text(tr('Alarm', 'Wecker')),
                          onPressed: () => _addAlarm(start),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(tr('Add a lesson start', 'Schulbeginn hinzufügen')),
            Wrap(
              spacing: 8,
              children: [
                for (final s in suggestions)
                  ActionChip(
                    label: Text(formatMinutes(s)),
                    onPressed: () => setState(() => _starts.add(s)),
                  ),
              ],
            ),
          ],
          TextButton.icon(
            onPressed: _store == null ? null : _addStart,
            icon: const Icon(Icons.more_time),
            label: Text(tr('Other start time', 'Andere Startzeit')),
          ),
        ],
      ),
    );
  }
}
