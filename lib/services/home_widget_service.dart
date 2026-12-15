import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';

import '../l10n/app_l10n.dart';
import '../models/subscription.dart';
import '../providers/app_store.dart';

class HomeWidgetService {
  static const MethodChannel _channel =
      MethodChannel('com.cardnest.cardnest/widgets');

  static bool get isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Map<String, dynamic> buildPayload(AppStore store, AppL10n l10n) {
    final active = store.activeSubscriptions;
    final recurring = List<Subscription>.from(active)
      ..removeWhere((s) => s.billingCycle == BillingCycle.lifetime)
      ..sort((a, b) => a.nextBillingDate.compareTo(b.nextBillingDate));

    final monthlyText = store.fmt(store.monthlyAmortizedTotal);
    final dailyText =
        '${l10n.t('日均', '日均', 'Daily')} ${store.fmt(store.dailyAmortizedTotal)}';
    final countPill = l10n.isEn
        ? '${active.length} active'
        : l10n.isHant
            ? '${active.length} 項'
            : '${active.length} 项';

    final upcomingItems = <Map<String, dynamic>>[];
    for (final s in recurring.take(3)) {
      final dueDays = s.daysUntilNextBilling();
      final converted = s.amountIn(store.primaryCurrency, store.exchangeRates);
      upcomingItems.add({
        'name': store.privacyMode ? '••••' : s.name,
        'price': store.fmt(converted),
        'due': l10n.countdownBadge(s),
        'isUrgent': dueDays <= 3,
        'aaLabel': s.hasActiveFamilySplit
            ? l10n.familyBadge(s.normalizedMySeats, s.normalizedTotalSeats)
            : '',
      });
    }

    final first = recurring.isNotEmpty ? recurring.first : null;
    final firstItem = upcomingItems.isNotEmpty ? upcomingItems.first : null;
    final nextLine = firstItem != null
        ? '${l10n.t('下次', '下次', 'Next')} · ${firstItem['name']} ${firstItem['due']}'
        : l10n.t('暂无即将扣费', '暫無即將扣費', 'No upcoming bills');

    return {
      'monthlyTitle': l10n.t('月度摊销', '月度攤銷', 'Monthly'),
      'monthlyAmount': monthlyText,
      'dailyText': dailyText,
      'countPill': countPill,
      'upcomingHeader': l10n.t('近期扣费', '近期扣費', 'Upcoming'),
      'nextLabel': l10n.t('下次扣费', '下次扣費', 'Next Billing'),
      'emptyHint': l10n.t('暂无近期扣费', '暫無近期扣費', 'All caught up'),
      'nextLine': nextLine,
      'nextName': firstItem?['name'] ?? l10n.t('暂无待扣费订阅', '暫無待扣費訂閱', 'No upcoming'),
      'nextPrice': firstItem?['price'] ?? monthlyText,
      'nextDue': firstItem?['due'] ?? '',
      'nextIsUrgent': first != null && first.daysUntilNextBilling() <= 3,
      'nextAaLabel': firstItem?['aaLabel'] ?? '',
      'upcomingItems': upcomingItems,
    };
  }

  static Future<void> syncFromStore(AppStore store) async {
    if (!isAndroidNative) return;
    try {
      final lang = store.appLanguage == AppLanguage.system
          ? AppLanguage.zhHans
          : store.appLanguage;
      final payload = buildPayload(store, AppL10n(lang));
      await _channel.invokeMethod('updateWidgets', payload);
    } on MissingPluginException {
      // Ignore in widget tests / non-Android runtimes.
    } catch (_) {
      // Never block store updates on launcher widget sync failures.
    }
  }

  static Future<bool> isPinSupported() async {
    if (!isAndroidNative) return false;
    try {
      final res = await _channel.invokeMethod<bool>('isPinSupported');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// widgetType: 'compact' | 'medium' | 'strip'
  static Future<bool> requestPinWidget(String widgetType) async {
    if (!isAndroidNative) return false;
    try {
      final res = await _channel.invokeMethod<bool>(
        'requestPinWidget',
        {'type': widgetType},
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }
}
