import 'dart:math' as math;

import 'package:flutter/material.dart';

enum GameSymbol {
  left,
  right,
  down,
  doubleDown,
  rotate,
  layout,
  close,
  check,
  plus,
  pierce,
  bolt,
  shield,
  hammer,
  sweep,
  blind,
  lock,
  back,
  settings,
  volume,
  copy,
  info,
  link,
}

/// Draws symbols directly so controls still render if the icon font is unavailable.
class GameIcon extends StatelessWidget {
  const GameIcon(this.symbol, {super.key, this.size, this.color});

  final GameSymbol symbol;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return Center(
      widthFactor: 1,
      heightFactor: 1,
      child: CustomPaint(
        size: Size.square(size ?? theme.size ?? 24),
        painter: _SymbolPainter(
          symbol,
          color ?? theme.color ?? Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}

class GameBackButton extends StatelessWidget {
  const GameBackButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: '返回',
      icon: const GameIcon(GameSymbol.back),
      onPressed: () => Navigator.of(context).maybePop(),
    );
  }
}

class _SymbolPainter extends CustomPainter {
  const _SymbolPainter(this.symbol, this.color);

  final GameSymbol symbol;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    void line(List<Offset> points, {bool close = false}) {
      final path = Path()..addPolygon(points, close);
      canvas.drawPath(path, stroke);
    }

    void circle(double x, double y, double radius) {
      canvas.drawCircle(Offset(x, y), radius, stroke);
    }

    void box(double x, double y, double width, double height) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, width, height),
          const Radius.circular(2),
        ),
        stroke,
      );
    }

    void arc(Offset center, double radius, double start, double sweep) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        false,
        stroke,
      );
    }

    void down(double y) {
      line([Offset(6, y), Offset(12, y + 6), Offset(18, y)]);
    }

    switch (symbol) {
      case GameSymbol.left:
        line(const [Offset(15, 5), Offset(8, 12), Offset(15, 19)]);
      case GameSymbol.right:
        line(const [Offset(9, 5), Offset(16, 12), Offset(9, 19)]);
      case GameSymbol.down:
        down(9);
      case GameSymbol.doubleDown:
        down(5);
        down(12);
      case GameSymbol.rotate:
        arc(const Offset(12, 13), 7, -.8, 5.2);
        line(const [Offset(12, 3), Offset(15, 6), Offset(11, 8)]);
      case GameSymbol.layout:
        canvas.save();
        canvas.translate(12, 12);
        canvas.rotate(-math.pi / 4);
        box(-4, -7, 8, 14);
        canvas.restore();
        arc(const Offset(12, 12), 10, -1.6, 1.3);
        line(const [Offset(18, 9), Offset(22, 9), Offset(22, 5)]);
      case GameSymbol.close:
        line(const [Offset(6, 6), Offset(18, 18)]);
        line(const [Offset(18, 6), Offset(6, 18)]);
      case GameSymbol.check:
        line(const [Offset(5, 12), Offset(10, 17), Offset(19, 7)]);
      case GameSymbol.plus:
        line(const [Offset(5, 12), Offset(19, 12)]);
        line(const [Offset(12, 5), Offset(12, 19)]);
      case GameSymbol.pierce:
        line(const [Offset(5, 19), Offset(19, 5), Offset(11, 5)]);
        line(const [Offset(19, 5), Offset(19, 13)]);
      case GameSymbol.bolt:
        line(const [
          Offset(13, 2),
          Offset(5, 13),
          Offset(11, 13),
          Offset(10, 22),
          Offset(19, 10),
          Offset(13, 10),
        ], close: true);
      case GameSymbol.shield:
        line(const [
          Offset(12, 3),
          Offset(20, 6),
          Offset(19, 15),
          Offset(16, 19),
          Offset(12, 22),
          Offset(8, 19),
          Offset(5, 15),
          Offset(4, 6),
        ], close: true);
      case GameSymbol.hammer:
        canvas.translate(12, 12);
        canvas.rotate(math.pi / 4);
        box(-7, -7, 14, 5);
        box(-2, -2, 4, 11);
      case GameSymbol.sweep:
        line(const [Offset(18, 3), Offset(12, 11)]);
        line(const [
          Offset(10, 9),
          Offset(15, 13),
          Offset(12, 21),
          Offset(4, 16),
        ], close: true);
      case GameSymbol.blind:
        final eye = Path()
          ..moveTo(2, 12)
          ..quadraticBezierTo(12, 0, 22, 12)
          ..quadraticBezierTo(12, 24, 2, 12);
        canvas.drawPath(eye, stroke);
        line(const [Offset(4, 4), Offset(20, 20)]);
      case GameSymbol.lock:
        box(5, 10, 14, 10);
        arc(const Offset(12, 8), 4, -math.pi, math.pi);
        line(const [Offset(8, 8), Offset(8, 10)]);
        line(const [Offset(16, 8), Offset(16, 10)]);
      case GameSymbol.back:
        line(const [Offset(11, 5), Offset(4, 12), Offset(11, 19)]);
        line(const [Offset(4, 12), Offset(20, 12)]);
      case GameSymbol.settings:
        for (final (y, x) in [(5.0, 9.0), (12.0, 15.0), (19.0, 8.0)]) {
          line([Offset(3, y), Offset(x - 2, y)]);
          circle(x, y, 2);
          line([Offset(x + 2, y), Offset(21, y)]);
        }
      case GameSymbol.volume:
        line(const [
          Offset(3, 9),
          Offset(7, 9),
          Offset(12, 5),
          Offset(12, 19),
          Offset(7, 15),
          Offset(3, 15),
        ], close: true);
        arc(const Offset(12, 12), 5, -.85, 1.7);
        arc(const Offset(12, 12), 9, -.85, 1.7);
      case GameSymbol.copy:
        line(const [Offset(4, 16), Offset(4, 3), Offset(16, 3)]);
        box(8, 7, 12, 14);
      case GameSymbol.info:
        circle(12, 12, 9);
        line(const [Offset(12, 7), Offset(12, 7.1)]);
        line(const [Offset(12, 11), Offset(12, 17)]);
      case GameSymbol.link:
        canvas.translate(12, 12);
        canvas.rotate(-math.pi / 4);
        box(-10, -3, 9, 6);
        box(1, -3, 9, 6);
        line(const [Offset(-4, 0), Offset(4, 0)]);
    }
  }

  @override
  bool shouldRepaint(_SymbolPainter oldDelegate) =>
      symbol != oldDelegate.symbol || color != oldDelegate.color;
}
