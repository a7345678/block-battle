import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/frost_challenge.dart';
import '../game/frost_rules.dart';

const _ink = Color(0xFF0B1321);
const _panel = Color(0xFF15243A);
const _outline = Color(0xFF314967);
const _ice = Color(0xFFBCEAFF);

extension FrostColorAppearance on FrostColor {
  Color get paint => switch (this) {
    FrostColor.mint => const Color(0xFF6FE5CD),
    FrostColor.peach => const Color(0xFFFFB486),
    FrostColor.lilac => const Color(0xFFD8ADFF),
    FrostColor.blue => const Color(0xFF88B8FF),
  };

  String get label => switch (this) {
    FrostColor.mint => '青色',
    FrostColor.peach => '橙色',
    FrostColor.lilac => '紫色',
    FrostColor.blue => '蓝色',
  };
}

class FrostBoardView extends StatelessWidget {
  const FrostBoardView({
    super.key,
    required this.tiles,
    this.boardKey,
    this.cellPrefix,
    this.playerLabel,
    this.piece,
    this.hint,
    this.pointed,
    this.onPoint,
    this.onPlace,
    this.shielded = false,
    this.flashing = const {},
    this.falls = const {},
  });

  final List<FrostTile?> tiles;
  final Key? boardKey;
  final String? cellPrefix;
  final String? playerLabel;
  final FrostPiece? piece;
  final int? hint;
  final int? pointed;
  final ValueChanged<int?>? onPoint;
  final ValueChanged<int>? onPlace;
  final bool shielded;
  final Set<int> flashing;
  final Map<int, int> falls;

  @override
  Widget build(BuildContext context) {
    final active = onPlace != null && piece != null;
    final origin = pointed;
    final preview = active && origin != null
        ? frostPositions(origin, piece!.cells)
        : const <int>[];
    final valid =
        active &&
        preview.length == piece!.cells.length &&
        preview.every((index) => tiles[index] == null);
    final positionLabel = playerLabel == null ? '' : '，$playerLabel';
    return MouseRegion(
      onExit: (_) => onPoint?.call(null),
      child: DecoratedBox(
        key: boardKey,
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: shielded ? FrostColor.mint.paint : _outline,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: GridView.builder(
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tiles.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: FrostChallenge.size,
            ),
            itemBuilder: (context, index) {
              final tile = tiles[index];
              final hinted = active && hint == index;
              final hovered =
                  preview.contains(index) || (active && pointed == index);
              final movement = falls[index];
              final label = tile == null
                  ? '空格'
                  : '${tile.color.label}${tile.frozen ? '冰格' : '方块'}';
              return Semantics(
                key: ValueKey('${cellPrefix ?? 'frost-cell'}-$index'),
                button: active,
                label:
                    '第 ${index ~/ FrostChallenge.size + 1} 行第 ${index % FrostChallenge.size + 1} 列 $label${hinted ? '，推荐落点' : ''}$positionLabel',
                onTap: active ? () => onPlace?.call(index) : null,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: active ? () => onPlace?.call(index) : null,
                  child: MouseRegion(
                    onHover: active ? (_) => onPoint?.call(index) : null,
                    child: Padding(
                      padding: const EdgeInsets.all(1.5),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: hovered && valid
                                  ? piece!.color.paint.withValues(alpha: .25)
                                  : const Color(0xFF0F1C2E),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: hovered && !valid
                                    ? FrostColor.peach.paint
                                    : hinted || hovered
                                    ? _ice
                                    : _outline.withValues(alpha: .48),
                              ),
                            ),
                          ),
                          if (tile != null)
                            if (movement == null ||
                                MediaQuery.disableAnimationsOf(context))
                              _Gem(
                                tile: tile,
                                flashing: flashing.contains(index),
                              )
                            else
                              TweenAnimationBuilder<double>(
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeIn,
                                tween: Tween(
                                  begin: -movement.toDouble(),
                                  end: 0,
                                ),
                                child: _Gem(tile: tile),
                                builder: (context, dy, child) =>
                                    FractionalTranslation(
                                      translation: Offset(0, dy),
                                      child: child,
                                    ),
                              ),
                          if (hinted && tile == null)
                            Center(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _ice,
                                ),
                                child: const SizedBox.square(dimension: 7),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class FrostPieceButton extends StatelessWidget {
  const FrostPieceButton({
    super.key,
    this.buttonKey,
    required this.piece,
    required this.slot,
    required this.selected,
    required this.select,
    this.height = 62,
  });

  final Key? buttonKey;
  final FrostPiece piece;
  final int slot;
  final bool selected;
  final VoidCallback? select;
  final double height;

  @override
  Widget build(BuildContext context) {
    final unit = height < 55 ? 11.0 : 16.0;
    return Semantics(
      button: true,
      enabled: select != null,
      selected: selected,
      label: '第 ${slot + 1} 块，${piece.color.label}，${piece.cells.length} 格',
      onTap: select,
      excludeSemantics: true,
      child: OutlinedButton(
        key: buttonKey,
        onPressed: select,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          minimumSize: Size(0, height),
          backgroundColor: selected
              ? piece.color.paint.withValues(alpha: .13)
              : _panel,
          side: BorderSide(color: selected ? piece.color.paint : _outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: SizedBox(
          width: unit * 3,
          height: unit * 3,
          child: Center(
            child: SizedBox(
              width:
                  (piece.cells.map((cell) => cell.$2).reduce(math.max) + 1) *
                  unit,
              height:
                  (piece.cells.map((cell) => cell.$1).reduce(math.max) + 1) *
                  unit,
              child: Stack(
                children: [
                  for (final (row, col) in piece.cells)
                    Positioned(
                      top: row * unit,
                      left: col * unit,
                      width: unit - 2,
                      height: unit - 2,
                      child: _Gem(tile: (color: piece.color, frozen: false)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Gem extends StatelessWidget {
  const _Gem({required this.tile, this.flashing = false});

  final FrostTile tile;
  final bool flashing;

  @override
  Widget build(BuildContext context) {
    final color = tile.color.paint;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: flashing ? Colors.white : color,
        borderRadius: BorderRadius.circular(5),
        border: tile.frozen ? Border.all(color: Colors.white, width: 2) : null,
        boxShadow: flashing
            ? [BoxShadow(color: color, blurRadius: 12, spreadRadius: 2)]
            : null,
      ),
      child: CustomPaint(painter: _GemMark(tile)),
    );
  }
}

class _GemMark extends CustomPainter {
  const _GemMark(this.tile);

  final FrostTile tile;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.center(Offset.zero);
    final unit = size.shortestSide * .17;
    final mark = Paint()
      ..color = _ink.withValues(alpha: .65)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1, unit * .34)
      ..style = PaintingStyle.stroke;
    final x = middle.dx;
    final y = middle.dy;
    switch (tile.color) {
      case FrostColor.mint:
        canvas.drawCircle(middle, unit * .78, mark);
      case FrostColor.peach:
        canvas.drawLine(Offset(x - unit, y), Offset(x + unit, y), mark);
      case FrostColor.lilac:
        canvas.drawPath(
          Path()..addPolygon([
            Offset(x, y - unit),
            Offset(x + unit, y),
            Offset(x, y + unit),
            Offset(x - unit, y),
          ], true),
          mark,
        );
      case FrostColor.blue:
        canvas.drawLine(Offset(x - unit, y), Offset(x + unit, y), mark);
        canvas.drawLine(Offset(x, y - unit), Offset(x, y + unit), mark);
    }
    if (tile.frozen) {
      mark.color = Colors.white;
      canvas.drawLine(
        Offset(unit * .6, size.height - unit * .6),
        Offset(unit * 1.8, size.height - unit * 1.8),
        mark,
      );
      canvas.drawLine(
        Offset(size.width - unit * 1.6, unit * 1.6),
        Offset(size.width - unit * .6, unit * .6),
        mark,
      );
    }
  }

  @override
  bool shouldRepaint(_GemMark oldDelegate) => tile != oldDelegate.tile;
}
