import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../audio/game_sfx.dart';
import 'items.dart';
import 'player_board.dart';
import 'tetromino.dart';

enum SoloPhase { ready, playing, paused, finished }

/// Builds a new opening with a reserved, top-accessible path for the first piece.
@visibleForTesting
void seedChallengeBoard(PlayerBoard board, Random random) {
  final type = PieceType.values[random.nextInt(PieceType.values.length)];
  final piece = Tetromino(type, random.nextInt(4));
  final cells = piece.cells;
  final firstRow = cells.map((cell) => cell.$1).reduce(min);
  final lastRow = cells.map((cell) => cell.$1).reduce(max);
  final firstCol = cells.map((cell) => cell.$2).reduce(min);
  final lastCol = cells.map((cell) => cell.$2).reduce(max);
  final width = lastCol - firstCol + 1;
  final originCol = random.nextInt(PlayerBoard.cols - width + 1) - firstCol;
  final originRow = PlayerBoard.rows - 1 - lastRow;
  final height = max(lastRow - firstRow + 1, 2 + random.nextInt(2));

  board.reset(firstPiece: type);
  for (var row = PlayerBoard.rows - height; row < PlayerBoard.rows; row++) {
    final gaps = {
      for (final (dr, dc) in cells)
        if (originRow + dr >= row) originCol + dc,
    };
    if (row < PlayerBoard.rows - 1 && random.nextBool()) {
      gaps.add(random.nextInt(PlayerBoard.cols));
    }
    for (var col = 0; col < PlayerBoard.cols; col++) {
      if (!gaps.contains(col)) {
        final type = PieceType.values[random.nextInt(PieceType.values.length)];
        board.grid[row][col] = Cell(type);
      }
    }
  }
}

class SoloChallenge extends ChangeNotifier {
  SoloChallenge({Random? random, this.onFinished})
    : _random = random ?? Random();

  static const duration = Duration(seconds: 90);
  static const waveInterval = Duration(seconds: 20);
  static const defenseCost = 2;

  final Random _random;
  final ValueChanged<int>? onFinished;
  final board = PlayerBoard(name: '单人挑战', awardItems: false);
  final _clock = Stopwatch();
  Timer? _timer;
  DateTime? _pausedAt;
  Duration _elapsed = Duration.zero;
  Duration _gravityProgress = Duration.zero;
  Duration _nextWave = waveInterval;
  SoloPhase phase = SoloPhase.ready;

  Duration get remaining => duration - _elapsed;
  bool get survived =>
      phase == SoloPhase.finished && remaining == Duration.zero;
  int get level => min(9, 1 + _elapsed.inSeconds ~/ 10);
  Duration get fallInterval => Duration(milliseconds: 820 - 72 * (level - 1));
  Duration? get nextFrost => _nextWave < duration ? _nextWave - _elapsed : null;
  bool get canShield =>
      phase == SoloPhase.playing &&
      board.energy >= defenseCost &&
      board.shieldCharges == 0;
  bool get canThaw =>
      phase == SoloPhase.playing &&
      board.energy >= defenseCost &&
      board.frozenCells.isNotEmpty;

  void start() {
    _timer?.cancel();
    _clock
      ..stop()
      ..reset();
    _pausedAt = null;
    _elapsed = Duration.zero;
    _gravityProgress = Duration.zero;
    _nextWave = waveInterval;
    seedChallengeBoard(board, _random);
    _resumeClock();
    GameSfx.start();
    notifyListeners();
  }

  void _resumeClock() {
    phase = SoloPhase.playing;
    _clock.start();
    _timer = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => advanceTo(_clock.elapsed),
    );
  }

  void pause() {
    if (phase != SoloPhase.playing) return;
    advanceTo(_clock.elapsed);
    if (phase != SoloPhase.playing) return;
    _timer?.cancel();
    _clock.stop();
    _pausedAt = DateTime.now();
    phase = SoloPhase.paused;
    notifyListeners();
  }

  void resume() {
    final pausedAt = _pausedAt;
    if (phase != SoloPhase.paused || pausedAt == null) return;
    if (board.frostUntil case final deadline?) {
      board.frostUntil = deadline.add(DateTime.now().difference(pausedAt));
    }
    _pausedAt = null;
    _resumeClock();
    notifyListeners();
  }

  @visibleForTesting
  void advanceTo(Duration elapsed) {
    if (phase != SoloPhase.playing || elapsed <= _elapsed) return;
    final previous = _elapsed;
    _elapsed = elapsed >= duration ? duration : elapsed;
    if (_elapsed == duration) {
      _finish();
      return;
    }

    var changed = board.expireTimedEffects(DateTime.now());
    while (_elapsed >= _nextWave) {
      _nextWave += waveInterval;
      switch (board.receiveFrost(count: level > 5 ? 3 : 2)) {
        case FrostImpact.hit:
          _effect(ItemType.garbageHammer, ItemEffectKind.hit);
        case FrostImpact.blocked:
          _effect(ItemType.shield, ItemEffectKind.blocked);
        case FrostImpact.noTarget:
          break;
      }
      changed = true;
    }

    _gravityProgress += _elapsed - previous;
    while (_gravityProgress >= fallInterval && !board.toppedOut) {
      _gravityProgress -= fallInterval;
      final tick = board.tickGravity();
      if (tick.locked) _playLock(tick.cleared);
      changed = true;
    }
    if (board.toppedOut) {
      _finish();
    } else if (changed || previous.inSeconds != _elapsed.inSeconds) {
      notifyListeners();
    }
  }

  void left() => _input(() {
    if (board.move(0, -1)) GameSfx.move();
  });

  void right() => _input(() {
    if (board.move(0, 1)) GameSfx.move(right: true);
  });

  void soft() => _input(() {
    if (board.softDrop()) GameSfx.soft();
  });

  void hard() => _input(() {
    if (board.active == null) return;
    GameSfx.hard();
    while (board.softDrop()) {}
    _playLock(board.lockPiece().cleared);
    _gravityProgress = Duration.zero;
  });

  void rotate() => _input(() {
    if (board.rotate(1)) GameSfx.rotate();
  });

  void hold() => _input(() {
    if (board.holdPiece()) GameSfx.rotate();
  });

  void shield() => _input(() {
    if (!canShield || !board.spendEnergy(defenseCost)) return;
    board.armShield(charges: 1);
    _effect(ItemType.shield, ItemEffectKind.cast);
  });

  void thaw() => _input(() {
    if (!canThaw || !board.spendEnergy(defenseCost)) return;
    board.clearFrost();
    _effect(ItemType.sweep, ItemEffectKind.cast);
  });

  void _input(VoidCallback action) {
    advanceTo(_clock.elapsed);
    if (phase != SoloPhase.playing) return;
    action();
    if (board.toppedOut) {
      _finish();
    } else {
      notifyListeners();
    }
  }

  void _playLock(int lines) {
    if (lines > 0) {
      GameSfx.clear(lines);
    } else {
      GameSfx.lock();
    }
  }

  void _effect(ItemType item, ItemEffectKind kind) {
    board.showItemEffect(item, kind);
    GameSfx.item(kind);
  }

  void _finish() {
    _clock.stop();
    _timer?.cancel();
    phase = SoloPhase.finished;
    if (survived) {
      GameSfx.win();
    } else {
      GameSfx.lose();
    }
    onFinished?.call(board.score);
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clock.stop();
    super.dispose();
  }
}
