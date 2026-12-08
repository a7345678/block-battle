import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'frost_levels.dart';
import 'frost_rules.dart';

export 'frost_levels.dart';

enum FrostPhase {
  ready,
  playing,
  paused,
  won,
  timeUp,
  boardFull,
  outOfMoves,
  missedWave,
}

enum FrostCue {
  place,
  invalid,
  clear,
  shield,
  thaw,
  freeze,
  block,
  attack,
  win,
  lose,
}

class FrostChallenge extends ChangeNotifier {
  FrostChallenge({Random? random, this.onCue, this.level, this.duel = false})
    : _challengeRandom = random ?? Random() {
    _resetBoard();
  }

  static const size = frostSize;
  static const target = 6;
  static const energyCap = 6;
  static const defenseCost = 2;
  static const duration = Duration(seconds: 90);
  static const _flashTime = Duration(milliseconds: 220);
  static const _fallTime = Duration(milliseconds: 190);
  static const _shapes = <List<(int, int)>>[
    [(0, 0)],
    [(0, 0), (0, 1)],
    [(0, 0), (1, 0)],
    [(0, 1), (1, 0), (1, 1)],
    [(0, 0), (0, 1), (0, 2)],
    [(0, 0), (1, 0), (2, 0)],
    [(0, 2), (1, 1), (1, 2), (2, 0), (2, 1)],
  ];
  static const _opening = <(int, int, int, bool)>[
    (7, 1, 0, true),
    (7, 2, 0, false),
    (6, 1, 0, false),
    (6, 2, 0, false),
    (4, 4, 0, false),
    (3, 2, 0, false),
    (7, 3, 1, false),
    (7, 4, 1, true),
    (7, 5, 1, false),
    (6, 4, 1, false),
    (7, 0, 1, false),
    (4, 2, 1, false),
    (7, 7, 2, true),
    (6, 0, 2, false),
    (5, 0, 2, false),
    (5, 7, 2, false),
    (7, 6, 3, true),
    (6, 7, 3, false),
    (6, 5, 3, true),
    (4, 5, 3, true),
    (4, 0, 3, false),
  ];

  final FrostLevel? level;
  final bool duel;
  final Random _challengeRandom;
  late Random _random;
  final void Function(FrostCue cue, int count)? onCue;
  final _board = List<FrostTile?>.filled(size * size, null);
  late final board = UnmodifiableListView(_board);
  List<FrostPiece> _pieces = const [];
  List<FrostPiece> get pieces => _pieces;
  List<List<int>> _matches = const [];
  Set<int> get flashing => {for (final group in _matches) ...group};
  Map<int, int> _falls = const {};
  Map<int, int> get falls => _falls;

  FrostPhase _phase = FrostPhase.ready;
  FrostPhase get phase => _phase;
  int _selected = 0;
  int get selected => _selected;
  int? _hint;
  int? get hint => _firstMove && _selected == 0 ? _hint : null;
  bool _firstMove = true;
  int _energy = 1;
  int get energy => _energy;
  int get movesTaken => _movesTaken;
  int _freed = 0;
  int get freed => _freed;
  int _movesTaken = 0;
  int _cleared = 0;
  int _thawed = 0;
  int _blockedWaves = 0;
  int _score = 0;
  int get score => _score;
  int _chain = 0;
  int get chain => _chain;
  bool _shielded = false;
  int _pendingAttacks = 0;
  bool get shielded => _shielded;
  Duration _elapsed = Duration.zero;
  Duration? get timeLimit => duel
      ? null
      : level == null
      ? duration
      : level!.timeLimit;
  Duration? get remaining => timeLimit == null ? null : timeLimit! - _elapsed;
  int _wave = 0;
  List<int> get _waveTimes => duel ? const [] : level?.waves ?? frostWaveTimes;
  Duration? get nextWave => _wave < _waveTimes.length
      ? Duration(seconds: _waveTimes[_wave]) - _elapsed
      : null;
  Duration? _resolution;
  bool get busy => _resolution != null;
  bool _replacePieces = false;
  bool get acceptsInput => phase == FrostPhase.playing && !busy;
  int? get movesLeft =>
      level?.moveLimit == null ? null : level!.moveLimit! - _movesTaken;
  bool get canPlace => acceptsInput && movesLeft != 0;
  bool get showsShield => level?.allowsShield ?? true;
  bool get showsThaw => level?.allowsThaw ?? true;
  bool get canAttack => duel && acceptsInput && energy >= defenseCost;
  bool get canShield =>
      showsShield && acceptsInput && energy >= defenseCost && !shielded;
  bool get canThaw =>
      showsThaw &&
      acceptsInput &&
      energy >= defenseCost &&
      _board.any((tile) => tile?.frozen ?? false);
  FrostGoal get goal => level?.goal ?? FrostGoal.freeIce;
  int get objectiveTarget => level?.target ?? target;
  int get objectiveProgress => switch (goal) {
    FrostGoal.chain => chain,
    FrostGoal.clear => _cleared,
    FrostGoal.thaw => _thawed,
    FrostGoal.block => _blockedWaves,
    FrostGoal.freeIce => freed,
  };

  void _resetBoard() {
    _board.fillRange(0, _board.length, null);
    if (level case final stage?) {
      _random = Random(stage.number);
      for (final (row, col, color, frozen) in stage.opening) {
        _board[row * size + col] = (color: color, frozen: frozen);
      }
      _hint = stage.hint;
      _pieces = stage.hands.first;
      return;
    }
    _random = _challengeRandom;
    final colors = FrostColor.values.toList()..shuffle(_random);
    final mirror = _random.nextBool();
    final upperInnerRow = 1 + _random.nextInt(3);
    final upperEdgeRow = 2 + _random.nextInt(3);
    int column(int col) => mirror ? size - 1 - col : col;
    for (final (row, col, color, frozen) in _opening) {
      // Vary two isolated cells without changing the first chain after gravity.
      final openingRow = switch ((row, col)) {
        (3, 2) => upperInnerRow,
        (4, 0) => upperEdgeRow,
        _ => row,
      };
      _board[openingRow * size + column(col)] = (
        color: colors[color],
        frozen: frozen,
      );
    }
    _hint = 5 * size + column(2);
    _pieces = List.unmodifiable([
      (color: colors[0], cells: _shapes[0]),
      (color: colors[2], cells: _shapes[3]),
    ]);
  }

  void start() {
    _resetBoard();
    _phase = FrostPhase.playing;
    _elapsed = Duration.zero;
    _resolution = null;
    _matches = const [];
    _falls = const {};
    _replacePieces = false;
    _selected = 0;
    _firstMove = true;
    _energy = 1;
    _freed = 0;
    _movesTaken = 0;
    _cleared = 0;
    _thawed = 0;
    _blockedWaves = 0;
    _score = 0;
    _chain = 0;
    _wave = 0;
    _shielded = false;
    _pendingAttacks = 0;
    notifyListeners();
  }

  void togglePause() {
    if (phase == FrostPhase.playing) {
      _phase = FrostPhase.paused;
    } else if (phase == FrostPhase.paused) {
      _phase = FrostPhase.playing;
    } else {
      return;
    }
    notifyListeners();
  }

  /// Advance both the clock and the visual stages using active play time.
  void advance(Duration delta) {
    if (phase != FrostPhase.playing || delta <= Duration.zero) return;
    final previous = secondsLeft(remaining);
    final previousWave = secondsLeft(nextWave);
    var changed = false;
    while (delta > Duration.zero && phase == FrostPhase.playing) {
      final boundary = _resolution ?? nextWave ?? remaining;
      if (boundary == null) break;
      final step = boundary < delta ? boundary : delta;
      _elapsed += step;
      if (timeLimit case final limit? when _elapsed > limit) _elapsed = limit;
      delta -= step;
      if (busy) {
        _resolution = _resolution! - step;
        if (_resolution == Duration.zero) {
          _resolution = null;
          if (_matches.isNotEmpty) {
            _removeMatches();
          } else {
            _findMatches();
          }
          changed = true;
        }
      } else {
        changed = _applyDueWaves() || changed;
        if (phase == FrostPhase.playing && remaining == Duration.zero) {
          _finish(FrostPhase.timeUp);
          changed = true;
        }
      }
    }
    if (changed ||
        previous != secondsLeft(remaining) ||
        previousWave != secondsLeft(nextWave)) {
      notifyListeners();
    }
  }

  static int secondsLeft(Duration? time) =>
      time == null || time <= Duration.zero
      ? 0
      : (time.inMicroseconds + 999999) ~/ Duration.microsecondsPerSecond;

  List<int> preview(int index) => frostPositions(index, pieces[selected].cells);

  bool fits(List<int> positions) =>
      positions.length == pieces[selected].cells.length &&
      positions.every((index) => _board[index] == null);

  void select(int index) {
    if (!canPlace || index == selected || index < 0 || index >= pieces.length) {
      return;
    }
    _selected = index;
    notifyListeners();
  }

  void place(int index) {
    if (!canPlace) return;
    final positions = preview(index);
    if (!fits(positions)) {
      _cue(FrostCue.invalid);
      notifyListeners();
      return;
    }
    for (final position in positions) {
      _board[position] = (color: pieces[selected].color, frozen: false);
    }
    _firstMove = false;
    _movesTaken++;
    _replacePieces = true;
    _chain = 0;
    _cue(FrostCue.place);
    _findMatches();
    notifyListeners();
  }

  void _findMatches() {
    _falls = const {};
    _matches = frostGroups(
      _board,
    ).where((group) => group.length >= frostMatchSize).toList();
    if (_matches.isEmpty) {
      _completeMove();
    } else {
      _chain++;
      _resolution = _flashTime;
      _cue(FrostCue.clear, _chain);
    }
  }

  void _removeMatches() {
    var removed = 0;
    for (final group in _matches) {
      for (final index in group) {
        if (_board[index]!.frozen) _freed++;
        _board[index] = null;
      }
      removed += group.length;
    }
    _score += removed * 100 * _chain;
    _cleared += removed;
    _energy = min(energyCap, energy + _matches.length);
    _matches = const [];
    _drop();
  }

  void _drop() {
    final falls = <int, int>{};
    for (var col = 0; col < size; col++) {
      var destination = size - 1;
      for (var row = size - 1; row >= 0; row--) {
        final index = row * size + col;
        final tile = _board[index];
        if (tile == null) continue;
        if (tile.frozen) {
          destination = row - 1;
        } else {
          if (destination != row) {
            final target = destination * size + col;
            _board[target] = tile;
            _board[index] = null;
            falls[target] = destination - row;
          }
          destination--;
        }
      }
    }
    _falls = Map.unmodifiable(falls);
    if (falls.isEmpty) {
      _findMatches();
    } else {
      _resolution = _fallTime;
    }
  }

  bool _hasPlacement(List<(int, int)> cells) {
    for (var index = 0; index < _board.length; index++) {
      final positions = frostPositions(index, cells);
      if (positions.length == cells.length &&
          positions.every((position) => _board[position] == null)) {
        return true;
      }
    }
    return false;
  }

  void _completeMove() {
    if (!duel && objectiveProgress >= objectiveTarget) {
      _finish(FrostPhase.won);
      return;
    }
    _applyDueWaves();
    if (phase != FrostPhase.playing) return;
    if (remaining == Duration.zero) {
      _finish(FrostPhase.timeUp);
    } else if (!_board.contains(null)) {
      _finish(FrostPhase.boardFull);
    } else if (movesLeft == 0) {
      if (!canThaw && !canShield && !shielded) {
        _finish(FrostPhase.outOfMoves);
      }
    } else if (_replacePieces ||
        !pieces.any((piece) => _hasPlacement(piece.cells))) {
      _dealNextHand();
    }
    _replacePieces = false;
    while (_pendingAttacks > 0 && phase == FrostPhase.playing) {
      _pendingAttacks--;
      _freeze(3);
    }
  }

  void _dealNextHand() {
    _selected = 0;
    if (level case final stage? when _movesTaken < stage.hands.length) {
      final hand = stage.hands[_movesTaken];
      if (hand.any((piece) => _hasPlacement(piece.cells))) {
        _pieces = hand;
        return;
      }
    }
    final shapes = _shapes.where(_hasPlacement).toList();
    final colors = {
      for (final cell in _board)
        if (cell != null) cell.color,
    }.toList();
    final available = colors.isEmpty ? FrostColor.values : colors;
    final first = (
      color: available[_random.nextInt(available.length)],
      cells: shapes[_random.nextInt(shapes.length)],
    );
    var second = (
      color: FrostColor.values[_random.nextInt(FrostColor.values.length)],
      cells: shapes[_random.nextInt(shapes.length)],
    );
    if (first == second) {
      second = (
        color: FrostColor
            .values[(first.color.index + 1) % FrostColor.values.length],
        cells: second.cells,
      );
    }
    _pieces = List.unmodifiable([first, second]);
  }

  void shield() {
    if (!canShield) return;
    _energy -= defenseCost;
    _shielded = true;
    _cue(FrostCue.shield);
    notifyListeners();
  }

  bool attack() {
    if (!canAttack) return false;
    _energy -= defenseCost;
    _cue(FrostCue.attack);
    notifyListeners();
    return true;
  }

  void receiveAttack() {
    if (!duel || phase != FrostPhase.playing) return;
    if (busy) {
      _pendingAttacks++;
    } else {
      _freeze(3);
      notifyListeners();
    }
  }

  void thaw() {
    if (!canThaw) return;
    _energy -= defenseCost;
    _chain = 0;
    var thawed = 0;
    for (var index = _board.length - 1; index >= 0 && thawed < 2; index--) {
      final tile = _board[index];
      if (tile == null || !tile.frozen) continue;
      _board[index] = (color: tile.color, frozen: false);
      thawed++;
    }
    _freed += thawed;
    _thawed += thawed;
    _score += thawed * 150;
    _cue(FrostCue.thaw, thawed);
    _drop();
    notifyListeners();
  }

  bool _applyDueWaves() {
    var changed = false;
    while (_wave < _waveTimes.length && nextWave! <= Duration.zero) {
      _wave++;
      changed = true;
      _freeze(_wave >= 3 ? 3 : 2);
      if (goal == FrostGoal.block) {
        _finish(
          _blockedWaves >= objectiveTarget
              ? FrostPhase.won
              : FrostPhase.missedWave,
        );
        break;
      }
    }
    return changed;
  }

  void _freeze(int limit) {
    if (shielded) {
      _shielded = false;
      _blockedWaves++;
      _cue(FrostCue.block);
      return;
    }
    final available = [
      for (var index = 0; index < _board.length; index++)
        if (_board[index]?.frozen == false) index,
    ]..shuffle(_random);
    final count = min(available.length, limit);
    for (final index in available.take(count)) {
      _board[index] = (color: _board[index]!.color, frozen: true);
    }
    if (count > 0) _cue(FrostCue.freeze, count);
  }

  void _finish(FrostPhase result) {
    _phase = result;
    _cue(result == FrostPhase.won ? FrostCue.win : FrostCue.lose);
  }

  void _cue(FrostCue cue, [int count = 0]) => onCue?.call(cue, count);
}
