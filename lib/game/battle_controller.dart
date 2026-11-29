import 'dart:async';

import 'package:flutter/foundation.dart';

import '../audio/game_sfx.dart';
import 'player_board.dart';

enum BattlePhase { ready, playing, finished }

class BattleController extends ChangeNotifier {
  BattleController() {
    p1 = PlayerBoard(name: '玩家 1');
    p2 = PlayerBoard(name: '玩家 2');
  }

  late PlayerBoard p1;
  late PlayerBoard p2;

  BattlePhase phase = BattlePhase.ready;
  String? winnerName;
  Duration gravityInterval = const Duration(milliseconds: 850);
  Timer? _gravityTimer;

  void start() {
    p1.reset();
    p2.reset();
    winnerName = null;
    phase = BattlePhase.playing;
    _restartGravity();
    GameSfx.start();
    notifyListeners();
  }

  void rematch() => start();

  void _restartGravity() {
    _gravityTimer?.cancel();
    _gravityTimer = Timer.periodic(gravityInterval, (_) => _onGravity());
  }

  void _onGravity() {
    if (phase != BattlePhase.playing) return;
    _applyGravity(p1, toOpponent: p2);
    _applyGravity(p2, toOpponent: p1);
    _checkWinner();
    notifyListeners();
  }

  void _applyGravity(PlayerBoard board, {required PlayerBoard toOpponent}) {
    final result = board.tickGravity();
    if (!result.locked) return;
    _playLockSfx(result);
    if (result.attack > 0) toOpponent.queueGarbage(result.attack);
  }

  void _playLockSfx(TickResult result) {
    if (result.cleared > 0) {
      GameSfx.clear(result.cleared);
      if (result.attack > 0) GameSfx.attack();
    } else {
      GameSfx.lock();
    }
  }

  void _afterMove() {
    _checkWinner();
    notifyListeners();
  }

  void _checkWinner() {
    if (phase != BattlePhase.playing) return;
    if (p1.toppedOut && p2.toppedOut) {
      phase = BattlePhase.finished;
      winnerName = '平局';
      _gravityTimer?.cancel();
      GameSfx.lose();
    } else if (p1.toppedOut) {
      phase = BattlePhase.finished;
      winnerName = p2.name;
      _gravityTimer?.cancel();
      GameSfx.win();
    } else if (p2.toppedOut) {
      phase = BattlePhase.finished;
      winnerName = p1.name;
      _gravityTimer?.cancel();
      GameSfx.win();
    }
  }

  // --- P1 actions ---
  void p1Left() {
    if (phase != BattlePhase.playing) return;
    if (p1.move(0, -1)) GameSfx.move();
    notifyListeners();
  }

  void p1Right() {
    if (phase != BattlePhase.playing) return;
    if (p1.move(0, 1)) GameSfx.move();
    notifyListeners();
  }

  void p1Soft() {
    if (phase != BattlePhase.playing) return;
    if (p1.softDrop()) GameSfx.soft();
    notifyListeners();
  }

  void p1Hard() {
    if (phase != BattlePhase.playing) return;
    _fixHardDrop(p1, toOpponent: p2);
    _afterMove();
  }

  void p1RotateCw() {
    if (phase != BattlePhase.playing) return;
    if (p1.rotate(1)) GameSfx.rotate();
    notifyListeners();
  }

  void p1RotateCcw() {
    if (phase != BattlePhase.playing) return;
    if (p1.rotate(-1)) GameSfx.rotate();
    notifyListeners();
  }

  void p1Hold() {
    if (phase != BattlePhase.playing) return;
    if (p1.holdPiece()) GameSfx.rotate();
    _checkWinner();
    notifyListeners();
  }

  // --- P2 actions ---
  void p2Left() {
    if (phase != BattlePhase.playing) return;
    if (p2.move(0, -1)) GameSfx.move();
    notifyListeners();
  }

  void p2Right() {
    if (phase != BattlePhase.playing) return;
    if (p2.move(0, 1)) GameSfx.move();
    notifyListeners();
  }

  void p2Soft() {
    if (phase != BattlePhase.playing) return;
    if (p2.softDrop()) GameSfx.soft();
    notifyListeners();
  }

  void p2Hard() {
    if (phase != BattlePhase.playing) return;
    _fixHardDrop(p2, toOpponent: p1);
    _afterMove();
  }

  void p2RotateCw() {
    if (phase != BattlePhase.playing) return;
    if (p2.rotate(1)) GameSfx.rotate();
    notifyListeners();
  }

  void p2RotateCcw() {
    if (phase != BattlePhase.playing) return;
    if (p2.rotate(-1)) GameSfx.rotate();
    notifyListeners();
  }

  void p2Hold() {
    if (phase != BattlePhase.playing) return;
    if (p2.holdPiece()) GameSfx.rotate();
    _checkWinner();
    notifyListeners();
  }

  void _fixHardDrop(PlayerBoard board, {required PlayerBoard toOpponent}) {
    if (board.active == null || board.toppedOut) return;
    GameSfx.hard();
    while (board.softDrop()) {}
    final beforeLines = board.linesCleared;
    final attack = board.lockPiece();
    final cleared = board.linesCleared - beforeLines;
    // hard already played; only layer clear/attack tones on top
    if (cleared > 0) {
      GameSfx.clear(cleared);
      if (attack > 0) GameSfx.attack();
    }
    if (attack > 0) toOpponent.queueGarbage(attack);
  }

  @override
  void dispose() {
    _gravityTimer?.cancel();
    super.dispose();
  }
}
