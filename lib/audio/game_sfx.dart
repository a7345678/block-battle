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

  static Future<void> _play(String key) async {
    if (!enabled) return;
    if (!_ready) {
      await unlock();
    }
    final player = _players[key];
    if (player == null) return;
    try {
      await player.seek(Duration.zero);
      await player.resume();
    } catch (e) {
      debugPrint('GameSfx.$key: $e');
    }
  }

  static void move() => _play('move');
  static void rotate() => _play('rotate');
  static void soft() => _play('soft');
  static void hard() => _play('hard');
  static void lock() => _play('lock');
  static void attack() => _play('attack');
  static void start() => _play('start');
  static void win() => _play('win');
  static void lose() => _play('lose');

  static void clear(int lines) {
    final n = lines.clamp(1, 4);
    _play('clear$n');
  }

  static Future<void> dispose() async {
    for (final p in _players.values) {
      await p.dispose();
    }
    _players.clear();
    _ready = false;
  }
}
