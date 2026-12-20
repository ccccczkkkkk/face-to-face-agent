import 'dart:async';

import 'package:flutter/material.dart';

import 'session_storage.dart';

const String _appLocaleSettingKey = 'app_locale';

final ValueNotifier<Locale?> appLocaleNotifier = ValueNotifier<Locale?>(null);

Future<void> loadAppLocale() async {
  try {
    final code = (await SessionStorage.loadAppSetting(
      _appLocaleSettingKey,
    )).trim();
    if (code.isEmpty || code == 'system') {
      appLocaleNotifier.value = null;
      return;
    }
    appLocaleNotifier.value = Locale(code);
  } catch (_) {
    // Fall back to system locale if local storage is unavailable.
  }
}

void setAppLocale(Locale? locale) {
  appLocaleNotifier.value = locale;
  unawaited(
    SessionStorage.saveAppSetting(
      _appLocaleSettingKey,
      locale?.languageCode ?? 'system',
    ),
  );
}
