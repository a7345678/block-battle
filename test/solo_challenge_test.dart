import 'dart:math';

import 'package:block_battle/audio/game_sfx.dart';
import 'package:block_battle/game/player_board.dart';
import 'package:block_battle/game/solo_challenge.dart';
import 'package:block_battle/game/tetromino.dart';
import 'package:block_battle/screens/solo_challenge_screen.dart';
import 'package:block_battle/widgets/board_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => GameSfx.enabled = false);
  tearDown(() => GameSfx.enabled = true);

  test('randomized openings always allow the first piece to clear a row', () {
    final layouts = <String>{};
    for (var seed = 0; seed < 100; seed++) {
      final board = PlayerBoard(awardItems: false);
      seedChallengeBoard(board, Random(seed));
      final layout = board.grid
          .map((row) => row.map((cell) => cell == null ? '.' : '#').join())
          .join();
      layouts.add(layout);
      final openingType = board.active!.type;
      for (
        var rotation = 0;
        rotation < 4 && board.linesCleared == 0;
        rotation++
      ) {
        for (var col = -3; col < PlayerBoard.cols; col++) {
          board
            ..active = Tetromino(openingType, rotation)
            ..activeRow = 0
            ..activeCol = col;
          if (!board.canMove(0, 0)) continue;
          final landing = board.ghostRow();
          final filled = {
            for (final (row, dx) in board.active!.cells)
              if (landing + row == PlayerBoard.rows - 1) col + dx,
          };
          if (List.generate(
            PlayerBoard.cols,
            (i) => i,
          ).every((i) => board.grid.last[i] != null || filled.contains(i))) {
            board.hardDrop();
            break;
          }
        }
      }
      expect(board.linesCleared, greaterThanOrEqualTo(1), reason: 'seed $seed');
      expect(board.energy, board.linesCleared);
      expect(board.inventory.slots, everyElement(isNull));
    }
    expect(layouts.length, greaterThan(25));
  });

  test('the clock accelerates, shield blocks a wave, and thaw removes ice', () {
    final game = SoloChallenge(random: Random(18))..start();
    addTearDown(game.dispose);
    final firstSpeed = game.fallInterval;
    game.board.energy = 4;
    game.shield();
    expect(game.board.shieldCharges, 1);
    game.advanceTo(const Duration(seconds: 20));
    expect(game.fallInterval, lessThan(firstSpeed));
    expect(game.board.shieldCharges, 0);
    expect(game.board.frozenCells, isEmpty);
    for (final row in game.board.grid) {
      row.fillRange(0, PlayerBoard.cols, null);
    }
    game.board.activeRow = 0;
    game.advanceTo(const Duration(seconds: 40));
    expect(game.board.frozenCells, isNotEmpty);
    expect(game.canThaw, isTrue);
    game.thaw();
    expect(game.board.frozenCells, isEmpty);
    expect(game.board.energy, 0);
  });

  test(
    'pause preserves remaining time and finishing publishes exactly one score',
    () {
      final scores = <int>[];
      final game = SoloChallenge(onFinished: scores.add)..start();
      addTearDown(game.dispose);
      game.board.score = 315;
      game.pause();
      final pausedTime = game.remaining;
      game.advanceTo(const Duration(seconds: 50));
      expect(game.remaining, pausedTime);
      game.resume();
      game.advanceTo(SoloChallenge.duration);
      game.advanceTo(const Duration(seconds: 91));
      expect(game.survived, isTrue);
      expect(scores, [315]);
    },
  );

  testWidgets(
    'single player opens, displays its defenses and persists the result',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({'solo.90s.highScore': 20});
      await tester.pumpWidget(const MaterialApp(home: SoloChallengeScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('开始挑战'));
      await tester.pump();
      expect(find.text('1:30'), findsOneWidget);
      expect(find.text('护盾'), findsOneWidget);
      expect(find.text('解冻'), findsOneWidget);
      final board = tester.getRect(find.byType(BoardView));
      expect(board.width, greaterThan(270));
      expect(tester.getCenter(find.text('左移')).dy, greaterThan(board.bottom));
      for (final label in ['护盾', '解冻']) {
        final button = find.widgetWithText(FilledButton, label);
        final surface = find.descendant(
          of: button,
          matching: find.byType(Material),
        );
        expect(tester.getSize(surface).height, greaterThanOrEqualTo(48));
      }
      final game = tester
          .widgetList<ListenableBuilder>(find.byType(ListenableBuilder))
          .map((widget) => widget.listenable)
          .whereType<SoloChallenge>()
          .single;
      game.board.score = 240;
      game.advanceTo(SoloChallenge.duration);
      await tester.pumpAndSettle();
      expect(find.text('挑战完成'), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getInt('solo.90s.highScore'),
        240,
      );
      await tester.tap(find.text('再来一局'));
      await tester.pump();
      expect(find.text('1:30'), findsOneWidget);
      expect(find.text('最高 240'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
