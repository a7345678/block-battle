import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio/game_sfx.dart';
import '../game/frost_challenge.dart';
import '../game/frost_duel.dart';
import '../game/items.dart';
import '../online/frost_online_duel.dart';
import '../online/online_session.dart';
import '../widgets/frost_board_view.dart';
import '../widgets/game_icon.dart';
import 'home_screen.dart';

const _background = Color(0xFF0B1321);
const _mint = Color(0xFF6FE5CD);
const _peach = Color(0xFFFFB486);
const _ice = Color(0xFFBCEAFF);

enum _Layout { automatic, portrait, landscape }

class FrostDuelScreen extends StatefulWidget {
  const FrostDuelScreen({super.key, this.computer = false, this.session});

  final bool computer;
  final OnlineSession? session;

  @override
  State<FrostDuelScreen> createState() => _FrostDuelScreenState();
}

class _FrostDuelScreenState extends State<FrostDuelScreen> {
  FrostDuel? _local;
  FrostOnlineDuel? _online;
  FrostAi _difficulty = FrostAi.normal;
  _Layout _layout = _Layout.automatic;
  final _clock = Stopwatch();
  final _keyboard = FocusNode();
  final _cursors = List<int?>.filled(2, null);
  late final Timer _timer;
  late final AppLifecycleListener _lifecycle;
  Duration _previous = Duration.zero;
  final _lastEffects = [0, 0];
  int _lastRound = 0;
  bool _resultPlayed = false;
  String? _error;

  bool get _sameDevice => _online == null && !widget.computer;
  int get _mySide => _online?.localSide ?? 0;
  FrostDuelFrame? get _frame => _online?.frame ?? _local?.frame;

  @override
  void initState() {
    super.initState();
    if (widget.session case final session?) {
      _online = FrostOnlineDuel(session)..addListener(_onChange);
    } else {
      _setLocal();
    }
    _lifecycle = AppLifecycleListener(
      onInactive: _pauseLocal,
      onHide: _pauseLocal,
    );
    _clock.start();
    _timer = Timer.periodic(const Duration(milliseconds: 40), (_) => _tick());
  }

  void _setLocal() {
    _local?.dispose();
    _local = FrostDuel(ai: widget.computer ? _difficulty : null)
      ..addListener(_onChange);
  }

  void _tick() {
    final elapsed = _clock.elapsed;
    final dt = elapsed - _previous;
    _previous = elapsed;
    _local?.advance(dt);
    _online?.advance(dt);
  }

  void _pauseLocal() {
    if (_local?.phase == FrostDuelPhase.playing) _local?.togglePause();
  }

  void _onChange() {
    if (!mounted) return;
    final frame = _frame;
    if (frame != null) {
      if (frame.round != _lastRound) {
        _lastRound = frame.round;
        _cursors.fillRange(0, 2, null);
        _resultPlayed = false;
        if (frame.round > 0) GameSfx.start();
      }
      for (var side = 0; side < 2; side++) {
        final effect = frame.players[side].effect;
        if (effect == null || effect.id == _lastEffects[side]) continue;
        _lastEffects[side] = effect.id;
        switch (effect.cue) {
          case FrostCue.place:
            GameSfx.lock();
          case FrostCue.invalid:
            if (_sameDevice || side == _mySide) GameSfx.soft();
          case FrostCue.clear:
            GameSfx.clear(effect.count);
          case FrostCue.attack:
          case FrostCue.shield:
          case FrostCue.thaw:
            GameSfx.item(ItemEffectKind.cast);
          case FrostCue.freeze:
            GameSfx.item(ItemEffectKind.hit);
          case FrostCue.block:
            GameSfx.item(ItemEffectKind.blocked);
          case FrostCue.win:
          case FrostCue.lose:
            break;
        }
      }
      if (frame.phase == FrostDuelPhase.finished && !_resultPlayed) {
        _resultPlayed = true;
        if (_sameDevice || frame.winner == null || frame.winner == _mySide) {
          GameSfx.win();
        } else {
          GameSfx.lose();
        }
      }
    }
    setState(() {});
  }

  void _act(int side, FrostDuelAction action, [int? value]) {
    unawaited(GameSfx.unlock());
    _tick();
    _local?.act(side, action, value: value);
    _online?.act(action, value: value);
  }

  void _start() {
    unawaited(GameSfx.unlock());
    _keyboard.requestFocus();
    _previous = _clock.elapsed;
    _local?.start();
    _online?.start();
  }

  void _rematch() {
    unawaited(GameSfx.unlock());
    _keyboard.requestFocus();
    _previous = _clock.elapsed;
    _local?.start();
    _online?.rematch();
  }

  void _changeDifficulty(FrostAi value) {
    if (value == _difficulty) return;
    setState(() {
      _difficulty = value;
      _lastEffects.fillRange(0, 2, 0);
      _setLocal();
    });
  }

  Future<void> _reconnect() async {
    setState(() => _error = null);
    try {
      await widget.session?.reconnect();
    } catch (_) {
      if (mounted) setState(() => _error = '重连失败，请检查网络后再试。');
    }
  }

  void _leave() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
      );
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final frame = _frame;
    if (frame?.phase != FrostDuelPhase.playing || _online?.connected == false) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final second =
        _sameDevice &&
        const [
          LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.arrowUp,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.digit8,
          LogicalKeyboardKey.digit9,
          LogicalKeyboardKey.digit4,
          LogicalKeyboardKey.digit5,
          LogicalKeyboardKey.digit6,
        ].contains(key);
    final side = second ? 1 : _mySide;
    final cursor = _cursors[side] ?? frame!.players[side].hint ?? 27;
    final (dr, dc) = switch (key) {
      LogicalKeyboardKey.keyA || LogicalKeyboardKey.arrowLeft => (0, -1),
      LogicalKeyboardKey.keyD || LogicalKeyboardKey.arrowRight => (0, 1),
      LogicalKeyboardKey.keyW || LogicalKeyboardKey.arrowUp => (-1, 0),
      LogicalKeyboardKey.keyS || LogicalKeyboardKey.arrowDown => (1, 0),
      _ => (0, 0),
    };
    if (dr != 0 || dc != 0) {
      const size = FrostChallenge.size;
      final row = (cursor ~/ size + dr).clamp(0, size - 1);
      final col = (cursor % size + dc).clamp(0, size - 1);
      final next = row * size + col;
      if (next != cursor && dc != 0) GameSfx.move(right: dc > 0);
      setState(() => _cursors[side] = next);
      return KeyEventResult.handled;
    }
    if (event is! KeyDownEvent || !_keyboard.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    final action = switch (key) {
      LogicalKeyboardKey.digit1 ||
      LogicalKeyboardKey.digit8 => (FrostDuelAction.choose, 0),
      LogicalKeyboardKey.digit2 ||
      LogicalKeyboardKey.digit9 => (FrostDuelAction.choose, 1),
      LogicalKeyboardKey.keyE ||
      LogicalKeyboardKey.enter => (FrostDuelAction.place, cursor),
      LogicalKeyboardKey.keyQ ||
      LogicalKeyboardKey.digit4 => (FrostDuelAction.attack, null),
      LogicalKeyboardKey.keyR ||
      LogicalKeyboardKey.digit5 => (FrostDuelAction.shield, null),
      LogicalKeyboardKey.keyF ||
      LogicalKeyboardKey.digit6 => (FrostDuelAction.thaw, null),
      _ => null,
    };
    if (action == null) return KeyEventResult.ignored;
    _act(side, action.$1, action.$2);
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _timer.cancel();
    _clock.stop();
    _keyboard.dispose();
    _local?.dispose();
    _online?.dispose();
    widget.session?.dispose();
    super.dispose();
  }

  String _label(int side) {
    if (_sameDevice) return '玩家 ${side + 1}';
    if (side == _mySide) return '你';
    return widget.computer ? '电脑' : '对手';
  }

  @override
  Widget build(BuildContext context) {
    final frame = _frame;
    final seconds = frame?.seconds ?? 90;
    final text =
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    return Focus(
      focusNode: _keyboard,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Scaffold(
        backgroundColor: _background,
        body: SafeArea(
          minimum: const EdgeInsets.all(3),
          child: Column(
            children: [
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    IconButton(
                      tooltip: '返回',
                      onPressed: _leave,
                      icon: const GameIcon(GameSymbol.back),
                    ),
                    Expanded(
                      child: Text(
                        _sameDevice
                            ? '同屏对战'
                            : widget.computer
                            ? '人机对战'
                            : '联机对战',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    Text(
                      text,
                      key: const ValueKey('ice-duel-clock'),
                      style: const TextStyle(
                        color: _ice,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (_sameDevice)
                      PopupMenuButton<_Layout>(
                        tooltip: '切换布局',
                        icon: const GameIcon(GameSymbol.layout),
                        initialValue: _layout,
                        onSelected: (choice) =>
                            setState(() => _layout = choice),
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: _Layout.automatic,
                            child: Text('自动'),
                          ),
                          PopupMenuItem(
                            value: _Layout.portrait,
                            child: Text('竖屏对坐'),
                          ),
                          PopupMenuItem(
                            value: _Layout.landscape,
                            child: Text('横屏并排'),
                          ),
                        ],
                      ),
                    if (_local != null)
                      TextButton(
                        onPressed: frame?.phase == FrostDuelPhase.playing
                            ? _pauseLocal
                            : null,
                        child: const Text('暂停'),
                      )
                    else
                      const SizedBox(width: 12),
                  ],
                ),
              ),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (frame != null)
                      _sameDevice ? _faceToFace(frame) : _singlePlayer(frame),
                    if (_online?.connected == false ||
                        frame == null ||
                        frame.phase != FrostDuelPhase.playing)
                      _overlay(frame),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _faceToFace(FrostDuelFrame frame) => LayoutBuilder(
    builder: (context, bounds) {
      final horizontal = switch (_layout) {
        _Layout.automatic => bounds.maxWidth > bounds.maxHeight,
        _Layout.portrait => false,
        _Layout.landscape => true,
      };
      final first = _pane(frame, 0, horizontal: horizontal, compact: true);
      final second = _pane(frame, 1, horizontal: horizontal, compact: true);
      if (horizontal) {
        return Row(
          children: [
            Expanded(child: first),
            const VerticalDivider(
              width: 7,
              thickness: 1,
              color: Color(0xFF314967),
            ),
            Expanded(child: second),
          ],
        );
      }
      return Column(
        children: [
          Expanded(child: RotatedBox(quarterTurns: 2, child: first)),
          const Divider(height: 5, thickness: 1, color: Color(0xFF314967)),
          Expanded(child: second),
        ],
      );
    },
  );

  Widget _singlePlayer(FrostDuelFrame frame) => LayoutBuilder(
    builder: (context, bounds) {
      final horizontal = bounds.maxWidth > bounds.maxHeight + 120;
      final rivalSide = 1 - _mySide;
      final rival = frame.players[rivalSide];
      if (horizontal) {
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Row(
              children: [
                Expanded(
                  child: _pane(
                    frame,
                    _mySide,
                    horizontal: true,
                    compact: false,
                  ),
                ),
                SizedBox(
                  width: math.min(175, bounds.maxWidth * .26),
                  child: _rival(rival, rivalSide, 126),
                ),
              ],
            ),
          ),
        );
      }
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: _rival(rival, rivalSide, 66),
              ),
              Expanded(
                child: _pane(frame, _mySide, horizontal: false, compact: false),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _rival(FrostDuelPlayer rival, int side, double size) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_label(side)}  ${rival.score}',
            style: const TextStyle(color: _peach, fontWeight: FontWeight.bold),
          ),
          Text('能量 ${rival.energy}/6'),
        ],
      ),
      const SizedBox(width: 8),
      ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: FrostBoardView(
            tiles: rival.tiles,
            flashing: rival.flashing,
            shielded: rival.shielded,
          ),
        ),
      ),
    ],
  );

  Widget _pane(
    FrostDuelFrame frame,
    int side, {
    required bool horizontal,
    required bool compact,
  }) => _DuelPane(
    key: ValueKey('duel-pane-$side'),
    player: frame.players[side],
    roomActive: _online?.connected ?? true,
    label: _label(side),
    side: side,
    horizontal: horizontal,
    compact: compact,
    keyboardCursor: _cursors[side],
    onAction: (action, [value]) => _act(side, action, value),
  );

  Widget _overlay(FrostDuelFrame? frame) {
    final online = _online;
    String title;
    String detail = '';
    String? action;
    VoidCallback? onAction;
    if (online != null && !online.connected) {
      title = online.reconnecting ? '正在重连' : '连接中断';
      detail =
          _error ??
          online.connectionError ??
          (online.host ? '请对手用同一房间号重连。' : '可用同一房间号重连。');
      if (!online.reconnecting && !online.host) {
        action = '重连';
        onAction = _reconnect;
      }
    } else if (frame == null || frame.phase == FrostDuelPhase.ready) {
      title = online != null && !online.host ? '等待房主开局' : '冰格对战';
      detail = '五个同色格相连即可消除。花 2 点能量冻结对手、开启护盾或解冻。90 秒后高分获胜，棋盘填满会提前落败。';
      if (online == null || online.host) {
        action = '开始对战';
        onAction = online == null || online.canStart ? _start : null;
      }
    } else if (frame.phase == FrostDuelPhase.finished) {
      final winner = frame.winner;
      title = winner == null ? '平局' : '${_label(winner)}获胜';
      detail = '${frame.players.first.score} : ${frame.players.last.score}';
      action = online?.waitingForRematch == true ? '等待对手再战' : '再战一局';
      onAction = online?.waitingForRematch == true ? null : _rematch;
    } else {
      title = '对战暂停';
      action = '继续对战';
      onAction = _local?.togglePause;
    }
    return ColoredBox(
      color: const Color(0xAA0B1321),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 390),
          child: Card(
            color: const Color(0xFF15243A),
            margin: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  if (detail.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(detail, textAlign: TextAlign.center),
                    ),
                  if (widget.computer && frame?.phase == FrostDuelPhase.ready)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: SegmentedButton<FrostAi>(
                        segments: const [
                          ButtonSegment(value: FrostAi.easy, label: Text('简单')),
                          ButtonSegment(
                            value: FrostAi.normal,
                            label: Text('普通'),
                          ),
                          ButtonSegment(value: FrostAi.hard, label: Text('困难')),
                        ],
                        selected: {_difficulty},
                        onSelectionChanged: (value) =>
                            _changeDifficulty(value.single),
                      ),
                    ),
                  if (action != null)
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(138, 48),
                      ),
                      onPressed: onAction,
                      child: Text(action),
                    ),
                  if (frame?.phase == FrostDuelPhase.finished ||
                      online?.connected == false)
                    TextButton(onPressed: _leave, child: const Text('退出对战')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DuelPane extends StatefulWidget {
  const _DuelPane({
    super.key,
    required this.player,
    required this.roomActive,
    required this.label,
    required this.side,
    required this.horizontal,
    required this.compact,
    required this.keyboardCursor,
    required this.onAction,
  });

  final FrostDuelPlayer player;
  final bool roomActive;
  final String label;
  final int side;
  final bool horizontal;
  final bool compact;
  final int? keyboardCursor;
  final void Function(FrostDuelAction, [int?]) onAction;

  @override
  State<_DuelPane> createState() => _DuelPaneState();
}

class _DuelPaneState extends State<_DuelPane> {
  int? _pointed;
  FrostDuelPlayer get _player => widget.player;
  bool get _active => _player.active && widget.roomActive;

  @override
  void didUpdateWidget(_DuelPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.keyboardCursor != widget.keyboardCursor) _pointed = null;
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(3),
    child: LayoutBuilder(
      builder: (context, bounds) {
        final beside = widget.horizontal && bounds.maxWidth >= 305;
        final board = _board();
        final controls = _controls(below: !beside);
        final accent = widget.side == 0 ? _mint : _peach;
        return Column(
          children: [
            Text(
              '${widget.label}  ${_player.score}　能量 ${_player.energy}/6',
              style: TextStyle(
                color: accent,
                fontSize: widget.compact ? 13 : 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            if (beside)
              Expanded(
                child: Row(
                  children: [
                    Expanded(child: board),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: widget.compact ? 118 : 165,
                      child: Center(
                        child: SingleChildScrollView(child: controls),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              Expanded(child: board),
              const SizedBox(height: 3),
              controls,
            ],
          ],
        );
      },
    ),
  );

  Widget _board() {
    final effect = _player.effect;
    final color = switch (effect?.cue) {
      FrostCue.attack => _peach,
      FrostCue.freeze => const Color(0xFF87C5FF),
      FrostCue.block || FrostCue.shield || FrostCue.thaw => _mint,
      FrostCue.clear when effect!.count > 1 => const Color(0xFFD8ADFF),
      _ => null,
    };
    final text = switch (effect?.cue) {
      FrostCue.attack => '施放冰冻',
      FrostCue.freeze => '霜冻命中',
      FrostCue.block => '护盾拦截',
      FrostCue.shield => '护盾就绪',
      FrostCue.thaw => '解冻 ${effect!.count} 格',
      FrostCue.clear when effect!.count > 1 => '${effect.count} 连锁',
      FrostCue.invalid => '这里放不下',
      _ => null,
    };
    return Center(
      child: AspectRatio(
        aspectRatio: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FrostBoardView(
              boardKey: ValueKey('ice-duel-board-${widget.side}'),
              cellPrefix: 'ice-duel-${widget.side}',
              playerLabel: widget.label,
              tiles: _player.tiles,
              piece: _player.pieces[_player.selected],
              flashing: _player.flashing,
              falls: _player.falls,
              shielded: _player.shielded,
              hint: _player.hint,
              pointed: _pointed ?? widget.keyboardCursor,
              onPoint: (index) {
                if (_pointed != index) setState(() => _pointed = index);
              },
              onPlace: _active
                  ? (index) => widget.onAction(FrostDuelAction.place, index)
                  : null,
            ),
            if (text != null)
              IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(effect!.id),
                  tween: Tween(begin: 1, end: 0),
                  duration: const Duration(milliseconds: 850),
                  builder: (context, value, _) => Stack(
                    fit: StackFit.expand,
                    children: [
                      if (color != null)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: color.withValues(alpha: value),
                              width: 3,
                            ),
                            gradient: RadialGradient(
                              radius: .71,
                              colors: [
                                Colors.transparent,
                                color.withValues(alpha: value * .62),
                              ],
                            ),
                          ),
                        ),
                      if (value > .15)
                        Center(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: _background.withValues(alpha: value * .9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              child: Text(
                                text,
                                style: TextStyle(
                                  color: (color ?? _ice).withValues(
                                    alpha: value,
                                  ),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _controls({required bool below}) {
    final attack = _tool('冰冻', FrostDuelAction.attack, _player.canAttack);
    final shield = _tool(
      _player.shielded ? '护盾中' : '护盾',
      FrostDuelAction.shield,
      _player.canShield,
    );
    final thaw = _tool('解冻', FrostDuelAction.thaw, _player.canThaw);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (var slot = 0; slot < _player.pieces.length; slot++) ...[
              if (slot > 0) const SizedBox(width: 4),
              Expanded(
                child: FrostPieceButton(
                  piece: _player.pieces[slot],
                  slot: slot,
                  height: widget.compact ? 47 : 54,
                  selected: slot == _player.selected,
                  select: _active
                      ? () => widget.onAction(FrostDuelAction.choose, slot)
                      : null,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        if (below)
          Row(
            children: [
              Expanded(child: attack),
              const SizedBox(width: 4),
              Expanded(child: shield),
              const SizedBox(width: 4),
              Expanded(child: thaw),
            ],
          )
        else ...[
          SizedBox(width: double.infinity, child: attack),
          const SizedBox(height: 3),
          SizedBox(width: double.infinity, child: shield),
          const SizedBox(height: 3),
          SizedBox(width: double.infinity, child: thaw),
        ],
      ],
    );
  }

  Widget _tool(String label, FrostDuelAction action, bool enabled) =>
      FilledButton.tonal(
        key: ValueKey('ice-duel-${widget.side}-${action.name}'),
        style: FilledButton.styleFrom(
          minimumSize: Size(0, widget.compact ? 46 : 52),
          padding: const EdgeInsets.symmetric(horizontal: 3),
          visualDensity: VisualDensity.standard,
        ),
        onPressed: _active && enabled ? () => widget.onAction(action) : null,
        child: Text(label),
      );
}
