import 'dart:async';

import 'package:alarm/alarm.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../alarms.dart';
import '../i18n.dart';
import '../store.dart';
import 'home.dart';

/// Colours the user can pick for the app.
const themeColors = <int>[
  0xFFFF5722, // orange
  0xFFE91E63, // pink
  0xFF9C27B0, // purple
  0xFF3F51B5, // indigo
  0xFF2196F3, // blue
  0xFF009688, // teal
  0xFF4CAF50, // green
  0xFFFFC107, // amber
  0xFF795548, // brown
  0xFF607D8B, // grey
];

class UntisweckerApp extends StatefulWidget {
  const UntisweckerApp({super.key, required this.store});
  final Store store;

  /// Redraws every screen after the language or the theme changes.
  static Future<void> rebuild(BuildContext context) =>
      context.findAncestorStateOfType<_UntisweckerAppState>()!._rebuild();

  @override
  State<UntisweckerApp> createState() => _UntisweckerAppState();
}

class _UntisweckerAppState extends State<UntisweckerApp> {
  Timer? _timer;
  AlarmSettings? _ringing;
  late Store _store = widget.store;

  @override
  void initState() {
    super.initState();
    // Asked directly: the background check can take over the plugin's events.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) async {
      final ringing = await ringingAlarm();
      if (mounted && ringing?.id != _ringing?.id) {
        setState(() => _ringing = ringing);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _rebuild() async {
    final store = await Store.open();
    if (!mounted) return;
    void visit(Element element) {
      element.markNeedsBuild();
      element.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
    setState(() => _store = store);
  }

  Future<void> _stop() async {
    await stopRinging();
    if (mounted) setState(() => _ringing = null);
  }

  Future<void> _snooze() async {
    final style = (await Store.open()).style;
    await snoozeRinging(style, style.snoozeMinutes);
    if (mounted) setState(() => _ringing = null);
  }

  @override
  Widget build(BuildContext context) {
    final seed = Color(_store.themeColor);
    ThemeData theme(Brightness brightness) => ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: seed,
        brightness: brightness,
      ),
    );
    return MaterialApp(
      title: 'Untiswecker',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeMode: switch (_store.themeMode) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      locale: Locale(isGerman ? 'de' : 'en'),
      supportedLocales: const [Locale('en'), Locale('de')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => Stack(
        children: [
          child!,
          if (_ringing != null)
            _RingScreen(
              alarm: _ringing!,
              snoozeMinutes: _store.style.snoozeMinutes,
              onStop: _stop,
              onSnooze: _snooze,
            ),
        ],
      ),
      home: const HomePage(),
    );
  }
}

class _RingScreen extends StatelessWidget {
  const _RingScreen({
    required this.alarm,
    required this.snoozeMinutes,
    required this.onStop,
    required this.onSnooze,
  });

  final AlarmSettings alarm;
  final int snoozeMinutes;
  final VoidCallback onStop;
  final VoidCallback onSnooze;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Material(
      color: scheme.primaryContainer,
      child: SafeArea(
        child: SizedBox.expand(
          child: Column(
            children: [
              const Spacer(),
              Icon(Icons.alarm, size: 72, color: scheme.onPrimaryContainer),
              const SizedBox(height: 16),
              StreamBuilder<DateTime>(
                stream: Stream.periodic(
                  const Duration(seconds: 1),
                  (_) => DateTime.now(),
                ),
                initialData: DateTime.now(),
                builder: (context, snap) => Text(
                  DateFormat.Hm().format(snap.data!),
                  style: text.displayLarge?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w300,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                alarm.notificationSettings.title,
                style: text.headlineSmall?.copyWith(
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  alarm.notificationSettings.body,
                  textAlign: TextAlign.center,
                  style: text.titleMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
              const Spacer(),
              if (snoozeMinutes > 0)
                OutlinedButton.icon(
                  onPressed: onSnooze,
                  icon: const Icon(Icons.snooze),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(240, 64),
                  ),
                  label: Text(
                    '${tr('Snooze', 'Schlummern')} $snoozeMinutes min',
                    style: const TextStyle(fontSize: 20),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onStop,
                style: FilledButton.styleFrom(minimumSize: const Size(240, 96)),
                child: Text(
                  tr('Stop', 'Stopp'),
                  style: const TextStyle(fontSize: 32),
                ),
              ),
              const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }
}
