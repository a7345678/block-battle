import 'bag.dart';
import 'tetromino.dart';

class Cell {
  const Cell(this.type, {this.garbage = false});

  final PieceType type;
  final bool garbage;
}

class PlayerBoard {
  PlayerBoard({this.name = '玩家'}) {
    _spawn();
  }

  static const int cols = 10;
  static const int rows = 20;

  final String name;

  final List<List<Cell?>> grid =
      List.generate(rows, (_) => List<Cell?>.filled(cols, null));

  final SevenBag _bag = SevenBag();

  Tetromino? active;
  int activeRow = 0;
  int activeCol = 0;

  PieceType? hold;
  bool holdUsed = false;

  int linesCleared = 0;
  int attackSent = 0;
  int pendingGarbage = 0;
  bool toppedOut = false;
  int _lockDelayTicks = 0;
  static const int lockDelayMax = 2;

  /// Latest line-clear explode FX (1–4 tiers). UI keys off [ClearBurst.id].
  ClearBurst? clearBurst;
  int _burstSeq = 0;

  List<PieceType> get nextQueue => _bag.peek(5);

  void reset() {
    for (final row in grid) {
      row.fillRange(0, cols, null);
    }
    hold = null;
    holdUsed = false;
    linesCleared = 0;
    attackSent = 0;
    pendingGarbage = 0;
    toppedOut = false;
    _lockDelayTicks = 0;
    clearBurst = null;
    active = null;
    _spawn();
  }

  void _spawn() {
    final type = _bag.next();
    active = Tetromino(type, 0);
    activeRow = 0;
    activeCol = 3;
    if (!_fits(active!, activeRow, activeCol)) {
      toppedOut = true;
      active = null;
    }
  }

  bool _fits(Tetromino piece, int row, int col) {
    for (final (dr, dc) in piece.cells) {
      final r = row + dr;
      final c = col + dc;
      if (c < 0 || c >= cols || r >= rows) return false;
      if (r < 0) continue;
      if (grid[r][c] != null) return false;
    }
    return true;
  }

  bool move(int dRow, int dCol) {
    if (active == null || toppedOut) return false;
    final nr = activeRow + dRow;
    final nc = activeCol + dCol;
    if (!_fits(active!, nr, nc)) return false;
    activeRow = nr;
    activeCol = nc;
    if (dRow != 0 || dCol != 0) _lockDelayTicks = 0;
    return true;
  }

  bool rotate(int dir) {
    if (active == null || toppedOut) return false;
    final rotated = active!.rotated(dir);
    const kicks = [
      (0, 0),
      (0, -1),
      (0, 1),
      (0, -2),
      (0, 2),
      (-1, 0),
      (-1, -1),
      (-1, 1),
      (1, 0),
    ];
    for (final (kr, kc) in kicks) {
      final nr = activeRow + kr;
      final nc = activeCol + kc;
      if (_fits(rotated, nr, nc)) {
        active = rotated;
        activeRow = nr;
        activeCol = nc;
        _lockDelayTicks = 0;
        return true;
      }
    }
    return false;
  }

  bool softDrop() => move(1, 0);

  int hardDrop() {
    if (active == null || toppedOut) return 0;
    var fallen = 0;
    while (move(1, 0)) {
      fallen++;
    }
    lockPiece();
    return fallen;
  }

  int ghostRow() {
    if (active == null) return activeRow;
    var r = activeRow;
    while (_fits(active!, r + 1, activeCol)) {
      r++;
    }
    return r;
  }

  /// Lock active piece, clear lines, apply garbage. Returns attack lines to send.
  int lockPiece() {
    if (active == null || toppedOut) return 0;
    for (final (dr, dc) in active!.cells) {
      final r = activeRow + dr;
      final c = activeCol + dc;
      if (r >= 0 && r < rows && c >= 0 && c < cols) {
        grid[r][c] = Cell(active!.type);
      }
    }
    active = null;

    final fullRows = _findFullRows();
    final cleared = _clearLines();
    linesCleared += cleared;
    if (cleared > 0) {
      clearBurst = ClearBurst(
        id: ++_burstSeq,
        lines: cleared.clamp(1, 4),
        rows: List<int>.unmodifiable(fullRows),
      );
    }

    var attack = _attackForClears(cleared);
    if (pendingGarbage > 0 && attack > 0) {
      final cancelled = pendingGarbage < attack ? pendingGarbage : attack;
      pendingGarbage -= cancelled;
      attack -= cancelled;
    }

    if (pendingGarbage > 0) {
      _injectGarbage(pendingGarbage);
      pendingGarbage = 0;
    }

    attackSent += attack;
    holdUsed = false;
    _spawn();
    return attack;
  }

  int _attackForClears(int cleared) {
    switch (cleared) {
      case 2:
        return 1;
      case 3:
        return 2;
      case 4:
        return 4;
      default:
        return 0;
    }
  }

  List<int> _findFullRows() {
    final out = <int>[];
    for (var r = 0; r < rows; r++) {
      if (grid[r].every((c) => c != null)) out.add(r);
    }
    return out;
  }

  int _clearLines() {
    var cleared = 0;
    for (var r = rows - 1; r >= 0;) {
      if (grid[r].every((c) => c != null)) {
        grid.removeAt(r);
        grid.insert(0, List<Cell?>.filled(cols, null));
        cleared++;
      } else {
        r--;
      }
    }
    return cleared;
  }

  void queueGarbage(int lines) {
    if (lines <= 0) return;
    pendingGarbage += lines;
  }

  void _injectGarbage(int lines) {
    final hole = DateTime.now().microsecondsSinceEpoch % cols;
    for (var i = 0; i < lines; i++) {
      // If top row occupied, top-out.
      if (grid[0].any((c) => c != null)) {
        toppedOut = true;
      }
      for (var r = 0; r < rows - 1; r++) {
        grid[r] = List<Cell?>.from(grid[r + 1]);
      }
      final row = List<Cell?>.filled(cols, null);
      for (var c = 0; c < cols; c++) {
        if (c != hole) {
          row[c] = const Cell(PieceType.i, garbage: true);
        }
      }
      grid[rows - 1] = row;
    }
  }

  bool holdPiece() {
    if (active == null || toppedOut || holdUsed) return false;
    final current = active!.type;
    holdUsed = true;
    if (hold == null) {
      hold = current;
      active = null;
      _spawn();
      holdUsed = true;
      return true;
    }
    final swap = hold!;
    hold = current;
    active = Tetromino(swap, 0);
    activeRow = 0;
    activeCol = 3;
    if (!_fits(active!, activeRow, activeCol)) {
      toppedOut = true;
      active = null;
    }
    return true;
  }

  /// Soft-drop or lock. [TickResult.locked] is true only when the piece locked.
  TickResult tickGravity() {
    if (active == null || toppedOut) {
      return const TickResult();
    }
    if (softDrop()) {
      _lockDelayTicks = 0;
      return const TickResult();
    }
    _lockDelayTicks++;
    if (_lockDelayTicks < lockDelayMax) {
      return const TickResult();
    }
    final beforeLines = linesCleared;
    final attack = lockPiece();
    return TickResult(
      locked: true,
      attack: attack,
      cleared: linesCleared - beforeLines,
    );
  }
}

class TickResult {
  const TickResult({
    this.locked = false,
    this.attack = 0,
    this.cleared = 0,
  });

  final bool locked;
  final int attack;
  final int cleared;
}

/// One-shot clear explode payload for board overlay (tiers 1–4).
class ClearBurst {
  const ClearBurst({
    required this.id,
    required this.lines,
    required this.rows,
  });

  final int id;
  final int lines;
  final List<int> rows;
}
