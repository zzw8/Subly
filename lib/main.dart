import 'dart:async' show unawaited;
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'l10n/app_l10n.dart';
import 'providers/app_store.dart';
import 'screens/home_shell.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore(notifications: NotificationService.instance);
  await store.preloadPreferences();
  unawaited(NotificationService.instance.init().then((_) => store.load()));
  runApp(CardNestApp(store: store));
}

class CardNestApp extends StatelessWidget {
  final AppStore store;

  const CardNestApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppStore>.value(
      value: store,
      child: Consumer<AppStore>(
        builder: (context, appStore, _) {
          return MaterialApp(
            onGenerateTitle: (ctx) =>
                AppL10n.of(ctx).t('订记 Subly', '訂記 Subly', 'Subly'),
            debugShowCheckedModeBanner: false,
            scrollBehavior: const MaterialScrollBehavior().copyWith(
              dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
                PointerDeviceKind.stylus,
              },
            ),
            themeMode: appStore.themeMode,
            theme: AppTheme.lightTheme(),
            darkTheme: AppTheme.darkTheme(),
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [
              Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
              Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
              Locale('zh', 'CN'),
              Locale('zh', 'TW'),
              Locale('zh', 'HK'),
              Locale('en', 'US'),
              Locale('en'),
            ],
            locale: appStore.resolvedLocale,
            builder: (context, child) {
              if (child == null) return const SizedBox.shrink();
              return _WebPhoneFrameWrapper(child: child);
            },
            home: const HomeShell(),
          );
        },
      ),
    );
  }
}

/// Wraps the app in an authentic iPhone Dynamic Island preview frame on wide Web screens.
/// Renders completely full-screen on Android devices.
class _WebPhoneFrameWrapper extends StatelessWidget {
  final Widget child;

  const _WebPhoneFrameWrapper({required this.child});

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return child;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= 500) {
          return child;
        }
        final frameHeight = math.min(860.0, constraints.maxHeight - 28);
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final statusColor = isDark ? Colors.white : Colors.black;

        return Container(
          color: isDark ? const Color(0xFF060708) : const Color(0xFFE5E8EF),
          alignment: Alignment.center,
          child: Container(
            width: 412,
            height: frameHeight,
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(48),
              border: Border.all(
                color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFF1C1C1E),
                width: 7,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.24),
                  blurRadius: 46,
                  offset: const Offset(0, 20),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(41),
              child: Stack(
                children: [
                  MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      size: Size(398, frameHeight - 14),
                      padding: const EdgeInsets.only(top: 44, bottom: 16),
                    ),
                    child: child,
                  ),
                  // Authentic iOS Status Bar + Dynamic Island (Web preview only)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 44,
                    child: IgnorePointer(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Row(
                          children: [
                            Text(
                              '09:41',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                                letterSpacing: -0.2,
                                decoration: TextDecoration.none,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              width: 108,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Colors.black,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 10),
                              child: Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF182032),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    width: 1,
                                  ),
                                ),
                              ),
                            ),
                            const Spacer(),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(CupertinoIcons.antenna_radiowaves_left_right,
                                    size: 13, color: statusColor),
                                const SizedBox(width: 4),
                                Icon(CupertinoIcons.wifi,
                                    size: 14, color: statusColor),
                                const SizedBox(width: 4),
                                Icon(CupertinoIcons.battery_full,
                                    size: 17, color: statusColor),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Bottom iOS Home Indicator
                  Positioned(
                    bottom: 6,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          width: 124,
                          height: 4.5,
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
