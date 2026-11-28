import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/battle_controller.dart';
import '../game/player_board.dart';
import '../widgets/board_view.dart';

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

    // P1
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

    // P2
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
      autofocus: true,
      onKeyEvent: _onKey,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _focus.requestFocus(),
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
                      Column(
                        children: [
                          _TopBar(battle: _battle),
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final wide = constraints.maxWidth >= 720;
                                if (wide) {
                                  return Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        child: _PlayerPane(
                                          board: _battle.p1,
                                          accent: _p1Accent,
                                          controls:
                                              'A D · S · W · J K · L',
                                          finished: _battle.phase ==
                                              BattlePhase.finished,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: _PlayerPane(
                                          board: _battle.p2,
                                          accent: _p2Accent,
                                          controls:
                                              '← → · ↓ · ↑ · 1 2 · 3',
                                          finished: _battle.phase ==
                                              BattlePhase.finished,
                                        ),
                                      ),
                                    ],
                                  );
                                }
                                return Column(
                                  children: [
                                    Expanded(
                                      child: _PlayerPane(
                                        board: _battle.p1,
                                        accent: _p1Accent,
                                        controls: 'A D S W · J K L',
                                        finished: _battle.phase ==
                                            BattlePhase.finished,
                                        compact: true,
                                      ),
                                    ),
                                    Expanded(
                                      child: _PlayerPane(
                                        board: _battle.p2,
                                        accent: _p2Accent,
                                        controls: '方向键 · 1 2 3',
                                        finished: _battle.phase ==
                                            BattlePhase.finished,
                                        compact: true,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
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
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.battle});

  final BattleController battle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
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
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ),
          TextButton(
            onPressed: battle.rematch,
            child: const Text('重开'),
          ),
        ],
      ),
    );
  }
}

class _PlayerPane extends StatelessWidget {
  const _PlayerPane({
    required this.board,
    required this.accent,
    required this.controls,
    required this.finished,
    this.compact = false,
  });

  final PlayerBoard board;
  final Color accent;
  final String controls;
  final bool finished;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                board.name,
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '消行 ${board.linesCleared} · 攻击 ${board.attackSent}'
                '${board.pendingGarbage > 0 ? ' · 待收 ${board.pendingGarbage}' : ''}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SideColumn(
                  title: '暂存',
                  accent: accent,
                  child: MiniPiece(type: board.hold, size: compact ? 40 : 52),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Center(
                    child: BoardView(
                      board: board,
                      accent: accent,
                      dimmed: finished && board.toppedOut,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _SideColumn(
                  title: '下一个',
                  accent: accent,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final t in board.nextQueue.take(compact ? 3 : 5))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: MiniPiece(type: t, size: compact ? 36 : 44),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!compact)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                controls,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 11,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SideColumn extends StatelessWidget {
  const _SideColumn({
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
      width: 64,
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              color: accent.withValues(alpha: 0.85),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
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
                  const SizedBox(height: 4),
                  Text(
                    '按 Enter 再来一局',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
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
