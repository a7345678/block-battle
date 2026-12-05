import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/player_board.dart';
import 'board_view.dart';
import 'game_icon.dart';
import 'item_inventory.dart';
import 'touch_controls.dart';

class PlayerBattlePane extends StatelessWidget {
  const PlayerBattlePane({
    super.key,
    required this.board,
    required this.accent,
    required this.onLeft,
    required this.onRight,
    required this.onSoft,
    required this.onHard,
    required this.onRotate,
    required this.onHold,
    this.onUseItem,
    this.onPower,
    required this.finished,
    this.alignment = Alignment.center,
    this.expandPortraitBoard = false,
  });

  final PlayerBoard board;
  final Color accent;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  final VoidCallback onSoft;
  final VoidCallback onHard;
  final VoidCallback onRotate;
  final VoidCallback onHold;
  final void Function(int slot)? onUseItem;
  final void Function(bool defense)? onPower;
  final bool finished;
  final Alignment alignment;
  final bool expandPortraitBoard;

  static const double _sideW = 46;

  Widget _nextPiece() => _SideBox(
    width: _sideW,
    title: '下一个',
    accent: accent,
    child: _NextPieces(board: board, accent: accent),
  );

  Widget _heldPiece() => _SideBox(
    width: _sideW,
    title: '暂存',
    accent: accent,
    onTap: onHold,
    child: MiniPiece(type: board.hold, size: 26, accent: accent),
  );

  Widget _controls(
    ControlGroup group,
    Size size,
    double gap, {
    double? groupGap,
  }) => TouchControls(
    accent: accent,
    group: group,
    buttonSize: size,
    gap: gap,
    groupGap: groupGap,
    rotateLocked: board.isRotateLocked,
    onLeft: onLeft,
    onRight: onRight,
    onSoft: onSoft,
    onHard: onHard,
    onRotate: onRotate,
  );

  Widget _battleBoard() =>
      _BattleBoard(board: board, accent: accent, finished: finished);

  Widget _portraitLayout(double width) {
    const gap = 7.0;
    const groupGap = 18.0;
    final buttonWidth = math.min(100.0, (width - 3 * gap - groupGap) / 5);
    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 90, child: _nextPiece()),
              Expanded(child: Center(child: _battleBoard())),
              SizedBox(height: 55, child: _heldPiece()),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _controls(
          ControlGroup.all,
          Size(buttonWidth, 76),
          gap,
          groupGap: groupGap,
        ),
      ],
    );
  }

  Widget _rail(
    Widget preview,
    ControlGroup group,
    int slot,
    double width,
    double height,
  ) {
    final isMovement = group == ControlGroup.movement;
    final previewHeight = isMovement
        ? math.min(108.0, height * .27)
        : math.min(48.0, height * .14);
    final itemSize = onUseItem == null
        ? 0.0
        : math.min(44.0, math.min(width, height * .13));
    final powerHeight = onPower != null && isMovement
        ? math.min(44.0, height * .15)
        : 0.0;
    final sectionGap = math.min(10.0, height * .03);
    final buttonGap = isMovement
        ? math.min(10.0, width * .10)
        : math.min(10.0, height * .035);
    final controlsHeight =
        height - previewHeight - itemSize - powerHeight - 2 * sectionGap;
    final buttonSize = isMovement
        ? Size((width - buttonGap) / 2, math.min(96.0, controlsHeight))
        : Size(width, math.min(88.0, (controlsHeight - 2 * buttonGap) / 3));

    return SizedBox(
      width: width,
      child: Column(
        children: [
          SizedBox(
            height: previewHeight,
            child: Align(
              alignment: Alignment.topCenter,
              child: FittedBox(fit: BoxFit.scaleDown, child: preview),
            ),
          ),
          SizedBox(height: sectionGap),
          const Spacer(),
          if (onUseItem case final useItem?)
            SizedBox.square(
              dimension: itemSize,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: InventorySlotButton(
                  board: board,
                  index: slot,
                  accent: accent,
                  onUse: useItem,
                ),
              ),
            ),
          if (powerHeight > 0)
            SizedBox(
              width: width,
              height: powerHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _powerButton(false)),
                  const SizedBox(width: 3),
                  Expanded(child: _powerButton(true)),
                ],
              ),
            ),
          SizedBox(height: sectionGap),
          _controls(group, buttonSize, buttonGap),
        ],
      ),
    );
  }

  Widget _powerButton(bool defense) => FilledButton.tonal(
    onPressed:
        !finished &&
            board.energy >= PlayerBoard.powerCost &&
            (!defense || board.shieldCharges == 0)
        ? () => onPower!(defense)
        : null,
    style: FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      minimumSize: Size.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: accent.withValues(alpha: .23),
      foregroundColor: accent,
    ),
    child: FittedBox(fit: BoxFit.scaleDown, child: Text(defense ? '防守' : '进攻')),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(2),
      child: LayoutBuilder(
        builder: (context, space) {
          final height = space.maxHeight;
          if (expandPortraitBoard && height > space.maxWidth) {
            return _portraitLayout(space.maxWidth);
          }
          final boardWidthForHeight =
              height * PlayerBoard.cols / PlayerBoard.rows;
          final railGap = math.min(4.0, space.maxWidth * .025);
          final widthForContent = space.maxWidth - 2 * railGap;
          // Grow the controls into spare width, and reserve room for touch
          // targets even when the board would otherwise fill the pane.
          final minimumRails = widthForContent >= 370 && height >= 345
              ? 175.0
              : 180.0;
          final railsWidth = math.min(
            math.min(216.0, widthForContent * .64),
            math.max(minimumRails, widthForContent - boardWidthForHeight),
          );
          final actionWidth = railsWidth * .35;
          final movementWidth = railsWidth - actionWidth;
          final boardWidth = math.min(
            widthForContent - railsWidth,
            boardWidthForHeight,
          );

          return Align(
            alignment: alignment,
            child: SizedBox(
              width: boardWidth + railsWidth + 2 * railGap,
              height: height,
              child: Row(
                children: [
                  _rail(
                    _nextPiece(),
                    ControlGroup.movement,
                    0,
                    movementWidth,
                    height,
                  ),
                  SizedBox(width: railGap),
                  Flexible(child: _battleBoard()),
                  SizedBox(width: railGap),
                  _rail(
                    _heldPiece(),
                    ControlGroup.actions,
                    1,
                    actionWidth,
                    height,
                  ),
                ],
              ),
            ),
          );
        },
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
        mainAxisSize: MainAxisSize.min,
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
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topCenter,
              child: child,
            ),
          ),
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

class _NextPieces extends StatelessWidget {
  const _NextPieces({required this.board, required this.accent});

  final PlayerBoard board;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MiniPiece(type: board.nextQueue.first, size: 25, accent: accent),
        const SizedBox(height: 2),
        Semantics(
          container: true,
          label: '能量 ${board.energy}/${PlayerBoard.maxEnergy}',
          child: SizedBox(
            width: 36,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: board.energy / PlayerBoard.maxEnergy,
                  minHeight: 4,
                  backgroundColor: const Color(0xFF283346),
                  color: accent,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        BoardScoreLabel(score: board.score, accent: accent),
        if (board.hasDoubleActive)
          Text(
            '×2',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        if (board.pierceArmed)
          GameIcon(GameSymbol.pierce, size: 11, color: accent),
        if (board.shieldCharges > 0)
          Text(
            '盾${board.shieldCharges}',
            style: const TextStyle(fontSize: 8, color: Colors.white54),
          ),
      ],
    );
  }
}

class _BattleBoard extends StatelessWidget {
  const _BattleBoard({
    required this.board,
    required this.accent,
    required this.finished,
  });

  final PlayerBoard board;
  final Color accent;
  final bool finished;

  @override
  Widget build(BuildContext context) {
    final overflowScore = board.itemFeedback?.overflowScore ?? 0;
    return AspectRatio(
      aspectRatio: PlayerBoard.cols / PlayerBoard.rows,
      child: Stack(
        fit: StackFit.expand,
        children: [
          BoardView(
            board: board,
            accent: accent,
            dimmed: finished && board.toppedOut,
          ),
          Positioned(
            left: 3,
            top: 2,
            child: Text(
              board.name,
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w700,
                fontSize: 9,
                shadows: const [Shadow(color: Colors.black87, blurRadius: 3)],
              ),
            ),
          ),
          if (overflowScore > 0)
            Positioned(
              right: 4,
              top: 4,
              child: Text(
                '+$overflowScore',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: accent,
                  shadows: const [Shadow(color: Colors.black87, blurRadius: 3)],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
