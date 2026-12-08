import '../game/frost_challenge.dart';
import '../game/frost_duel.dart';
import '../game/frost_rules.dart';

Map<String, Object?> encodeFrostDuel(FrostDuelFrame frame) => {
  'round': frame.round,
  'phase': frame.phase.index,
  'seconds': frame.seconds,
  'winner': frame.winner,
  'players': [
    for (final player in frame.players)
      {
        'board': [
          for (final tile in player.tiles)
            tile == null ? 0 : (tile.color.index + 1) + (tile.frozen ? 4 : 0),
        ],
        'pieces': [
          for (final piece in player.pieces)
            [piece.color.index, for (final (r, c) in piece.cells) r * 3 + c],
        ],
        'pick': player.selected,
        'score': player.score,
        'energy': player.energy,
        'turn': player.turn,
        'active': player.active,
        'shield': player.shielded,
        'hint': player.hint,
        'flash': player.flashing.toList(),
        'falls': [
          for (final entry in player.falls.entries) [entry.key, entry.value],
        ],
        'fx': player.effect == null
            ? null
            : [
                player.effect!.id,
                player.effect!.cue.index,
                player.effect!.count,
              ],
      },
  ],
};

FrostDuelFrame decodeFrostDuel(Map data) => FrostDuelFrame(
  round: _int(data['round'], 0, 1000000),
  phase: FrostDuelPhase
      .values[_int(data['phase'], 0, FrostDuelPhase.values.length - 1)],
  seconds: _int(data['seconds'], 0, 90),
  winner: data['winner'] == null ? null : _int(data['winner'], 0, 1),
  players: [
    for (final value in _list(data['players'], 2, 2)) _player(value as Map),
  ],
);

const _cells = frostSize * frostSize;

FrostDuelPlayer _player(Map data) {
  final pieces = [
    for (final value in _list(data['pieces'], 1, 2)) _piece(value),
  ];
  final effect = data['fx'] == null ? null : _list(data['fx'], 3, 3);
  return FrostDuelPlayer(
    tiles: [
      for (final value in _list(data['board'], _cells, _cells))
        _tile(_int(value, 0, 8)),
    ],
    pieces: pieces,
    selected: _int(data['pick'], 0, pieces.length - 1),
    score: _int(data['score'], 0, 100000000),
    energy: _int(data['energy'], 0, FrostChallenge.energyCap),
    turn: _int(data['turn'], 0, 100000),
    active: data['active'] as bool,
    shielded: data['shield'] as bool,
    hint: data['hint'] == null ? null : _int(data['hint'], 0, _cells - 1),
    flashing: {
      for (final value in _list(data['flash'], 0, _cells))
        _int(value, 0, _cells - 1),
    },
    falls: {
      for (final value in _list(
        data['falls'],
        0,
        _cells,
      ).map((value) => _list(value, 2, 2)))
        _int(value[0], 0, _cells - 1): _int(value[1], 1, frostSize - 1),
    },
    effect: effect == null
        ? null
        : (
            id: _int(effect[0], 0, 1000000),
            cue:
                FrostCue.values[_int(effect[1], 0, FrostCue.values.length - 1)],
            count: _int(effect[2], 0, _cells),
          ),
  );
}

FrostPiece _piece(Object? value) {
  final raw = _list(value, 2, 6);
  final points = [for (final point in raw.skip(1)) _int(point, 0, 8)];
  if (points.first > 2 || points.toSet().length != points.length) {
    throw const FormatException('Invalid piece offsets');
  }
  return (
    color: FrostColor.values[_int(raw.first, 0, FrostColor.values.length - 1)],
    cells: [for (final point in points) (point ~/ 3, point % 3)],
  );
}

FrostTile? _tile(int code) => code == 0
    ? null
    : (color: FrostColor.values[(code - 1) % 4], frozen: code > 4);

int _int(Object? value, int low, int high) {
  if (value is int && value >= low && value <= high) return value;
  throw const FormatException('Invalid duel value');
}

List _list(Object? value, int low, int high) {
  if (value is List && value.length >= low && value.length <= high) {
    return value;
  }
  throw const FormatException('Invalid duel list');
}
