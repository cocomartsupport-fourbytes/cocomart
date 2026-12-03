import 'package:flutter/material.dart';
import 'theme_storage_stub.dart' if (dart.library.html) 'theme_storage_web.dart' as storage;

final themeMode = ValueNotifier<ThemeMode>(switch (storage.readSavedTheme()) {
  'dark' => ThemeMode.dark,
  'light' => ThemeMode.light,
  _ => ThemeMode.system,
});

void toggleTheme() {
  themeMode.value = themeMode.value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
  storage.saveTheme(themeMode.value.name);
}
