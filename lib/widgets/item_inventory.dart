import 'package:flutter/material.dart';

import '../game/items.dart';
import '../game/player_board.dart';

/// Two 44pt item slots for one player — tap to use.
class ItemInventoryBar extends StatelessWidget {
  const ItemInventoryBar({
    super.key,
    required this.board,
    required this.accent,
    required this.onUse,
  });

  final PlayerBoard board;
  final Color accent;
  final void Function(int slot) onUse;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < inventorySlots; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          _ItemSlot(
            item: board.inventory.slots[i],
            accent: accent,
            shieldCharges: board.shieldCharges,
            enabled: board.inventory.canUse,
            onTap: () => onUse(i),
          ),
        ],
      ],
    );
  }
}

class _ItemSlot extends StatelessWidget {
  const _ItemSlot({
    required this.item,
    required this.accent,
    required this.shieldCharges,
    required this.enabled,
    required this.onTap,
  });

  final ItemType? item;
  final Color accent;
  final int shieldCharges;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const size = 44.0;
    final filled = item != null;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) {
        if (filled && enabled) onTap();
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
                      child: Icon(
                        _iconFor(item!),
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
                        item!.label,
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
                  child: Icon(
                    Icons.add,
                    size: 14,
                    color: Colors.white.withValues(alpha: 0.15),
                  ),
                ),
        ),
      ),
    );
  }

  IconData _iconFor(ItemType type) {
    switch (type) {
      case ItemType.garbageHammer:
        return Icons.hardware;
      case ItemType.pierceArrow:
        return Icons.north_east;
      case ItemType.doubleBomb:
        return Icons.bolt;
      case ItemType.shield:
        return Icons.shield;
      case ItemType.sweep:
        return Icons.cleaning_services;
      case ItemType.blind:
        return Icons.blur_on;
      case ItemType.lockKey:
        return Icons.lock;
    }
  }
}

/// Thin score strip beside the board — does not steal playfield space.
class BoardScoreLabel extends StatelessWidget {
  const BoardScoreLabel({
    super.key,
    required this.score,
    required this.accent,
  });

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
        shadows: const [
          Shadow(color: Colors.black87, blurRadius: 3),
        ],
      ),
    );
  }
}
