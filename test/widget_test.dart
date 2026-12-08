import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:block_battle/app.dart';
import 'package:block_battle/game/bag.dart';
import 'package:block_battle/game/items.dart';
import 'package:block_battle/game/player_board.dart';
import 'package:block_battle/game/tetromino.dart';
import 'package:block_battle/screens/battle_screen.dart';
import 'package:block_battle/widgets/board_view.dart';
import 'package:block_battle/widgets/item_inventory.dart';

void main() {
  testWidgets('首页显示应用名与同屏/联机入口', (tester) async {
    await tester.pumpWidget(const BlockBattleApp());
    expect(find.text('方块对战'), findsOneWidget);
    expect(find.text('同屏对战'), findsOneWidget);
    expect(find.text('联机对战'), findsOneWidget);
    expect(find.text('冰格挑战'), findsOneWidget);
    expect(find.text('冰格关卡'), findsOneWidget);
    expect(find.text('人机对战'), findsOneWidget);
    expect(find.text('练单词'), findsNothing);
    expect(find.textContaining('横屏（并列）'), findsOneWidget);
  });

  testWidgets('横屏并列两个玩家区域', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: BattleScreen()));
    await tester.pump();
    expect(find.text('消行得道具，点按使用'), findsNothing);
    expect(find.text('玩家 1'), findsOneWidget);
    expect(find.text('玩家 2'), findsOneWidget);
    final p1 = tester.getCenter(find.text('玩家 1'));
    final p2 = tester.getCenter(find.text('玩家 2'));
    expect(
      p1.dx < p2.dx,
      isTrue,
      reason: 'landscape should place P1 left of P2',
    );
    final boards = find.byType(BoardView);
    for (var i = 0; i < 2; i++) {
      final board = tester.getRect(boards.at(i));
      final left = tester.getCenter(find.text('左移').at(i));
      final right = tester.getCenter(find.text('右移').at(i));
      expect(left.dy, right.dy);
      expect(left.dx, lessThan(right.dx));
      expect(right.dx, lessThan(board.left));
      expect(
        tester.getCenter(find.text('旋转').at(i)).dx,
        greaterThan(board.right),
      );
    }
    expect(
      tester.getRect(boards.last).left - tester.getRect(boards.first).right,
      lessThan(270),
    );
    expect((p1.dy - p2.dy).abs() < 80, isTrue, reason: 'same horizontal band');
  });

  testWidgets('手动切换布局和自动旋转保留当前对局', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: BattleScreen()));

    final boards = find.byType(BoardView);
    final p1 = tester.widget<BoardView>(boards.first).board;
    final p2 = tester.widget<BoardView>(boards.last).board;
    expect(
      tester.getCenter(boards.first).dy,
      lessThan(tester.getCenter(boards.last).dy),
    );
    expect(tester.getSize(boards.first).height, greaterThan(350));

    Rect controlRect(String label, int player) {
      final control = find.ancestor(
        of: find.text(label).at(player),
        matching: find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.button == true,
        ),
      );
      return tester.getRect(control);
    }

    expect(controlRect('左移', 1).height, greaterThanOrEqualTo(90));
    expect(controlRect('硬降', 1).width, greaterThanOrEqualTo(60));
    expect(controlRect('硬降', 1).height, greaterThanOrEqualTo(80));

    Future<void> selectLayout(String label) async {
      await tester.tap(find.byTooltip('切换布局'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
        ),
      );
      await tester.pumpAndSettle();
    }

    await selectLayout('横屏并排');
    expect(
      tester.getCenter(boards.first).dx,
      lessThan(tester.getCenter(boards.last).dx),
    );
    expect(tester.getCenter(boards.first).dy, tester.getCenter(boards.last).dy);

    await selectLayout('自动');
    expect(
      tester.getCenter(boards.first).dy,
      lessThan(tester.getCenter(boards.last).dy),
    );

    await tester.binding.setSurfaceSize(const Size(740, 320));
    await tester.pump();
    expect(
      tester.getCenter(boards.first).dx,
      lessThan(tester.getCenter(boards.last).dx),
    );
    final size = tester.getSize(boards.first);
    expect(size.height, greaterThan(270));
    expect(
      size.aspectRatio,
      closeTo(PlayerBoard.cols / PlayerBoard.rows, 0.001),
    );
    final left = controlRect('左移', 0);
    final right = controlRect('右移', 0);
    final softDrop = controlRect('软降', 0);
    final hardDrop = controlRect('硬降', 0);
    expect(left.width, greaterThanOrEqualTo(53));
    expect(left.height, greaterThanOrEqualTo(90));
    expect(right.left - left.right, greaterThanOrEqualTo(9));
    expect(hardDrop.height, greaterThanOrEqualTo(60));
    expect(hardDrop.top - softDrop.bottom, greaterThanOrEqualTo(9));
    expect(tester.widget<BoardView>(boards.first).board, same(p1));
    expect(tester.widget<BoardView>(boards.last).board, same(p2));
    final initialCol = p1.activeCol;
    await tester.tapAt(Offset((left.right + right.left) / 2, left.center.dy));
    expect(p1.activeCol, initialCol);
    await tester.tapAt(right.center);
    expect(p1.activeCol, initialCol + 1);
  });

  testWidgets('道具键在自己的棋盘显示施放，在对手棋盘显示命中', (tester) async {
    await tester.binding.setSurfaceSize(const Size(740, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: BattleScreen()));
    final boards = find.byType(BoardView);
    final caster = tester.widget<BoardView>(boards.first).board;
    caster.inventory.tryAdd(ItemType.garbageHammer);
    await tester.pump(const Duration(milliseconds: 850));

    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is InventorySlotButton &&
            widget.board == caster &&
            widget.index == 0,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));

    expect(
      find.descendant(of: boards.first, matching: find.text('施放 · 冰锤')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: boards.last, matching: find.text('冰锤 · 命中')),
      findsOneWidget,
    );
  });

  test('隐私链接不再使用 example.com 占位', () {
    expect(BlockBattleApp.privacyPolicyUrl.contains('example.com'), isFalse);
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
