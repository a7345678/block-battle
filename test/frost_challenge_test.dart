import 'dart:math';

import 'package:block_battle/app.dart';
import 'package:block_battle/audio/game_sfx.dart';
import 'package:block_battle/game/frost_challenge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('each shuffled opening can clear ice and trigger a chain', () {
    for (var seed = 0; seed < 32; seed++) {
      final game = FrostChallenge(random: Random(seed))..start();
      expect(game.board.where((tile) => tile?.frozen ?? false), hasLength(6));
      game.place(game.hint!);
      expect(game.flashing, hasLength(5));
      expect(game.acceptsInput, isFalse);
      game.advance(const Duration(seconds: 2));
      expect(game.chain, greaterThanOrEqualTo(2));
      expect(game.freed, greaterThanOrEqualTo(2));
      expect(game.energy, greaterThanOrEqualTo(3));
      expect(game.acceptsInput, isTrue);
      game.dispose();
    }
  });

  test('thaw removes two ice layers and shield intercepts one wave', () {
    final game = FrostChallenge(random: Random(1))..start();
    addTearDown(game.dispose);
    game.place(game.hint!);
    game.advance(const Duration(seconds: 2));
    final freed = game.freed;
    game.thaw();
    expect(game.freed, freed + 2);
    game.advance(const Duration(seconds: 1));

    game.start();
    game.place(game.hint!);
    game.advance(const Duration(seconds: 2));
    game.shield();
    expect(game.shielded, isTrue);
    final frozen = game.board.where((tile) => tile?.frozen ?? false).length;
    game.advance(const Duration(seconds: 18));
    expect(game.shielded, isFalse);
    expect(
      game.board.where((tile) => tile?.frozen ?? false),
      hasLength(frozen),
    );
    expect(FrostChallenge.secondsLeft(game.nextWave!), 18);
    game.advance(const Duration(seconds: 18));
    expect(
      game.board.where((tile) => tile?.frozen ?? false),
      hasLength(frozen + 2),
    );
  });

  test('placement cannot wrap and a paused chain and clock both resume', () {
    final game = FrostChallenge(random: Random(3))..start();
    addTearDown(game.dispose);
    game.select(1);
    final before = game.board.toList();
    expect(game.preview(9), contains(9));
    game.place(0);
    expect(game.board, before);
    game.select(0);
    game.place(game.hint!);
    game.togglePause();
    game.advance(const Duration(minutes: 2));
    expect(game.remaining, FrostChallenge.duration);
    expect(game.flashing, hasLength(5));
    game.togglePause();
    game.advance(FrostChallenge.duration);
    expect(game.phase, FrostPhase.timeUp);
    expect(game.chain, greaterThanOrEqualTo(2));
    game.start();
    expect(game.freed, 0);
    expect(game.remaining, FrostChallenge.duration);
  });

  test('an opening can be played through to a win before time runs out', () {
    final game = FrostChallenge(random: Random(1))..start();
    addTearDown(game.dispose);
    for (final index in [game.hint!, 7, 38]) {
      expect(game.fits(game.preview(index)), isTrue);
      game.place(index);
      game.advance(const Duration(seconds: 1));
    }
    game.thaw();
    game.advance(const Duration(seconds: 1));
    expect(game.phase, FrostPhase.won);
    expect(game.freed, greaterThanOrEqualTo(FrostChallenge.target));
    final timeAtWin = game.remaining;
    expect(timeAtWin, greaterThan(Duration.zero));
    game.advance(FrostChallenge.duration);
    expect(game.remaining, timeAtWin);
    expect(game.acceptsInput, isFalse);
  });

  testWidgets('home entry supports play and rotation without resetting', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final audio = GameSfx.enabled;
    GameSfx.enabled = false;
    addTearDown(() => GameSfx.enabled = audio);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const BlockBattleApp());
    await tester.tap(find.text('冰格挑战'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始挑战'));
    await tester.pump();
    final hint = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          (widget.properties.label?.contains('推荐落点') ?? false),
    );
    expect(hint, findsOneWidget);
    await tester.tap(hint);
    await tester.pump();
    expect(find.text('同色连消'), findsOneWidget);
    await tester.tap(find.text('暂停'));
    await tester.pump();
    final board = find.byKey(const ValueKey('frost-board'));
    expect(tester.getSize(board).width, greaterThan(350));
    await tester.binding.setSurfaceSize(const Size(740, 320));
    await tester.pump();
    expect(find.text('继续挑战'), findsOneWidget);
    expect(tester.getSize(board).height, greaterThan(235));
    final shieldButton = find.ancestor(
      of: find.text('护盾 · 2'),
      matching: find.byType(FilledButton),
    );
    expect(tester.getSize(shieldButton).height, greaterThanOrEqualTo(52));
    expect(
      tester.getCenter(shieldButton).dx,
      greaterThan(tester.getRect(board).right),
    );
    await tester.tap(find.text('继续挑战'));
    await tester.pump();
    expect(find.text('同色连消'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
