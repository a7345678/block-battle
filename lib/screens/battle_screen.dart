import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/battle_controller.dart';
import '../game/player_board.dart';
import '../widgets/board_view.dart';
import '../widgets/touch_controls.dart';

/// Same-device 2P battle.
///
/// **Portrait (phone):** split top/bottom. P2 zone is at the top and rotated
/// 180° so two people facing each other across the phone each see upright UI.
/// Touch pads use pointer events (true multi-touch — both sides at once).
///
/// **Wide / landscape:** side-by-side boards + touch pads; keyboard still works.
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
    // Focus only for optional keyboard — does not gate touch.
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0A0F1C), Color(0xFF152238)],
            ),
          ),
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
                          return _PortraitSplit(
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

/// Top = P2 (rotated 180°), bottom = P1. Independent touch zones.
class _PortraitSplit extends StatelessWidget {
  const _PortraitSplit({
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
            child: _PlayerZone(
              board: battle.p2,
              accent: p2Accent,
              compact: true,
              finished: battle.phase == BattlePhase.finished,
              onLeft: battle.p2Left,
              onRight: battle.p2Right,
              onSoft: battle.p2Soft,
              onHard: battle.p2Hard,
              onRotateCw: battle.p2RotateCw,
              onRotateCcw: battle.p2RotateCcw,
              onHold: battle.p2Hold,
              trailing: IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: '返回',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.close, size: 18),
              ),
            ),
          ),
        ),
        const _VsDivider(),
        Expanded(
          child: _PlayerZone(
            board: battle.p1,
            accent: p1Accent,
            compact: true,
            finished: battle.phase == BattlePhase.finished,
            onLeft: battle.p1Left,
            onRight: battle.p1Right,
            onSoft: battle.p1Soft,
            onHard: battle.p1Hard,
            onRotateCw: battle.p1RotateCw,
            onRotateCcw: battle.p1RotateCcw,
            onHold: battle.p1Hold,
            trailing: TextButton(
              onPressed: battle.rematch,
              child: const Text('重开', style: TextStyle(fontSize: 12)),
            ),
          ),
        ),
      ],
    );
  }
}

class _VsDivider extends StatelessWidget {
  const _VsDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.12))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'VS · 双手可同时操作',
              style: TextStyle(
                fontSize: 10,
                color: Colors.white.withValues(alpha: 0.4),
              ),
            ),
          ),
          Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.12))),
        ],
      ),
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              IconButton(
                tooltip: '返回',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back),
              ),
              const Expanded(
                child: Text(
                  '俄罗斯方块对战',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              TextButton(
                onPressed: battle.rematch,
                child: const Text('重开'),
              ),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: _PlayerZone(
                  board: battle.p1,
                  accent: p1Accent,
                  finished: battle.phase == BattlePhase.finished,
                  onLeft: battle.p1Left,
                  onRight: battle.p1Right,
                  onSoft: battle.p1Soft,
                  onHard: battle.p1Hard,
                  onRotateCw: battle.p1RotateCw,
                  onRotateCcw: battle.p1RotateCcw,
                  onHold: battle.p1Hold,
                ),
              ),
              Expanded(
                child: _PlayerZone(
                  board: battle.p2,
                  accent: p2Accent,
                  finished: battle.phase == BattlePhase.finished,
                  onLeft: battle.p2Left,
                  onRight: battle.p2Right,
                  onSoft: battle.p2Soft,
                  onHard: battle.p2Hard,
                  onRotateCw: battle.p2RotateCw,
                  onRotateCcw: battle.p2RotateCcw,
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

class _PlayerZone extends StatelessWidget {
  const _PlayerZone({
    required this.board,
    required this.accent,
    required this.onLeft,
    required this.onRight,
    required this.onSoft,
    required this.onHard,
    required this.onRotateCw,
    required this.onRotateCcw,
    required this.onHold,
    required this.finished,
    this.compact = false,
    this.trailing,
  });

  final PlayerBoard board;
  final Color accent;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  final VoidCallback onSoft;
  final VoidCallback onHard;
  final VoidCallback onRotateCw;
  final VoidCallback onRotateCcw;
  final VoidCallback onHold;
  final bool finished;
  final bool compact;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 10,
        vertical: compact ? 2 : 6,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                board.name,
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w700,
                  fontSize: compact ? 12 : 14,
                ),
              ),
              const Spacer(),
              Text(
                '消${board.linesCleared} · 攻${board.attackSent}'
                '${board.pendingGarbage > 0 ? ' · 待${board.pendingGarbage}' : ''}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: compact ? 10 : 12,
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 2),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SideRail(
                  title: '暂存',
                  accent: accent,
                  child: MiniPiece(type: board.hold, size: compact ? 32 : 48),
                ),
                const SizedBox(width: 4),
                Expanded(
                  flex: 5,
                  child: Center(
                    child: BoardView(
                      board: board,
                      accent: accent,
                      dimmed: finished && board.toppedOut,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                _SideRail(
                  title: '下一个',
                  accent: accent,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final t in board.nextQueue.take(compact ? 3 : 5))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: MiniPiece(type: t, size: compact ? 28 : 40),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          // Touch zone — independent of the other player's zone (multi-touch).
          TouchControls(
            accent: accent,
            compact: compact,
            onLeft: onLeft,
            onRight: onRight,
            onSoft: onSoft,
            onHard: onHard,
            onRotateCw: onRotateCw,
            onRotateCcw: onRotateCcw,
            onHold: onHold,
          ),
        ],
      ),
    );
  }
}

class _SideRail extends StatelessWidget {
  const _SideRail({
    required this.title,
    required this.child,
    required this.accent,
  });

  final String title;
  final Widget child;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 52,
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              color: accent.withValues(alpha: 0.85),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
        ],
      ),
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
