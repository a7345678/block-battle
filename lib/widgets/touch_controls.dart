import 'package:flutter/material.dart';

/// On-screen pad for one player.
///
/// Uses [Listener] + pointer IDs (not GestureArena taps) so **both players can
/// press at the same time** — each button reacts to its own pointer independently.
class TouchControls extends StatelessWidget {
  const TouchControls({
    super.key,
    required this.accent,
    required this.onLeft,
    required this.onRight,
    required this.onSoft,
    required this.onHard,
    required this.onRotateCw,
    required this.onRotateCcw,
    required this.onHold,
    this.compact = false,
  });

  final Color accent;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  final VoidCallback onSoft;
  final VoidCallback onHard;
  final VoidCallback onRotateCw;
  final VoidCallback onRotateCcw;
  final VoidCallback onHold;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final gap = compact ? 4.0 : 6.0;
    final size = compact ? 42.0 : 50.0;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PtrBtn(
                icon: Icons.rotate_left,
                label: '旋',
                accent: accent,
                size: size,
                onPress: onRotateCcw,
              ),
              SizedBox(width: gap),
              _PtrBtn(
                icon: Icons.keyboard_arrow_up,
                label: '硬',
                accent: accent,
                size: size,
                onPress: onHard,
              ),
              SizedBox(width: gap),
              _PtrBtn(
                icon: Icons.rotate_right,
                label: '旋',
                accent: accent,
                size: size,
                onPress: onRotateCw,
              ),
            ],
          ),
          SizedBox(height: gap),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PtrBtn(
                icon: Icons.keyboard_arrow_left,
                label: '左',
                accent: accent,
                size: size,
                onPress: onLeft,
              ),
              SizedBox(width: gap),
              _PtrBtn(
                icon: Icons.keyboard_arrow_down,
                label: '软',
                accent: accent,
                size: size,
                onPress: onSoft,
              ),
              SizedBox(width: gap),
              _PtrBtn(
                icon: Icons.keyboard_arrow_right,
                label: '右',
                accent: accent,
                size: size,
                onPress: onRight,
              ),
              SizedBox(width: gap),
              _PtrBtn(
                icon: Icons.swap_vert,
                label: '存',
                accent: accent,
                size: size,
                onPress: onHold,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Pointer-driven button: fires on [PointerDownEvent] so concurrent fingers
/// on different buttons do not wait on a single gesture arena winner.
class _PtrBtn extends StatefulWidget {
  const _PtrBtn({
    required this.icon,
    required this.label,
    required this.accent,
    required this.size,
    required this.onPress,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final double size;
  final VoidCallback onPress;

  @override
  State<_PtrBtn> createState() => _PtrBtnState();
}

class _PtrBtnState extends State<_PtrBtn> {
  int? _activePointer;

  @override
  Widget build(BuildContext context) {
    final pressed = _activePointer != null;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (_activePointer != null) return;
        _activePointer = event.pointer;
        setState(() {});
        widget.onPress();
      },
      onPointerUp: (event) {
        if (event.pointer == _activePointer) {
          _activePointer = null;
          setState(() {});
        }
      },
      onPointerCancel: (event) {
        if (event.pointer == _activePointer) {
          _activePointer = null;
          setState(() {});
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 60),
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: widget.accent.withValues(alpha: pressed ? 0.45 : 0.18),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: widget.accent.withValues(alpha: pressed ? 0.95 : 0.45),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              widget.icon,
              size: widget.size * 0.42,
              color: widget.accent,
            ),
            Text(
              widget.label,
              style: TextStyle(
                fontSize: widget.size * 0.2,
                color: Colors.white.withValues(alpha: 0.75),
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
