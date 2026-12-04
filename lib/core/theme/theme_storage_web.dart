import 'dart:js_interop';

@JS('localStorage')
external _Storage get _storage;

extension type _Storage(JSObject _) implements JSObject {
  external JSString? getItem(JSString key);
  external void setItem(JSString key, JSString value);
}

String? readSavedTheme() {
  try { return _storage.getItem('cocomart-theme'.toJS)?.toDart; }
  catch (_) { return null; }
}
Future<String?> readSavedThemeAsync() async => readSavedTheme();
void saveTheme(String value) {
  try { _storage.setItem('cocomart-theme'.toJS, value.toJS); }
  catch (_) { /* A blocked storage preference should not prevent using the app. */ }
}
