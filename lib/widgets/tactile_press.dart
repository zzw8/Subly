import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Provides iOS-style tactile press feedback: smooth spring scale-down,
/// gentle opacity dim, and optional haptic feedback on tap down.
class TactilePress extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final double pressedOpacity;
  final bool useLightImpact;
  final HitTestBehavior behavior;

  const TactilePress({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.96,
    this.pressedOpacity = 0.86,
    this.useLightImpact = false,
    this.behavior = HitTestBehavior.opaque,
  });

  @override
  State<TactilePress> createState() => _TactilePressState();
}

class _TactilePressState extends State<TactilePress> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed == value) return;
    setState(() => _isPressed = value);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;

    return GestureDetector(
      behavior: widget.behavior,
      onTapDown: (_) {
        _setPressed(true);
        if (widget.useLightImpact) {
          HapticFeedback.lightImpact();
        } else {
          HapticFeedback.selectionClick();
        }
      },
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? widget.pressedScale : 1.0,
        duration: Duration(milliseconds: _isPressed ? 90 : 180),
        curve: _isPressed ? Curves.easeOutCubic : Curves.easeOutBack,
        child: AnimatedOpacity(
          opacity: _isPressed ? widget.pressedOpacity : 1.0,
          duration: Duration(milliseconds: _isPressed ? 90 : 160),
          child: widget.child,
        ),
      ),
    );
  }
}
