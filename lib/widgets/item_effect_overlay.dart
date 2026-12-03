import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/items.dart';

class ItemEffectOverlay extends StatefulWidget {
  const ItemEffectOverlay({
    super.key,
    required this.effect,
    required this.showLabel,
  });

  final ItemEffect effect;
  final bool showLabel;

  @override
  State<ItemEffectOverlay> createState() => _ItemEffectOverlayState();
}

class _ItemEffectOverlayState extends State<ItemEffectOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _time;

  @override
  void initState() {
    super.initState();
    final remaining = widget.effect.endsAt.difference(DateTime.now());
    final elapsed =
        1 - remaining.inMilliseconds / itemEffectDuration.inMilliseconds;
    _time = AnimationController(vsync: this, duration: itemEffectDuration)
      ..forward(from: elapsed.clamp(0.0, 1.0));
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effect = widget.effect;
    final color = switch (effect.item) {
      ItemType.garbageHammer => const Color(0xFFFF7160),
      ItemType.pierceArrow => const Color(0xFF61DEFF),
      ItemType.doubleBomb => const Color(0xFFFFBA4E),
      ItemType.shield => const Color(0xFF65F7C6),
      ItemType.sweep => const Color(0xFFC7FC75),
      ItemType.blind => const Color(0xFFD49CFF),
      ItemType.lockKey => const Color(0xFF91A7FF),
    };
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    return IgnorePointer(
      child: RepaintBoundary(
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(
                painter: _ItemPainter(effect, color, _time, reducedMotion),
              ),
              if (widget.showLabel)
                Align(
                  alignment: const Alignment(0, -.18),
                  child: FractionallySizedBox(
                    widthFactor: .93,
                    child: FadeTransition(
                      opacity: _time.drive(
                        TweenSequence([
                          TweenSequenceItem(
                            tween: Tween(begin: 0.0, end: 1.0),
                            weight: 12,
                          ),
                          TweenSequenceItem(
                            tween: ConstantTween(1.0),
                            weight: 54,
                          ),
                          TweenSequenceItem(
                            tween: Tween(begin: 1.0, end: 0.0),
                            weight: 34,
                          ),
                        ]),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xEF08101E),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: color.withValues(alpha: .85),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            child: Text(
                              switch (effect.kind) {
                                ItemEffectKind.cast =>
                                  '施放 · ${effect.item.fullName}',
                                ItemEffectKind.hit =>
                                  '${effect.item.fullName} · 命中',
                                ItemEffectKind.blocked => '护盾 · 格挡',
                              },
                              style: TextStyle(
                                color: color,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemPainter extends CustomPainter {
  _ItemPainter(this.effect, this.color, this.time, this.reducedMotion)
    : super(repaint: time);

  final ItemEffect effect;
  final Color color;
  final Animation<double> time;
  final bool reducedMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    if (t >= 1 || size.isEmpty) return;
    final progress = Curves.easeOutCubic.transform(t);
    final opacity = (1 - t) * math.min(1.0, t * 14);
    final center = size.center(Offset.zero);
    final unit = size.shortestSide;
    final impact = effect.kind != ItemEffectKind.cast;
    final stroke = Paint()
      ..color = color.withValues(alpha: opacity)
      ..strokeWidth = impact ? 2.5 : 1.7
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (reducedMotion) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(3),
          const Radius.circular(8),
        ),
        stroke,
      );
      return;
    }

    void arc(double radius, double angle, double sweep, {Offset? origin}) {
      final rect = Rect.fromCircle(center: origin ?? center, radius: radius);
      canvas.drawArc(rect, angle, sweep, false, stroke);
    }

    void beam(Offset a, Offset b) {
      final halo = Paint()
        ..color = color.withValues(alpha: opacity * .22)
        ..strokeWidth = unit * .08
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(a, b, halo);
      canvas.drawLine(a, b, stroke);
    }

    var origin = center;
    switch (effect.item) {
      case ItemType.garbageHammer:
        origin = Offset(center.dx, size.height * (impact ? .85 : .55));
        final y = size.height * (.94 - progress * .52);
        beam(Offset(2, y), Offset(size.width - 2, y));
        arc(unit * (.1 + progress * .66), math.pi, math.pi, origin: origin);
      case ItemType.pierceArrow:
        final y = size.height * (.82 - progress * .64);
        beam(
          Offset(unit * .12, y + unit * .28),
          Offset(unit * .88, y - unit * .28),
        );
        arc(unit * (.09 + progress * .42), progress * 6, math.pi * 1.1);
      case ItemType.doubleBomb:
        for (var i = 0; i < 3; i++) {
          arc(
            unit * (.07 + progress * (.66 - i * .15)),
            i * 2.1 + progress,
            math.pi * 1.55,
          );
        }
      case ItemType.shield:
        for (var i = 0; i < 3; i++) {
          arc(
            unit * (.27 + i * .06 + progress * .24),
            i * 2 + progress * 1.3,
            math.pi * 1.42,
          );
        }
      case ItemType.sweep:
        origin = Offset(center.dx, size.height * .78);
        final y = size.height * (.94 - .54 * progress);
        beam(Offset(2, y), Offset(size.width - 2, y));
        beam(
          Offset(unit * .16, y + unit * .10),
          Offset(unit * .84, y + unit * .10),
        );
      case ItemType.blind:
        final veil = Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: opacity * .32),
              color.withValues(alpha: 0),
            ],
          ).createShader(Offset.zero & size);
        canvas.drawRect(Offset.zero & size, veil);
        for (var i = 0; i < 3; i++) {
          arc(
            unit * (.17 + progress * .36 + i * .07),
            i * 2.2 - progress * 3,
            math.pi,
          );
        }
      case ItemType.lockKey:
        final margin = unit * (.18 - progress * .12);
        final frame = (Offset.zero & size).deflate(margin);
        canvas.drawRRect(
          RRect.fromRectAndRadius(frame, Radius.circular(unit * .09)),
          stroke,
        );
        beam(
          Offset(frame.left, center.dy + unit * .28),
          Offset(frame.right, center.dy + unit * .28),
        );
    }

    final random = math.Random(effect.id * 997);
    final spark = Paint();
    final count = impact ? 26 : 16;
    for (var i = 0; i < count; i++) {
      final angle = random.nextDouble() * math.pi * 2;
      final ray = Offset(math.cos(angle), math.sin(angle));
      final reach = unit * (.20 + random.nextDouble() * .57);
      final point = origin + ray * (reach * progress);
      final length = unit * (.02 + random.nextDouble() * .06) * (1 - t);
      spark
        ..strokeWidth = 1.1 + random.nextDouble() * 2
        ..strokeCap = StrokeCap.round
        ..color = Color.lerp(
          color,
          Colors.white,
          i.isEven ? .58 : .12,
        )!.withValues(alpha: opacity);
      canvas.drawLine(point, point - ray * length, spark);
    }
  }

  @override
  bool shouldRepaint(covariant _ItemPainter oldDelegate) =>
      effect != oldDelegate.effect ||
      color != oldDelegate.color ||
      reducedMotion != oldDelegate.reducedMotion ||
      time != oldDelegate.time;
}
