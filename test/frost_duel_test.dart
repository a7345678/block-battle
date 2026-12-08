import 'dart:async';
import 'dart:math';

import 'package:block_battle/app.dart';
import 'package:block_battle/audio/game_sfx.dart';
import 'package:block_battle/game/frost_challenge.dart';
import 'package:block_battle/game/frost_duel.dart';
import 'package:block_battle/online/frost_duel_codec.dart';
import 'package:block_battle/online/frost_online_duel.dart';
import 'package:block_battle/online/online_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

int icy(FrostDuelPlayer player) =>
    player.tiles.where((tile) => tile?.frozen ?? false).length;

void opening(FrostDuel game, int side) => game.act(
  side,
  FrostDuelAction.place,
  value: game.frame.players[side].hint!,
);

Future<void> deliver() => Future<void>.delayed(Duration.zero);

void main() {
  test(
    'both players receive the same opening and can clear simultaneously',
    () {
      final game = FrostDuel(random: Random(2))..start();
      addTearDown(game.dispose);
      expect(game.frame.players.first.tiles, game.frame.players.last.tiles);
      expect(game.frame.players.first.pieces, game.frame.players.last.pieces);
      opening(game, 0);
      opening(game, 1);
      game.advance(const Duration(seconds: 1));
      expect(game.frame.players.first.score, 1500);
      expect(game.frame.players.last.score, 1500);
      expect(game.frame.players.first.active, isTrue);
      expect(game.frame.players.last.active, isTrue);
    },
  );

  test('freeze hits the rival, shield blocks and thaw spends energy', () {
    final game = FrostDuel(random: Random(3))..start();
    addTearDown(game.dispose);
    opening(game, 0);
    opening(game, 1);
    game.advance(const Duration(seconds: 1));

    game.act(0, FrostDuelAction.shield);
    final before = icy(game.frame.players.first);
    game.act(1, FrostDuelAction.attack);
    expect(game.frame.players.first.effect?.cue, FrostCue.block);
    expect(icy(game.frame.players.first), before);
    expect(game.frame.players.first.shielded, isFalse);

    game.start(); // Starting while active must leave the current match alone.
    expect(game.frame.round, 1);
    game.advance(FrostDuel.duration);
    expect(game.phase, FrostDuelPhase.finished);
    expect(game.frame.winner, isNull);
    game.start();
    opening(game, 0);
    opening(game, 1);
    game.advance(const Duration(seconds: 1));
    final beforeHit = icy(game.frame.players.last);
    game.act(0, FrostDuelAction.attack);
    expect(game.frame.players.first.effect?.cue, FrostCue.attack);
    expect(game.frame.players.last.effect?.cue, FrostCue.freeze);
    expect(icy(game.frame.players.last), beforeHit + 3);
    game.act(1, FrostDuelAction.thaw);
    expect(game.frame.players.last.effect?.cue, FrostCue.thaw);
    expect(game.frame.players.last.energy, 1);
    expect(icy(game.frame.players.last), beforeHit + 1);
  });

  test('attack queued during clearing cannot corrupt the in-flight match', () {
    final game = FrostDuel(random: Random(4))..start();
    addTearDown(game.dispose);
    opening(game, 0);
    game.advance(const Duration(seconds: 1));
    opening(game, 1);
    game.act(0, FrostDuelAction.attack);
    expect(game.frame.players.last.effect?.cue, FrostCue.clear);
    game.advance(const Duration(seconds: 1));
    expect(game.frame.players.last.score, 1500);
    expect(game.frame.players.last.effect?.cue, FrostCue.freeze);
  });

  test(
    'AI takes legal turns, scores, and pauses and resumes with the same board',
    () {
      for (final ai in FrostAi.values) {
        final game = FrostDuel(ai: ai, random: Random(5))..start();
        for (var tick = 0; tick < 12; tick++) {
          game.advance(const Duration(milliseconds: 250));
        }
        expect(game.frame.players.last.turn, greaterThan(0));
        expect(game.frame.players.last.score, greaterThan(0));
        game.togglePause();
        final paused = game.frame;
        game.advance(FrostDuel.duration);
        expect(game.frame, same(paused));
        game.togglePause();
        game.advance(FrostDuel.duration);
        expect(game.frame.winner, 1);
        expect(game.phase, FrostDuelPhase.finished);
        game.dispose();
      }
    },
  );

  test('wire snapshot preserves both boards and rejects malformed frames', () {
    final game = FrostDuel(random: Random(1))..start();
    addTearDown(game.dispose);
    opening(game, 0);
    game.advance(const Duration(milliseconds: 220));
    final packet = encodeFrostDuel(game.frame);
    expect(encodeFrostDuel(decodeFrostDuel(packet)), packet);
    expect(
      () => decodeFrostDuel({...packet, 'players': []}),
      throwsFormatException,
    );
  });

  test(
    'guest can move and attack, and both players must opt into rematch',
    () async {
      final hostSession = _Room(OnlineRole.host);
      final guestSession = _Room(OnlineRole.guest);
      hostSession.peer = guestSession;
      guestSession.peer = hostSession;
      final host = FrostOnlineDuel(
        hostSession,
        hostGame: FrostDuel(random: Random(1)),
      );
      final guest = FrostOnlineDuel(guestSession);
      addTearDown(() {
        host.dispose();
        guest.dispose();
        hostSession.dispose();
        guestSession.dispose();
      });
      await deliver();
      expect(host.canStart, isTrue);
      expect(guest.frame?.phase, FrostDuelPhase.ready);
      host.start();
      await deliver();

      host.act(FrostDuelAction.place, value: host.frame!.players.first.hint);
      guest.act(FrostDuelAction.place, value: guest.frame!.players.last.hint);
      await deliver();
      host.advance(const Duration(seconds: 1));
      await deliver();
      expect(guest.frame!.players.first.score, 1500);
      expect(guest.frame!.players.last.score, 1500);

      host.act(FrostDuelAction.shield);
      guest.act(FrostDuelAction.attack);
      await deliver();
      expect(host.frame!.players.first.effect?.cue, FrostCue.block);
      expect(guest.frame!.players.first.effect?.cue, FrostCue.block);
      expect(guest.frame!.players.last.effect?.cue, FrostCue.attack);

      hostSession.updateConnection(SessionStatus.disconnected);
      guestSession.updateConnection(SessionStatus.disconnected);
      await deliver();
      expect(host.frame!.phase, FrostDuelPhase.paused);
      expect(guest.frame, isNull);
      hostSession.updateConnection(SessionStatus.connected);
      guestSession.updateConnection(SessionStatus.connected);
      await deliver();
      expect(guest.frame!.phase, FrostDuelPhase.playing);
      expect(guest.frame!.round, 1);
      expect(guest.frame!.players.first.score, 1500);

      host.advance(FrostDuel.duration);
      await deliver();
      guest.rematch();
      await deliver();
      expect(host.frame!.phase, FrostDuelPhase.finished);
      host.rematch();
      await deliver();
      expect(guest.frame!.round, 2);
      expect(guest.frame!.phase, FrostDuelPhase.playing);
      expect(guest.waitingForRematch, isFalse);
    },
  );

  testWidgets(
    'same-device entry shows two touch boards and rotates the match',
    (tester) async {
      final audio = GameSfx.enabled;
      GameSfx.enabled = false;
      addTearDown(() => GameSfx.enabled = audio);
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const BlockBattleApp());
      await tester.ensureVisible(find.text('同屏对战'));
      await tester.tap(find.text('同屏对战'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('开始对战'));
      await tester.pump();
      final top = find.byKey(const ValueKey('ice-duel-board-0'));
      final bottom = find.byKey(const ValueKey('ice-duel-board-1'));
      expect(tester.getCenter(top).dy, lessThan(tester.getCenter(bottom).dy));
      final hints = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            (widget.properties.label?.contains('推荐落点') ?? false),
      );
      expect(hints, findsNWidgets(2));
      final fingers = await tester.startGesture(
        tester.getCenter(hints.first),
        pointer: 1,
      );
      final second = await tester.startGesture(
        tester.getCenter(hints.last),
        pointer: 2,
      );
      await fingers.up();
      await second.up();
      await tester.pump();
      expect(hints, findsNothing);
      await tester.binding.setSurfaceSize(const Size(844, 390));
      await tester.pump();
      expect(tester.getCenter(top).dx, lessThan(tester.getCenter(bottom).dx));
      expect(
        tester.getSize(find.byKey(const ValueKey('ice-duel-1-attack'))).height,
        greaterThanOrEqualTo(44),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

class _Room extends OnlineSession {
  _Room(OnlineRole side) {
    role = side;
    status = SessionStatus.connected;
  }

  final _inbox = StreamController<Map<String, dynamic>>.broadcast();
  final _statuses = StreamController<SessionStatus>.broadcast();
  late _Room peer;
  @override
  Stream<Map<String, dynamic>> get messages => _inbox.stream;
  @override
  Stream<SessionStatus> get statusChanges => _statuses.stream;

  void updateConnection(SessionStatus next) {
    status = next;
    _statuses.add(next);
  }

  @override
  Future<void> send(Map<String, dynamic> message) async =>
      peer._inbox.add(message);

  @override
  void dispose() {
    unawaited(_inbox.close());
    unawaited(_statuses.close());
    super.dispose();
  }
}
