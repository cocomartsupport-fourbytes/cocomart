import 'package:flutter/services.dart';

const _preferences = MethodChannel('copramart/preferences');

String? readSavedTheme() => null;

Future<String?> readSavedThemeAsync() async {
  try { return await _preferences.invokeMethod<String>('readTheme'); }
  catch (_) { return null; }
}

void saveTheme(String value) {
  _preferences.invokeMethod<void>('saveTheme', {'value': value})
    .then((_) {}, onError: (Object _) {});
}
