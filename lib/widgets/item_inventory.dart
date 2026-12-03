import 'package:flutter/material.dart';

import '../game/items.dart';
import '../game/player_board.dart';
import 'game_icon.dart';

class InventorySlotButton extends StatelessWidget {
  const InventorySlotButton({
    super.key,
    required this.board,
    required this.index,
    required this.accent,
    required this.onUse,
  });

  final PlayerBoard board;
  final int index;
  final Color accent;
  final ValueChanged<int> onUse;

  @override
  Widget build(BuildContext context) {
    final item = board.inventory.slots[index];
    final enabled = board.inventory.canUse;
    final shieldCharges = board.shieldCharges;
    const size = 44.0;
    final filled = item != null;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) {
        if (filled && enabled) onUse(index);
      },
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 80),
        opacity: filled && !enabled ? 0.45 : 1,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: filled
                ? accent.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: filled
                  ? accent.withValues(alpha: 0.85)
                  : Colors.white.withValues(alpha: 0.12),
              width: 1.2,
            ),
          ),
          child: filled
              ? Stack(
                  children: [
                    Center(
                      child: GameIcon(
                        _iconFor(item),
                        size: 22,
                        color: Colors.white.withValues(alpha: 0.95),
                      ),
                    ),
                    if (item == ItemType.shield && shieldCharges > 0)
                      Positioned(
                        right: 2,
                        bottom: 1,
                        child: Text(
                          '$shieldCharges',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: accent,
                            shadows: const [
                              Shadow(color: Colors.black87, blurRadius: 2),
                            ],
                          ),
                        ),
                      ),
                    Positioned(
                      left: 2,
                      top: 1,
                      child: Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                  ],
                )
              : Center(
                  child: GameIcon(
                    GameSymbol.plus,
                    size: 14,
                    color: Colors.white.withValues(alpha: 0.15),
                  ),
                ),
        ),
      ),
    );
  }

  GameSymbol _iconFor(ItemType type) {
    switch (type) {
      case ItemType.garbageHammer:
        return GameSymbol.hammer;
      case ItemType.pierceArrow:
        return GameSymbol.pierce;
      case ItemType.doubleBomb:
        return GameSymbol.bolt;
      case ItemType.shield:
        return GameSymbol.shield;
      case ItemType.sweep:
        return GameSymbol.sweep;
      case ItemType.blind:
        return GameSymbol.blind;
      case ItemType.lockKey:
        return GameSymbol.lock;
    }
  }
}

/// Thin score strip beside the board — does not steal playfield space.
class BoardScoreLabel extends StatelessWidget {
  const BoardScoreLabel({super.key, required this.score, required this.accent});

  final int score;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$score',
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.2,
        color: accent.withValues(alpha: 0.95),
        shadows: const [Shadow(color: Colors.black87, blurRadius: 3)],
      ),
    );
  }
}
