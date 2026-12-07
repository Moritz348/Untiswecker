import 'dart:io';

/// 'system', 'en' or 'de'. Set from the saved settings.
String languageSetting = 'system';

bool get isGerman => languageSetting == 'system'
    ? Platform.localeName.toLowerCase().startsWith('de')
    : languageSetting == 'de';

String tr(String en, String de) => isGerman ? de : en;
