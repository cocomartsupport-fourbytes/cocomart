import 'package:flutter/material.dart';
import 'theme_storage_stub.dart' if (dart.library.html) 'theme_storage_web.dart' as storage;

final themeMode = ValueNotifier<ThemeMode>(switch (storage.readSavedTheme()) {
  'dark' => ThemeMode.dark,
  'light' => ThemeMode.light,
  _ => ThemeMode.system,
});

bool _changedManually = false;

Future<void> initializeTheme() async {
  final saved = await storage.readSavedThemeAsync();
  if (_changedManually) return;
  if (saved == 'dark') themeMode.value = ThemeMode.dark;
  if (saved == 'light') themeMode.value = ThemeMode.light;
}

void toggleTheme() {
  _changedManually = true;
  themeMode.value = themeMode.value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
  storage.saveTheme(themeMode.value.name);
}
