import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Reads optional `window.TETRIS_ONLINE_CONFIG` object from web/online_config.js.
Map<String, dynamic> readJsOnlineConfig() {
  try {
    final win = web.window as JSObject;
    final raw = win.getProperty('TETRIS_ONLINE_CONFIG'.toJS);
    if (raw == null || raw.isUndefinedOrNull) return const {};
    final obj = raw as JSObject;
    final out = <String, dynamic>{};
    for (final key in const [
      'PEERJS_HOST',
      'PEERJS_PORT',
      'PEERJS_PATH',
      'PEERJS_KEY',
      'PEERJS_SECURE',
      'STUN_URL',
      'TURN_URL',
      'TURN_USERNAME',
      'TURN_CREDENTIAL',
    ]) {
      final v = obj.getProperty(key.toJS);
      if (v == null || v.isUndefinedOrNull) continue;
      if (v.isA<JSString>()) {
        out[key] = (v as JSString).toDart;
      } else if (v.isA<JSNumber>()) {
        out[key] = (v as JSNumber).toDartDouble.toInt().toString();
      } else if (v.isA<JSBoolean>()) {
        out[key] = (v as JSBoolean).toDart ? 'true' : 'false';
      }
    }
    return out;
  } catch (_) {
    return const {};
  }
}
