import '../game/items.dart';
import '../game/player_board.dart';
import '../game/tetromino.dart';

const _pieceChars = {
  PieceType.i: 'I',
  PieceType.o: 'O',
  PieceType.t: 'T',
  PieceType.s: 'S',
  PieceType.z: 'Z',
  PieceType.j: 'J',
  PieceType.l: 'L',
};

final _charPieces = {
  for (final e in _pieceChars.entries) e.value: e.key,
  for (final e in _pieceChars.entries) e.value.toLowerCase(): e.key,
};

/// Compact board snapshot for host → guest sync.
Map<String, dynamic> encodeBoard(PlayerBoard b) {
  final grid = StringBuffer();
  for (var r = 0; r < PlayerBoard.rows; r++) {
    for (var c = 0; c < PlayerBoard.cols; c++) {
      final cell = b.grid[r][c];
      if (cell == null) {
        grid.write('.');
      } else {
        final ch = _pieceChars[cell.type] ?? 'I';
        grid.write(cell.garbage ? ch.toLowerCase() : ch);
      }
    }
  }

  Map<String, dynamic>? active;
  if (b.active != null) {
    active = {
      't': _pieceChars[b.active!.type],
      'rot': b.active!.rotation,
      'r': b.activeRow,
      'c': b.activeCol,
    };
  }

  final now = DateTime.now();
  int? remain(DateTime? until) {
    if (until == null) return null;
    final ms = until.difference(now).inMilliseconds;
    return ms > 0 ? ms : 0;
  }

  final burst = b.clearBurst;
  Map<String, dynamic>? burstMap;
  if (burst != null) {
    burstMap = {
      'id': burst.id,
      'lines': burst.lines,
      'rows': burst.rows,
      'cells': [
        for (final cell in burst.cells)
          {
            'r': cell.row,
            'c': cell.col,
            't': _pieceChars[cell.type],
            'g': cell.garbage,
          },
      ],
    };
  }

  return {
    'name': b.name,
    'grid': grid.toString(),
    'active': active,
    'hold': b.hold != null ? _pieceChars[b.hold!] : null,
    'holdUsed': b.holdUsed,
    'next': [for (final p in b.nextQueue.take(5)) _pieceChars[p]],
    'score': b.score,
    'energy': b.energy,
    'lines': b.linesCleared,
    'attack': b.attackSent,
    'pending': b.pendingGarbage,
    'top': b.toppedOut,
    'shield': b.shieldCharges,
    'pierce': b.pierceArmed,
    'inv': [for (final s in b.inventory.slots) s?.name],
    'dblMs': remain(b.doubleUntil),
    'blindMs': remain(b.blindUntil),
    'lockMs': remain(b.lockRotateUntil),
    'frostMs': remain(b.frostUntil),
    if (b.frozenCells.isNotEmpty)
      'frozen': [
        for (final (row, col) in b.frozenCells) row * PlayerBoard.cols + col,
      ],
    'burst': burstMap,
    if (b.itemEffects.isNotEmpty)
      'fx': [
        for (final effect in b.itemEffects)
          if (effect.endsAt.isAfter(now))
            {
              'id': effect.id,
              'i': effect.item.name,
              'k': effect.kind.name,
              'ms': remain(effect.endsAt),
            },
      ],
  };
}

void applyBoard(PlayerBoard b, Map<String, dynamic> m) {
  final gridStr = m['grid'];
  if (gridStr is! String ||
      gridStr.length != PlayerBoard.rows * PlayerBoard.cols) {
    return;
  }
  var i = 0;
  for (var r = 0; r < PlayerBoard.rows; r++) {
    for (var c = 0; c < PlayerBoard.cols; c++) {
      final ch = gridStr[i];
      i++;
      if (ch == '.') {
        b.grid[r][c] = null;
      } else {
        final type = _charPieces[ch.toUpperCase()] ?? PieceType.i;
        b.grid[r][c] = Cell(type, garbage: ch == ch.toLowerCase());
      }
    }
  }

  // ignore: invalid_use_of_visible_for_testing_member, avoid private via helper
  final next = <PieceType>[];
  for (final p in (m['next'] as List? ?? const [])) {
    final parsed = _parsePiece(p);
    if (parsed != null) next.add(parsed);
  }

  b.applyNetFields(
    hold: _parsePiece(m['hold']),
    holdUsed: m['holdUsed'] as bool? ?? false,
    next: next,
    score: m['score'] as int? ?? 0,
    linesCleared: m['lines'] as int? ?? 0,
    attackSent: m['attack'] as int? ?? 0,
    pendingGarbage: m['pending'] as int? ?? 0,
    toppedOut: m['top'] as bool? ?? false,
    shieldCharges: m['shield'] as int? ?? 0,
    pierceArmed: m['pierce'] as bool? ?? false,
    inventory: [
      for (final s in (m['inv'] as List? ?? const [null, null])) _parseItem(s),
    ],
    doubleMs: m['dblMs'] as int?,
    blindMs: m['blindMs'] as int?,
    lockMs: m['lockMs'] as int?,
    active: m['active'] as Map<String, dynamic>?,
    burst: m['burst'] as Map<String, dynamic>?,
  );

  b.energy = (m['energy'] as int? ?? 0).clamp(0, PlayerBoard.maxEnergy);
  b.clearFrost();
  final frostMs = m['frostMs'];
  if (frostMs is int && frostMs > 0) {
    final frozen = m['frozen'];
    if (frozen is List) {
      for (final index in frozen.whereType<int>().take(4)) {
        if (index >= 0 && index < PlayerBoard.rows * PlayerBoard.cols) {
          b.frozenCells.add((
            index ~/ PlayerBoard.cols,
            index % PlayerBoard.cols,
          ));
        }
      }
      if (b.frozenCells.isNotEmpty) {
        b.frostUntil = DateTime.now().add(
          Duration(
            milliseconds: frostMs.clamp(0, frostDuration.inMilliseconds),
          ),
        );
      }
    }
  }

  final previous = {for (final effect in b.itemEffects) effect.id: effect};
  final now = DateTime.now();
  final encoded = m['fx'];
  b.itemEffects.clear();
  if (encoded is! List) return;
  for (final entry in encoded.take(3)) {
    if (entry is! Map) continue;
    final id = entry['id'];
    final ms = entry['ms'];
    final item = _parseItem(entry['i']);
    final kind = switch (entry['k']) {
      'cast' => ItemEffectKind.cast,
      'hit' => ItemEffectKind.hit,
      'blocked' => ItemEffectKind.blocked,
      _ => null,
    };
    if (id is! int || ms is! int || ms <= 0 || item == null || kind == null) {
      continue;
    }
    // Repeated snapshots reuse the original deadline and animation identity.
    final effect =
        previous[id] ??
        ItemEffect(
          id: id,
          item: item,
          kind: kind,
          endsAt: now.add(
            Duration(
              milliseconds: ms.clamp(0, itemEffectDuration.inMilliseconds),
            ),
          ),
        );
    b.itemEffects.add(effect);
  }
}

PieceType? _parsePiece(dynamic v) {
  if (v == null) return null;
  return _charPieces[v.toString().toUpperCase()];
}

ItemType? _parseItem(dynamic v) {
  if (v == null) return null;
  final name = v.toString();
  for (final t in ItemType.values) {
    if (t.name == name) return t;
  }
  return null;
}
