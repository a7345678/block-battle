import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tetris_battle/app.dart';
import 'package:tetris_battle/game/bag.dart';
import 'package:tetris_battle/game/player_board.dart';
import 'package:tetris_battle/game/tetromino.dart';
import 'package:tetris_battle/screens/battle_screen.dart';

void main() {
  testWidgets('首页显示应用名与同屏/联机入口', (tester) async {
    await tester.pumpWidget(const TetrisBattleApp());
    expect(find.text('方块对战'), findsOneWidget);
    expect(find.text('同屏对战'), findsOneWidget);
    expect(find.text('联机对战'), findsOneWidget);
    expect(find.text('练单词'), findsNothing);
    expect(find.textContaining('横屏（并列）'), findsOneWidget);
  });

  testWidgets('横屏并列两个玩家区域', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(home: BattleScreen()),
    );
    await tester.pump();
    expect(find.text('玩家 1'), findsOneWidget);
    expect(find.text('玩家 2'), findsOneWidget);
    final p1 = tester.getCenter(find.text('玩家 1'));
    final p2 = tester.getCenter(find.text('玩家 2'));
    expect(p1.dx < p2.dx, isTrue, reason: 'landscape should place P1 left of P2');
    expect((p1.dy - p2.dy).abs() < 80, isTrue, reason: 'same horizontal band');
  });

  test('隐私链接不再使用 example.com 占位', () {
    expect(TetrisBattleApp.privacyPolicyUrl.contains('example.com'), isFalse);
  });

  test('7-bag 每袋含全部七种', () {
    final bag = SevenBag();
    final first = <PieceType>{};
    for (var i = 0; i < 7; i++) {
      first.add(bag.next());
    }
    expect(first.length, 7);
  });

  test('棋盘左右移动不会越界', () {
    final board = PlayerBoard()..reset();
    expect(board.active, isNotNull);
    for (var i = 0; i < 20; i++) {
      board.move(0, -1);
    }
    for (final (dr, dc) in board.active!.cells) {
      final c = board.activeCol + dc;
      expect(c >= 0 && c < PlayerBoard.cols, isTrue, reason: 'dr=$dr');
    }
    for (var i = 0; i < 30; i++) {
      board.move(0, 1);
    }
    for (final (_, dc) in board.active!.cells) {
      final c = board.activeCol + dc;
      expect(c >= 0 && c < PlayerBoard.cols, isTrue);
    }
  });

  test('硬降锁定后生成下一块', () {
    final board = PlayerBoard()..reset();
    final before = board.active!.type;
    board.hardDrop();
    expect(board.toppedOut || board.active != null, isTrue);
    if (!board.toppedOut) {
      // New piece or same type by chance — grid should have locked cells
      final locked = board.grid.any((row) => row.any((c) => c != null));
      expect(locked, isTrue);
      expect(board.active, isNotNull);
      // silence unused
      expect(before, isNotNull);
    }
  });
}
