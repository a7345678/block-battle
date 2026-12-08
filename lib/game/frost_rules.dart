import 'frost_levels.dart';

const frostSize = 8;
const frostMatchSize = 5;

List<int> frostPositions(int index, List<(int, int)> cells) {
  if (index < 0 || index >= frostSize * frostSize) return const [];
  final row = index ~/ frostSize;
  final col = index % frostSize;
  // The tap anchors the first occupied cell in the top row.
  final anchorCol = cells.first.$2;
  final positions = <int>[];
  for (final (dr, dc) in cells) {
    final targetCol = col + dc - anchorCol;
    if (row + dr < frostSize && targetCol >= 0 && targetCol < frostSize) {
      positions.add((row + dr) * frostSize + targetCol);
    }
  }
  return positions;
}

Iterable<int> frostNeighbors(int index) sync* {
  if (index % frostSize > 0) yield index - 1;
  if (index % frostSize < frostSize - 1) yield index + 1;
  if (index >= frostSize) yield index - frostSize;
  if (index < frostSize * (frostSize - 1)) yield index + frostSize;
}

Iterable<List<int>> frostGroups(List<FrostTile?> board) sync* {
  final visited = <int>{};
  for (var index = 0; index < board.length; index++) {
    final tile = board[index];
    if (tile == null || !visited.add(index)) continue;
    final group = [index];
    for (var i = 0; i < group.length; i++) {
      for (final neighbor in frostNeighbors(group[i])) {
        if (board[neighbor]?.color == tile.color && visited.add(neighbor)) {
          group.add(neighbor);
        }
      }
    }
    yield group;
  }
}
