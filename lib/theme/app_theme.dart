import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class CardSkin {
  final String id;
  final String name;
  final Color startColor;
  final Color endColor;
  final Color textColor;
  final Color subTextColor;
  final Color badgeBgColor;
  final Color badgeTextColor;
  final Color borderColor;
  final bool isLight;

  const CardSkin({
    required this.id,
    required this.name,
    required this.startColor,
    required this.endColor,
    required this.textColor,
    required this.subTextColor,
    required this.badgeBgColor,
    required this.badgeTextColor,
    required this.borderColor,
    this.isLight = false,
  });

  LinearGradient get gradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [startColor, endColor],
      );
}

class WalletCover {
  final String id;
  final String name;
  final Color startColor;
  final Color endColor;
  final Color accentColor;
  final Color textColor;
  final String styleTag;

  const WalletCover({
    required this.id,
    required this.name,
    required this.startColor,
    required this.endColor,
    required this.accentColor,
    required this.textColor,
    required this.styleTag,
  });

  LinearGradient get gradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [startColor, endColor],
      );
}

class AppTheme {
  static const Color bgLight = Color(0xFFF2F2F7);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color borderLight = Color(0xFFE5E5EA);
  static const Color textPrimaryLight = Color(0xFF000000);
  static const Color textSecondaryLight = Color(0xFF8E8E93);

  static const Color bgDark = Color(0xFF000000);
  static const Color surfaceDark = Color(0xFF1C1C1E);
  static const Color borderDark = Color(0xFF2C2C2E);
  static const Color textPrimaryDark = Color(0xFFFFFFFF);
  static const Color textSecondaryDark = Color(0xFF8E8E93);

  static const Color iosBlue = Color(0xFF007AFF);
  static const Color iosGreen = Color(0xFF34C759);

  static const Color heroDarkStart = Color(0xFF181A18);
  static const Color heroDarkEnd = Color(0xFF232623);
  static const Color limeAccent = Color(0xFFC8E64A);
  static const Color dangerColor = Color(0xFFEF4444);
  static const Color warningColor = Color(0xFFF59E0B);
  static const Color successColor = Color(0xFF10B981);

  static const List<CardSkin> cardSkins = [
    CardSkin(
      id: 'alabaster',
      name: '瓷白卡片',
      startColor: Color(0xFFFBFBFC),
      endColor: Color(0xFFEFF1F5),
      textColor: Color(0xFF111315),
      subTextColor: Color(0xFF6B7280),
      badgeBgColor: Color(0xFF111315),
      badgeTextColor: Color(0xFFFFFFFF),
      borderColor: Color(0xFFE2E5EC),
      isLight: true,
    ),
    CardSkin(
      id: 'terracotta',
      name: '陶土橙',
      startColor: Color(0xFFE58A58),
      endColor: Color(0xFFCD6D3B),
      textColor: Color(0xFF231107),
      subTextColor: Color(0xFF4A2511),
      badgeBgColor: Color(0xFF231107),
      badgeTextColor: Color(0xFFFFF7ED),
      borderColor: Color(0xFFEC9B6E),
      isLight: true,
    ),
    CardSkin(
      id: 'amethyst',
      name: '紫晶石',
      startColor: Color(0xFF7B49D2),
      endColor: Color(0xFF5D2EB8),
      textColor: Color(0xFFFFFFFF),
      subTextColor: Color(0xFFE9D8FD),
      badgeBgColor: Color(0xFFFFFFFF),
      badgeTextColor: Color(0xFF4C1D95),
      borderColor: Color(0xFF9062E2),
    ),
    CardSkin(
      id: 'cobalt',
      name: '钴蓝卡',
      startColor: Color(0xFF2374E1),
      endColor: Color(0xFF1254B5),
      textColor: Color(0xFFFFFFFF),
      subTextColor: Color(0xFFDBEAFE),
      badgeBgColor: Color(0xFFFFFFFF),
      badgeTextColor: Color(0xFF1E3A8A),
      borderColor: Color(0xFF498FEF),
    ),
    CardSkin(
      id: 'obsidian',
      name: '曜石黑',
      startColor: Color(0xFF202327),
      endColor: Color(0xFF111315),
      textColor: Color(0xFFFFFFFF),
      subTextColor: Color(0xFFA1A1AA),
      badgeBgColor: Color(0xFFC8E64A),
      badgeTextColor: Color(0xFF111315),
      borderColor: Color(0xFF33373E),
    ),
    CardSkin(
      id: 'emerald',
      name: '祖母绿',
      startColor: Color(0xFF10B981),
      endColor: Color(0xFF047857),
      textColor: Color(0xFFFFFFFF),
      subTextColor: Color(0xFFD1FAE5),
      badgeBgColor: Color(0xFFFFFFFF),
      badgeTextColor: Color(0xFF064E3B),
      borderColor: Color(0xFF34D399),
    ),
    CardSkin(
      id: 'crimson',
      name: '绯红绒',
      startColor: Color(0xFFE11D48),
      endColor: Color(0xFF9F1239),
      textColor: Color(0xFFFFFFFF),
      subTextColor: Color(0xFFFFE4E6),
      badgeBgColor: Color(0xFFFFFFFF),
      badgeTextColor: Color(0xFF881337),
      borderColor: Color(0xFFFB7185),
    ),
    CardSkin(
      id: 'amber',
      name: '琥珀金',
      startColor: Color(0xFFF7C95B),
      endColor: Color(0xFFE0A326),
      textColor: Color(0xFF241802),
      subTextColor: Color(0xFF543908),
      badgeBgColor: Color(0xFF241802),
      badgeTextColor: Color(0xFFFEF3C7),
      borderColor: Color(0xFFFBD87E),
      isLight: true,
    ),
    CardSkin(
      id: 'rose',
      name: '暮樱粉',
      startColor: Color(0xFFF6C8D6),
      endColor: Color(0xFFE69DB4),
      textColor: Color(0xFF3B1020),
      subTextColor: Color(0xFF6E2942),
      badgeBgColor: Color(0xFF3B1020),
      badgeTextColor: Color(0xFFFFF1F2),
      borderColor: Color(0xFFFAD8E2),
      isLight: true,
    ),
    CardSkin(
      id: 'slate',
      name: '星岩灰',
      startColor: Color(0xFF526071),
      endColor: Color(0xFF334155),
      textColor: Color(0xFFFFFFFF),
      subTextColor: Color(0xFFCBD5E1),
      badgeBgColor: Color(0xFFFFFFFF),
      badgeTextColor: Color(0xFF1E293B),
      borderColor: Color(0xFF6B7B8F),
    ),
  ];

  static CardSkin getSkin(String id) {
    return cardSkins.firstWhere(
      (s) => s.id == id,
      orElse: () => cardSkins.first,
    );
  }

  static const List<WalletCover> walletCovers = [
    WalletCover(
      id: 'mist_blue',
      name: '雾蓝折叠夹',
      startColor: Color(0xFF7B9AB8),
      endColor: Color(0xFF527292),
      accentColor: Color(0xFFD6E4F0),
      textColor: Color(0xFFFFFFFF),
      styleTag: '折叠卡扣',
    ),
    WalletCover(
      id: 'obsidian_buckle',
      name: '曜石黑搭扣夹',
      startColor: Color(0xFF272A2E),
      endColor: Color(0xFF141618),
      accentColor: Color(0xFFC8E64A),
      textColor: Color(0xFFFFFFFF),
      styleTag: '荔枝纹皮',
    ),
    WalletCover(
      id: 'sage_weave',
      name: '鼠尾草编织夹',
      startColor: Color(0xFF7E9A84),
      endColor: Color(0xFF56735D),
      accentColor: Color(0xFFE2EFE5),
      textColor: Color(0xFFFFFFFF),
      styleTag: '斜纹编织',
    ),
    WalletCover(
      id: 'cognac_brown',
      name: '干邑棕零钱夹',
      startColor: Color(0xFFA4643E),
      endColor: Color(0xFF7A4424),
      accentColor: Color(0xFFF5DFD0),
      textColor: Color(0xFFFFFFFF),
      styleTag: '植鞣牛皮',
    ),
    WalletCover(
      id: 'burgundy_envelope',
      name: '酒红信封夹',
      startColor: Color(0xFF8C2D42),
      endColor: Color(0xFF5D1827),
      accentColor: Color(0xFFFCE7EC),
      textColor: Color(0xFFFFFFFF),
      styleTag: '信封封口',
    ),
    WalletCover(
      id: 'indigo_dye',
      name: '靛蓝云染',
      startColor: Color(0xFF394D8F),
      endColor: Color(0xFF212E61),
      accentColor: Color(0xFFDBEAFE),
      textColor: Color(0xFFFFFFFF),
      styleTag: '手工云染',
    ),
  ];

  static WalletCover getWalletCover(String id) {
    return walletCovers.firstWhere(
      (c) => c.id == id,
      orElse: () => walletCovers.first,
    );
  }

  static ThemeData lightTheme() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      platform: TargetPlatform.iOS,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.black.withValues(alpha: 0.04),
      scaffoldBackgroundColor: bgLight,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
        },
      ),
      colorScheme: ColorScheme.fromSeed(
        seedColor: iosBlue,
        brightness: Brightness.light,
        surface: surfaceLight,
      ),
      cardColor: surfaceLight,
      dividerColor: borderLight,
      dividerTheme: const DividerThemeData(thickness: 0.5, space: 0.5),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceLight,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surfaceLight.withValues(alpha: 0.96),
        elevation: 10,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: bgLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: textPrimaryLight,
        centerTitle: true,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: textPrimaryLight,
        displayColor: textPrimaryLight,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static ThemeData darkTheme() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      platform: TargetPlatform.iOS,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.white.withValues(alpha: 0.06),
      scaffoldBackgroundColor: bgDark,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
        },
      ),
      colorScheme: ColorScheme.fromSeed(
        seedColor: iosBlue,
        brightness: Brightness.dark,
        surface: surfaceDark,
      ),
      cardColor: surfaceDark,
      dividerColor: borderDark,
      dividerTheme: const DividerThemeData(thickness: 0.5, space: 0.5),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surfaceDark.withValues(alpha: 0.96),
        elevation: 12,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF141416),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: textPrimaryDark,
        centerTitle: true,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: textPrimaryDark,
        displayColor: textPrimaryDark,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static List<BoxShadow> softShadow(bool isDark) {
    if (isDark) {
      return [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.35),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ];
    }
    return [
      BoxShadow(
        color: const Color(0xFF0F172A).withValues(alpha: 0.05),
        blurRadius: 16,
        offset: const Offset(0, 6),
      ),
    ];
  }
}
