import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Cross-platform English TTS (iOS / Android / Web / desktop system voices).
class WordTts {
  WordTts._();

  static final FlutterTts _tts = FlutterTts();
  static bool enabled = true;
  static bool _ready = false;
  static String? _lastSpoken;

  static Future<void> unlock() async {
    if (_ready) return;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.42);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      if (!kIsWeb) {
        await _tts.awaitSpeakCompletion(true);
      }
      _ready = true;
    } catch (e, st) {
      debugPrint('WordTts.unlock failed: $e\n$st');
    }
  }

  /// Speak [word] in English. Safe to call repeatedly; skips empty.
  static Future<void> speak(String word) async {
    if (!enabled) return;
    final text = word.trim();
    if (text.isEmpty) return;
    if (!_ready) await unlock();
    try {
      _lastSpoken = text;
      await _tts.stop();
      await _tts.speak(text);
    } catch (e) {
      debugPrint('WordTts.speak($text): $e');
    }
  }

  static String? get lastSpoken => _lastSpoken;

  static Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
