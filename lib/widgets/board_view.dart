import 'package:flutter/material.dart';

import '../game/player_board.dart';
import '../game/tetromino.dart';
import 'clear_burst_overlay.dart';
import 'item_effect_overlay.dart';

class BoardView extends StatelessWidget {
  const BoardView({
    super.key,
    required this.board,
    required this.accent,
    this.dimmed = false,
  });

  final PlayerBoard board;
  final Color accent;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final burst = board.clearBurst;
    final blinded = board.isBlinded;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF0B1220),
        border: Border.all(color: accent.withValues(alpha: 0.8), width: 1.5),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _BoardPainter(
              board: board,
              accent: accent,
              dimmed: dimmed,
            ),
            child: const SizedBox.expand(),
          ),
          if (burst != null)
            ClearBurstOverlay(
              key: ValueKey(burst.id),
              burst: burst,
              accent: accent,
            ),
          // Blind fog — board-local, still operable (design).
          if (blinded)
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xAA1A1F2E),
                      Color(0xCC2A3148),
                      Color(0xAA1A1F2E),
                    ],
                  ),
                ),
                child: SizedBox.expand(),
              ),
            ),
          if (blinded)
            IgnorePointer(
              child: CustomPaint(
                painter: _FogNoisePainter(seed: board.name.hashCode),
                child: const SizedBox.expand(),
              ),
            ),
          for (final effect in board.itemEffects)
            ItemEffectOverlay(
              key: ValueKey(('item', effect.id)),
              effect: effect,
              showLabel: identical(effect, board.itemEffects.last),
            ),
        ],
      ),
    );
  }
}

class _FogNoisePainter extends CustomPainter {
  _FogNoisePainter({required this.seed});

  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = _Lcg(seed ^ 0x5f3759df);
    final paint = Paint()..color = const Color(0x33FFFFFF);
    for (var i = 0; i < 48; i++) {
      final x = rng.nextDouble() * size.width;
      final y = rng.nextDouble() * size.height;
      final r = 6 + rng.nextDouble() * 18;
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FogNoisePainter oldDelegate) =>
      oldDelegate.seed != seed;
}

class _Lcg {
  _Lcg(this._state);
  int _state;
  double nextDouble() {
    _state = (1103515245 * _state + 12345) & 0x7fffffff;
    return _state / 0x7fffffff;
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.board,
    required this.accent,
    required this.dimmed,
  });

  final PlayerBoard board;
  final Color accent;
  final bool dimmed;

  @override
  void paint(Canvas canvas, Size size) {
    final cellW = size.width / PlayerBoard.cols;
    final cellH = size.height / PlayerBoard.rows;

    final gridPaint = Paint()
      ..color = const Color(0xFF1A2740)
      ..strokeWidth = 1;

    for (var c = 1; c < PlayerBoard.cols; c++) {
      final x = c * cellW;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var r = 1; r < PlayerBoard.rows; r++) {
      final y = r * cellH;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    void drawCell(int r, int c, PieceType type, {bool seed = false}) {
      final rect = Rect.fromLTWH(
        c * cellW + 1,
        r * cellH + 1,
        cellW - 2,
        cellH - 2,
      );
      if (rect.isEmpty) return;
      final color = seed ? const Color(0xFF64758A) : accent;
      _paintTile(canvas, rect, type, color.withValues(alpha: dimmed ? .45 : 1));
    }

    for (var r = 0; r < PlayerBoard.rows; r++) {
      for (var c = 0; c < PlayerBoard.cols; c++) {
        final cell = board.grid[r][c];
        if (cell == null) continue;
        drawCell(r, c, cell.type, seed: cell.garbage);
      }
    }

    if (board.frostUntil?.isAfter(DateTime.now()) ?? false) {
      final ice = Paint()
        ..color = const Color(0xFFAAE6FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      final fill = Paint()..color = const Color(0x443DC7FF);
      for (final (row, col) in board.frozenCells) {
        final rect = Rect.fromLTWH(
          col * cellW,
          row * cellH,
          cellW,
          cellH,
        ).deflate(2);
        if (rect.isEmpty) continue;
        final tile = RRect.fromRectAndRadius(rect, const Radius.circular(3));
        canvas.drawRRect(tile, fill);
        canvas.drawRRect(tile, ice);
        canvas.drawLine(rect.topLeft, rect.bottomRight, ice);
        canvas.drawLine(rect.topRight, rect.bottomLeft, ice);
      }
    }

    final active = board.active;
    if (active != null) {
      final ghost = board.ghostRow();
      if (ghost > board.activeRow) {
        final feet = <int, int>{};
        for (final (dr, dc) in active.cells) {
          if (dr > (feet[dc] ?? -1)) feet[dc] = dr;
        }
        final guide = Paint()
          ..color = accent.withValues(alpha: .72)
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round;
        for (final foot in feet.entries) {
          final x = (board.activeCol + foot.key) * cellW;
          final y = (ghost + foot.value + 1) * cellH - 2;
          canvas.drawLine(Offset(x + 2, y), Offset(x + cellW - 2, y), guide);
        }
      }
      for (final (dr, dc) in active.cells) {
        final r = board.activeRow + dr;
        final c = board.activeCol + dc;
        if (r >= 0 && r < PlayerBoard.rows && c >= 0 && c < PlayerBoard.cols) {
          drawCell(r, c, active.type);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) => true;
}

void _paintTile(Canvas canvas, Rect rect, PieceType type, Color accent) {
  final tint = Color.lerp(
    accent,
    const Color(0xFF0B1220),
    .09 * (type.index % 3),
  )!;
  final tile = RRect.fromRectAndRadius(rect, const Radius.circular(3));
  canvas.drawRRect(tile, Paint()..color = tint);
  if (rect.shortestSide < 7) return;
  final mark = Paint()
    ..color = const Color(0xFF091522).withValues(alpha: .48)
    ..strokeWidth = 1.2
    ..strokeCap = StrokeCap.round;
  final center = rect.center;
  final unit = rect.shortestSide * .17;
  switch (type) {
    case PieceType.i:
      canvas.drawLine(
        center.translate(-unit, 0),
        center.translate(unit, 0),
        mark,
      );
    case PieceType.o:
      canvas.drawCircle(center, unit * .65, mark);
    case PieceType.t:
      canvas.drawLine(
        center.translate(0, -unit),
        center.translate(0, unit),
        mark,
      );
    case PieceType.s:
      canvas.drawLine(
        center.translate(-unit, unit),
        center.translate(unit, -unit),
        mark,
      );
    case PieceType.z:
      canvas.drawLine(
        center.translate(-unit, -unit),
        center.translate(unit, unit),
        mark,
      );
    case PieceType.j:
      canvas.drawCircle(center.translate(-unit * .85, 0), unit * .38, mark);
      canvas.drawCircle(center.translate(unit * .85, 0), unit * .38, mark);
    case PieceType.l:
      mark.style = PaintingStyle.stroke;
      canvas.drawCircle(center, unit, mark);
  }
}

class MiniPiece extends StatelessWidget {
  const MiniPiece({
    super.key,
    required this.type,
    this.size = 48,
    this.accent = const Color(0xFF2EC4B6),
  });

  final PieceType? type;
  final double size;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MiniPainter(type, accent)),
    );
  }
}

class _MiniPainter extends CustomPainter {
  _MiniPainter(this.type, this.accent);
  final PieceType? type;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (type == null) return;
    final piece = Tetromino(type!, 0);
    final cells = piece.cells;
    var minR = 99, maxR = -1, minC = 99, maxC = -1;
    for (final (r, c) in cells) {
      if (r < minR) minR = r;
      if (r > maxR) maxR = r;
      if (c < minC) minC = c;
      if (c > maxC) maxC = c;
    }
    final rows = maxR - minR + 1;
    final cols = maxC - minC + 1;
    final cell = (size.shortestSide / (rows > cols ? rows : cols)) * 0.85;
    final totalW = cols * cell;
    final totalH = rows * cell;
    final ox = (size.width - totalW) / 2;
    final oy = (size.height - totalH) / 2;
    for (final (r, c) in cells) {
      final rect = Rect.fromLTWH(
        ox + (c - minC) * cell + 1,
        oy + (r - minR) * cell + 1,
        cell - 2,
        cell - 2,
      );
      _paintTile(canvas, rect, type!, accent);
    }
  }

  @override
  bool shouldRepaint(covariant _MiniPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.accent != accent;
}
