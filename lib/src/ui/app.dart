import 'dart:async';

import 'package:alarm/alarm.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import 'home.dart';

class UntisweckerApp extends StatefulWidget {
  const UntisweckerApp({super.key});

  /// Redraws every screen after the language changes.
  static void rebuild(BuildContext context) =>
      context.findAncestorStateOfType<_UntisweckerAppState>()!._rebuild();

  @override
  State<UntisweckerApp> createState() => _UntisweckerAppState();
}

class _UntisweckerAppState extends State<UntisweckerApp> {
  Timer? _timer;
  bool _ringing = false;

  @override
  void initState() {
    super.initState();
    // Asked directly: the background check can take over the plugin's events.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) async {
      final ringing = await Alarm.isRinging();
      if (mounted && ringing != _ringing) setState(() => _ringing = ringing);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _rebuild() {
    void visit(Element element) {
      element.markNeedsBuild();
      element.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
    setState(() {});
  }

  Future<void> _stop() async {
    for (final alarm in await Alarm.getAlarms()) {
      if (await Alarm.isRinging(alarm.id)) await Alarm.stop(alarm.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness brightness) => ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.deepOrange,
            brightness: brightness,
          ),
        );
    return MaterialApp(
      title: 'Untiswecker',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      locale: Locale(isGerman ? 'de' : 'en'),
      supportedLocales: const [Locale('en'), Locale('de')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => Stack(
        children: [
          child!,
          if (_ringing)
            Material(
              child: SizedBox.expand(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.alarm, size: 120),
                    const SizedBox(height: 48),
                    FilledButton(
                      onPressed: _stop,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(240, 96),
                      ),
                      child: Text(
                        tr('Stop', 'Stopp'),
                        style: const TextStyle(fontSize: 32),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      home: const HomePage(),
    );
  }
}
