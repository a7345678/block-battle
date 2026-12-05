import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:block_battle/audio/game_sfx.dart';
import 'package:block_battle/game/items.dart';
import 'package:block_battle/game/player_board.dart';
import 'package:block_battle/game/tetromino.dart';
import 'package:block_battle/online/board_codec.dart';
import 'package:block_battle/online/deep_link.dart';
import 'package:block_battle/online/online_battle_controller.dart';
import 'package:block_battle/online/online_session.dart';
import 'package:block_battle/online/room_code.dart';

void main() {
  test(
    'guest item input makes the host and guest see both item cues',
    () async {
      final soundWasEnabled = GameSfx.enabled;
      GameSfx.enabled = false;
      final hostLink = _MemoryRoom(OnlineRole.host);
      final guestLink = _MemoryRoom(OnlineRole.guest);
      hostLink.peer = guestLink;
      guestLink.peer = hostLink;
      final guest = OnlineBattleController(session: guestLink);
      final host = OnlineBattleController(session: hostLink);
      addTearDown(() {
        host.dispose();
        guest.dispose();
        hostLink.dispose();
        guestLink.dispose();
        GameSfx.enabled = soundWasEnabled;
      });
      host.remoteBoard.inventory.tryAdd(ItemType.lockKey);
      host.localLeft();
      await Future<void>.delayed(Duration.zero);
      expect(guest.localBoard.inventory.slots[0], ItemType.lockKey);

      guest.localUseItem(0);
      await Future<void>.delayed(Duration.zero);
      expect(host.localBoard.isRotateLocked, isTrue);
      expect(guest.remoteBoard.isRotateLocked, isTrue);
      expect(guest.localBoard.itemEffects.single.kind, ItemEffectKind.cast);
      expect(guest.remoteBoard.itemEffects.single.kind, ItemEffectKind.hit);
    },
  );

  group('RoomCode', () {
    test('generate + normalize roundtrip', () {
      final code = RoomCode.generate();
      expect(code.startsWith('tb'), isTrue);
      expect(RoomCode.normalize(code), code);
      expect(RoomCode.normalize(code.toUpperCase()), code);
      expect(RoomCode.normalize('  $code  '), code);
    });

    test('rejects garbage', () {
      expect(RoomCode.normalize(''), isNull);
      expect(RoomCode.normalize('tb'), isNull);
      expect(RoomCode.normalize('hello'), isNull);
    });
  });

  group('deep link', () {
    test('native invites use the public game URL', () {
      final link = roomInviteUri(Uri.parse('file:///app/Runner'), 'tbabcd23');
      expect(
        link.toString(),
        'https://h5.aigrowpark.com/block-battle/?room=tbabcd23',
      );
    });

    test('builds a clean invite for a subdirectory deployment', () {
      const code = 'tbabcd23';
      final link = roomInviteUri(
        Uri.parse('https://x.test/block-battle/?startup_retry=123#/online'),
        code,
      );
      expect(link.toString(), 'https://x.test/block-battle/?room=$code');
      expect(roomCodeFromUri(link), code);
    });

    test('links point to the site directory from an explicit entry file', () {
      final link = roomInviteUri(
        Uri.parse('http://localhost:8080/block-battle/index.html'),
        'tbabcd23',
      );
      expect(
        link.toString(),
        'http://localhost:8080/block-battle/?room=tbabcd23',
      );
    });

    test('parses query and hash', () {
      final code = RoomCode.generate();
      expect(roomCodeFromUri(Uri.parse('https://x.test/?room=$code')), code);
      expect(roomCodeFromUri(Uri.parse('https://x.test/#/r/$code')), code);
    });
  });

  group('board codec', () {
    test('item cast and hit cues survive snapshots without restarting', () {
      final host = PlayerBoard();
      host.showItemEffect(ItemType.blind, ItemEffectKind.hit);
      final snapshot = encodeBoard(host);
      final guest = PlayerBoard();
      applyBoard(guest, snapshot);
      final first = guest.itemEffects.single;
      expect(first.kind, ItemEffectKind.hit);
      expect(first.item, ItemType.blind);
      applyBoard(guest, snapshot);
      expect(guest.itemEffects.single, same(first));
      applyBoard(guest, Map.of(snapshot)..remove('fx'));
      expect(guest.itemEffects, isEmpty);
    });

    test('encode/apply preserves grid score items', () {
      final src = PlayerBoard(name: 'A');
      src.grid.last[0] = const Cell(PieceType.t);
      src.grid.last[1] = const Cell(PieceType.i, garbage: true);
      src.score = 420;
      src.energy = 4;
      src.frozenCells.add((PlayerBoard.rows - 2, 3));
      src.frostUntil = DateTime.now().add(frostDuration);
      src.pendingGarbage = 2;
      src.shieldCharges = 1;
      src.pierceArmed = true;
      src.inventory.tryAdd(ItemType.blind);
      src.active = const Tetromino(PieceType.o, 0);
      src.activeRow = 3;
      src.activeCol = 4;

      final encoded = encodeBoard(src);
      final dst = PlayerBoard(name: 'B');
      applyBoard(dst, encoded);

      expect(dst.grid.last[0]?.type, PieceType.t);
      expect(dst.grid.last[1]?.garbage, isTrue);
      expect(dst.score, 420);
      expect(dst.energy, 4);
      expect(dst.frozenCells, {(PlayerBoard.rows - 2, 3)});
      expect(dst.pendingGarbage, 2);
      expect(dst.shieldCharges, 1);
      expect(dst.pierceArmed, isTrue);
      expect(dst.inventory.slots[0], ItemType.blind);
      expect(dst.active?.type, PieceType.o);
      expect(dst.activeRow, 3);
      expect(dst.activeCol, 4);
    });
  });
}

class _MemoryRoom extends OnlineSession {
  _MemoryRoom(OnlineRole player) {
    role = player;
    status = SessionStatus.connected;
  }

  final _inbox = StreamController<Map<String, dynamic>>.broadcast();
  late _MemoryRoom peer;

  @override
  Stream<Map<String, dynamic>> get messages => _inbox.stream;

  @override
  Future<void> send(Map<String, dynamic> message) async {
    peer._inbox.add(message);
  }

  @override
  void dispose() {
    _inbox.close();
    super.dispose();
  }
}
