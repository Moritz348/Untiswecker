import 'package:alarm/alarm.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'src/store.dart';
import 'src/ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  await Alarm.init();
  final store = await Store.open(); // Loads the language and theme.
  runApp(UntisweckerApp(store: store));
}
