import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_store.dart';
import '../services/update_service.dart';
import '../widgets/floating_nav_bar.dart';
import '../widgets/onboarding_sheet.dart';
import '../widgets/update_dialog.dart';
import 'calendar_screen.dart';
import 'overview_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';
import 'wallet_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;
  bool _startupRan = false;

  Future<void> _runStartupFlow(AppStore store) async {
    if (store.isTestMode || !mounted) return;
    await UpdateService.instance.loadCurrentVersion();
    if (!mounted) return;
    if (!store.onboardingCompleted) {
      await showOnboardingDialog(context, store);
    }
    if (!mounted) return;
    final release = await UpdateService.instance.checkForUpdate(manual: false);
    if (release != null && mounted) {
      await showUpdateSheet(context, release);
    }
  }

  static const List<Widget> _pages = [
    WalletScreen(),
    OverviewScreen(),
    CalendarScreen(),
    StatsScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final isLoaded = context.select<AppStore, bool>((s) => s.isLoaded);
    final store = context.read<AppStore>();
    if (isLoaded && !_startupRan) {
      _startupRan = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _runStartupFlow(store);
      });
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeOut,
      child: !isLoaded
          ? Scaffold(
              key: const ValueKey('home_loading'),
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            )
          : Scaffold(
              key: const ValueKey('home_ready'),
              extendBody: true,
              body: IndexedStack(
                index: _currentIndex,
                children: _pages,
              ),
              bottomNavigationBar: ValueListenableBuilder<bool>(
                valueListenable: store.immersiveNotifier,
                builder: (context, immersive, child) {
                  final hideNav = _currentIndex == 0 && immersive;
                  return AnimatedSlide(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    offset: hideNav ? const Offset(0, 1.35) : Offset.zero,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 220),
                      opacity: hideNav ? 0.0 : 1.0,
                      child: child,
                    ),
                  );
                },
                child: FloatingNavBar(
                  currentIndex: _currentIndex,
                  onTap: (idx) {
                    if (idx != 0 && store.isImmersiveScrolling) {
                      store.setImmersiveScrolling(false);
                    }
                    setState(() => _currentIndex = idx);
                  },
                ),
              ),
            ),
    );
  }
}
