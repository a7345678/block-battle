import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tetris_battle/game/items.dart';
import 'package:tetris_battle/game/player_board.dart';
import 'package:tetris_battle/game/tetromino.dart';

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
    expect(
      board.grid[PlayerBoard.rows - 1].every((c) => c == null),
      isTrue,
    );
  });
}
