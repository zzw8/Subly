import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'liquid_glass.dart';
import 'tactile_press.dart';

sealed class LiquidMenuEntry<T> {
  const LiquidMenuEntry();
}

class LiquidMenuHeader<T> extends LiquidMenuEntry<T> {
  final String title;
  const LiquidMenuHeader(this.title);
}

class LiquidMenuDivider<T> extends LiquidMenuEntry<T> {
  const LiquidMenuDivider();
}

class LiquidMenuItem<T> extends LiquidMenuEntry<T> {
  final T value;
  final String label;
  final IconData? icon;
  final bool checked;
  final bool destructive;

  const LiquidMenuItem({
    required this.value,
    required this.label,
    this.icon,
    this.checked = false,
    this.destructive = false,
  });
}

/// Shows an authentic iOS 26 Liquid Glass pull-down menu anchored right
/// beneath (or beside) the widget associated with [anchorContext].
Future<T?> showLiquidGlassMenu<T>({
  required BuildContext anchorContext,
  required List<LiquidMenuEntry<T>> entries,
  double width = 224,
  double? maxHeight,
}) async {
  final renderBox = anchorContext.findRenderObject() as RenderBox?;
  final overlayBox =
      Overlay.of(anchorContext).context.findRenderObject() as RenderBox?;
  if (renderBox == null || overlayBox == null) return null;

  final buttonRect = Rect.fromPoints(
    renderBox.localToGlobal(Offset.zero, ancestor: overlayBox),
    renderBox.localToGlobal(
      renderBox.size.bottomRight(Offset.zero),
      ancestor: overlayBox,
    ),
  );
  final screenSize = overlayBox.size;
  final isDark = Theme.of(anchorContext).brightness == Brightness.dark;

  // Estimate height to avoid overflowing bottom
  double estHeight = 16;
  for (final e in entries) {
    if (e is LiquidMenuHeader<T>) {
      estHeight += 28;
    } else if (e is LiquidMenuDivider<T>) {
      estHeight += 9;
    } else if (e is LiquidMenuItem<T>) {
      estHeight += 42;
    }
  }
  final effectiveMaxHeight = maxHeight ?? (screenSize.height * 0.62);
  final menuHeight = estHeight.clamp(60.0, effectiveMaxHeight);

  double left = buttonRect.right - width;
  if (left < 12) left = 12;
  if (left + width > screenSize.width - 12) {
    left = screenSize.width - width - 12;
  }

  double top = buttonRect.bottom + 8;
  bool alignBottom = false;
  if (top + menuHeight > screenSize.height - 24) {
    final aboveTop = buttonRect.top - menuHeight - 8;
    if (aboveTop >= 24) {
      top = aboveTop;
      alignBottom = true;
    } else {
      top = (screenSize.height - menuHeight - 24).clamp(24.0, screenSize.height);
    }
  }

  final hasAnyCheck = entries.any((e) => e is LiquidMenuItem<T> && e.checked);

  return showGeneralDialog<T>(
    context: anchorContext,
    barrierDismissible: true,
    barrierLabel: '关闭菜单',
    barrierColor: Colors.black.withValues(alpha: 0.08),
    transitionDuration: const Duration(milliseconds: 210),
    pageBuilder: (dialogCtx, animation, secondaryAnimation) {
      return Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            width: width,
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: effectiveMaxHeight),
                child: LiquidGlassContainer(
                  borderRadius: 20,
                  blurSigma: 32,
                  tintAlpha: isDark ? 0.68 : 0.72,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: entries.map((entry) {
                        if (entry is LiquidMenuHeader<T>) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                            child: Text(
                              entry.title,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? const Color(0xFF98989D)
                                    : const Color(0xFF6C6C70),
                              ),
                            ),
                          );
                        }
                        if (entry is LiquidMenuDivider<T>) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Container(
                              height: 0.5,
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.14)
                                  : Colors.black.withValues(alpha: 0.08),
                            ),
                          );
                        }
                        final item = entry as LiquidMenuItem<T>;
                        final textColor = item.destructive
                            ? AppTheme.dangerColor
                            : (isDark ? Colors.white : const Color(0xFF1C1C1E));
                        return TactilePress(
                          pressedScale: 0.96,
                          pressedOpacity: 0.80,
                          onTap: () => Navigator.of(dialogCtx).pop(item.value),
                          child: Container(
                            height: 42,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            color: item.checked
                                ? AppTheme.iosBlue.withValues(
                                    alpha: isDark ? 0.16 : 0.08,
                                  )
                                : Colors.transparent,
                            child: Row(
                              children: [
                                if (hasAnyCheck)
                                  SizedBox(
                                    width: 22,
                                    child: item.checked
                                        ? const Icon(
                                            CupertinoIcons.checkmark_alt,
                                            size: 16,
                                            color: AppTheme.iosBlue,
                                          )
                                        : null,
                                  ),
                                Expanded(
                                  child: Text(
                                    item.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: item.checked
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                                if (item.icon != null) ...[
                                  const SizedBox(width: 8),
                                  Icon(
                                    item.icon,
                                    size: 16,
                                    color: item.destructive
                                        ? AppTheme.dangerColor
                                        : (item.checked
                                            ? AppTheme.iosBlue
                                            : (isDark
                                                ? Colors.white70
                                                : const Color(0xFF48484A))),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.90, end: 1.0).animate(curved),
          alignment: alignBottom ? Alignment.bottomRight : Alignment.topRight,
          child: child,
        ),
      );
    },
  );
}
