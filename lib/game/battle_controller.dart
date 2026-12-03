import 'dart:async';

import 'package:flutter/foundation.dart';

import '../audio/game_sfx.dart';
import 'items.dart';
import 'player_board.dart';

enum BattlePhase { ready, playing, finished }

class BattleController extends ChangeNotifier {
  BattleController() {
    // Separate bags so each player has independent drop luck.
    p1 = PlayerBoard(name: '玩家 1', itemBag: ItemDropBag());
    p2 = PlayerBoard(name: '玩家 2', itemBag: ItemDropBag());
  }

  late PlayerBoard p1;
  late PlayerBoard p2;

  BattlePhase phase = BattlePhase.ready;
  String? winnerName;
  Duration gravityInterval = const Duration(milliseconds: 850);
  Timer? _gravityTimer;
  Timer? _fxTimer;

  void start() {
    p1.reset();
    p2.reset();
    winnerName = null;
    phase = BattlePhase.playing;
    _restartGravity();
    _restartFxTicker();
    GameSfx.start();
    notifyListeners();
  }

  void rematch() => start();

  void _restartGravity() {
    _gravityTimer?.cancel();
    _gravityTimer = Timer.periodic(gravityInterval, (_) => _onGravity());
  }

  void _restartFxTicker() {
    _fxTimer?.cancel();
    _fxTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      final now = DateTime.now();
      final p1Changed = p1.expireTimedEffects(now);
      final p2Changed = p2.expireTimedEffects(now);
      if (p1Changed || p2Changed) notifyListeners();
    });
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
    _deliverAttack(board, toOpponent, result.attack, pierce: result.pierce);
  }

  void _deliverAttack(
    PlayerBoard attacker,
    PlayerBoard defender,
    int attack, {
    required bool pierce,
  }) {
    if (attack <= 0) return;
    final landed = defender.receiveAttack(attack, pierce: pierce);
    if (landed < attack) {
      defender.showItemEffect(ItemType.shield, ItemEffectKind.blocked);
      GameSfx.item(ItemEffectKind.blocked);
    }
    if (pierce && landed > 0) {
      defender.showItemEffect(ItemType.pierceArrow, ItemEffectKind.hit);
    }
    if (pierce) attacker.consumePierceIfArmed();
    if (landed > 0) {
      attacker.score += landed * attackScorePerLandedLine;
    }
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
    if (!p1.toppedOut && !p2.toppedOut) return;

    phase = BattlePhase.finished;
    _gravityTimer?.cancel();
    winnerName = _resolveWinner();
    if (winnerName == '平局') {
      GameSfx.lose();
    } else {
      GameSfx.win();
    }
  }

  /// Top-out ends the match; winner by score → attackSent → draw.
  String _resolveWinner() {
    if (p1.score != p2.score) {
      return p1.score > p2.score ? p1.name : p2.name;
    }
    if (p1.attackSent != p2.attackSent) {
      return p1.attackSent > p2.attackSent ? p1.name : p2.name;
    }
    return '平局';
  }

  // --- P1 actions ---
  void p1Left() {
    if (phase != BattlePhase.playing) return;
    if (p1.move(0, -1)) GameSfx.move();
    notifyListeners();
  }

  void p1Right() {
    if (phase != BattlePhase.playing) return;
    if (p1.move(0, 1)) GameSfx.move(right: true);
    notifyListeners();
  }

  void p1Soft() {
    if (phase != BattlePhase.playing) return;
    if (p1.softDrop()) GameSfx.soft();
    notifyListeners();
  }

  void p1Hard() {
    if (phase != BattlePhase.playing) return;
    _doHardDrop(p1, toOpponent: p2);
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

  void p1UseItem(int slot) {
    _useItem(p1, opponent: p2, slot: slot);
  }

  // --- P2 actions ---
  void p2Left() {
    if (phase != BattlePhase.playing) return;
    if (p2.move(0, -1)) GameSfx.move();
    notifyListeners();
  }

  void p2Right() {
    if (phase != BattlePhase.playing) return;
    if (p2.move(0, 1)) GameSfx.move(right: true);
    notifyListeners();
  }

  void p2Soft() {
    if (phase != BattlePhase.playing) return;
    if (p2.softDrop()) GameSfx.soft();
    notifyListeners();
  }

  void p2Hard() {
    if (phase != BattlePhase.playing) return;
    _doHardDrop(p2, toOpponent: p1);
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

  void p2UseItem(int slot) {
    _useItem(p2, opponent: p1, slot: slot);
  }

  void _useItem(
    PlayerBoard self, {
    required PlayerBoard opponent,
    required int slot,
  }) {
    if (phase != BattlePhase.playing) return;
    final item = self.inventory.take(slot);
    if (item == null) return;

    self.showItemEffect(item, ItemEffectKind.cast);
    var sound = ItemEffectKind.cast;
    switch (item) {
      case ItemType.garbageHammer:
        final pierce = self.pierceArmed;
        final landed = opponent.injectGarbageNow(
          garbageHammerLines,
          pierce: pierce,
        );
        if (pierce) self.consumePierceIfArmed();
        self.attackSent += landed;
        if (landed < garbageHammerLines) {
          opponent.showItemEffect(ItemType.shield, ItemEffectKind.blocked);
          sound = ItemEffectKind.blocked;
        }
        if (landed > 0) {
          self.score += landed * attackScorePerLandedLine;
          opponent.showItemEffect(item, ItemEffectKind.hit);
          sound = ItemEffectKind.hit;
        }
      case ItemType.pierceArrow:
        self.armPierce();
      case ItemType.doubleBomb:
        self.armDouble();
      case ItemType.shield:
        self.armShield();
      case ItemType.sweep:
        self.sweepBottom();
      case ItemType.blind:
        opponent.applyBlind();
        opponent.showItemEffect(item, ItemEffectKind.hit);
        sound = ItemEffectKind.hit;
      case ItemType.lockKey:
        opponent.applyLockKey();
        opponent.showItemEffect(item, ItemEffectKind.hit);
        sound = ItemEffectKind.hit;
    }
    GameSfx.item(sound);
    _checkWinner();
    notifyListeners();
  }

  void _doHardDrop(PlayerBoard board, {required PlayerBoard toOpponent}) {
    if (board.active == null || board.toppedOut) return;
    GameSfx.hard();
    while (board.softDrop()) {}
    final result = board.lockPiece();
    if (result.cleared > 0) {
      GameSfx.clear(result.cleared);
      if (result.attack > 0) GameSfx.attack();
    }
    _deliverAttack(board, toOpponent, result.attack, pierce: result.pierce);
  }

  @override
  void dispose() {
    _gravityTimer?.cancel();
    _fxTimer?.cancel();
    super.dispose();
  }
}
