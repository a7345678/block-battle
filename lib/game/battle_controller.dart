import 'dart:async';

import 'package:flutter/foundation.dart';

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
  Duration gravityInterval = const Duration(milliseconds: 700);
  Timer? _gravityTimer;

  void start() {
    p1.reset();
    p2.reset();
    winnerName = null;
    phase = BattlePhase.playing;
    _restartGravity();
    notifyListeners();
  }

  void rematch() => start();

  void _restartGravity() {
    _gravityTimer?.cancel();
    _gravityTimer = Timer.periodic(gravityInterval, (_) => _onGravity());
  }

  void _onGravity() {
    if (phase != BattlePhase.playing) return;
    final a1 = p1.tickGravity();
    if (a1 > 0) p2.queueGarbage(a1);
    final a2 = p2.tickGravity();
    if (a2 > 0) p1.queueGarbage(a2);
    _checkWinner();
    notifyListeners();
  }

  void _afterMove({int attackFromP1 = 0, int attackFromP2 = 0}) {
    if (attackFromP1 > 0) p2.queueGarbage(attackFromP1);
    if (attackFromP2 > 0) p1.queueGarbage(attackFromP2);
    _checkWinner();
    notifyListeners();
  }

  void _checkWinner() {
    if (phase != BattlePhase.playing) return;
    if (p1.toppedOut && p2.toppedOut) {
      phase = BattlePhase.finished;
      winnerName = '平局';
      _gravityTimer?.cancel();
    } else if (p1.toppedOut) {
      phase = BattlePhase.finished;
      winnerName = p2.name;
      _gravityTimer?.cancel();
    } else if (p2.toppedOut) {
      phase = BattlePhase.finished;
      winnerName = p1.name;
      _gravityTimer?.cancel();
    }
  }

  // --- P1 actions ---
  void p1Left() {
    if (phase != BattlePhase.playing) return;
    p1.move(0, -1);
    notifyListeners();
  }

  void p1Right() {
    if (phase != BattlePhase.playing) return;
    p1.move(0, 1);
    notifyListeners();
  }

  void p1Soft() {
    if (phase != BattlePhase.playing) return;
    p1.softDrop();
    notifyListeners();
  }

  void p1Hard() {
    if (phase != BattlePhase.playing) return;
    _fixHardDrop(p1, toOpponent: p2);
    _afterMove();
  }

  void p1RotateCw() {
    if (phase != BattlePhase.playing) return;
    p1.rotate(1);
    notifyListeners();
  }

  void p1RotateCcw() {
    if (phase != BattlePhase.playing) return;
    p1.rotate(-1);
    notifyListeners();
  }

  void p1Hold() {
    if (phase != BattlePhase.playing) return;
    p1.holdPiece();
    _checkWinner();
    notifyListeners();
  }

  // --- P2 actions ---
  void p2Left() {
    if (phase != BattlePhase.playing) return;
    p2.move(0, -1);
    notifyListeners();
  }

  void p2Right() {
    if (phase != BattlePhase.playing) return;
    p2.move(0, 1);
    notifyListeners();
  }

  void p2Soft() {
    if (phase != BattlePhase.playing) return;
    p2.softDrop();
    notifyListeners();
  }

  void p2Hard() {
    if (phase != BattlePhase.playing) return;
    _fixHardDrop(p2, toOpponent: p1);
    _afterMove();
  }

  void p2RotateCw() {
    if (phase != BattlePhase.playing) return;
    p2.rotate(1);
    notifyListeners();
  }

  void p2RotateCcw() {
    if (phase != BattlePhase.playing) return;
    p2.rotate(-1);
    notifyListeners();
  }

  void p2Hold() {
    if (phase != BattlePhase.playing) return;
    p2.holdPiece();
    _checkWinner();
    notifyListeners();
  }

  void _fixHardDrop(PlayerBoard board, {required PlayerBoard toOpponent}) {
    if (board.active == null || board.toppedOut) return;
    while (board.softDrop()) {}
    final attack = board.lockPiece();
    if (attack > 0) toOpponent.queueGarbage(attack);
  }

  @override
  void dispose() {
    _gravityTimer?.cancel();
    super.dispose();
  }
}
