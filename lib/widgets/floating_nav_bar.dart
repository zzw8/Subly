import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../l10n/app_l10n.dart';
import 'liquid_glass.dart';
import 'tactile_press.dart';

class FloatingNavItem {
  final String labelZhHans;
  final String labelZhHant;
  final String labelEn;
  final IconData icon;
  final IconData activeIcon;

  const FloatingNavItem({
    required this.labelZhHans,
    required this.labelZhHant,
    required this.labelEn,
    required this.icon,
    required this.activeIcon,
  });
}

class FloatingNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const FloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const List<FloatingNavItem> items = [
    FloatingNavItem(
      labelZhHans: '卡包',
      labelZhHant: '卡包',
      labelEn: 'Wallet',
      icon: CupertinoIcons.creditcard,
      activeIcon: CupertinoIcons.creditcard_fill,
    ),
    FloatingNavItem(
      labelZhHans: '概览',
      labelZhHant: '總覽',
      labelEn: 'Overview',
      icon: CupertinoIcons.doc_text,
      activeIcon: CupertinoIcons.doc_text_fill,
    ),
    FloatingNavItem(
      labelZhHans: '日历',
      labelZhHant: '日曆',
      labelEn: 'Calendar',
      icon: CupertinoIcons.calendar,
      activeIcon: CupertinoIcons.calendar_today,
    ),
    FloatingNavItem(
      labelZhHans: '统计',
      labelZhHant: '統計',
      labelEn: 'Stats',
      icon: CupertinoIcons.chart_bar_alt_fill,
      activeIcon: CupertinoIcons.chart_bar_alt_fill,
    ),
    FloatingNavItem(
      labelZhHans: '设置',
      labelZhHant: '設定',
      labelEn: 'Settings',
      icon: CupertinoIcons.slider_horizontal_3,
      activeIcon: CupertinoIcons.slider_horizontal_3,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor =
        isDark ? Colors.white : const Color(0xFF007AFF);
    final inactiveColor =
        isDark ? const Color(0xFF8E8E93) : const Color(0xFF3C3C43).withValues(alpha: 0.72);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: LiquidGlassContainer(
          height: 66,
          borderRadius: 34,
          blurSigma: 30,
          tintAlpha: isDark ? 0.44 : 0.36,
          padding: const EdgeInsets.all(5),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tabWidth = constraints.maxWidth / items.length;
              return Stack(
                children: [
                  // Sliding Liquid Glass Lens Pill
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    left: currentIndex * tabWidth,
                    top: 0,
                    bottom: 0,
                    width: tabWidth,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: isDark
                              ? [
                                  Colors.white.withValues(alpha: 0.22),
                                  Colors.white.withValues(alpha: 0.10),
                                ]
                              : [
                                  Colors.white.withValues(alpha: 0.88),
                                  Colors.white.withValues(alpha: 0.62),
                                ],
                        ),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.26)
                              : Colors.white.withValues(alpha: 0.95),
                          width: 0.9,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black
                                .withValues(alpha: isDark ? 0.30 : 0.08),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Tab Icons & Labels
                  Row(
                    children: List.generate(items.length, (i) {
                      final item = items[i];
                      final selected = i == currentIndex;
                      return Expanded(
                        child: TactilePress(
                          pressedScale: 0.92,
                          pressedOpacity: 0.82,
                          onTap: () => onTap(i),
                          child: AnimatedScale(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutBack,
                            scale: selected ? 1.04 : 0.98,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  selected ? item.activeIcon : item.icon,
                                  size: 21,
                                  color: selected ? activeColor : inactiveColor,
                                ),
                                const SizedBox(height: 2),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      l10n.t(
                                        item.labelZhHans,
                                        item.labelZhHant,
                                        item.labelEn,
                                      ),
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        letterSpacing: -0.1,
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: selected
                                            ? activeColor
                                            : inactiveColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
