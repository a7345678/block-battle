import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audio/game_sfx.dart';
import '../game/frost_challenge.dart';
import '../game/items.dart';
import '../widgets/game_icon.dart';
import '../widgets/frost_board_view.dart';

const _ink = Color(0xFF0B1321);
const _outline = Color(0xFF314967);
const _ice = Color(0xFFBCEAFF);

class FrostChallengeScreen extends StatefulWidget {
  const FrostChallengeScreen({super.key, this.level, this.onLevelWon});

  final FrostLevel? level;
  final ValueChanged<FrostLevel>? onLevelWon;

  @override
  State<FrostChallengeScreen> createState() => _FrostChallengeScreenState();
}

class _FrostChallengeScreenState extends State<FrostChallengeScreen> {
  static const _bestKey = 'solo.frost.highScore';
  late final FrostChallenge _game;
  late final AppLifecycleListener _lifecycle;
  late final _preferences = SharedPreferences.getInstance();
  final _focus = FocusNode();
  final _clock = Stopwatch();
  Timer? _ticker;
  Duration _step = Duration.zero;
  int? _pointed;
  int _cursor = 0;
  int _best = 0;
  int _pulse = 0;
  Color? _pulseColor;
  String _notice = '';

  @override
  void initState() {
    super.initState();
    _game = FrostChallenge(level: widget.level, onCue: _onCue);
    _lifecycle = AppLifecycleListener(onInactive: _pause, onHide: _pause);
    if (widget.level == null) unawaited(_loadBest());
  }

  Future<void> _loadBest() async {
    try {
      final preferences = await _preferences;
      final best = preferences.getInt(_bestKey) ?? 0;
      if (mounted && best > _best) setState(() => _best = best);
    } on Exception catch (error) {
      debugPrint('Could not read the frost challenge high score: $error');
    }
  }

  Future<void> _saveBest(int score) async {
    try {
      final preferences = await _preferences;
      if (score > (preferences.getInt(_bestKey) ?? 0)) {
        await preferences.setInt(_bestKey, score);
      }
    } on Exception catch (error) {
      debugPrint('Could not store the frost challenge high score: $error');
    }
  }

  void _onCue(FrostCue cue, int count) {
    _notice = switch (cue) {
      FrostCue.place || FrostCue.attack => '',
      FrostCue.invalid => '这里放不下',
      FrostCue.clear => count == 1 ? '同色连消' : '$count 连锁',
      FrostCue.shield => '护盾已就绪',
      FrostCue.thaw => '解冻 $count 格',
      FrostCue.freeze => '霜冻冻结 $count 格',
      FrostCue.block => '护盾挡住了霜冻',
      FrostCue.win || FrostCue.lose => '',
    };
    switch (cue) {
      case FrostCue.attack:
      case FrostCue.place:
        GameSfx.lock();
      case FrostCue.invalid:
        GameSfx.soft();
      case FrostCue.clear:
        GameSfx.clear(count);
        if (count > 1) _flash(FrostColor.lilac.paint);
      case FrostCue.shield:
      case FrostCue.thaw:
        GameSfx.item(ItemEffectKind.cast);
        _flash(FrostColor.mint.paint);
      case FrostCue.freeze:
        GameSfx.item(ItemEffectKind.hit);
        _flash(FrostColor.blue.paint);
      case FrostCue.block:
        GameSfx.item(ItemEffectKind.blocked);
        _flash(FrostColor.mint.paint);
      case FrostCue.win:
      case FrostCue.lose:
        _stopClock();
        if (cue == FrostCue.win) {
          GameSfx.win();
          if (widget.level case final level?) widget.onLevelWon?.call(level);
        } else {
          GameSfx.lose();
        }
        if (widget.level == null && _game.score > _best) {
          _best = _game.score;
          unawaited(_saveBest(_best));
        }
    }
  }

  void _flash(Color color) {
    _pulseColor = color;
    _pulse++;
  }

  void _runClock() {
    _clock
      ..reset()
      ..start();
    _step = Duration.zero;
    _ticker = Timer.periodic(const Duration(milliseconds: 40), (_) => _tick());
  }

  void _stopClock() {
    _clock.stop();
    _ticker?.cancel();
    _ticker = null;
  }

  void _tick() {
    final elapsed = _clock.elapsed;
    final delta = elapsed - _step;
    _step = elapsed;
    _game.advance(delta);
  }

  void _begin() {
    unawaited(GameSfx.unlock());
    GameSfx.start();
    _stopClock();
    _pointed = null;
    _pulseColor = null;
    _game.start();
    _notice = _game.hint == null ? widget.level?.instruction ?? '' : '试试高亮的空格';
    _cursor = _game.hint ?? 3 * FrostChallenge.size + 3;
    _focus.requestFocus();
    _runClock();
  }

  void _pause() {
    if (_game.phase != FrostPhase.playing) return;
    _tick();
    _stopClock();
    if (_game.phase == FrostPhase.playing) _game.togglePause();
  }

  void _resume() {
    _game.togglePause();
    _focus.requestFocus();
    _runClock();
  }

  void _act(VoidCallback action) {
    _tick();
    action();
  }

  void _place(int index) {
    _cursor = index;
    _act(() => _game.place(index));
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape && event is KeyDownEvent) {
      if (_game.phase == FrostPhase.playing) {
        _pause();
      } else if (_game.phase == FrostPhase.paused) {
        _resume();
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    if (!_game.acceptsInput) return KeyEventResult.ignored;
    const size = FrostChallenge.size;
    final row = _cursor ~/ size;
    final col = _cursor % size;
    final int? next = switch (key) {
      LogicalKeyboardKey.arrowLeft => row * size + math.max(col - 1, 0),
      LogicalKeyboardKey.arrowRight => row * size + math.min(col + 1, size - 1),
      LogicalKeyboardKey.arrowUp => math.max(row - 1, 0) * size + col,
      LogicalKeyboardKey.arrowDown => math.min(row + 1, size - 1) * size + col,
      _ => null,
    };
    if (next != null) {
      if (next != _cursor) GameSfx.move(right: next > _cursor);
      _cursor = next;
      _pointAt(next);
    } else if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    } else if (key == LogicalKeyboardKey.enter && _focus.hasPrimaryFocus) {
      _place(_cursor);
    } else if (key == LogicalKeyboardKey.digit1 ||
        key == LogicalKeyboardKey.digit2) {
      _act(() => _game.select(key == LogicalKeyboardKey.digit1 ? 0 : 1));
    } else if (key == LogicalKeyboardKey.keyQ) {
      _act(_game.shield);
    } else if (key == LogicalKeyboardKey.keyW) {
      _act(_game.thaw);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _pointAt(int? index) {
    if (_pointed != index) setState(() => _pointed = index);
  }

  void _nextLevel() {
    final next = widget.level?.next;
    if (next == null) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            FrostChallengeScreen(level: next, onLevelWon: widget.onLevelWon),
      ),
    );
  }

  @override
  void dispose() {
    _stopClock();
    _lifecycle.dispose();
    _focus.dispose();
    _game.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _focus,
    onKeyEvent: _key,
    child: Scaffold(
      backgroundColor: _ink,
      body: SafeArea(
        child: ListenableBuilder(listenable: _game, builder: _layout),
      ),
    ),
  );

  Widget _layout(BuildContext context, Widget? child) {
    final seconds = FrostChallenge.secondsLeft(_game.remaining);
    final clock =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    return Column(
      children: [
        Row(
          children: [
            const GameBackButton(),
            Expanded(
              child: Text(
                widget.level?.title ?? '冰格挑战',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (_game.timeLimit != null) ...[
              Semantics(
                label: '剩余 $seconds 秒',
                excludeSemantics: true,
                child: Text(
                  clock,
                  key: const ValueKey('frost-clock'),
                  style: TextStyle(
                    color: seconds <= 15 ? FrostColor.peach.paint : _ice,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                onPressed: _game.phase == FrostPhase.playing ? _pause : null,
                child: const Text('暂停'),
              ),
            ),
          ],
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, bounds) {
              final landscape = bounds.maxWidth > bounds.maxHeight + 110;
              if (landscape) {
                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1050),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
                      child: Row(
                        children: [
                          Expanded(child: _arena()),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: math.min(310, bounds.maxWidth * .42),
                            child: Center(
                              child: SingleChildScrollView(child: _controls()),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
                    child: Column(
                      children: [
                        Expanded(child: _arena()),
                        const SizedBox(height: 8),
                        _controls(),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _arena() => Center(
    child: AspectRatio(
      aspectRatio: 1,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _board(),
          if (_pulseColor case final color?)
            IgnorePointer(
              child: TweenAnimationBuilder<double>(
                key: ValueKey(_pulse),
                tween: Tween(begin: 1, end: 0),
                duration: const Duration(milliseconds: 540),
                builder: (context, intensity, _) => DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: color.withValues(alpha: intensity),
                      width: 3,
                    ),
                    gradient: RadialGradient(
                      radius: .78,
                      colors: [
                        Colors.transparent,
                        color.withValues(alpha: intensity * .38),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (_game.phase != FrostPhase.playing) _overlay(),
        ],
      ),
    ),
  );

  Widget _board() => FrostBoardView(
    boardKey: const ValueKey('frost-board'),
    tiles: _game.board,
    piece: _game.pieces[_game.selected],
    hint: _game.hint,
    pointed: _pointed,
    onPoint: _pointAt,
    onPlace: _game.canPlace ? _place : null,
    shielded: _game.shielded,
    flashing: _game.flashing,
    falls: _game.falls,
  );

  Widget _controls() {
    final next = _game.nextWave;
    final energy = _game.energy;
    final goalLabel = switch (_game.goal) {
      FrostGoal.chain => '连锁',
      FrostGoal.clear => '消除',
      FrostGoal.thaw => '已解冻',
      FrostGoal.block => '已抵挡',
      FrostGoal.freeIce => '冰格',
    };
    final progress = math.min(_game.objectiveProgress, _game.objectiveTarget);
    final notice = _game.canThaw && _game.goal == FrostGoal.thaw
        ? '点「解冻」清掉剩下的冰格'
        : _game.canShield && _game.goal == FrostGoal.block
        ? '点「护盾」挡住这波霜冻'
        : _notice;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text('$goalLabel $progress/${_game.objectiveTarget}'),
            if (_game.movesLeft case final moves?) Text('剩余 $moves 步'),
            if (widget.level == null) ...[
              Text('分数 ${_game.score}'),
              Text('最高 $_best'),
            ],
            if (next != null && _game.phase == FrostPhase.playing)
              Text(
                '霜冻 ${FrostChallenge.secondsLeft(next)} 秒',
                style: const TextStyle(color: _ice),
              ),
          ],
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            for (var i = 0; i < _game.pieces.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: _choice(i)),
            ],
          ],
        ),
        if (_game.showsShield || _game.showsThaw) ...[
          const SizedBox(height: 7),
          Text(
            '能量 $energy/${FrostChallenge.energyCap}',
            style: const TextStyle(color: _ice),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              if (_game.showsShield)
                Expanded(
                  child: _defense(
                    _game.shielded ? '护盾已就绪' : '护盾 · 2',
                    _game.canShield ? () => _act(_game.shield) : null,
                  ),
                ),
              if (_game.showsShield && _game.showsThaw)
                const SizedBox(width: 8),
              if (_game.showsThaw)
                Expanded(
                  child: _defense(
                    '解冻 · 2',
                    _game.canThaw ? () => _act(_game.thaw) : null,
                  ),
                ),
            ],
          ),
        ],
        Semantics(
          liveRegion: notice.isNotEmpty,
          child: Text(
            notice,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _ice, height: 1.6),
          ),
        ),
      ],
    );
  }

  Widget _choice(int i) => FrostPieceButton(
    buttonKey: ValueKey('frost-piece-$i'),
    piece: _game.pieces[i],
    slot: i,
    selected: i == _game.selected,
    select: _game.canPlace ? () => _act(() => _game.select(i)) : null,
  );

  Widget _defense(String label, VoidCallback? action) => FilledButton.tonal(
    style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
    onPressed: action,
    child: Text(label),
  );

  Widget _overlay() {
    final level = widget.level;
    final levelWon = level != null && _game.phase == FrostPhase.won;
    final retry = level == null ? '再来一局' : '重试本关';
    final iceStatus = '已解冰 ${_game.freed}/${_game.objectiveTarget} 格';
    final (title, detail, action, press) = switch (_game.phase) {
      FrostPhase.ready => (
        level?.name ?? '消除 6 个冰格',
        level?.instruction ?? '选一个方块，点空格放下。\n上下左右连满 5 个同色格即可消除。',
        level == null ? '开始挑战' : '开始本关',
        _begin,
      ),
      FrostPhase.paused => ('挑战暂停', '', '继续挑战', _resume),
      FrostPhase.won => (
        level == null
            ? '挑战完成'
            : level.next == null
            ? '全部通关'
            : '本关通过',
        level?.goal == FrostGoal.block ? '护盾挡住了这波霜冻' : '分数 ${_game.score}',
        level == null
            ? retry
            : level.next != null
            ? '下一关'
            : '返回选关',
        level == null ? _begin : _nextLevel,
      ),
      FrostPhase.timeUp => ('时间到', iceStatus, retry, _begin),
      FrostPhase.boardFull => ('棋盘已满', iceStatus, retry, _begin),
      FrostPhase.outOfMoves => (
        '步数用完',
        level?.instruction ?? '',
        retry,
        _begin,
      ),
      FrostPhase.missedWave => ('霜冻来袭', '连消后用能量开启护盾', retry, _begin),
      FrostPhase.playing => throw StateError('The challenge is active.'),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _ink.withValues(alpha: .86),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _outline),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (detail.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  detail,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _ice, height: 1.45),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(128, 48)),
                onPressed: press,
                child: Text(action),
              ),
              if (levelWon)
                TextButton(onPressed: _begin, child: const Text('再玩一次')),
            ],
          ),
        ),
      ),
    );
  }
}
