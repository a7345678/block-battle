import 'package:flutter_test/flutter_test.dart';
import 'package:tetris_battle/game/items.dart';
import 'package:tetris_battle/game/player_board.dart';
import 'package:tetris_battle/game/tetromino.dart';
import 'package:tetris_battle/online/board_codec.dart';
import 'package:tetris_battle/online/deep_link.dart';
import 'package:tetris_battle/online/room_code.dart';

void main() {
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
    test('parses query and hash', () {
      final code = RoomCode.generate();
      expect(
        roomCodeFromUri(Uri.parse('https://x.test/?room=$code')),
        code,
      );
      expect(
        roomCodeFromUri(Uri.parse('https://x.test/#/r/$code')),
        code,
      );
    });
  });

  group('board codec', () {
    test('encode/apply preserves grid score items', () {
      final src = PlayerBoard(name: 'A');
      src.grid[19][0] = const Cell(PieceType.t);
      src.grid[19][1] = const Cell(PieceType.i, garbage: true);
      src.score = 420;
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

      expect(dst.grid[19][0]?.type, PieceType.t);
      expect(dst.grid[19][1]?.garbage, isTrue);
      expect(dst.score, 420);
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
