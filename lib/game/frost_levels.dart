enum FrostColor { mint, peach, lilac, blue }

typedef FrostTile = ({FrostColor color, bool frozen});
typedef FrostPiece = ({FrostColor color, List<(int, int)> cells});

enum FrostGoal { chain, clear, thaw, block, freeIce }

class FrostLevel {
  const FrostLevel({
    required this.number,
    required this.name,
    required this.instruction,
    required this.goal,
    required this.target,
    required this.opening,
    required this.hands,
    this.hint,
    this.moveLimit,
    this.timeLimit,
    this.waves = const [],
  });

  final int number;
  final String name;
  final String instruction;
  final FrostGoal goal;
  final int target;
  final List<(int row, int col, FrostColor color, bool frozen)> opening;
  final List<List<FrostPiece>> hands;
  final int? hint;
  final int? moveLimit;
  final Duration? timeLimit;
  final List<int> waves;

  String get title => '第 $number 关 · $name';
  bool get allowsShield => goal == FrostGoal.block || goal == FrostGoal.freeIce;
  bool get allowsThaw => goal == FrostGoal.thaw || goal == FrostGoal.freeIce;
  FrostLevel? get next =>
      number < frostLevels.length ? frostLevels[number] : null;
}

const _mint = FrostColor.mint;
const _peach = FrostColor.peach;
const _lilac = FrostColor.lilac;
const _blue = FrostColor.blue;
const _one = [(0, 0)];
const _wide = [(0, 0), (0, 1)];
const _tall = [(0, 0), (1, 0)];
const _corner = [(0, 1), (1, 0), (1, 1)];
const _line = [(0, 0), (0, 1), (0, 2)];

const frostWaveTimes = [20, 38, 54, 68, 80];

const frostLevels = <FrostLevel>[
  FrostLevel(
    number: 1,
    name: '连锁入门',
    instruction: '把青色单格放进亮起的格子，触发两段连锁。',
    goal: FrostGoal.chain,
    target: 2,
    moveLimit: 1,
    hint: 42,
    opening: [
      (4, 2, _peach, false),
      (6, 1, _mint, false),
      (6, 2, _mint, false),
      (6, 4, _peach, false),
      (7, 1, _mint, false),
      (7, 2, _mint, false),
      (7, 3, _peach, false),
      (7, 4, _peach, false),
      (7, 5, _peach, false),
    ],
    hands: [
      [(color: _mint, cells: _one)],
    ],
  ),
  FrostLevel(
    number: 2,
    name: '挑对方块',
    instruction: '从两个方块里选一个，用一次放置连满 5 个同色格。',
    goal: FrostGoal.clear,
    target: 5,
    moveLimit: 1,
    opening: [
      (5, 6, _peach, false),
      (6, 2, _blue, false),
      (6, 6, _peach, false),
      (7, 2, _blue, false),
      (7, 3, _blue, false),
    ],
    hands: [
      [(color: _peach, cells: _wide), (color: _blue, cells: _wide)],
    ],
  ),
  FrostLevel(
    number: 3,
    name: '破冰练习',
    instruction: '先连消攒到 2 点能量，再点「解冻」清掉两个冰格。',
    goal: FrostGoal.thaw,
    target: 2,
    moveLimit: 1,
    opening: [
      (6, 1, _mint, false),
      (6, 2, _mint, false),
      (6, 6, _blue, true),
      (7, 1, _mint, false),
      (7, 2, _mint, false),
      (7, 4, _lilac, true),
    ],
    hands: [
      [(color: _mint, cells: _one), (color: _peach, cells: _corner)],
    ],
  ),
  FrostLevel(
    number: 4,
    name: '抵挡霜冻',
    instruction: '先连消攒能量，在 12 秒内开启「护盾」，挡住一波霜冻。',
    goal: FrostGoal.block,
    target: 1,
    moveLimit: 1,
    timeLimit: Duration(seconds: 12),
    waves: [12],
    opening: [
      (6, 4, _peach, false),
      (6, 5, _peach, false),
      (6, 7, _blue, false),
      (7, 4, _peach, false),
      (7, 5, _peach, false),
      (7, 7, _lilac, false),
    ],
    hands: [
      [(color: _peach, cells: _one), (color: _blue, cells: _wide)],
    ],
  ),
  FrostLevel(
    number: 5,
    name: '冰封决战',
    instruction: '90 秒内解开 6 个冰格，连消、解冻和护盾都能帮到你。',
    goal: FrostGoal.freeIce,
    target: 6,
    timeLimit: Duration(seconds: 90),
    waves: frostWaveTimes,
    opening: [
      (1, 2, _peach, false),
      (4, 0, _mint, false),
      (4, 2, _blue, false),
      (4, 4, _peach, false),
      (4, 5, _mint, true),
      (5, 0, _lilac, false),
      (5, 7, _lilac, false),
      (6, 0, _lilac, false),
      (6, 1, _peach, false),
      (6, 2, _peach, false),
      (6, 4, _blue, false),
      (6, 5, _mint, true),
      (6, 7, _mint, false),
      (7, 0, _blue, false),
      (7, 1, _peach, true),
      (7, 2, _peach, false),
      (7, 3, _blue, false),
      (7, 4, _blue, true),
      (7, 5, _blue, false),
      (7, 6, _mint, true),
      (7, 7, _lilac, true),
    ],
    hands: [
      [(color: _peach, cells: _one), (color: _lilac, cells: _corner)],
      [(color: _lilac, cells: _tall), (color: _blue, cells: _wide)],
      [(color: _mint, cells: _corner), (color: _blue, cells: _line)],
    ],
  ),
];
