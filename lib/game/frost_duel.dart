import 'dart:math';

import 'package:flutter/foundation.dart';

import 'frost_challenge.dart';
import 'frost_rules.dart';

enum FrostDuelPhase { ready, playing, paused, finished }

enum FrostDuelAction { choose, place, attack, shield, thaw }

enum FrostAi { easy, normal, hard }

typedef FrostEffect = ({int id, FrostCue cue, int count});

class FrostDuelPlayer {
  const FrostDuelPlayer({
    required this.tiles,
    required this.pieces,
    required this.selected,
    required this.score,
    required this.energy,
    required this.turn,
    required this.active,
    required this.shielded,
    required this.hint,
    this.flashing = const {},
    this.falls = const {},
    this.effect,
  });

  final List<FrostTile?> tiles;
  final List<FrostPiece> pieces;
  final int selected;
  final int score;
  final int energy;
  final int turn;
  final bool active;
  final bool shielded;
  final int? hint;
  final Set<int> flashing;
  final Map<int, int> falls;
  final FrostEffect? effect;

  bool get canAttack => active && energy >= FrostChallenge.defenseCost;
  bool get canShield => canAttack && !shielded;
  bool get canThaw => canAttack && tiles.any((tile) => tile?.frozen == true);
}

class FrostDuelFrame {
  const FrostDuelFrame({
    required this.round,
    required this.phase,
    required this.seconds,
    required this.players,
    this.winner,
  });

  final int round;
  final FrostDuelPhase phase;
  final int seconds;
  final List<FrostDuelPlayer> players;
  final int? winner;
}

class FrostDuel extends ChangeNotifier {
  FrostDuel({this.ai, Random? random}) : _random = random ?? Random() {
    _resetBoards(run: false);
  }

  static const duration = Duration(seconds: 90);
  final FrostAi? ai;
  final Random _random;
  late List<FrostChallenge> _boards;
  final _effects = List<FrostEffect?>.filled(2, null);
  int _effectId = 0;
  int _round = 0;
  int? _winner;
  Duration _remaining = duration;
  Duration _thinkTime = Duration.zero;
  FrostDuelPhase _phase = FrostDuelPhase.ready;
  FrostDuelPhase get phase => _phase;
  late FrostDuelFrame frame;

  void _resetBoards({required bool run}) {
    final seed = _random.nextInt(1 << 30);
    _effects.fillRange(0, 2, null);
    _boards = List.generate(2, (side) {
      final board = FrostChallenge(
        duel: true,
        random: Random(seed),
        onCue: (cue, count) =>
            _effects[side] = (id: ++_effectId, cue: cue, count: count),
      );
      if (run) board.start();
      return board;
    });
    _publish();
  }

  void start() {
    if (phase != FrostDuelPhase.ready && phase != FrostDuelPhase.finished) {
      return;
    }
    for (final board in _boards) {
      board.dispose();
    }
    _round++;
    _remaining = duration;
    _winner = null;
    _phase = FrostDuelPhase.playing;
    _thinkTime = Duration.zero;
    _resetBoards(run: true);
  }

  void togglePause() {
    if (phase == FrostDuelPhase.playing) {
      _phase = FrostDuelPhase.paused;
    } else if (phase == FrostDuelPhase.paused) {
      _phase = FrostDuelPhase.playing;
    } else {
      return;
    }
    _publish();
  }

  void act(
    int side,
    FrostDuelAction action, {
    int? value,
    int? round,
    int? turn,
  }) {
    if (side < 0 ||
        side >= 2 ||
        phase != FrostDuelPhase.playing ||
        _remaining == Duration.zero ||
        (round != null && round != _round)) {
      return;
    }
    final board = _boards[side];
    if (!board.acceptsInput || (turn != null && turn != board.movesTaken)) {
      return;
    }
    switch (action) {
      case FrostDuelAction.choose:
        if (value == null || value < 0 || value >= board.pieces.length) return;
        board.select(value);
      case FrostDuelAction.place:
        if (value == null || value < 0 || value >= frostSize * frostSize) {
          return;
        }
        board.place(value);
      case FrostDuelAction.attack:
        if (board.attack()) _boards[1 - side].receiveAttack();
      case FrostDuelAction.shield:
        board.shield();
      case FrostDuelAction.thaw:
        board.thaw();
    }
    _finishIfNeeded();
    _publish();
  }

  void advance(Duration dt) {
    if (phase != FrostDuelPhase.playing || dt <= Duration.zero) return;
    final previous = FrostChallenge.secondsLeft(_remaining);
    final animating = _boards.any((board) => board.busy);
    _remaining = _remaining > dt ? _remaining - dt : Duration.zero;
    for (final board in _boards) {
      board.advance(dt);
    }
    _finishIfNeeded();
    if (animating ||
        phase == FrostDuelPhase.finished ||
        previous != FrostChallenge.secondsLeft(_remaining)) {
      _publish();
    }
    if (phase == FrostDuelPhase.playing &&
        _remaining > Duration.zero &&
        ai != null) {
      _thinkTime += dt;
      if (_thinkTime >= _aiDelay && _boards[1].canPlace) {
        _thinkTime = Duration.zero;
        _playAi();
      }
    }
  }

  Duration get _aiDelay => switch (ai!) {
    FrostAi.easy => const Duration(milliseconds: 1900),
    FrostAi.normal => const Duration(milliseconds: 1150),
    FrostAi.hard => const Duration(milliseconds: 760),
  };

  void _playAi() {
    final bot = _boards[1];
    final rival = _boards[0];
    if (ai != FrostAi.easy &&
        bot.canShield &&
        rival.canAttack &&
        !rival.shielded) {
      act(1, FrostDuelAction.shield);
    } else if (bot.canThaw &&
        bot.board.where((tile) => tile?.frozen == true).length >= 6) {
      act(1, FrostDuelAction.thaw);
    } else if (bot.canAttack && !rival.shielded) {
      act(1, FrostDuelAction.attack);
    }
    if (!bot.canPlace) return;

    var bestValue = double.negativeInfinity;
    (int, int)? best;
    for (var choice = 0; choice < bot.pieces.length; choice++) {
      final piece = bot.pieces[choice];
      for (var anchor = 0; anchor < bot.board.length; anchor++) {
        final cells = frostPositions(anchor, piece.cells);
        if (cells.length != piece.cells.length ||
            cells.any((index) => bot.board[index] != null)) {
          continue;
        }
        final board = bot.board.toList();
        for (final index in cells) {
          board[index] = (color: piece.color, frozen: false);
        }
        var value = _random.nextDouble() * (ai == FrostAi.easy ? 18 : 3);
        for (final group in frostGroups(
          board,
        ).where((group) => group.any(cells.contains))) {
          if (group.length >= frostMatchSize) {
            value +=
                group.length * 25 +
                group.where((index) => board[index]!.frozen).length * 5;
          } else {
            final space = {for (final index in group) ...frostNeighbors(index)};
            value +=
                group.length * group.length +
                space.where((index) => board[index] == null).length;
          }
        }
        if (value > bestValue) {
          bestValue = value;
          best = (choice, anchor);
        }
      }
    }
    if (best case (final choice, final anchor)) {
      bot.select(choice);
      act(1, FrostDuelAction.place, value: anchor);
    }
  }

  void _finishIfNeeded() {
    final firstFull = _boards.first.phase == FrostPhase.boardFull;
    final secondFull = _boards.last.phase == FrostPhase.boardFull;
    if (firstFull != secondFull) {
      _winner = firstFull ? 1 : 0;
    } else if ((firstFull && secondFull) ||
        (_remaining == Duration.zero && !_boards.any((board) => board.busy))) {
      final difference = _boards.first.score - _boards.last.score;
      _winner = difference == 0
          ? null
          : difference > 0
          ? 0
          : 1;
    } else {
      return;
    }
    _phase = FrostDuelPhase.finished;
  }

  void _publish() {
    frame = FrostDuelFrame(
      round: _round,
      phase: _phase,
      seconds: FrostChallenge.secondsLeft(_remaining),
      winner: _winner,
      players: List.generate(2, (side) {
        final board = _boards[side];
        return FrostDuelPlayer(
          tiles: board.board.toList(growable: false),
          pieces: board.pieces,
          selected: board.selected,
          score: board.score,
          energy: board.energy,
          turn: board.movesTaken,
          active:
              phase == FrostDuelPhase.playing &&
              _remaining > Duration.zero &&
              board.canPlace,
          shielded: board.shielded,
          hint: board.hint,
          flashing: board.flashing,
          falls: board.falls,
          effect: _effects[side],
        );
      }, growable: false),
    );
    notifyListeners();
  }

  @override
  void dispose() {
    for (final board in _boards) {
      board.dispose();
    }
    super.dispose();
  }
}
