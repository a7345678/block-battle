import 'dart:math';

/// Seven battle items from the approved v1 design.
enum ItemType {
  garbageHammer, // 冰锤
  pierceArrow, // 穿透箭
  doubleBomb, // 加倍弹
  shield, // 护盾
  sweep, // 清扫
  blind, // 致盲
  lockKey, // 锁键
}

enum ItemPool { common, rare, mixed }

extension ItemTypeX on ItemType {
  String get label {
    switch (this) {
      case ItemType.garbageHammer:
        return '锤';
      case ItemType.pierceArrow:
        return '箭';
      case ItemType.doubleBomb:
        return '倍';
      case ItemType.shield:
        return '盾';
      case ItemType.sweep:
        return '扫';
      case ItemType.blind:
        return '盲';
      case ItemType.lockKey:
        return '锁';
    }
  }

  String get fullName {
    switch (this) {
      case ItemType.garbageHammer:
        return '冰锤';
      case ItemType.pierceArrow:
        return '穿透箭';
      case ItemType.doubleBomb:
        return '加倍弹';
      case ItemType.shield:
        return '护盾';
      case ItemType.sweep:
        return '清扫';
      case ItemType.blind:
        return '致盲';
      case ItemType.lockKey:
        return '锁键';
    }
  }

  bool get isRare {
    switch (this) {
      case ItemType.pierceArrow:
      case ItemType.doubleBomb:
      case ItemType.lockKey:
        return true;
      case ItemType.garbageHammer:
      case ItemType.shield:
      case ItemType.sweep:
      case ItemType.blind:
        return false;
    }
  }

  /// Material-ish glyph for compact inventory chips.
  IconDataProxy get iconKind {
    switch (this) {
      case ItemType.garbageHammer:
        return IconDataProxy.hammer;
      case ItemType.pierceArrow:
        return IconDataProxy.arrow;
      case ItemType.doubleBomb:
        return IconDataProxy.flash;
      case ItemType.shield:
        return IconDataProxy.shield;
      case ItemType.sweep:
        return IconDataProxy.sweep;
      case ItemType.blind:
        return IconDataProxy.fog;
      case ItemType.lockKey:
        return IconDataProxy.lock;
    }
  }
}

/// Avoid importing Flutter in pure game logic; map in UI.
enum IconDataProxy { hammer, arrow, flash, shield, sweep, fog, lock }

/// Base clear scores (v1).
int baseScoreForClears(int cleared) {
  switch (cleared) {
    case 1:
      return 100;
    case 2:
      return 300;
    case 3:
      return 500;
    case 4:
      return 800;
    default:
      return 0;
  }
}

/// Overflow-item conversion: 50% of that clear-tier base (single = 50).
int overflowScoreForClears(int cleared) => baseScoreForClears(cleared) ~/ 2;

const int attackScorePerLandedLine = 50;
const int inventorySlots = 2;
const Duration itemUseCooldown = Duration(milliseconds: 400);
const Duration doubleBombDuration = Duration(seconds: 8);
const Duration blindDuration = Duration(seconds: 3);
const Duration lockKeyDuration = Duration(milliseconds: 2500);
const int shieldMaxCharges = 3;
const int garbageHammerLines = 2;
const int sweepMaxRows = 2;
const frostDuration = Duration(seconds: 4);
const itemEffectDuration = Duration(milliseconds: 1050);

enum ItemEffectKind { cast, hit, blocked }

class ItemEffect {
  const ItemEffect({
    required this.id,
    required this.item,
    required this.kind,
    required this.endsAt,
  });

  final int id;
  final ItemType item;
  final ItemEffectKind kind;
  final DateTime endsAt;
}

/// Weighted item bag: common×2, rare×1; reshuffle when empty.
class ItemDropBag {
  ItemDropBag([Random? random]) : _random = random ?? Random();

  final Random _random;
  final List<ItemType> _bag = [];

  void _refill() {
    _bag.clear();
    for (final type in ItemType.values) {
      final copies = type.isRare ? 1 : 2;
      for (var i = 0; i < copies; i++) {
        _bag.add(type);
      }
    }
    _bag.shuffle(_random);
  }

  ItemType draw(ItemPool pool) {
    final wantRare = switch (pool) {
      ItemPool.common => false,
      ItemPool.rare => true,
      ItemPool.mixed => _random.nextDouble() < 0.3,
    };
    return _drawMatching(wantRare: wantRare);
  }

  ItemType _drawMatching({required bool wantRare}) {
    for (var attempt = 0; attempt < 3; attempt++) {
      if (_bag.isEmpty) _refill();
      final deferred = <ItemType>[];
      while (_bag.isNotEmpty) {
        final next = _bag.removeAt(0);
        if (next.isRare == wantRare) {
          _bag.addAll(deferred);
          return next;
        }
        deferred.add(next);
      }
      _bag.addAll(deferred);
      _refill();
    }
    // Extremely unlikely fallback.
    return wantRare ? ItemType.pierceArrow : ItemType.garbageHammer;
  }

  /// Roll drops for a clear of [cleared] lines (1–4).
  List<ItemType> rollDrops(int cleared) {
    if (cleared <= 0) return const [];
    switch (cleared.clamp(1, 4)) {
      case 1:
        if (_random.nextDouble() >= 0.3) return const [];
        return [draw(ItemPool.common)];
      case 2:
        return [draw(ItemPool.common)];
      case 3:
        return [draw(ItemPool.mixed)];
      default:
        return [draw(ItemPool.mixed), draw(ItemPool.rare)];
    }
  }
}

/// Two-slot inventory with use cooldown.
class ItemInventory {
  final List<ItemType?> slots = List<ItemType?>.filled(inventorySlots, null);

  DateTime? _lastUseAt;

  int get filledCount => slots.where((s) => s != null).length;

  bool get isFull => filledCount >= inventorySlots;

  bool get canUse {
    final last = _lastUseAt;
    if (last == null) return true;
    return DateTime.now().difference(last) >= itemUseCooldown;
  }

  bool expireCooldown(DateTime now) {
    final last = _lastUseAt;
    if (last == null || now.difference(last) < itemUseCooldown) return false;
    _lastUseAt = null;
    return true;
  }

  /// Returns true if the item was stored; false if inventory was full.
  bool tryAdd(ItemType item) {
    for (var i = 0; i < slots.length; i++) {
      if (slots[i] == null) {
        slots[i] = item;
        return true;
      }
    }
    return false;
  }

  /// Remove and return item at [index], or null if empty / cooling down.
  ItemType? take(int index) {
    if (index < 0 || index >= slots.length) return null;
    if (!canUse) return null;
    final item = slots[index];
    if (item == null) return null;
    slots[index] = null;
    _lastUseAt = DateTime.now();
    return item;
  }

  void clear() {
    for (var i = 0; i < slots.length; i++) {
      slots[i] = null;
    }
    _lastUseAt = null;
  }
}

/// Transient UI cue for a dropped / overflowed item.
class ItemFeedback {
  ItemFeedback({
    required this.id,
    required this.item,
    required this.overflowScore,
  });

  final int id;
  final ItemType item;
  final int overflowScore; // 0 = stored in inventory
}
