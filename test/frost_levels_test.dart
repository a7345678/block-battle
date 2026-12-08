import 'package:block_battle/app.dart';
import 'package:block_battle/game/frost_challenge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  FrostChallenge start(int number) {
    final game = FrostChallenge(level: frostLevels[number - 1])..start();
    addTearDown(game.dispose);
    return game;
  }

  void place(FrostChallenge game, int index) {
    expect(game.fits(game.preview(index)), isTrue);
    game.place(index);
    game.advance(const Duration(seconds: 1));
  }

  test('level 1 teaches a double chain without a countdown', () {
    final game = start(1);
    game.advance(const Duration(minutes: 10));
    expect(game.phase, FrostPhase.playing);
    expect(game.remaining, isNull);
    place(game, game.hint!);
    expect(game.objectiveProgress, 2);
    expect(game.phase, FrostPhase.won);
  });

  test('level 2 requires the right candidate and resets the exact puzzle', () {
    final game = start(2);
    final opening = game.board.toList();
    final hand = game.pieces;
    game.place(63);
    expect(game.movesLeft, 1, reason: 'an invalid placement should be free');
    place(game, 0);
    expect(game.phase, FrostPhase.outOfMoves);
    game.start();
    expect(game.board, opening);
    expect(game.pieces, hand);
    expect(game.movesLeft, 1);
    game.select(1);
    place(game, 51);
    expect(game.objectiveProgress, 5);
    expect(game.phase, FrostPhase.won);
  });

  test('level 3 earns energy and requires using thaw', () {
    final game = start(3);
    expect(game.canThaw, isFalse);
    place(game, 42);
    expect(game.canPlace, isFalse);
    expect(game.canThaw, isTrue);
    expect(game.canShield, isFalse);
    expect(game.phase, FrostPhase.playing);
    game.thaw();
    game.advance(const Duration(seconds: 1));
    expect(game.objectiveProgress, 2);
    expect(game.phase, FrostPhase.won);
  });

  test('level 4 wins only when the shield blocks the wave at the deadline', () {
    final game = start(4);
    place(game, 45);
    expect(game.canShield, isTrue);
    game.advance(const Duration(seconds: 11));
    expect(game.phase, FrostPhase.missedWave);
    expect(game.objectiveProgress, 0);
    game.start();
    place(game, 45);
    game.shield();
    expect(game.phase, FrostPhase.playing);
    game.advance(const Duration(seconds: 11));
    expect(game.shielded, isFalse);
    expect(game.objectiveProgress, 1);
    expect(game.phase, FrostPhase.won);
  });

  test('level 5 has a complete winning route inside its 90-second limit', () {
    final game = start(5);
    expect(game.remaining, const Duration(seconds: 90));
    for (final index in [42, 7, 38]) {
      place(game, index);
    }
    expect(game.canThaw, isTrue);
    game.thaw();
    game.advance(const Duration(seconds: 1));
    expect(game.objectiveProgress, 6);
    expect(game.phase, FrostPhase.won);
    game.start();
    game.advance(const Duration(seconds: 90));
    expect(game.phase, FrostPhase.timeUp);
  });

  testWidgets('saved progress opens the next level and permits replay', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'solo.frost.completedLevels': 2});
    await tester.pumpWidget(const BlockBattleApp());
    await tester.tap(find.text('冰格关卡'));
    await tester.pumpAndSettle();
    expect(find.text('已完成 2/5 关'), findsOneWidget);

    OutlinedButton choice(int index) => tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, frostLevels[index].title),
    );

    expect(choice(0).onPressed, isNotNull);
    expect(choice(2).onPressed, isNotNull);
    expect(choice(3).onPressed, isNull);
    await tester.tap(find.text(frostLevels[2].title));
    await tester.pumpAndSettle();
    expect(find.text('开始本关'), findsOneWidget);
    expect(find.byKey(const ValueKey('frost-clock')), findsNothing);
  });
}
