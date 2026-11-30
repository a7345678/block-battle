import 'package:flutter/material.dart';

/// Edge pad matching the mobile prototype:
/// ←  →  旋  软降  硬降
///
/// [axis] is horizontal under the board (portrait) or vertical on the outer
/// edge (landscape side-by-side).
///
/// Uses [Listener] pointer-down (not GestureArena) so both players can press
/// at the same time.
class TouchControls extends StatelessWidget {
  const TouchControls({
    super.key,
    required this.accent,
    required this.onLeft,
    required this.onRight,
    required this.onSoft,
    required this.onHard,
    required this.onRotate,
    this.compact = false,
    this.rotateLocked = false,
    this.axis = Axis.horizontal,
  });

  final Color accent;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  final VoidCallback onSoft;
  final VoidCallback onHard;
  final VoidCallback onRotate;
  final bool compact;
  final bool rotateLocked;
  final Axis axis;

  @override
  Widget build(BuildContext context) {
    // Dense pads free board space on phone.
    final gap = compact ? 3.0 : 8.0;
    final size = compact
        ? (axis == Axis.vertical ? 34.0 : 36.0)
        : 54.0;
    final buttons = <Widget>[
      _PtrBtn(
        icon: Icons.chevron_left,
        accent: accent,
        size: size,
        onPress: onLeft,
      ),
      _PtrBtn(
        icon: Icons.chevron_right,
        accent: accent,
        size: size,
        onPress: onRight,
      ),
      _PtrBtn(
        icon: Icons.rotate_right,
        accent: rotateLocked ? Colors.white38 : accent,
        size: size,
        onPress: onRotate,
        disabled: rotateLocked,
      ),
      _PtrBtn(
        icon: Icons.keyboard_arrow_down,
        accent: accent,
        size: size,
        onPress: onSoft,
      ),
      _PtrBtn(
        icon: Icons.keyboard_double_arrow_down,
        accent: accent,
        size: size,
        onPress: onHard,
      ),
    ];

    final spaced = <Widget>[];
    for (var i = 0; i < buttons.length; i++) {
      if (i > 0) {
        spaced.add(
          axis == Axis.horizontal
              ? SizedBox(width: gap)
              : SizedBox(height: gap),
        );
      }
      spaced.add(buttons[i]);
    }

    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: compact && axis == Axis.horizontal ? 1 : 0,
        horizontal: compact && axis == Axis.vertical ? 1 : 0,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: axis == Axis.horizontal
            ? Row(mainAxisSize: MainAxisSize.min, children: spaced)
            : Column(mainAxisSize: MainAxisSize.min, children: spaced),
      ),
    );
  }
}

class _PtrBtn extends StatefulWidget {
  const _PtrBtn({
    required this.icon,
    required this.accent,
    required this.size,
    required this.onPress,
    this.disabled = false,
  });

  final IconData icon;
  final Color accent;
  final double size;
  final VoidCallback onPress;
  final bool disabled;

  @override
  State<_PtrBtn> createState() => _PtrBtnState();
}

class _PtrBtnState extends State<_PtrBtn> {
  int? _activePointer;

  @override
  Widget build(BuildContext context) {
    final pressed = _activePointer != null;
    final disabled = widget.disabled;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (disabled) return;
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
          color: Colors.white.withValues(
            alpha: disabled ? 0.04 : (pressed ? 0.22 : 0.08),
          ),
          borderRadius: BorderRadius.circular(widget.size > 40 ? 10 : 7),
          border: Border.all(
            color: widget.accent.withValues(
              alpha: disabled ? 0.25 : (pressed ? 0.95 : 0.55),
            ),
            width: 1.1,
          ),
        ),
        child: Icon(
          widget.icon,
          size: widget.size * 0.52,
          color: Colors.white.withValues(alpha: disabled ? 0.28 : 0.92),
        ),
      ),
    );
  }
}
