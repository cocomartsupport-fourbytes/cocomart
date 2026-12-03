import 'dart:js_interop';

@JS('window.open')
external JSAny? _openWindow(JSString url, JSString target, JSString features);

bool openExternalLink(String url) {
  _openWindow(url.toJS, '_blank'.toJS, 'noopener,noreferrer'.toJS);
  return true;
}
