import 'package:flutter_test/flutter_test.dart';
import 'package:tetris_battle/app.dart';
import 'package:tetris_battle/game/bag.dart';
import 'package:tetris_battle/game/player_board.dart';
import 'package:tetris_battle/game/tetromino.dart';

void main() {
  testWidgets('首页显示应用名与同屏/联机入口', (tester) async {
    await tester.pumpWidget(const TetrisBattleApp());
    expect(find.text('方块对战'), findsOneWidget);
    expect(find.text('同屏对战'), findsOneWidget);
    expect(find.text('联机对战'), findsOneWidget);
    expect(find.text('练单词'), findsOneWidget);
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
