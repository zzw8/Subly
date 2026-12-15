import 'dart:ui';
import 'package:flutter/material.dart';

import 'tactile_press.dart';

/// iOS 26 Liquid Glass container with translucent backdrop blur,
/// top specular lens highlight, and diagonal refractive rim border.
class LiquidGlassContainer extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final double blurSigma;
  final double? tintAlpha;
  final VoidCallback? onTap;

  const LiquidGlassContainer({
    super.key,
    required this.child,
    this.borderRadius = 26,
    this.padding,
    this.width,
    this.height,
    this.blurSigma = 28,
    this.tintAlpha,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);
    final baseAlpha = tintAlpha ?? (isDark ? 0.46 : 0.44);
    final baseColor = isDark
        ? const Color(0xFF1C1C1E).withValues(alpha: baseAlpha)
        : Colors.white.withValues(alpha: baseAlpha);

    Widget content = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.09),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: isDark ? 0.04 : 0.25),
            blurRadius: 6,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: CustomPaint(
            foregroundPainter: _LiquidRimPainter(
              borderRadius: borderRadius,
              isDark: isDark,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: baseColor,
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.42, 1.0],
                  colors: isDark
                      ? [
                          Colors.white.withValues(alpha: 0.14),
                          Colors.white.withValues(alpha: 0.02),
                          Colors.black.withValues(alpha: 0.18),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.56),
                          Colors.white.withValues(alpha: 0.12),
                          Colors.white.withValues(alpha: 0.22),
                        ],
                ),
              ),
              child: padding != null
                  ? Padding(padding: padding!, child: child)
                  : child,
            ),
          ),
        ),
      ),
    );

    if (onTap != null) {
      content = TactilePress(
        onTap: onTap,
        pressedScale: 0.94,
        pressedOpacity: 0.88,
        child: content,
      );
    }
    return content;
  }
}

class LiquidGlassCircle extends StatelessWidget {
  final Widget child;
  final double size;
  final VoidCallback? onTap;

  const LiquidGlassCircle({
    super.key,
    required this.child,
    this.size = 38,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlassContainer(
      width: size,
      height: size,
      borderRadius: size / 2,
      blurSigma: 24,
      onTap: onTap,
      child: Center(child: child),
    );
  }
}

class _LiquidRimPainter extends CustomPainter {
  final double borderRadius;
  final bool isDark;

  _LiquidRimPainter({required this.borderRadius, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.6),
      Radius.circular(borderRadius),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.48, 1.0],
        colors: isDark
            ? [
                Colors.white.withValues(alpha: 0.36),
                Colors.white.withValues(alpha: 0.08),
                Colors.white.withValues(alpha: 0.22),
              ]
            : [
                Colors.white.withValues(alpha: 0.92),
                Colors.white.withValues(alpha: 0.28),
                Colors.white.withValues(alpha: 0.65),
              ],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _LiquidRimPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius || oldDelegate.isDark != isDark;
}
