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
    // Parent sizes the board (keeps 10×20). Fill to maximize play area.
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
            painter: _BoardPainter(board: board, dimmed: dimmed),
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
  _BoardPainter({required this.board, required this.dimmed});

  final PlayerBoard board;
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

    void drawCell(int r, int c, Color color, {double alpha = 1}) {
      final rect = Rect.fromLTWH(
        c * cellW + 1,
        r * cellH + 1,
        cellW - 2,
        cellH - 2,
      );
      final paint = Paint()
        ..color = color.withValues(alpha: alpha * (dimmed ? 0.45 : 1));
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2)),
        paint,
      );
      final gloss = Paint()
        ..color = Colors.white.withValues(
          alpha: 0.12 * alpha * (dimmed ? 0.45 : 1),
        );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height * 0.35),
          const Radius.circular(2),
        ),
        gloss,
      );
    }

    for (var r = 0; r < PlayerBoard.rows; r++) {
      for (var c = 0; c < PlayerBoard.cols; c++) {
        final cell = board.grid[r][c];
        if (cell == null) continue;
        final color = cell.garbage
            ? const Color(0xFF6B7280)
            : Tetromino(cell.type, 0).color;
        drawCell(r, c, color);
      }
    }

    final active = board.active;
    if (active != null) {
      final ghost = board.ghostRow();
      for (final (dr, dc) in active.cells) {
        final r = ghost + dr;
        final c = board.activeCol + dc;
        if (r >= 0 && r < PlayerBoard.rows && c >= 0 && c < PlayerBoard.cols) {
          drawCell(r, c, active.color, alpha: 0.22);
        }
      }
      for (final (dr, dc) in active.cells) {
        final r = board.activeRow + dr;
        final c = board.activeCol + dc;
        if (r >= 0 && r < PlayerBoard.rows && c >= 0 && c < PlayerBoard.cols) {
          drawCell(r, c, active.color);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) => true;
}

class MiniPiece extends StatelessWidget {
  const MiniPiece({super.key, required this.type, this.size = 48});

  final PieceType? type;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MiniPainter(type)),
    );
  }
}

class _MiniPainter extends CustomPainter {
  _MiniPainter(this.type);
  final PieceType? type;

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
    final paint = Paint()..color = piece.color;
    for (final (r, c) in cells) {
      final rect = Rect.fromLTWH(
        ox + (c - minC) * cell + 1,
        oy + (r - minR) * cell + 1,
        cell - 2,
        cell - 2,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MiniPainter oldDelegate) =>
      oldDelegate.type != type;
}
