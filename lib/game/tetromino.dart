/// Classic 7 tetromino types with SRS-ish spawn orientations.
enum PieceType { i, o, t, s, z, j, l }

class Tetromino {
  const Tetromino(this.type, this.rotation);

  final PieceType type;
  final int rotation; // 0..3

  Tetromino rotated(int delta) {
    var r = (rotation + delta) % 4;
    if (r < 0) r += 4;
    return Tetromino(type, r);
  }

  /// Relative cells for current rotation (row, col) with origin at top-left of bbox.
  List<(int, int)> get cells {
    final shapes = _shapes[type]!;
    return shapes[rotation % shapes.length];
  }

  /// Each rotation: list of (row, col) within a 4x4 (I/O) or 3x3 box.
  static final Map<PieceType, List<List<(int, int)>>> _shapes = {
    PieceType.i: [
      [(1, 0), (1, 1), (1, 2), (1, 3)],
      [(0, 2), (1, 2), (2, 2), (3, 2)],
      [(2, 0), (2, 1), (2, 2), (2, 3)],
      [(0, 1), (1, 1), (2, 1), (3, 1)],
    ],
    PieceType.o: [
      [(0, 1), (0, 2), (1, 1), (1, 2)],
      [(0, 1), (0, 2), (1, 1), (1, 2)],
      [(0, 1), (0, 2), (1, 1), (1, 2)],
      [(0, 1), (0, 2), (1, 1), (1, 2)],
    ],
    PieceType.t: [
      [(0, 1), (1, 0), (1, 1), (1, 2)],
      [(0, 1), (1, 1), (1, 2), (2, 1)],
      [(1, 0), (1, 1), (1, 2), (2, 1)],
      [(0, 1), (1, 0), (1, 1), (2, 1)],
    ],
    PieceType.s: [
      [(0, 1), (0, 2), (1, 0), (1, 1)],
      [(0, 1), (1, 1), (1, 2), (2, 2)],
      [(1, 1), (1, 2), (2, 0), (2, 1)],
      [(0, 0), (1, 0), (1, 1), (2, 1)],
    ],
    PieceType.z: [
      [(0, 0), (0, 1), (1, 1), (1, 2)],
      [(0, 2), (1, 1), (1, 2), (2, 1)],
      [(1, 0), (1, 1), (2, 1), (2, 2)],
      [(0, 1), (1, 0), (1, 1), (2, 0)],
    ],
    PieceType.j: [
      [(0, 0), (1, 0), (1, 1), (1, 2)],
      [(0, 1), (0, 2), (1, 1), (2, 1)],
      [(1, 0), (1, 1), (1, 2), (2, 2)],
      [(0, 1), (1, 1), (2, 0), (2, 1)],
    ],
    PieceType.l: [
      [(0, 2), (1, 0), (1, 1), (1, 2)],
      [(0, 1), (1, 1), (2, 1), (2, 2)],
      [(1, 0), (1, 1), (1, 2), (2, 0)],
      [(0, 0), (0, 1), (1, 1), (2, 1)],
    ],
  };
}
