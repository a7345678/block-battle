import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/player_board.dart';
import '../game/tetromino.dart';

/// Shatter / 炸裂 overlay: cleared blocks break into flying shards.
/// Intensity scales with clear tier 1–4; effects stay band-local for 2P readability.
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
  late final List<_Shard> _shards;
  late final math.Random _rng;

  Duration get _duration {
    switch (widget.burst.lines.clamp(1, 4)) {
      case 1:
        return const Duration(milliseconds: 380);
      case 2:
        return const Duration(milliseconds: 480);
      case 3:
        return const Duration(milliseconds: 600);
      default:
        return const Duration(milliseconds: 760);
    }
  }

  @override
  void initState() {
    super.initState();
    _rng = math.Random(widget.burst.id * 9973);
    _shards = _buildShards(widget.burst, widget.accent, _rng);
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
          final raw = _ctrl.value;
          final progress = Curves.easeOutCubic.transform(raw);
          return CustomPaint(
            painter: _ShatterPainter(
              progress: progress,
              raw: raw,
              burst: widget.burst,
              accent: widget.accent,
              shards: _shards,
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}

class _Shard {
  _Shard({
    required this.origin,
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.spin,
    required this.sides,
    required this.delay,
  });

  final Offset origin;
  final double vx;
  final double vy;
  final double size;
  final Color color;
  final double spin;
  final int sides;
  final double delay;
}

List<_Shard> _buildShards(ClearBurst burst, Color accent, math.Random rng) {
  final lines = burst.lines.clamp(1, 4);
  final shardsPerCell = switch (lines) {
    1 => 4,
    2 => 6,
    3 => 8,
    _ => 10,
  };
  final speedMul = switch (lines) {
    1 => 0.85,
    2 => 1.15,
    3 => 1.45,
    _ => 1.85,
  };

  final out = <_Shard>[];
  final cells = burst.cells;
  if (cells.isEmpty) {
    // Fallback: synthetic shards along cleared rows.
    for (final r in burst.rows) {
      for (var c = 0; c < PlayerBoard.cols; c++) {
        out.addAll(
          _shardsForCell(
            row: r,
            col: c,
            color: accent,
            count: shardsPerCell,
            speedMul: speedMul,
            rng: rng,
          ),
        );
      }
    }
    return out;
  }

  for (final cell in cells) {
    final color = cell.garbage
        ? const Color(0xFF9CA3AF)
        : Tetromino(cell.type, 0).color;
    out.addAll(
      _shardsForCell(
        row: cell.row,
        col: cell.col,
        color: color,
        count: shardsPerCell,
        speedMul: speedMul,
        rng: rng,
      ),
    );
  }
  return out;
}

List<_Shard> _shardsForCell({
  required int row,
  required int col,
  required Color color,
  required int count,
  required double speedMul,
  required math.Random rng,
}) {
  // Origins in normalized board space (col/row units); painter scales to size.
  final cx = col + 0.5;
  final cy = row + 0.5;
  final list = <_Shard>[];
  for (var i = 0; i < count; i++) {
    final angle = rng.nextDouble() * math.pi * 2;
    final speed = (0.55 + rng.nextDouble() * 1.4) * speedMul;
    // Bias horizontal for row-clear feel; keep some vertical scatter.
    final vx = math.cos(angle) * speed * (0.7 + rng.nextDouble() * 0.8);
    final vy = math.sin(angle) * speed * 0.55 - (0.2 + rng.nextDouble() * 0.6);
    list.add(
      _Shard(
        origin: Offset(cx, cy),
        vx: vx,
        vy: vy,
        size: 0.18 + rng.nextDouble() * 0.28,
        color: Color.lerp(
          color,
          Colors.white,
          rng.nextDouble() * 0.25,
        )!,
        spin: (rng.nextDouble() - 0.5) * 8,
        sides: 3 + rng.nextInt(3),
        delay: rng.nextDouble() * 0.08,
      ),
    );
  }
  return list;
}

class _ShatterPainter extends CustomPainter {
  _ShatterPainter({
    required this.progress,
    required this.raw,
    required this.burst,
    required this.accent,
    required this.shards,
  });

  final double progress;
  final double raw;
  final ClearBurst burst;
  final Color accent;
  final List<_Shard> shards;

  @override
  void paint(Canvas canvas, Size size) {
    final lines = burst.lines.clamp(1, 4);
    final cellW = size.width / PlayerBoard.cols;
    final cellH = size.height / PlayerBoard.rows;
    final rows = burst.rows.isEmpty
        ? <int>[PlayerBoard.rows ~/ 2]
        : burst.rows;

    // Brief band flash under shards (tier-scaled, localized).
    _paintBandFlash(canvas, size, cellH, rows, lines);

    // Flying shards = the main 炸裂 read.
    _paintShards(canvas, cellW, cellH, lines);

    // Tier garnish: sparks / rings / label — keep light so board stays readable.
    switch (lines) {
      case 1:
        break;
      case 2:
        _paintSideSparks(canvas, size, cellH, rows);
        break;
      case 3:
        _paintShockRing(canvas, size, cellH, rows, const Color(0xFFFFB703));
        break;
      default:
        _paintFourLineGarnish(canvas, size, cellH, rows);
        break;
    }
  }

  void _paintBandFlash(
    Canvas canvas,
    Size size,
    double cellH,
    List<int> rows,
    int lines,
  ) {
    final peak = (1 - (raw * 2.2).clamp(0.0, 1.0));
    final alpha = switch (lines) {
      1 => 0.35,
      2 => 0.42,
      3 => 0.5,
      _ => 0.55,
    };
    for (final r in rows) {
      final y = r * cellH;
      final inflate = progress * (2.0 + lines);
      final band = Rect.fromLTWH(
        -inflate,
        y - inflate * 0.25,
        size.width + inflate * 2,
        cellH + inflate * 0.5,
      );
      canvas.drawRect(
        band,
        Paint()..color = Colors.white.withValues(alpha: alpha * peak),
      );
    }
    if (lines >= 4) {
      // Short full-board punch, fades fast so opposite board stays readable.
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = Colors.white.withValues(alpha: 0.18 * peak),
      );
    }
  }

  void _paintShards(
    Canvas canvas,
    double cellW,
    double cellH,
    int lines,
  ) {
    final gravity = 2.8 + lines * 0.55;
    for (final s in shards) {
      final localT = ((raw - s.delay) / (1 - s.delay)).clamp(0.0, 1.0);
      if (localT <= 0) continue;
      final t = Curves.easeOut.transform(localT);
      final fade = (1 - Curves.easeIn.transform(localT)).clamp(0.0, 1.0);
      if (fade < 0.02) continue;

      final nx = s.origin.dx + s.vx * t * 3.2;
      final ny = s.origin.dy + s.vy * t * 3.2 + gravity * t * t;
      final cx = nx * cellW;
      final cy = ny * cellH;
      final radius = s.size * math.min(cellW, cellH) * (1 - t * 0.35);
      final rot = s.spin * t;

      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(rot);
      final path = _polygon(radius, s.sides);
      canvas.drawPath(
        path,
        Paint()..color = s.color.withValues(alpha: 0.95 * fade),
      );
      // Tiny highlight edge for glass-break read.
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Colors.white.withValues(alpha: 0.55 * fade),
      );
      canvas.restore();
    }
  }

  Path _polygon(double radius, int sides) {
    final path = Path();
    for (var i = 0; i < sides; i++) {
      final a = -math.pi / 2 + i * math.pi * 2 / sides;
      final p = Offset(math.cos(a) * radius, math.sin(a) * radius);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    return path;
  }

  void _paintSideSparks(
    Canvas canvas,
    Size size,
    double cellH,
    List<int> rows,
  ) {
    final fade = (1 - progress).clamp(0.0, 1.0);
    final cyan = const Color(0xFF5CE1FF);
    final cy = _bandCenterY(rows, cellH);
    for (var i = 0; i < 14; i++) {
      final dir = i.isEven ? -1.0 : 1.0;
      final x = size.width / 2 + dir * (12 + progress * (40 + i * 4));
      canvas.drawCircle(
        Offset(x, cy + (i % 3 - 1) * 4.0),
        2.0 * (1 - progress * 0.5),
        Paint()..color = cyan.withValues(alpha: 0.8 * fade),
      );
    }
  }

  void _paintShockRing(
    Canvas canvas,
    Size size,
    double cellH,
    List<int> rows,
    Color color,
  ) {
    final fade = (1 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);
    final cx = size.width / 2;
    final cy = _bandCenterY(rows, cellH);
    final radius = 10 + progress * size.width * 0.55;
    canvas.drawCircle(
      Offset(cx, cy),
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2 * (1 - progress * 0.55)
        ..color = color.withValues(alpha: 0.75 * fade),
    );
  }

  void _paintFourLineGarnish(
    Canvas canvas,
    Size size,
    double cellH,
    List<int> rows,
  ) {
    final fade = (1 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);
    final rainbow = const [
      Color(0xFFFF006E),
      Color(0xFFFFBE0B),
      Color(0xFF3A86FF),
      Color(0xFF8338EC),
      Color(0xFF06D6A0),
    ];
    final cx = size.width / 2;
    final cy = _bandCenterY(rows, cellH);
    for (var ring = 0; ring < 2; ring++) {
      final radius =
          14 + progress * (size.shortestSide * (0.28 + ring * 0.18));
      canvas.drawCircle(
        Offset(cx, cy),
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6 - ring
          ..color =
              rainbow[ring % rainbow.length].withValues(alpha: 0.7 * fade),
      );
    }

    final tp = TextPainter(
      text: TextSpan(
        text: '4 LINES',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.92 * fade),
          fontWeight: FontWeight.w900,
          fontSize: 16 + 5 * (1 - progress),
          letterSpacing: 2,
          shadows: [
            Shadow(
              color: const Color(0xFFFF006E).withValues(alpha: 0.85 * fade),
              blurRadius: 8,
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));
  }

  double _bandCenterY(List<int> rows, double cellH) {
    final top = rows.reduce(math.min) * cellH;
    final bottom = (rows.reduce(math.max) + 1) * cellH;
    return (top + bottom) / 2;
  }

  @override
  bool shouldRepaint(covariant _ShatterPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.raw != raw ||
      oldDelegate.burst.id != burst.id;
}
