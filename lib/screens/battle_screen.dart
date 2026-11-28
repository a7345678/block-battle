import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/battle_controller.dart';
import '../game/player_board.dart';
import '../widgets/board_view.dart';
import '../widgets/touch_controls.dart';

/// Same-device 2P battle.
///
/// Portrait matches prototype: opposite ends of the phone.
/// - Top half: 玩家1, rotated 180°, touch pad on the outer (top) edge
/// - Bottom half: 玩家2, upright, touch pad on the outer (bottom) edge
/// - NEXT left / HOLD right; multi-touch via pointer Listener pads
class BattleScreen extends StatefulWidget {
  const BattleScreen({super.key});

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> {
  late final BattleController _battle;
  final FocusNode _focus = FocusNode();

  static const _p1Accent = Color(0xFF2EC4B6);
  static const _p2Accent = Color(0xFFF4A261);

  @override
  void initState() {
    super.initState();
    _battle = BattleController()..start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _battle.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.keyA) {
      _battle.p1Left();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyD) {
      _battle.p1Right();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyS) {
      _battle.p1Soft();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyW) {
      _battle.p1Hard();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyJ) {
      _battle.p1RotateCcw();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyK) {
      _battle.p1RotateCw();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyL) {
      _battle.p1Hold();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowLeft) {
      _battle.p2Left();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _battle.p2Right();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _battle.p2Soft();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _battle.p2Hard();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
      _battle.p2RotateCcw();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) {
      _battle.p2RotateCw();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) {
      _battle.p2Hold();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).maybePop();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_battle.phase == BattlePhase.finished) {
        _battle.rematch();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: Scaffold(
        body: Container(
          color: const Color(0xFF05070D),
          child: SafeArea(
            child: ListenableBuilder(
              listenable: _battle,
              builder: (context, _) {
                return Stack(
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final portrait = constraints.maxHeight >=
                            constraints.maxWidth * 0.95;
                        if (portrait) {
                          return _PortraitOppositeEnds(
                            battle: _battle,
                            p1Accent: _p1Accent,
                            p2Accent: _p2Accent,
                          );
                        }
                        return _LandscapeRow(
                          battle: _battle,
                          p1Accent: _p1Accent,
                          p2Accent: _p2Accent,
                        );
                      },
                    ),
                    if (_battle.phase == BattlePhase.finished)
                      _ResultOverlay(
                        winnerName: _battle.winnerName ?? '',
                        onRematch: () {
                          _battle.rematch();
                          _focus.requestFocus();
                        },
                        onHome: () => Navigator.of(context).pop(),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Prototype layout: top P1 @ 180°, bottom P2 upright, pads on outer edges.
class _PortraitOppositeEnds extends StatelessWidget {
  const _PortraitOppositeEnds({
    required this.battle,
    required this.p1Accent,
    required this.p2Accent,
  });

  final BattleController battle;
  final Color p1Accent;
  final Color p2Accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: RotatedBox(
            quarterTurns: 2,
            child: _PlayerEnd(
              board: battle.p1,
              accent: p1Accent,
              finished: battle.phase == BattlePhase.finished,
              onLeft: battle.p1Left,
              onRight: battle.p1Right,
              onSoft: battle.p1Soft,
              onHard: battle.p1Hard,
              onRotate: battle.p1RotateCw,
              onHold: battle.p1Hold,
            ),
          ),
        ),
        _CenterStatusBar(battle: battle),
        Expanded(
          child: _PlayerEnd(
            board: battle.p2,
            accent: p2Accent,
            finished: battle.phase == BattlePhase.finished,
            onLeft: battle.p2Left,
            onRight: battle.p2Right,
            onSoft: battle.p2Soft,
            onHard: battle.p2Hard,
            onRotate: battle.p2RotateCw,
            onHold: battle.p2Hold,
          ),
        ),
      ],
    );
  }
}

class _CenterStatusBar extends StatelessWidget {
  const _CenterStatusBar({required this.battle});

  final BattleController battle;

  @override
  Widget build(BuildContext context) {
    final g1 = battle.p1.pendingGarbage;
    final g2 = battle.p2.pendingGarbage;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0C1220),
        border: Border.symmetric(
          horizontal: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.favorite, size: 12, color: const Color(0xFF3DDC97)),
          const SizedBox(width: 4),
          Text(
            battle.phase == BattlePhase.playing ? '对战中' : '已结束',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.75),
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            tooltip: '返回',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: Icon(Icons.close, size: 16, color: Colors.white.withValues(alpha: 0.5)),
          ),
          TextButton(
            onPressed: battle.rematch,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('重开', style: TextStyle(fontSize: 11)),
          ),
          const Spacer(),
          Text(
            '垃圾行',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(width: 6),
          _GarbagePips(count: g1, color: const Color(0xFF2EC4B6), label: '1'),
          const SizedBox(width: 4),
          _GarbagePips(count: g2, color: const Color(0xFFF4A261), label: '2'),
        ],
      ),
    );
  }
}

class _GarbagePips extends StatelessWidget {
  const _GarbagePips({
    required this.count,
    required this.color,
    required this.label,
  });

  final int count;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final shown = count.clamp(0, 8);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 9, color: color.withValues(alpha: 0.8)),
        ),
        const SizedBox(width: 2),
        ...List.generate(4, (i) {
          final on = i < shown;
          return Container(
            width: 7,
            height: 10,
            margin: const EdgeInsets.only(left: 1),
            decoration: BoxDecoration(
              color: on ? const Color(0xFFE63946) : Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(1),
            ),
          );
        }),
        const SizedBox(width: 3),
        Text(
          '$count',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: count > 0 ? const Color(0xFFE63946) : Colors.white38,
          ),
        ),
      ],
    );
  }
}

/// One player's end: board + NEXT/HOLD, then outer-edge touch row.
class _PlayerEnd extends StatelessWidget {
  const _PlayerEnd({
    required this.board,
    required this.accent,
    required this.onLeft,
    required this.onRight,
    required this.onSoft,
    required this.onHard,
    required this.onRotate,
    required this.onHold,
    required this.finished,
  });

  final PlayerBoard board;
  final Color accent;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  final VoidCallback onSoft;
  final VoidCallback onHard;
  final VoidCallback onRotate;
  final VoidCallback onHold;
  final bool finished;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Column(
        children: [
          // Board cluster (toward center of phone)
          Text(
            board.name,
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 2),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SideBox(
                  title: 'NEXT',
                  accent: accent,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final t in board.nextQueue.take(3))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: MiniPiece(type: t, size: 30),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Center(
                    child: BoardView(
                      board: board,
                      accent: accent,
                      dimmed: finished && board.toppedOut,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _SideBox(
                  title: 'HOLD',
                  accent: accent,
                  onTap: onHold,
                  child: MiniPiece(type: board.hold, size: 36),
                ),
              ],
            ),
          ),
          Text(
            '消${board.linesCleared} · 攻${board.attackSent}',
            style: TextStyle(
              fontSize: 10,
              color: Colors.white.withValues(alpha: 0.4),
            ),
          ),
          const SizedBox(height: 4),
          // Outer-edge pad (after RotatedBox on top half → physical top)
          TouchControls(
            accent: accent,
            compact: true,
            onLeft: onLeft,
            onRight: onRight,
            onSoft: onSoft,
            onHard: onHard,
            onRotate: onRotate,
          ),
        ],
      ),
    );
  }
}

class _SideBox extends StatelessWidget {
  const _SideBox({
    required this.title,
    required this.child,
    required this.accent,
    this.onTap,
  });

  final String title;
  final Widget child;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: 56,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      decoration: BoxDecoration(
        color: const Color(0xFF0A101C),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 9,
              letterSpacing: 0.6,
              color: accent.withValues(alpha: 0.85),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Expanded(child: Align(alignment: Alignment.topCenter, child: child)),
        ],
      ),
    );
    if (onTap == null) return box;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onTap!(),
      child: box,
    );
  }
}

class _LandscapeRow extends StatelessWidget {
  const _LandscapeRow({
    required this.battle,
    required this.p1Accent,
    required this.p2Accent,
  });

  final BattleController battle;
  final Color p1Accent;
  final Color p2Accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _CenterStatusBar(battle: battle),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: _PlayerEnd(
                  board: battle.p1,
                  accent: p1Accent,
                  finished: battle.phase == BattlePhase.finished,
                  onLeft: battle.p1Left,
                  onRight: battle.p1Right,
                  onSoft: battle.p1Soft,
                  onHard: battle.p1Hard,
                  onRotate: battle.p1RotateCw,
                  onHold: battle.p1Hold,
                ),
              ),
              Expanded(
                child: _PlayerEnd(
                  board: battle.p2,
                  accent: p2Accent,
                  finished: battle.phase == BattlePhase.finished,
                  onLeft: battle.p2Left,
                  onRight: battle.p2Right,
                  onSoft: battle.p2Soft,
                  onHard: battle.p2Hard,
                  onRotate: battle.p2RotateCw,
                  onHold: battle.p2Hold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ResultOverlay extends StatelessWidget {
  const _ResultOverlay({
    required this.winnerName,
    required this.onRematch,
    required this.onHome,
  });

  final String winnerName;
  final VoidCallback onRematch;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final isDraw = winnerName == '平局';
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.55),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Material(
            color: const Color(0xFF152033),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 28, 28, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isDraw ? '平局' : '胜者',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isDraw ? '双方同时见顶' : winnerName,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF2EC4B6),
                    ),
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: onRematch,
                    child: const Text('再来一局'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: onHome,
                    child: const Text('返回首页'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
