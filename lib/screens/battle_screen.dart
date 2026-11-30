import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/battle_controller.dart';
import '../game/player_board.dart';
import '../widgets/board_view.dart';
import '../widgets/item_inventory.dart';
import '../widgets/touch_controls.dart';

/// Same-device 2P battle.
///
/// Portrait (对坐): opposite ends of the phone.
/// - Top half: 玩家1, rotated 180°, touch pad on the outer (top) edge
/// - Bottom half: 玩家2, upright, touch pad on the outer (bottom) edge
///
/// Landscape (并列): two upright zones side by side.
/// - Left: 玩家1, vertical pad on the outer (left) edge
/// - Right: 玩家2, vertical pad on the outer (right) edge
/// - NEXT / HOLD beside each board; multi-touch via pointer Listener pads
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
    if (key == LogicalKeyboardKey.keyE) {
      _battle.p1RotateCw();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyL) {
      _battle.p1Hold();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
      _battle.p1UseItem(0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) {
      _battle.p1UseItem(1);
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
    if (key == LogicalKeyboardKey.shiftRight) {
      _battle.p2RotateCw();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) {
      _battle.p2Hold();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit8 || key == LogicalKeyboardKey.numpad8) {
      _battle.p2UseItem(0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit9 || key == LogicalKeyboardKey.numpad9) {
      _battle.p2UseItem(1);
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
          // Minimal inset — keep notch/home clear but maximize boards.
          child: SafeArea(
            minimum: const EdgeInsets.all(2),
            child: ListenableBuilder(
              listenable: _battle,
              builder: (context, _) {
                return Stack(
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final landscape =
                            constraints.maxWidth > constraints.maxHeight;
                        if (landscape) {
                          return _LandscapeSideBySide(
                            battle: _battle,
                            p1Accent: _p1Accent,
                            p2Accent: _p2Accent,
                          );
                        }
                        return _PortraitOppositeEnds(
                          battle: _battle,
                          p1Accent: _p1Accent,
                          p2Accent: _p2Accent,
                        );
                      },
                    ),
                    if (BattleController.showItemTip &&
                        _battle.phase == BattlePhase.playing)
                      Positioned(
                        left: 12,
                        right: 12,
                        // Keep clear of landscape outer pads / portrait bottom pad.
                        top: 10,
                        child: _ItemTipBanner(
                          onDismiss: _battle.dismissItemTip,
                        ),
                      ),
                    if (_battle.phase == BattlePhase.finished)
                      _ResultOverlay(
                        winnerName: _battle.winnerName ?? '',
                        p1Score: _battle.p1.score,
                        p2Score: _battle.p2.score,
                        p1Attack: _battle.p1.attackSent,
                        p2Attack: _battle.p2.attackSent,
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
              onUseItem: battle.p1UseItem,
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
            onUseItem: battle.p2UseItem,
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
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0C1220),
        border: Border.symmetric(
          horizontal: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Row(
        children: [
          Text(
            battle.phase == BattlePhase.playing ? '对战' : '结束',
            style: TextStyle(
              fontSize: 10,
              color: Colors.white.withValues(alpha: 0.7),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 4),
          _MiniIconBtn(
            icon: Icons.close,
            tooltip: '返回',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          _MiniTextBtn(label: '重开', onTap: battle.rematch),
          const Spacer(),
          _GarbagePips(count: g1, color: const Color(0xFF2EC4B6), label: '1'),
          const SizedBox(width: 4),
          _GarbagePips(count: g2, color: const Color(0xFFF4A261), label: '2'),
          const Spacer(),
          Text(
            '${battle.p1.score}/${battle.p2.score}',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniIconBtn extends StatelessWidget {
  const _MiniIconBtn({
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final child = Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onTap(),
      child: SizedBox(
        width: 24,
        height: 24,
        child: Icon(icon, size: 14, color: Colors.white.withValues(alpha: 0.5)),
      ),
    );
    if (tooltip == null) return child;
    return Tooltip(message: tooltip!, child: child);
  }
}

class _MiniTextBtn extends StatelessWidget {
  const _MiniTextBtn({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onTap(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Colors.white.withValues(alpha: 0.7),
            fontWeight: FontWeight.w600,
          ),
        ),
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
    final shown = count.clamp(0, 6);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 8, color: color.withValues(alpha: 0.85)),
        ),
        const SizedBox(width: 2),
        ...List.generate(3, (i) {
          final on = i < shown;
          return Container(
            width: 5,
            height: 8,
            margin: const EdgeInsets.only(left: 1),
            decoration: BoxDecoration(
              color: on
                  ? const Color(0xFFE63946)
                  : Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(1),
            ),
          );
        }),
        const SizedBox(width: 2),
        Text(
          '$count',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: count > 0 ? const Color(0xFFE63946) : Colors.white38,
          ),
        ),
      ],
    );
  }
}

/// One player's end: maximize equal board area; dense NEXT/HOLD + outer pad.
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
    required this.onUseItem,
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
  final void Function(int slot) onUseItem;
  final bool finished;

  static const double _sideW = 38;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 1, 2, 1),
      child: Column(
        children: [
          // Board cluster fills remaining height (equal flex from parent).
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SideBox(
                  width: _sideW,
                  title: 'N',
                  accent: accent,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final t in board.nextQueue.take(2))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 1),
                          child: MiniPiece(type: t, size: 22),
                        ),
                      const SizedBox(height: 4),
                      BoardScoreLabel(score: board.score, accent: accent),
                      if (board.hasDoubleActive)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            '×2',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: accent.withValues(alpha: 0.9),
                            ),
                          ),
                        ),
                      if (board.pierceArmed)
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.north_east,
                            size: 11,
                            color: accent.withValues(alpha: 0.85),
                          ),
                        ),
                      if (board.shieldCharges > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Text(
                            '盾${board.shieldCharges}',
                            style: TextStyle(
                              fontSize: 8,
                              color: Colors.white.withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      // Fit largest 10×20 board into the equal half.
                      final maxW = constraints.maxWidth;
                      final maxH = constraints.maxHeight;
                      final byHeight =
                          maxH * PlayerBoard.cols / PlayerBoard.rows;
                      final boardW = maxW < byHeight ? maxW : byHeight;
                      return Center(
                        child: SizedBox(
                          width: boardW,
                          height: boardW * PlayerBoard.rows / PlayerBoard.cols,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: BoardView(
                                  board: board,
                                  accent: accent,
                                  dimmed: finished && board.toppedOut,
                                ),
                              ),
                              Positioned(
                                left: 3,
                                top: 2,
                                child: Text(
                                  board.name,
                                  style: TextStyle(
                                    color: accent.withValues(alpha: 0.9),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 9,
                                    shadows: const [
                                      Shadow(
                                        color: Colors.black87,
                                        blurRadius: 3,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (board.itemFeedback != null &&
                                  board.itemFeedback!.overflowScore > 0)
                                Positioned(
                                  right: 4,
                                  top: 4,
                                  child: Text(
                                    '+${board.itemFeedback!.overflowScore}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: accent,
                                      shadows: const [
                                        Shadow(
                                          color: Colors.black87,
                                          blurRadius: 3,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 2),
                _SideBox(
                  width: _sideW,
                  title: 'H',
                  accent: accent,
                  onTap: onHold,
                  child: MiniPiece(type: board.hold, size: 26),
                ),
              ],
            ),
          ),
          // Item slots in thumb zone (outer edge), then pad.
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 1),
            child: ItemInventoryBar(
              board: board,
              accent: accent,
              onUse: onUseItem,
            ),
          ),
          TouchControls(
            accent: accent,
            compact: true,
            rotateLocked: board.isRotateLocked,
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
    required this.width,
    this.onTap,
  });

  final String title;
  final Widget child;
  final Color accent;
  final double width;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 1),
      decoration: BoxDecoration(
        color: const Color(0xFF0A101C),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 8,
              letterSpacing: 0.4,
              color: accent.withValues(alpha: 0.85),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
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

/// Landscape: P1 | status | P2, controls on the outer left/right edges.
class _LandscapeSideBySide extends StatelessWidget {
  const _LandscapeSideBySide({
    required this.battle,
    required this.p1Accent,
    required this.p2Accent,
  });

  final BattleController battle;
  final Color p1Accent;
  final Color p2Accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _LandscapePlayerPane(
            board: battle.p1,
            accent: p1Accent,
            controlsOnStart: true,
            finished: battle.phase == BattlePhase.finished,
            onLeft: battle.p1Left,
            onRight: battle.p1Right,
            onSoft: battle.p1Soft,
            onHard: battle.p1Hard,
            onRotate: battle.p1RotateCw,
            onHold: battle.p1Hold,
            onUseItem: battle.p1UseItem,
          ),
        ),
        _LandscapeStatusRail(battle: battle),
        Expanded(
          child: _LandscapePlayerPane(
            board: battle.p2,
            accent: p2Accent,
            controlsOnStart: false,
            finished: battle.phase == BattlePhase.finished,
            onLeft: battle.p2Left,
            onRight: battle.p2Right,
            onSoft: battle.p2Soft,
            onHard: battle.p2Hard,
            onRotate: battle.p2RotateCw,
            onHold: battle.p2Hold,
            onUseItem: battle.p2UseItem,
          ),
        ),
      ],
    );
  }
}

class _LandscapeStatusRail extends StatelessWidget {
  const _LandscapeStatusRail({required this.battle});

  final BattleController battle;

  @override
  Widget build(BuildContext context) {
    final g1 = battle.p1.pendingGarbage;
    final g2 = battle.p2.pendingGarbage;
    return Container(
      width: 36,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0C1220),
        border: Border.symmetric(
          vertical: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Column(
        children: [
          Text(
            battle.phase == BattlePhase.playing ? '对战' : '结束',
            style: TextStyle(
              fontSize: 9,
              color: Colors.white.withValues(alpha: 0.7),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          _MiniIconBtn(
            icon: Icons.close,
            tooltip: '返回',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          _MiniTextBtn(label: '重开', onTap: battle.rematch),
          const Spacer(),
          _RailGarbage(count: g1, color: const Color(0xFF2EC4B6), label: '1'),
          const SizedBox(height: 8),
          _RailGarbage(count: g2, color: const Color(0xFFF4A261), label: '2'),
          const Spacer(),
          Text(
            '${battle.p1.score}',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF2EC4B6).withValues(alpha: 0.85),
            ),
          ),
          Text(
            ':',
            style: TextStyle(
              fontSize: 9,
              color: Colors.white.withValues(alpha: 0.4),
            ),
          ),
          Text(
            '${battle.p2.score}',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: const Color(0xFFF4A261).withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _RailGarbage extends StatelessWidget {
  const _RailGarbage({
    required this.count,
    required this.color,
    required this.label,
  });

  final int count;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final shown = count.clamp(0, 4);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 8, color: color.withValues(alpha: 0.9)),
        ),
        const SizedBox(height: 2),
        ...List.generate(4, (i) {
          final on = i < shown;
          return Container(
            width: 10,
            height: 5,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(
              color: on
                  ? const Color(0xFFE63946)
                  : Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(1),
            ),
          );
        }),
        Text(
          '$count',
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: count > 0 ? const Color(0xFFE63946) : Colors.white38,
          ),
        ),
      ],
    );
  }
}

class _LandscapePlayerPane extends StatelessWidget {
  const _LandscapePlayerPane({
    required this.board,
    required this.accent,
    required this.controlsOnStart,
    required this.onLeft,
    required this.onRight,
    required this.onSoft,
    required this.onHard,
    required this.onRotate,
    required this.onHold,
    required this.onUseItem,
    required this.finished,
  });

  final PlayerBoard board;
  final Color accent;
  final bool controlsOnStart;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  final VoidCallback onSoft;
  final VoidCallback onHard;
  final VoidCallback onRotate;
  final VoidCallback onHold;
  final void Function(int slot) onUseItem;
  final bool finished;

  static const double _sideW = 34;

  @override
  Widget build(BuildContext context) {
    final controls = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Center(
        child: TouchControls(
          accent: accent,
          compact: true,
          axis: Axis.vertical,
          rotateLocked: board.isRotateLocked,
          onLeft: onLeft,
          onRight: onRight,
          onSoft: onSoft,
          onHard: onHard,
          onRotate: onRotate,
        ),
      ),
    );

    final playfield = Expanded(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(2, 2, 2, 2),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                children: [
                  Text(
                    board.name,
                    style: TextStyle(
                      color: accent.withValues(alpha: 0.9),
                      fontWeight: FontWeight.w700,
                      fontSize: 10,
                    ),
                  ),
                  const Spacer(),
                  ItemInventoryBar(
                    board: board,
                    accent: accent,
                    onUse: onUseItem,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SideBox(
                    width: _sideW,
                    title: 'N',
                    accent: accent,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final t in board.nextQueue.take(2))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 1),
                            child: MiniPiece(type: t, size: 20),
                          ),
                        const SizedBox(height: 4),
                        BoardScoreLabel(score: board.score, accent: accent),
                        if (board.hasDoubleActive)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '×2',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: accent.withValues(alpha: 0.9),
                              ),
                            ),
                          ),
                        if (board.pierceArmed)
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.north_east,
                              size: 11,
                              color: accent.withValues(alpha: 0.85),
                            ),
                          ),
                        if (board.shieldCharges > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Text(
                              '盾${board.shieldCharges}',
                              style: TextStyle(
                                fontSize: 8,
                                color: Colors.white.withValues(alpha: 0.55),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final maxW = constraints.maxWidth;
                        final maxH = constraints.maxHeight;
                        final byHeight =
                            maxH * PlayerBoard.cols / PlayerBoard.rows;
                        final boardW = maxW < byHeight ? maxW : byHeight;
                        return Center(
                          child: SizedBox(
                            width: boardW,
                            height:
                                boardW * PlayerBoard.rows / PlayerBoard.cols,
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: BoardView(
                                    board: board,
                                    accent: accent,
                                    dimmed: finished && board.toppedOut,
                                  ),
                                ),
                                if (board.itemFeedback != null &&
                                    board.itemFeedback!.overflowScore > 0)
                                  Positioned(
                                    right: 4,
                                    top: 4,
                                    child: Text(
                                      '+${board.itemFeedback!.overflowScore}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: accent,
                                        shadows: const [
                                          Shadow(
                                            color: Colors.black87,
                                            blurRadius: 3,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 2),
                  _SideBox(
                    width: _sideW,
                    title: 'H',
                    accent: accent,
                    onTap: onHold,
                    child: MiniPiece(type: board.hold, size: 24),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Row(
      children: controlsOnStart
          ? [controls, playfield]
          : [playfield, controls],
    );
  }
}

class _ItemTipBanner extends StatelessWidget {
  const _ItemTipBanner({required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => onDismiss(),
      child: Material(
        color: const Color(0xEE152033),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(
                Icons.lightbulb_outline,
                size: 16,
                color: Colors.white.withValues(alpha: 0.7),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '消行得道具，点按使用',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ),
              Text(
                '知道了',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultOverlay extends StatelessWidget {
  const _ResultOverlay({
    required this.winnerName,
    required this.p1Score,
    required this.p2Score,
    required this.p1Attack,
    required this.p2Attack,
    required this.onRematch,
    required this.onHome,
  });

  final String winnerName;
  final int p1Score;
  final int p2Score;
  final int p1Attack;
  final int p2Attack;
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
                    isDraw ? '总分相同' : winnerName,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF2EC4B6),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '分数  $p1Score  :  $p2Score',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.75),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '垃圾  $p1Attack  :  $p2Attack',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.45),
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
