import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

/// Resume audio from actual browser gestures, including Safari touch release.
abstract final class WebGameAudio {
  static web.AudioContext? _context;
  static JSFunction? _unlockListener;
  static final _buffers = <String, Future<web.AudioBuffer>>{};

  static Future<void> unlock() async {
    final context = _context ??= web.AudioContext();
    if (_unlockListener == null) {
      _unlockListener = ((web.Event _) {
        if (_context?.state == 'running') return;
        unawaited(unlock().catchError((Object _) {}));
      }).toJS;
      web.window.addEventListener('pointerup', _unlockListener);
      web.window.addEventListener('touchend', _unlockListener);
      web.window.addEventListener('keydown', _unlockListener);
    }
    if (context.state != 'running') {
      await context.resume().toDart;
    }
  }

  static Future<void> play(
    String asset, {
    required double volume,
    bool? moveRight,
  }) async {
    final playedAt = DateTime.now();
    await unlock().timeout(const Duration(milliseconds: 450));
    final context = _context;
    if (context == null) return;
    final now = context.currentTime;
    final gain = context.createGain()..connect(context.destination);

    if (moveRight != null) {
      // A short tone works on the very first movement without fetching a sample.
      final tone = context.createOscillator()
        ..type = 'triangle'
        ..connect(gain);
      final frequency = moveRight ? 670.0 : 500.0;
      tone.frequency
        ..setValueAtTime(frequency, now)
        ..exponentialRampToValueAtTime(frequency * .75, now + .065);
      gain.gain
        ..setValueAtTime(.0001, now)
        ..exponentialRampToValueAtTime(.18 * volume, now + .006)
        ..exponentialRampToValueAtTime(.0001, now + .07);
      tone.start(now);
      tone.stop(now + .075);
      tone.onended = ((web.Event _) => gain.disconnect()).toJS;
      return;
    }

    final web.AudioBuffer buffer;
    try {
      buffer = await _buffers.putIfAbsent(asset, () async {
        final bytes = await rootBundle.load('assets/$asset');
        final sample = Uint8List.fromList(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        return context.decodeAudioData(sample.buffer.toJS).toDart;
      });
    } catch (_) {
      _buffers.remove(asset);
      gain.disconnect();
      rethrow;
    }
    if (DateTime.now().difference(playedAt) >
            const Duration(milliseconds: 650) ||
        _context != context) {
      gain.disconnect();
      return;
    }
    gain.gain.value = volume;
    final source = context.createBufferSource()
      ..buffer = buffer
      ..connect(gain);
    source.onended = ((web.Event _) => gain.disconnect()).toJS;
    source.start();
  }

  static Future<void> dispose() async {
    final context = _context;
    _context = null;
    _buffers.clear();
    if (_unlockListener case final listener?) {
      web.window.removeEventListener('pointerup', listener);
      web.window.removeEventListener('touchend', listener);
      web.window.removeEventListener('keydown', listener);
      _unlockListener = null;
    }
    if (context != null) await context.close().toDart;
  }
}
