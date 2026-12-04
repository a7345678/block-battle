import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../game/items.dart';
import 'web_game_audio.dart'
    if (dart.library.js_interop) 'web_game_audio_browser.dart';

/// Short game SFX. Unlocks on first user gesture (needed for mobile Web).
class GameSfx {
  GameSfx._();

  static bool enabled = true;
  static final _players = <String, Future<AudioPlayer>>{};

  /// Call from a button tap so browsers allow audio.
  static Future<void> unlock() async {
    if (!enabled) return;
    try {
      if (kIsWeb) {
        await WebGameAudio.unlock();
      } else {
        await _playerFor('move');
      }
    } catch (error) {
      debugPrint('GameSfx.unlock: $error');
    }
  }

  static Future<AudioPlayer> _playerFor(String key) {
    return _players.putIfAbsent(key, () async {
      final player = AudioPlayer();
      try {
        await player.setPlayerMode(PlayerMode.lowLatency);
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setSource(AssetSource('sfx/$key.wav'));
        return player;
      } catch (_) {
        _players.remove(key);
        await player.dispose();
        rethrow;
      }
    });
  }

  static Future<void> _play(
    String key, {
    double volume = 0.85,
    bool? moveRight,
  }) async {
    if (!enabled) return;
    try {
      if (kIsWeb) {
        await WebGameAudio.play(
          'sfx/$key.wav',
          volume: volume,
          moveRight: moveRight,
        );
        return;
      }
      final player = await _playerFor(key);
      await player.setVolume(volume);
      await player.seek(Duration.zero);
      await player.resume();
    } on TimeoutException {
      // A browser can keep audio suspended until the player's next gesture.
    } catch (error) {
      debugPrint('GameSfx.$key: $error');
    }
  }

  static void move({bool right = false}) =>
      _play(right ? 'move_right' : 'move', volume: .78, moveRight: right);

  static void item(ItemEffectKind kind) => _play('item_${kind.name}');
  static void rotate() => _play('rotate', volume: 0.65);
  static void soft() => _play('soft', volume: 0.5);
  static void hard() => _play('hard', volume: 0.8);
  static void lock() => _play('lock', volume: 0.7);
  static void attack() => _play('attack', volume: 0.9);
  static void start() => _play('start', volume: 0.85);
  static void win() => _play('win', volume: 0.95);
  static void lose() => _play('lose', volume: 0.9);

  /// Distinct SFX tiers: clear1 / clear2 / clear3 / clear4 (four-line clear).
  static void clear(int lines) {
    final n = lines.clamp(1, 4);
    const vols = <int, double>{1: 0.78, 2: 0.88, 3: 0.96, 4: 1.0};
    _play('clear$n', volume: vols[n]!);
  }

  static Future<void> dispose() async {
    if (kIsWeb) {
      await WebGameAudio.dispose();
      return;
    }
    final players = _players.values.toList();
    _players.clear();
    for (final future in players) {
      final player = await future;
      await player.dispose();
    }
  }
}
