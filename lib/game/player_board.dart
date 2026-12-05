import 'dart:math';

import 'bag.dart';
import 'items.dart';
import 'tetromino.dart';

class Cell {
  const Cell(this.type, {this.garbage = false});

  final PieceType type;
  final bool garbage;
}

enum FrostImpact { noTarget, blocked, hit }

class PlayerBoard {
  PlayerBoard({
    this.name = '玩家',
    ItemDropBag? itemBag,
    this.awardItems = true,
    Random? random,
  }) : itemBag = itemBag ?? ItemDropBag(),
       _random = random ?? Random() {
    _spawn();
  }

  static const int cols = 9;
  static const int rows = 16;
  static const int powerCost = 3;
  static const int maxEnergy = 6;

  final String name;
  final ItemDropBag itemBag;
  final bool awardItems;
  final Random _random;

  final List<List<Cell?>> grid = List.generate(
    rows,
    (_) => List<Cell?>.filled(cols, null),
  );

  final SevenBag _bag = SevenBag();
  final ItemInventory inventory = ItemInventory();

  Tetromino? active;
  int activeRow = 0;
  int activeCol = 0;

  PieceType? hold;
  bool holdUsed = false;

  int linesCleared = 0;
  int attackSent = 0;
  int score = 0;
  int energy = 0;
  int pendingGarbage = 0;
  bool toppedOut = false;
  int _lockDelayTicks = 0;
  static const int lockDelayMax = 2;

  /// Shield charges remaining (0–3).
  int shieldCharges = 0;

  /// Next outgoing garbage ignores opponent shield (one batch).
  bool pierceArmed = false;

  DateTime? doubleUntil;
  DateTime? blindUntil;
  DateTime? lockRotateUntil;
  DateTime? frostUntil;
  final frozenCells = <(int, int)>{};

  /// Latest line-clear explode FX (1–4 tiers). UI keys off [ClearBurst.id].
  ClearBurst? clearBurst;
  int _burstSeq = 0;

  ItemFeedback? itemFeedback;
  int _itemFeedbackSeq = 0;
  final itemEffects = <ItemEffect>[];
  int _itemEffectSeq = 0;

  List<PieceType> get nextQueue => _bag.peek(5);

  bool get isBlinded {
    final until = blindUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  bool get isRotateLocked {
    final until = lockRotateUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  bool get hasDoubleActive {
    final until = doubleUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  void reset({PieceType? firstPiece}) {
    for (final row in grid) {
      row.fillRange(0, cols, null);
    }
    hold = null;
    holdUsed = false;
    linesCleared = 0;
    attackSent = 0;
    score = 0;
    energy = 0;
    pendingGarbage = 0;
    toppedOut = false;
    _lockDelayTicks = 0;
    clearBurst = null;
    itemFeedback = null;
    itemEffects.clear();
    shieldCharges = 0;
    pierceArmed = false;
    doubleUntil = null;
    blindUntil = null;
    lockRotateUntil = null;
    clearFrost();
    inventory.clear();
    active = null;
    if (firstPiece != null) _bag.seedFront([firstPiece]);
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
    final frostActive = frostUntil?.isAfter(DateTime.now()) ?? false;
    for (final (dr, dc) in piece.cells) {
      final r = row + dr;
      final c = col + dc;
      if (c < 0 || c >= cols || r >= rows) return false;
      if (r < 0) continue;
      if (grid[r][c] != null || (frostActive && frozenCells.contains((r, c)))) {
        return false;
      }
    }
    return true;
  }

  bool canMove(int dRow, int dCol) {
    final piece = active;
    return piece != null &&
        !toppedOut &&
        _fits(piece, activeRow + dRow, activeCol + dCol);
  }

  bool move(int dRow, int dCol) {
    if (!canMove(dRow, dCol)) return false;
    activeRow += dRow;
    activeCol += dCol;
    if (dRow != 0 || dCol != 0) _lockDelayTicks = 0;
    return true;
  }

  bool rotate(int dir) {
    if (active == null || toppedOut) return false;
    if (isRotateLocked) return false;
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

  /// Lock active piece, clear lines, apply pending garbage.
  /// Returns attack lines to send (after cancel vs pending, before opponent shield).
  LockResult lockPiece() {
    if (active == null || toppedOut) return const LockResult();
    if (active!.cells.any((cell) => activeRow + cell.$1 < 0)) {
      toppedOut = true;
      active = null;
      return const LockResult(locked: true);
    }
    for (final (dr, dc) in active!.cells) {
      final r = activeRow + dr;
      final c = activeCol + dc;
      if (r >= 0 && r < rows && c >= 0 && c < cols) {
        grid[r][c] = Cell(active!.type);
      }
    }
    active = null;

    final fullRows = _findFullRows();
    final shardCells = _snapshotFullRows(fullRows);
    final cleared = _clearLines();
    linesCleared += cleared;
    energy = min(maxEnergy, energy + cleared);

    var base = 0;
    final drops = <ItemType>[];
    if (cleared > 0) {
      base = baseScoreForClears(cleared.clamp(1, 4));
      score += base;
      clearBurst = ClearBurst(
        id: ++_burstSeq,
        lines: cleared.clamp(1, 4),
        rows: List<int>.unmodifiable(fullRows),
        cells: List<ClearedCell>.unmodifiable(shardCells),
      );
      if (awardItems) {
        drops.addAll(itemBag.rollDrops(cleared.clamp(1, 4)));
        _applyItemDrops(drops, cleared.clamp(1, 4));
      }
    }

    var attack = _attackForClears(cleared);
    if (attack > 0 && hasDoubleActive) {
      attack *= 2;
    }

    if (pendingGarbage > 0 && attack > 0) {
      final cancelled = pendingGarbage < attack ? pendingGarbage : attack;
      pendingGarbage -= cancelled;
      attack -= cancelled;
    }

    var garbageInjected = 0;
    if (pendingGarbage > 0) {
      garbageInjected = pendingGarbage;
      _injectGarbage(pendingGarbage);
      pendingGarbage = 0;
    }

    holdUsed = false;
    _spawn();
    return LockResult(
      locked: true,
      attack: attack,
      cleared: cleared,
      baseScore: base,
      garbageInjected: garbageInjected,
      pierce: pierceArmed && attack > 0,
      drops: List<ItemType>.unmodifiable(drops),
    );
  }

  void _applyItemDrops(List<ItemType> drops, int clearedTier) {
    ItemFeedback? last;
    for (final item in drops) {
      if (inventory.tryAdd(item)) {
        last = ItemFeedback(
          id: ++_itemFeedbackSeq,
          item: item,
          overflowScore: 0,
        );
      } else {
        final bonus = overflowScoreForClears(clearedTier);
        score += bonus;
        last = ItemFeedback(
          id: ++_itemFeedbackSeq,
          item: item,
          overflowScore: bonus,
        );
      }
    }
    if (last != null) itemFeedback = last;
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

  List<ClearedCell> _snapshotFullRows(List<int> fullRows) {
    final out = <ClearedCell>[];
    for (final r in fullRows) {
      for (var c = 0; c < cols; c++) {
        final cell = grid[r][c];
        if (cell == null) continue;
        out.add(
          ClearedCell(row: r, col: c, type: cell.type, garbage: cell.garbage),
        );
      }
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

  /// Apply incoming attack with shield / pierce. Returns lines that land.
  int receiveAttack(int lines, {required bool pierce}) {
    if (lines <= 0) return 0;
    var remaining = lines;
    if (!pierce && shieldCharges > 0) {
      final blocked = remaining < shieldCharges ? remaining : shieldCharges;
      shieldCharges -= blocked;
      remaining -= blocked;
    }
    if (remaining > 0) {
      queueGarbage(remaining);
    }
    return remaining;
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

  /// Instantly inject garbage (item hammer), respecting shield unless [pierce].
  int injectGarbageNow(int lines, {required bool pierce}) {
    if (lines <= 0) return 0;
    var remaining = lines;
    if (!pierce && shieldCharges > 0) {
      final blocked = remaining < shieldCharges ? remaining : shieldCharges;
      shieldCharges -= blocked;
      remaining -= blocked;
    }
    if (remaining > 0) {
      _injectGarbage(remaining);
      // The falling piece rises with the stack on an instant item hit.
      if (active != null) activeRow -= remaining;
    }
    return remaining;
  }

  /// Clear up to [sweepMaxRows] bottom rows (including garbage).
  int sweepBottom({int maxRows = sweepMaxRows}) {
    var removed = 0;
    while (removed < maxRows) {
      final bottom = rows - 1;
      if (grid[bottom].every((c) => c == null)) break;
      grid.removeAt(bottom);
      grid.insert(0, List<Cell?>.filled(cols, null));
      removed++;
    }
    return removed;
  }

  bool spendEnergy(int cost) {
    if (energy < cost) return false;
    energy -= cost;
    return true;
  }

  void armShield({int charges = shieldMaxCharges}) {
    shieldCharges = charges;
  }

  bool blockHostileItem({bool pierce = false}) {
    if (pierce || shieldCharges == 0) return false;
    shieldCharges--;
    return true;
  }

  FrostImpact receiveFrost({int count = 2, bool pierce = false}) {
    if (toppedOut) return FrostImpact.noTarget;
    final now = DateTime.now();
    if (!(frostUntil?.isAfter(now) ?? false)) clearFrost();
    final activeCells = {
      for (final (row, col) in active?.cells ?? const <(int, int)>[])
        (activeRow + row, activeCol + col),
    };
    final columns = List.generate(cols, (col) => col)..shuffle(_random);
    final added = <(int, int)>[];
    for (final col in columns) {
      if (added.length >= count || frozenCells.length + added.length >= 4) {
        break;
      }
      final first = grid.indexWhere((row) => row[col] != null);
      final cell = ((first == -1 ? rows : first) - 1, col);
      if (cell.$1 >= rows ~/ 2 &&
          !activeCells.contains(cell) &&
          !frozenCells.contains(cell)) {
        added.add(cell);
      }
    }
    if (added.isEmpty) return FrostImpact.noTarget;
    if (blockHostileItem(pierce: pierce)) return FrostImpact.blocked;
    frozenCells.addAll(added);
    frostUntil = now.add(frostDuration);
    return FrostImpact.hit;
  }

  void clearFrost() {
    frozenCells.clear();
    frostUntil = null;
  }

  void armPierce() {
    pierceArmed = true;
  }

  void armDouble() {
    // Refresh to full duration (design: 刷新为新时长).
    doubleUntil = DateTime.now().add(doubleBombDuration);
  }

  void applyBlind() {
    blindUntil = DateTime.now().add(blindDuration);
  }

  void applyLockKey() {
    lockRotateUntil = DateTime.now().add(lockKeyDuration);
  }

  void showItemEffect(ItemType item, ItemEffectKind kind) {
    final now = DateTime.now();
    itemEffects.removeWhere((effect) => !effect.endsAt.isAfter(now));
    // Keep the newest cues when both players use items in quick succession.
    if (itemEffects.length >= 3) itemEffects.removeAt(0);
    itemEffects.add(
      ItemEffect(
        id: ++_itemEffectSeq,
        item: item,
        kind: kind,
        endsAt: now.add(itemEffectDuration),
      ),
    );
  }

  bool expireTimedEffects(DateTime now) {
    var changed = inventory.expireCooldown(now);
    if (blindUntil case final expiry? when !expiry.isAfter(now)) {
      blindUntil = null;
      changed = true;
    }
    if (lockRotateUntil case final expiry? when !expiry.isAfter(now)) {
      lockRotateUntil = null;
      changed = true;
    }
    if (doubleUntil case final expiry? when !expiry.isAfter(now)) {
      doubleUntil = null;
      changed = true;
    }
    if (frostUntil case final expiry? when !expiry.isAfter(now)) {
      clearFrost();
      changed = true;
    }
    final count = itemEffects.length;
    itemEffects.removeWhere((effect) => !effect.endsAt.isAfter(now));
    return changed || itemEffects.length != count;
  }

  /// Consume pierce flag after a successful outgoing attack batch.
  void consumePierceIfArmed() {
    if (pierceArmed) pierceArmed = false;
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

  /// Hydrate board from a network snapshot (guest render path).
  void applyNetFields({
    required PieceType? hold,
    required bool holdUsed,
    required List<PieceType> next,
    required int score,
    required int linesCleared,
    required int attackSent,
    required int pendingGarbage,
    required bool toppedOut,
    required int shieldCharges,
    required bool pierceArmed,
    required List<ItemType?> inventory,
    required int? doubleMs,
    required int? blindMs,
    required int? lockMs,
    required Map<String, dynamic>? active,
    required Map<String, dynamic>? burst,
  }) {
    this.hold = hold;
    this.holdUsed = holdUsed;
    _bag.seedFront(next);
    this.score = score;
    this.linesCleared = linesCleared;
    this.attackSent = attackSent;
    this.pendingGarbage = pendingGarbage;
    this.toppedOut = toppedOut;
    this.shieldCharges = shieldCharges;
    this.pierceArmed = pierceArmed;

    for (var i = 0; i < this.inventory.slots.length; i++) {
      this.inventory.slots[i] = i < inventory.length ? inventory[i] : null;
    }

    final now = DateTime.now();
    doubleUntil = doubleMs != null && doubleMs > 0
        ? now.add(Duration(milliseconds: doubleMs))
        : null;
    blindUntil = blindMs != null && blindMs > 0
        ? now.add(Duration(milliseconds: blindMs))
        : null;
    lockRotateUntil = lockMs != null && lockMs > 0
        ? now.add(Duration(milliseconds: lockMs))
        : null;

    if (active == null) {
      this.active = null;
    } else {
      final typeName = active['t']?.toString() ?? 'I';
      final type = switch (typeName.toUpperCase()) {
        'I' => PieceType.i,
        'O' => PieceType.o,
        'T' => PieceType.t,
        'S' => PieceType.s,
        'Z' => PieceType.z,
        'J' => PieceType.j,
        'L' => PieceType.l,
        _ => PieceType.i,
      };
      this.active = Tetromino(type, active['rot'] as int? ?? 0);
      activeRow = active['r'] as int? ?? 0;
      activeCol = active['c'] as int? ?? 0;
    }

    if (burst == null) {
      clearBurst = null;
    } else {
      final cells = <ClearedCell>[];
      for (final raw in (burst['cells'] as List? ?? const [])) {
        if (raw is! Map) continue;
        final t = switch ((raw['t']?.toString() ?? 'I').toUpperCase()) {
          'I' => PieceType.i,
          'O' => PieceType.o,
          'T' => PieceType.t,
          'S' => PieceType.s,
          'Z' => PieceType.z,
          'J' => PieceType.j,
          'L' => PieceType.l,
          _ => PieceType.i,
        };
        cells.add(
          ClearedCell(
            row: raw['r'] as int? ?? 0,
            col: raw['c'] as int? ?? 0,
            type: t,
            garbage: raw['g'] as bool? ?? false,
          ),
        );
      }
      clearBurst = ClearBurst(
        id: burst['id'] as int? ?? 0,
        lines: burst['lines'] as int? ?? 1,
        rows: [for (final r in (burst['rows'] as List? ?? const [])) r as int],
        cells: cells,
      );
    }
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
    final result = lockPiece();
    return TickResult(
      locked: result.locked,
      attack: result.attack,
      cleared: result.cleared,
      pierce: result.pierce,
    );
  }
}

class TickResult {
  const TickResult({
    this.locked = false,
    this.attack = 0,
    this.cleared = 0,
    this.pierce = false,
  });

  final bool locked;
  final int attack;
  final int cleared;
  final bool pierce;
}

class LockResult {
  const LockResult({
    this.locked = false,
    this.attack = 0,
    this.cleared = 0,
    this.baseScore = 0,
    this.garbageInjected = 0,
    this.pierce = false,
    this.drops = const [],
  });

  final bool locked;
  final int attack;
  final int cleared;
  final int baseScore;
  final int garbageInjected;
  final bool pierce;
  final List<ItemType> drops;
}

/// One locked cell snapshot used to spawn shatter shards.
class ClearedCell {
  const ClearedCell({
    required this.row,
    required this.col,
    required this.type,
    required this.garbage,
  });

  final int row;
  final int col;
  final PieceType type;
  final bool garbage;
}

/// One-shot clear explode payload for board overlay (tiers 1–4).
class ClearBurst {
  const ClearBurst({
    required this.id,
    required this.lines,
    required this.rows,
    this.cells = const [],
  });

  final int id;
  final int lines;
  final List<int> rows;
  final List<ClearedCell> cells;
}
