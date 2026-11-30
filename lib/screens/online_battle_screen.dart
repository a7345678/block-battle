import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/battle_controller.dart';
import '../game/player_board.dart';
import '../online/online_battle_controller.dart';
import '../online/online_session.dart';
import '../widgets/board_view.dart';
import '../widgets/item_inventory.dart';
import '../widgets/touch_controls.dart';

class OnlineBattleScreen extends StatefulWidget {
  const OnlineBattleScreen({super.key, required this.session});

  final OnlineSession session;

  @override
  State<OnlineBattleScreen> createState() => _OnlineBattleScreenState();
}

class _OnlineBattleScreenState extends State<OnlineBattleScreen> {
  late final OnlineBattleController _ctrl;
  final FocusNode _focus = FocusNode();

  static const _localAccent = Color(0xFF2EC4B6);
  static const _remoteAccent = Color(0xFFF4A261);

  @override
  void initState() {
    super.initState();
    _ctrl = OnlineBattleController(session: widget.session);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    widget.session.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.keyA || key == LogicalKeyboardKey.arrowLeft) {
      _ctrl.localLeft();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyD || key == LogicalKeyboardKey.arrowRight) {
      _ctrl.localRight();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyS || key == LogicalKeyboardKey.arrowDown) {
      _ctrl.localSoft();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyW || key == LogicalKeyboardKey.arrowUp) {
      _ctrl.localHard();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyE || key == LogicalKeyboardKey.shiftRight) {
      _ctrl.localRotate();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyL || key == LogicalKeyboardKey.digit3) {
      _ctrl.localHold();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
      _ctrl.localUseItem(0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) {
      _ctrl.localUseItem(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).maybePop();
      return KeyEventResult.handled;
    }
    if ((key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        _ctrl.phase == BattlePhase.finished) {
      _ctrl.rematch();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _reconnect() async {
    try {
      if (widget.session.role == OnlineRole.guest) {
        await widget.session.reconnect();
      } else {
        // Host: re-listen; peer still open with same room code.
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('房主请保持此页；请对手用同一房间号重连')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('重连失败: $e')),
      );
    }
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
              listenable: Listenable.merge([_ctrl, widget.session]),
              builder: (context, _) {
                final local = _ctrl.localBoard;
                final remote = _ctrl.remoteBoard;
                return Stack(
                  children: [
                    Column(
                      children: [
                        _TopBar(
                          room: widget.session.roomCode ?? '',
                          role: widget.session.role == OnlineRole.host
                              ? '房主'
                              : '加入',
                          status: widget.session.status,
                          localScore: local.score,
                          remoteScore: remote.score,
                          onHome: () => Navigator.of(context).maybePop(),
                          onReconnect: _reconnect,
                        ),
                        Expanded(
                          flex: 2,
                          child: _SpectateBoard(
                            board: remote,
                            accent: _remoteAccent,
                            label: widget.session.role == OnlineRole.host
                                ? '对手'
                                : '房主',
                          ),
                        ),
                        Expanded(
                          flex: 5,
                          child: _LocalPlayArea(
                            board: local,
                            accent: _localAccent,
                            finished: _ctrl.phase == BattlePhase.finished,
                            onLeft: _ctrl.localLeft,
                            onRight: _ctrl.localRight,
                            onSoft: _ctrl.localSoft,
                            onHard: _ctrl.localHard,
                            onRotate: _ctrl.localRotate,
                            onHold: _ctrl.localHold,
                            onUseItem: _ctrl.localUseItem,
                          ),
                        ),
                      ],
                    ),
                    if (!_ctrl.connected)
                      Positioned(
                        left: 12,
                        right: 12,
                        top: 56,
                        child: Material(
                          color: const Color(0xEE3D1F1F),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    '连接中断。可用同一房间号重连。',
                                    style: TextStyle(fontSize: 13),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _reconnect,
                                  child: const Text('重连'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (_ctrl.phase == BattlePhase.finished)
                      _ResultOverlay(
                        winnerName: _ctrl.winnerName ?? '',
                        localScore: local.score,
                        remoteScore: remote.score,
                        onRematch: _ctrl.rematch,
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

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.room,
    required this.role,
    required this.status,
    required this.localScore,
    required this.remoteScore,
    required this.onHome,
    required this.onReconnect,
  });

  final String room;
  final String role;
  final SessionStatus status;
  final int localScore;
  final int remoteScore;
  final VoidCallback onHome;
  final VoidCallback onReconnect;

  @override
  Widget build(BuildContext context) {
    final ok = status == SessionStatus.connected;
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      color: const Color(0xFF0C1220),
      child: Row(
        children: [
          IconButton(
            iconSize: 18,
            padding: EdgeInsets.zero,
            onPressed: onHome,
            icon: const Icon(Icons.close),
          ),
          Text(
            room,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: ok
                  ? const Color(0xFF1B4332)
                  : const Color(0xFF4A1942),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '$role · ${ok ? '已连' : status.name}',
              style: const TextStyle(fontSize: 10),
            ),
          ),
          const Spacer(),
          Text(
            '$localScore : $remoteScore',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ),
          if (!ok)
            TextButton(
              onPressed: onReconnect,
              child: const Text('重连', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

class _SpectateBoard extends StatelessWidget {
  const _SpectateBoard({
    required this.board,
    required this.accent,
    required this.label,
  });

  final PlayerBoard board;
  final Color accent;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '$label  分${board.score}  攻${board.attackSent}',
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          AspectRatio(
            aspectRatio: PlayerBoard.cols / PlayerBoard.rows,
            child: BoardView(board: board, accent: accent, dimmed: false),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _LocalPlayArea extends StatelessWidget {
  const _LocalPlayArea({
    required this.board,
    required this.accent,
    required this.finished,
    required this.onLeft,
    required this.onRight,
    required this.onSoft,
    required this.onHard,
    required this.onRotate,
    required this.onHold,
    required this.onUseItem,
  });

  final PlayerBoard board;
  final Color accent;
  final bool finished;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  final VoidCallback onSoft;
  final VoidCallback onHard;
  final VoidCallback onRotate;
  final VoidCallback onHold;
  final void Function(int) onUseItem;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: [
                SizedBox(
                  width: 40,
                  child: Column(
                    children: [
                      Text('N', style: TextStyle(color: accent, fontSize: 10)),
                      for (final t in board.nextQueue.take(2))
                        MiniPiece(type: t, size: 22),
                      const Spacer(),
                      BoardScoreLabel(score: board.score, accent: accent),
                    ],
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final byH = c.maxHeight * PlayerBoard.cols / PlayerBoard.rows;
                      final w = c.maxWidth < byH ? c.maxWidth : byH;
                      return Center(
                        child: SizedBox(
                          width: w,
                          height: w * PlayerBoard.rows / PlayerBoard.cols,
                          child: BoardView(
                            board: board,
                            accent: accent,
                            dimmed: finished && board.toppedOut,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Column(
                    children: [
                      Text('H', style: TextStyle(color: accent, fontSize: 10)),
                      Listener(
                        onPointerDown: (_) => onHold(),
                        child: MiniPiece(type: board.hold, size: 26),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ItemInventoryBar(board: board, accent: accent, onUse: onUseItem),
          const SizedBox(height: 4),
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

class _ResultOverlay extends StatelessWidget {
  const _ResultOverlay({
    required this.winnerName,
    required this.localScore,
    required this.remoteScore,
    required this.onRematch,
    required this.onHome,
  });

  final String winnerName;
  final int localScore;
  final int remoteScore;
  final VoidCallback onRematch;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black54,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Material(
            color: const Color(0xFF121A2A),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    winnerName == '平局' ? '平局' : '$winnerName 获胜',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('比分 $localScore : $remoteScore'),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: onRematch,
                    child: const Text('再来一局'),
                  ),
                  TextButton(onPressed: onHome, child: const Text('返回')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
