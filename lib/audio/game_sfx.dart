import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Short game SFX. Unlocks on first user gesture (needed for mobile Web).
class GameSfx {
  GameSfx._();

  static bool enabled = true;
  static bool _ready = false;
  static final Map<String, AudioPlayer> _players = {};

  static const _assets = <String, String>{
    'move': 'sfx/move.wav',
    'rotate': 'sfx/rotate.wav',
    'soft': 'sfx/soft.wav',
    'hard': 'sfx/hard.wav',
    'lock': 'sfx/lock.wav',
    'clear1': 'sfx/clear1.wav',
    'clear2': 'sfx/clear2.wav',
    'clear3': 'sfx/clear3.wav',
    'clear4': 'sfx/clear4.wav',
    'attack': 'sfx/attack.wav',
    'start': 'sfx/start.wav',
    'win': 'sfx/win.wav',
    'lose': 'sfx/lose.wav',
  };

  /// Call from a button tap so browsers allow audio.
  static Future<void> unlock() async {
    if (_ready) return;
    try {
      for (final entry in _assets.entries) {
        final player = AudioPlayer();
        await player.setPlayerMode(PlayerMode.lowLatency);
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setSource(AssetSource(entry.value));
        await player.setVolume(0.85);
        _players[entry.key] = player;
      }
      // Warm the audio graph with a silent play/stop when possible.
      final warm = _players['move'];
      if (warm != null) {
        await warm.setVolume(0.001);
        await warm.resume();
        await warm.stop();
        await warm.setVolume(0.85);
      }
      _ready = true;
    } catch (e, st) {
      debugPrint('GameSfx.unlock failed: $e\n$st');
    }
  }

  static Future<void> _play(String key, {double volume = 0.85}) async {
    if (!enabled) return;
    if (!_ready) {
      await unlock();
    }
    final player = _players[key];
    if (player == null) return;
    try {
      await player.setVolume(volume);
      await player.seek(Duration.zero);
      await player.resume();
    } catch (e) {
      debugPrint('GameSfx.$key: $e');
    }
  }

  static void move() => _play('move', volume: 0.55);
  static void rotate() => _play('rotate', volume: 0.65);
  static void soft() => _play('soft', volume: 0.5);
  static void hard() => _play('hard', volume: 0.8);
  static void lock() => _play('lock', volume: 0.7);
  static void attack() => _play('attack', volume: 0.9);
  static void start() => _play('start', volume: 0.85);
  static void win() => _play('win', volume: 0.95);
  static void lose() => _play('lose', volume: 0.9);

  /// Distinct SFX tiers: clear1 / clear2 / clear3 / clear4 (Tetris).
  static void clear(int lines) {
    final n = lines.clamp(1, 4);
    const vols = <int, double>{1: 0.78, 2: 0.88, 3: 0.96, 4: 1.0};
    _play('clear$n', volume: vols[n]!);
  }

  static Future<void> dispose() async {
    for (final p in _players.values) {
      await p.dispose();
    }
    _players.clear();
    _ready = false;
  }
}
