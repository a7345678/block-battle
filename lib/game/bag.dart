import 'dart:math';

import 'tetromino.dart';

/// 7-bag randomizer.
class SevenBag {
  SevenBag([Random? random]) : _random = random ?? Random();

  final Random _random;
  final List<PieceType> _queue = [];

  void _ensure(int count) {
    while (_queue.length < count) {
      final bag = PieceType.values.toList()..shuffle(_random);
      _queue.addAll(bag);
    }
  }

  PieceType next() {
    _ensure(1);
    return _queue.removeAt(0);
  }

  /// Peek upcoming pieces without consuming.
  List<PieceType> peek(int count) {
    _ensure(count);
    return _queue.take(count).toList();
  }

  /// Replace the front of the queue (used when applying online snapshots).
  void seedFront(List<PieceType> pieces) {
    _queue
      ..clear()
      ..addAll(pieces);
  }
}
