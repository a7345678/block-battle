import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:block_battle/audio/game_sfx.dart';
import 'package:block_battle/game/battle_controller.dart';
import 'package:block_battle/game/items.dart';
import 'package:block_battle/game/player_board.dart';
import 'package:block_battle/game/tetromino.dart';

void main() {
  test('clear base scores match design 100/300/500/800', () {
    expect(baseScoreForClears(1), 100);
    expect(baseScoreForClears(2), 300);
    expect(baseScoreForClears(3), 500);
    expect(baseScoreForClears(4), 800);
    expect(overflowScoreForClears(1), 50);
    expect(overflowScoreForClears(4), 400);
  });

  test('item bag yields commons and rares', () {
    final bag = ItemDropBag(Random(42));
    final seen = <ItemType>{};
    for (var i = 0; i < 40; i++) {
      seen.add(bag.draw(ItemPool.mixed));
    }
    expect(seen.contains(ItemType.garbageHammer), isTrue);
    expect(seen.contains(ItemType.pierceArrow), isTrue);
  });

  test('drop counts match clear tiers', () {
    for (var seed = 0; seed < 20; seed++) {
      final b = ItemDropBag(Random(seed));
      expect(b.rollDrops(1).length, anyOf(0, 1));
      expect(b.rollDrops(2).length, 1);
      expect(b.rollDrops(3).length, 1);
      expect(b.rollDrops(4).length, 2);
    }
  });

  test('inventory holds two items then rejects', () {
    final board = PlayerBoard(itemBag: ItemDropBag(Random(7)))..reset();
    expect(board.inventory.tryAdd(ItemType.shield), isTrue);
    expect(board.inventory.tryAdd(ItemType.sweep), isTrue);
    expect(board.inventory.isFull, isTrue);
    expect(board.inventory.tryAdd(ItemType.blind), isFalse);
  });

  test('shield blocks garbage; pierce ignores shield', () {
    final board = PlayerBoard()..reset();
    board.armShield();
    expect(board.shieldCharges, 3);
    final landed = board.receiveAttack(2, pierce: false);
    expect(landed, 0);
    expect(board.shieldCharges, 1);
    final pierced = board.receiveAttack(2, pierce: true);
    expect(pierced, 2);
    expect(board.pendingGarbage, 2);
  });

  test('sweep clears bottom rows', () {
    final board = PlayerBoard()..reset();
    for (var r = PlayerBoard.rows - 2; r < PlayerBoard.rows; r++) {
      for (var c = 0; c < PlayerBoard.cols; c++) {
        board.grid[r][c] = const Cell(PieceType.i, garbage: true);
      }
    }
    final removed = board.sweepBottom();
    expect(removed, 2);
    expect(board.grid[PlayerBoard.rows - 1].every((c) => c == null), isTrue);
  });
  group('item activation', () {
    late BattleController battle;

    setUp(() {
      GameSfx.enabled = false;
      battle = BattleController()..start();
    });

    tearDown(() {
      battle.dispose();
      GameSfx.enabled = true;
    });

    test('ice hammer blocks empty cells without shifting the stack', () {
      final activeRow = battle.p2.activeRow;
      battle.p1.inventory.tryAdd(ItemType.garbageHammer);
      battle.p1UseItem(0);

      expect(battle.p1.inventory.slots[0], isNull);
      expect(battle.p1.itemEffects.single.kind, ItemEffectKind.cast);
      expect(battle.p2.itemEffects.single.kind, ItemEffectKind.hit);
      expect(battle.p2.itemEffects.single.item, ItemType.garbageHammer);
      expect(battle.p2.frozenCells, hasLength(2));
      expect(battle.p2.grid.last, everyElement(isNull));
      expect(battle.p2.activeRow, activeRow);
      expect(battle.p1.attackSent, 1);
      expect(battle.p1.score, attackScorePerLandedLine);
    });

    test('shield stops hammer, and a blocked attack gives a shield cue', () {
      battle.p2.armShield();
      battle.p1.inventory.tryAdd(ItemType.garbageHammer);
      battle.p1UseItem(0);
      expect(battle.p2.shieldCharges, shieldMaxCharges - 1);
      expect(battle.p2.itemEffects.single.kind, ItemEffectKind.blocked);
      expect(battle.p2.itemEffects.single.item, ItemType.shield);
      expect(battle.p1.score, 0);
    });

    test('charged defense blocks one charged frost attack', () {
      battle.p1.energy = PlayerBoard.powerCost;
      battle.p2.energy = PlayerBoard.powerCost;
      battle.p2Power(true);
      expect(battle.p2.energy, 0);
      expect(battle.p2.shieldCharges, 1);
      battle.p1Power(false);
      expect(battle.p1.energy, 0);
      expect(battle.p2.shieldCharges, 0);
      expect(battle.p2.frozenCells, isEmpty);
    });

    for (final item in [ItemType.blind, ItemType.lockKey]) {
      test('${item.name} applies to the other board and expires', () {
        battle.p2.inventory.tryAdd(item);
        battle.p2UseItem(0);
        expect(battle.p1.itemEffects.single.item, item);
        expect(battle.p1.itemEffects.single.kind, ItemEffectKind.hit);
        expect(battle.p2.itemEffects.single.kind, ItemEffectKind.cast);
        expect(battle.p1.isBlinded, item == ItemType.blind);
        expect(battle.p1.isRotateLocked, item == ItemType.lockKey);
        expect(battle.p2.isBlinded || battle.p2.isRotateLocked, isFalse);

        expect(
          battle.p1.expireTimedEffects(
            DateTime.now().add(const Duration(seconds: 4)),
          ),
          isTrue,
        );
        expect(battle.p1.itemEffects, isEmpty);
        expect(battle.p1.isBlinded || battle.p1.isRotateLocked, isFalse);
      });
    }

    for (final item in [
      ItemType.pierceArrow,
      ItemType.doubleBomb,
      ItemType.shield,
      ItemType.sweep,
    ]) {
      test('${item.name} gives a cue and acts on the caster', () {
        battle.p1.grid.last[0] = const Cell(PieceType.l);
        battle.p1.inventory.tryAdd(item);
        battle.p1UseItem(0);
        expect(battle.p1.itemEffects.single.kind, ItemEffectKind.cast);
        expect(battle.p2.itemEffects, isEmpty);
        expect(battle.p1.pierceArmed, item == ItemType.pierceArrow);
        expect(battle.p1.hasDoubleActive, item == ItemType.doubleBomb);
        expect(
          battle.p1.shieldCharges,
          item == ItemType.shield ? shieldMaxCharges : 0,
        );
        expect(battle.p1.grid.last[0] == null, item == ItemType.sweep);
      });
    }

    test('cooldown rejects a second use without starting an effect', () {
      battle.p1.inventory.tryAdd(ItemType.pierceArrow);
      battle.p1.inventory.tryAdd(ItemType.doubleBomb);
      battle.p1UseItem(0);
      battle.p1UseItem(1);
      expect(battle.p1.itemEffects.length, 1);
      expect(battle.p1.inventory.slots[1], ItemType.doubleBomb);
      battle.rematch();
      expect(battle.p1.itemEffects, isEmpty);
    });
  });
}
