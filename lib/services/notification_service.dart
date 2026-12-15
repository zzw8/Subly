import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';

import '../models/subscription.dart';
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

  Future<void> rescheduleAll(List<Subscription> subscriptions) async {
    if (!_isAndroid || _disabledForSession) return;
    await init();
    if (!_initialized) return;
    try {
      final now = DateTime.now();
      int notifId = 1000;
      final items = <Map<String, Object>>[];

      for (final sub in subscriptions) {
        if (sub.status != SubscriptionStatus.active ||
            sub.billingCycle == BillingCycle.lifetime) {
          continue;
        }
        for (final daysBefore in sub.reminderDaysList) {
          final targetDate = sub.nextBillingDate.subtract(Duration(days: daysBefore));
          final fireAt = DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day,
            sub.reminderHour,
            sub.reminderMinute,
          );
          if (fireAt.isAfter(now)) {
            final whenText = daysBefore == 0
                ? '今天即将扣费'
                : daysBefore == 1
                    ? '明天即将扣费'
                    : '还有 $daysBefore 天即将扣费';
            items.add({
              'id': notifId++,
              'title': '续费提醒 · ${sub.name}',
              'body': '$whenText · ${CurrencyService.format(sub.amount, sub.currency)}',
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
              'body': '试用期将于明天结束，请确认是否继续订阅 (${CurrencyService.format(sub.amount, sub.currency)})',
              'triggerAtMillis': trialFire.millisecondsSinceEpoch,
            });
          }
        }
      }

      await _channel.invokeMethod<bool>('rescheduleAll', {'items': items});
    } catch (_) {
      // Ignore notification scheduling failures on unsupported test runners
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
