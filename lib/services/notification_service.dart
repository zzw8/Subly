import 'dart:convert';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';

import '../models/subscription.dart';
import '../widgets/brand_badge.dart';
import 'currency_service.dart';

class NotificationService {
  static final NotificationService instance = NotificationService._internal();
  NotificationService._internal();

  static const MethodChannel _channel =
      MethodChannel('com.cardnest.cardnest/notifications');

  bool _initialized = false;
  bool _disabledForSession = false;

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init() async {
    if (_initialized || _disabledForSession || !_isAndroid) return;
    _initialized = true;
  }

  /// Groups active recurring subscriptions by their billing date (`yyyy-MM-dd`).
  static Map<String, List<Subscription>> groupSubscriptionsByDueDay(
    List<Subscription> subscriptions,
  ) {
    final grouped = <String, List<Subscription>>{};
    for (final sub in subscriptions) {
      if (sub.status != SubscriptionStatus.active ||
          sub.billingCycle == BillingCycle.lifetime) {
        continue;
      }
      final d = sub.nextBillingDate;
      final key =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      grouped.putIfAbsent(key, () => []).add(sub);
    }
    return grouped;
  }

  static String _iconKeyFor(String brandKey, String name) {
    final resolved = BrandBadge.resolveAssetKey(brandKey, name);
    if (resolved != null && resolved.isNotEmpty) return resolved;
    final raw = (brandKey.isNotEmpty ? brandKey : name).toLowerCase().trim();
    final safe = raw.replaceAll(RegExp(r'[^a-z0-9_\-]'), '_');
    return safe.isEmpty ? 'sub' : safe;
  }

  Map<String, Object> _buildLiveIslandPayload(
    List<Subscription> subs, {
    required String primaryCurrency,
    required Map<String, double> exchangeRates,
  }) {
    final apps = <Map<String, Object>>[];
    double totalInPrimary = 0;
    for (final sub in subs) {
      final iconKey = _iconKeyFor(sub.brandKey, sub.name);
      final color = BrandBadge.brandColorFor(sub.brandKey, sub.name);
      final priceText = CurrencyService.format(sub.effectiveAmount, sub.currency);
      totalInPrimary += CurrencyService.convert(
        sub.effectiveAmount,
        sub.currency,
        primaryCurrency,
        exchangeRates,
      );
      apps.add({
        'iconKey': iconKey,
        'name': sub.name,
        'priceText': priceText,
        'colorInt': color.toARGB32(),
      });
    }

    final names = subs.map((s) => s.name).take(4).join('、');
    final suffix = subs.length > 4 ? ' 等 ${subs.length} 项' : '';
    final totalText = CurrencyService.format(totalInPrimary, primaryCurrency);
    final title = subs.length == 1
        ? '今日续费 · ${subs.first.name}'
        : '今日待续费 ${subs.length} 项 · 合计 $totalText';
    final body = subs.length == 1
        ? '${CurrencyService.format(subs.first.effectiveAmount, subs.first.currency)} · 灵动胶囊持续提醒'
        : '$names$suffix · 共 $totalText';

    return {
      'appsJson': jsonEncode(apps),
      'title': title,
      'body': body,
      'shortChip': subs.length == 1 ? subs.first.name : '续费·${subs.length}项',
      'totalText': totalText,
    };
  }

  Future<void> _cacheBrandIcons(List<Subscription> subs) async {
    if (!_isAndroid || _disabledForSession || subs.isEmpty) return;
    final payload = <String, Uint8List>{};
    for (final sub in subs) {
      final key = _iconKeyFor(sub.brandKey, sub.name);
      if (payload.containsKey(key)) continue;
      final bytes = await BrandBadge.renderIconPngBytes(
        brandKey: sub.brandKey,
        name: sub.name,
        sizePx: 96,
      );
      if (bytes != null && bytes.isNotEmpty) {
        payload[key] = bytes;
      }
    }
    if (payload.isEmpty) return;
    try {
      await _channel.invokeMethod<bool>('cacheBrandIcons', payload);
    } catch (_) {}
  }

  bool get supportsOverlaySettings => _isAndroid;

  Future<bool> canDrawOverlays() => _overlayPermission('canDrawOverlays');

  Future<bool> requestOverlayPermission() =>
      _overlayPermission('requestOverlayPermission');

  Future<bool> _overlayPermission(String method) async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>(method) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermissions() async {
    if (!_isAndroid || _disabledForSession) return false;
    await init();
    if (!_initialized) return false;
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> rescheduleAll(
    List<Subscription> subscriptions, {
    String primaryCurrency = 'CNY',
    Map<String, double>? exchangeRates,
  }) async {
    if (!_isAndroid || _disabledForSession) return;
    await init();
    if (!_initialized) return;
    final rates = exchangeRates ?? CurrencyService.defaultRatesMap();
    try {
      await _cacheBrandIcons(subscriptions);
      final now = DateTime.now();
      int notifId = 1000;
      final items = <Map<String, Object>>[];

      // Schedule due-day Live Island capsules grouped by day (shows all due apps together).
      final byDay = groupSubscriptionsByDueDay(subscriptions);
      for (final daySubs in byDay.values) {
        final hasDayZero = daySubs.any((s) => s.reminderDaysList.contains(0));
        if (!hasDayZero) continue;
        final earliest = daySubs.first;
        DateTime fireAt = DateTime(
          earliest.nextBillingDate.year,
          earliest.nextBillingDate.month,
          earliest.nextBillingDate.day,
          earliest.reminderHour,
          earliest.reminderMinute,
        );
        for (final s in daySubs.skip(1)) {
          final candidate = DateTime(
            s.nextBillingDate.year,
            s.nextBillingDate.month,
            s.nextBillingDate.day,
            s.reminderHour,
            s.reminderMinute,
          );
          if (candidate.isBefore(fireAt)) fireAt = candidate;
        }
        if (fireAt.isAfter(now)) {
          final island = _buildLiveIslandPayload(
            daySubs,
            primaryCurrency: primaryCurrency,
            exchangeRates: rates,
          );
          items.add({
            'id': notifId++,
            'isLiveIsland': true,
            'triggerAtMillis': fireAt.millisecondsSinceEpoch,
            ...island,
          });
        }
      }

      for (final sub in subscriptions) {
        if (sub.status != SubscriptionStatus.active ||
            sub.billingCycle == BillingCycle.lifetime) {
          continue;
        }
        for (final daysBefore in sub.reminderDaysList) {
          if (daysBefore == 0) continue; // Handled by grouped Live Island capsule
          final targetDate = sub.nextBillingDate.subtract(Duration(days: daysBefore));
          final fireAt = DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day,
            sub.reminderHour,
            sub.reminderMinute,
          );
          if (fireAt.isAfter(now)) {
            final whenText = daysBefore == 1
                ? '明天即将扣费'
                : '还有 $daysBefore 天即将扣费';
            items.add({
              'id': notifId++,
              'title': '续费提醒 · ${sub.name}',
              'body': '$whenText · ${CurrencyService.format(sub.effectiveAmount, sub.currency)}',
              'triggerAtMillis': fireAt.millisecondsSinceEpoch,
            });
          }
        }
        if (sub.isTrial && sub.trialEndDate != null) {
          final trialFire = DateTime(
            sub.trialEndDate!.year,
            sub.trialEndDate!.month,
            sub.trialEndDate!.day,
            sub.reminderHour,
            sub.reminderMinute,
          ).subtract(const Duration(days: 1));
          if (trialFire.isAfter(now)) {
            items.add({
              'id': notifId++,
              'title': '免费试用即将结束 · ${sub.name}',
              'body': '试用期将于明天结束，请确认是否继续订阅 (${CurrencyService.format(sub.effectiveAmount, sub.currency)})',
              'triggerAtMillis': trialFire.millisecondsSinceEpoch,
            });
          }
        }
      }

      await _channel.invokeMethod<bool>('rescheduleAll', {'items': items});
      await syncTodayLiveIsland(
        subscriptions,
        primaryCurrency: primaryCurrency,
        exchangeRates: rates,
      );
    } catch (_) {
      // Ignore notification scheduling failures on unsupported test runners
    }
  }

  /// Displays (or dismisses) today's renewal Dynamic Island capsule immediately if due today.
  Future<void> syncTodayLiveIsland(
    List<Subscription> subscriptions, {
    String primaryCurrency = 'CNY',
    Map<String, double>? exchangeRates,
  }) async {
    if (!_isAndroid || _disabledForSession) return;
    await init();
    if (!_initialized) return;
    final rates = exchangeRates ?? CurrencyService.defaultRatesMap();
    final today = DateTime.now();
    final dueToday = subscriptions
        .where(
          (s) =>
              s.status == SubscriptionStatus.active &&
              s.billingCycle != BillingCycle.lifetime &&
              s.nextBillingDate.year == today.year &&
              s.nextBillingDate.month == today.month &&
              s.nextBillingDate.day == today.day,
        )
        .toList();
    try {
      if (dueToday.isEmpty) {
        await _channel.invokeMethod<bool>('cancelLiveIsland');
      } else {
        await _cacheBrandIcons(dueToday);
        final payload = _buildLiveIslandPayload(
          dueToday,
          primaryCurrency: primaryCurrency,
          exchangeRates: rates,
        );
        await _channel.invokeMethod<bool>('showLiveIsland', payload);
      }
    } catch (_) {}
  }

  Future<bool> sendTestLiveIsland(
    List<Subscription> subscriptions, {
    String primaryCurrency = 'CNY',
    Map<String, double>? exchangeRates,
  }) async {
    if (!_isAndroid || _disabledForSession) return false;
    await init();
    if (!_initialized) return false;
    final rates = exchangeRates ?? CurrencyService.defaultRatesMap();
    final now = DateTime.now();
    final sample = subscriptions
        .where((s) => s.status == SubscriptionStatus.active)
        .take(6)
        .toList();
    final previewList = sample.isNotEmpty
        ? sample
        : [
            Subscription(
              id: 'demo_chatgpt_biz',
              name: 'ChatGPT Business',
              brandKey: 'chatgpt_business',
              amount: 25,
              currency: 'USD',
              billingCycle: BillingCycle.monthly,
              startDate: now,
              nextBillingDate: now,
            ),
            Subscription(
              id: 'demo_spotify',
              name: 'Spotify Premium',
              brandKey: 'spotify',
              amount: 12.99,
              currency: 'USD',
              billingCycle: BillingCycle.monthly,
              startDate: now,
              nextBillingDate: now,
            ),
            Subscription(
              id: 'demo_netflix',
              name: 'Netflix 4K',
              brandKey: 'netflix',
              amount: 26.99,
              currency: 'USD',
              billingCycle: BillingCycle.monthly,
              startDate: now,
              nextBillingDate: now,
            ),
            Subscription(
              id: 'demo_apple_music',
              name: 'Apple Music',
              brandKey: 'apple_music',
              amount: 12,
              currency: 'CNY',
              billingCycle: BillingCycle.monthly,
              startDate: now,
              nextBillingDate: now,
            ),
          ];
    try {
      await requestPermissions();
      await _cacheBrandIcons(previewList);
      final payload = _buildLiveIslandPayload(
        previewList,
        primaryCurrency: primaryCurrency,
        exchangeRates: rates,
      );
      final ok = await _channel.invokeMethod<bool>('showLiveIsland', payload);
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> sendTestNotification() async {
    if (!_isAndroid || _disabledForSession) return false;
    await init();
    if (!_initialized) return false;
    try {
      await requestPermissions();
      final ok = await _channel.invokeMethod<bool>('showNow', {
        'id': 9999,
        'title': '订记 Subly · 测试提醒',
        'body': '提醒通道已就绪！到期前将按设定时间准时提醒你。',
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> showUpdateNotification({
    required String title,
    required String body,
  }) async {
    if (!_isAndroid || _disabledForSession) return false;
    await init();
    if (!_initialized) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('showNow', {
        'id': 9998,
        'title': title,
        'body': body,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}
