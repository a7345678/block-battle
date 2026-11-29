import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/player_board.dart';

/// Distinct explode / 炸裂 overlay for 1–4 line clears.
class ClearBurstOverlay extends StatefulWidget {
  const ClearBurstOverlay({
    super.key,
    required this.burst,
    required this.accent,
  });

  final ClearBurst burst;
  final Color accent;

  @override
  State<ClearBurstOverlay> createState() => _ClearBurstOverlayState();
}

class _ClearBurstOverlayState extends State<ClearBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  Duration get _duration {
    switch (widget.burst.lines.clamp(1, 4)) {
      case 1:
        return const Duration(milliseconds: 280);
      case 2:
        return const Duration(milliseconds: 360);
      case 3:
        return const Duration(milliseconds: 440);
      default:
        return const Duration(milliseconds: 560);
    }
  }

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: _duration)..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return CustomPaint(
            painter: _ClearBurstPainter(
              progress: Curves.easeOutCubic.transform(_ctrl.value),
              raw: _ctrl.value,
              burst: widget.burst,
              accent: widget.accent,
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}

class _ClearBurstPainter extends CustomPainter {
  _ClearBurstPainter({
    required this.progress,
    required this.raw,
    required this.burst,
    required this.accent,
  });

  final double progress;
  final double raw;
  final ClearBurst burst;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final lines = burst.lines.clamp(1, 4);
    final cellH = size.height / PlayerBoard.rows;
    final rows = burst.rows.isEmpty
        ? <int>[PlayerBoard.rows ~/ 2]
        : burst.rows;

    switch (lines) {
      case 1:
        _paintSingle(canvas, size, cellH, rows);
        break;
      case 2:
        _paintDouble(canvas, size, cellH, rows);
        break;
      case 3:
        _paintTriple(canvas, size, cellH, rows);
        break;
      default:
        _paintTetris(canvas, size, cellH, rows);
        break;
    }
  }

  void _paintSingle(Canvas canvas, Size size, double cellH, List<int> rows) {
    final fade = (1 - progress).clamp(0.0, 1.0);
    for (final r in rows) {
      final y = r * cellH;
      final band = Rect.fromLTWH(0, y, size.width, cellH);
      canvas.drawRect(
        band,
        Paint()..color = Colors.white.withValues(alpha: 0.55 * fade),
      );
      // thin sparks outward
      final midY = y + cellH / 2;
      for (var i = 0; i < 8; i++) {
        final dir = i.isEven ? -1.0 : 1.0;
        final x = size.width / 2 + dir * (8 + progress * (28 + i * 6));
        canvas.drawCircle(
          Offset(x, midY + (i % 3 - 1) * 3.0),
          1.6 + (1 - progress) * 1.2,
          Paint()..color = accent.withValues(alpha: 0.75 * fade),
        );
      }
    }
  }

  void _paintDouble(Canvas canvas, Size size, double cellH, List<int> rows) {
    final fade = (1 - progress).clamp(0.0, 1.0);
    final cyan = const Color(0xFF5CE1FF);
    for (final r in rows) {
      final y = r * cellH;
      final inflate = progress * 6;
      final band = Rect.fromLTWH(
        -inflate,
        y - inflate * 0.35,
        size.width + inflate * 2,
        cellH + inflate * 0.7,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(band, const Radius.circular(3)),
        Paint()..color = cyan.withValues(alpha: 0.42 * fade),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(band.deflate(2), const Radius.circular(2)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.white.withValues(alpha: 0.7 * fade),
      );
    }
    final cx = size.width / 2;
    final cy = _bandCenterY(rows, cellH);
    for (var i = 0; i < 16; i++) {
      final a = (i / 16) * math.pi * 2 + progress * 0.8;
      final dist = 10 + progress * (36 + (i % 4) * 8);
      final p = Offset(cx + math.cos(a) * dist, cy + math.sin(a) * dist * 0.55);
      canvas.drawCircle(
        p,
        2.2 * (1 - progress * 0.55),
        Paint()..color = cyan.withValues(alpha: 0.85 * fade),
      );
    }
  }

  void _paintTriple(Canvas canvas, Size size, double cellH, List<int> rows) {
    final fade = (1 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);
    final gold = const Color(0xFFFFB703);
    final orange = const Color(0xFFF77F00);
    final top = rows.reduce(math.min) * cellH;
    final bottom = (rows.reduce(math.max) + 1) * cellH;
    final band = Rect.fromLTRB(0, top, size.width, bottom);
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          colors: [
            gold.withValues(alpha: 0.55 * fade),
            orange.withValues(alpha: 0.35 * fade),
            gold.withValues(alpha: 0.55 * fade),
          ],
        ).createShader(band),
    );

    final cx = size.width / 2;
    final cy = (top + bottom) / 2;
    final radius = 12 + progress * math.max(size.width, size.height) * 0.55;
    canvas.drawCircle(
      Offset(cx, cy),
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5 * (1 - progress * 0.6)
        ..color = gold.withValues(alpha: 0.8 * fade),
    );
    for (var i = 0; i < 22; i++) {
      final a = (i / 22) * math.pi * 2;
      final dist = 8 + progress * (48 + (i % 5) * 10);
      final p = Offset(cx + math.cos(a) * dist, cy + math.sin(a) * dist);
      canvas.drawCircle(
        p,
        2.8 * (1 - progress * 0.5),
        Paint()..color = (i.isEven ? gold : orange).withValues(alpha: 0.9 * fade),
      );
    }
  }

  void _paintTetris(Canvas canvas, Size size, double cellH, List<int> rows) {
    final fade = (1 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);
    final flash = (1 - (raw * 2).clamp(0.0, 1.0));
    // full-board flash
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Colors.white.withValues(alpha: 0.28 * flash),
    );

    final top = rows.reduce(math.min) * cellH;
    final bottom = (rows.reduce(math.max) + 1) * cellH;
    final band = Rect.fromLTRB(0, top, size.width, bottom);
    final rainbow = const [
      Color(0xFFFF006E),
      Color(0xFFFFBE0B),
      Color(0xFF3A86FF),
      Color(0xFF8338EC),
      Color(0xFF06D6A0),
    ];
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          colors: [
            for (final c in rainbow) c.withValues(alpha: 0.7 * fade),
          ],
        ).createShader(band),
    );

    final cx = size.width / 2;
    final cy = (top + bottom) / 2;
    for (var ring = 0; ring < 3; ring++) {
      final radius =
          16 + progress * (size.shortestSide * (0.35 + ring * 0.22));
      canvas.drawCircle(
        Offset(cx, cy),
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.2 - ring * 0.9
          ..color = rainbow[ring % rainbow.length]
              .withValues(alpha: 0.85 * fade),
      );
    }
    for (var i = 0; i < 36; i++) {
      final a = (i / 36) * math.pi * 2 + progress * 1.2;
      final dist = 14 + progress * (70 + (i % 6) * 12);
      final p = Offset(cx + math.cos(a) * dist, cy + math.sin(a) * dist);
      canvas.drawCircle(
        p,
        3.4 * (1 - progress * 0.45),
        Paint()
          ..color = rainbow[i % rainbow.length].withValues(alpha: 0.95 * fade),
      );
    }

    // punchy center label
    final tp = TextPainter(
      text: TextSpan(
        text: 'TETRIS',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.95 * fade),
          fontWeight: FontWeight.w900,
          fontSize: 18 + 6 * (1 - progress),
          letterSpacing: 2.2,
          shadows: [
            Shadow(
              color: const Color(0xFFFF006E).withValues(alpha: 0.9 * fade),
              blurRadius: 10,
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(cx - tp.width / 2, cy - tp.height / 2),
    );
  }

  double _bandCenterY(List<int> rows, double cellH) {
    final top = rows.reduce(math.min) * cellH;
    final bottom = (rows.reduce(math.max) + 1) * cellH;
    return (top + bottom) / 2;
  }

  @override
  bool shouldRepaint(covariant _ClearBurstPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.raw != raw ||
      oldDelegate.burst.id != burst.id;
}
