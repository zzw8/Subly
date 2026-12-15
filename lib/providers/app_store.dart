import 'dart:async' show unawaited;
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../data/sample_data.dart';
import '../l10n/app_l10n.dart';
import '../models/payment_record.dart';
import '../models/subscription.dart';
import '../models/wallet.dart';
import '../services/currency_service.dart';
import '../services/database_helper.dart';
import '../services/home_widget_service.dart';
import '../services/notification_service.dart';

enum WalletViewMode {
  spiral3d('3D 螺旋'),
  flatDeck('完整平铺'),
  compactList('列表视图');

  final String label;
  const WalletViewMode(this.label);

  static WalletViewMode fromName(String? value) {
    return WalletViewMode.values.firstWhere(
      (e) => e.name == value,
      orElse: () => WalletViewMode.spiral3d,
    );
  }
}

enum SubscriptionSortMode {
  nextBilling('按扣费日期'),
  amountDesc('按月均金额'),
  nameAsc('按名称排序'),
  customOrder('自定义排序');

  final String label;
  const SubscriptionSortMode(this.label);
}

class DuplicateGroup {
  final String category;
  final List<Subscription> subscriptions;
  final double monthlyTotalInPrimary;

  const DuplicateGroup({
    required this.category,
    required this.subscriptions,
    required this.monthlyTotalInPrimary,
  });
}

class BackupParsePreview {
  final List<Subscription> subscriptions;
  final List<PaymentRecord> payments;
  final List<PrepaidWallet> wallets;
  final Map<String, dynamic>? settings;

  const BackupParsePreview({
    required this.subscriptions,
    required this.payments,
    required this.wallets,
    this.settings,
  });
}

class AppStore extends ChangeNotifier {
  final DatabaseHelper _db;
  final NotificationService? _notifications;
  final bool _skipPrefs;
  final _uuid = const Uuid();

  AppStore({
    DatabaseHelper? db,
    NotificationService? notifications,
    bool skipPrefs = false,
  })  : _db = db ?? DatabaseHelper.instance,
        _notifications = notifications,
        _skipPrefs = skipPrefs;

  bool isLoaded = false;
  bool onboardingCompleted = true;
  bool _prefsPreloaded = false;
  bool get isTestMode => _skipPrefs;
  List<Subscription> _subscriptions = [];
  List<PaymentRecord> _payments = [];
  List<PrepaidWallet> _wallets = [];

  String primaryCurrency = 'CNY';
  Map<String, double> exchangeRates = CurrencyService.defaultRatesMap();
  DateTime? ratesUpdatedAt;
  String ratesSource = '内置参考汇率';
  bool isSyncingRates = false;
  double? monthlyBudget;
  ThemeMode themeMode = ThemeMode.light;
  AppLanguage appLanguage = AppLanguage.zhHans;
  bool privacyMode = false;
  int defaultReminderHour = 9;
  int defaultReminderMinute = 0;
  List<int> defaultReminderDays = [1];
  SubscriptionSortMode sortMode = SubscriptionSortMode.nextBilling;
  WalletViewMode walletViewMode = WalletViewMode.spiral3d;
  final ValueNotifier<bool> immersiveNotifier = ValueNotifier<bool>(false);
  bool get isImmersiveScrolling => immersiveNotifier.value;

  Locale? get resolvedLocale {
    switch (appLanguage) {
      case AppLanguage.system:
        return null;
      case AppLanguage.zhHans:
        return const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans');
      case AppLanguage.zhHant:
        return const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant');
      case AppLanguage.en:
        return const Locale('en');
    }
  }

  static const _prefsKeyInitialized = 'cardnest_initialized_v2';
  static const _prefsKeyOnboardingDone = 'subly_onboarding_done_v1';
  static const _prefsKeyCurrency = 'cardnest_primary_currency';
  static const _prefsKeyRates = 'cardnest_rates_json';
  static const _prefsKeyRatesUpdatedAt = 'cardnest_rates_updated_at';
  static const _prefsKeyRatesSource = 'cardnest_rates_source';
  static const _prefsKeyBudget = 'cardnest_monthly_budget';
  static const _prefsKeyTheme = 'cardnest_theme_mode';
  static const _prefsKeyLanguage = 'cardnest_app_language';
  static const _prefsKeyPrivacy = 'cardnest_privacy_mode';
  static const _prefsKeyRemHour = 'cardnest_rem_hour';
  static const _prefsKeyRemMin = 'cardnest_rem_min';
  static const _prefsKeyRemDays = 'cardnest_rem_days';
  static const _prefsKeyViewMode = 'cardnest_wallet_view_mode';
  static const MethodChannel _backupChannel =
      MethodChannel('com.cardnest.cardnest/backup');

  List<Subscription> get subscriptions => List.unmodifiable(_subscriptions);
  List<PaymentRecord> get payments => List.unmodifiable(_payments);
  List<PrepaidWallet> get wallets => List.unmodifiable(_wallets);

  List<Subscription> get activeSubscriptions =>
      _subscriptions.where((s) => s.status == SubscriptionStatus.active).toList();

  Future<void> preloadPreferences() async {
    if (_skipPrefs || _prefsPreloaded) return;
    final prefs = await SharedPreferences.getInstance();
    primaryCurrency = prefs.getString(_prefsKeyCurrency) ?? 'CNY';
    final ratesRaw = prefs.getString(_prefsKeyRates);
    if (ratesRaw != null && ratesRaw.isNotEmpty) {
      final decoded = jsonDecode(ratesRaw) as Map<String, dynamic>;
      exchangeRates = {
        ...CurrencyService.defaultRatesMap(),
        ...decoded.map((k, v) => MapEntry(k, (v as num).toDouble())),
      };
    }
    final ratesUpdatedRaw = prefs.getString(_prefsKeyRatesUpdatedAt);
    if (ratesUpdatedRaw != null && ratesUpdatedRaw.isNotEmpty) {
      ratesUpdatedAt = DateTime.tryParse(ratesUpdatedRaw);
    }
    final storedSource = prefs.getString(_prefsKeyRatesSource);
    if (storedSource != null && storedSource.isNotEmpty) {
      ratesSource = storedSource;
    }
    final budgetVal = prefs.getDouble(_prefsKeyBudget);
    monthlyBudget = (budgetVal != null && budgetVal > 0) ? budgetVal : null;
    final themeName = prefs.getString(_prefsKeyTheme) ?? 'light';
    themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == themeName,
      orElse: () => ThemeMode.light,
    );
    appLanguage = AppLanguage.fromName(prefs.getString(_prefsKeyLanguage));
    privacyMode = prefs.getBool(_prefsKeyPrivacy) ?? false;
    defaultReminderHour = prefs.getInt(_prefsKeyRemHour) ?? 9;
    defaultReminderMinute = prefs.getInt(_prefsKeyRemMin) ?? 0;
    final remDaysRaw = prefs.getString(_prefsKeyRemDays);
    if (remDaysRaw != null) {
      defaultReminderDays = (jsonDecode(remDaysRaw) as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList();
    }
    walletViewMode =
        WalletViewMode.fromName(prefs.getString(_prefsKeyViewMode));
    _prefsPreloaded = true;
  }

  Future<void> load() async {
    _subscriptions = await _db.getSubscriptions();
    _payments = await _db.getPaymentRecords();
    _wallets = await _db.getWallets();
    final hasExistingUserData = _subscriptions.isNotEmpty ||
        _payments.isNotEmpty ||
        _wallets.isNotEmpty;

    if (!_skipPrefs) {
      await preloadPreferences();
      final prefs = await SharedPreferences.getInstance();
      final initialized = prefs.getBool(_prefsKeyInitialized) ?? false;
      final donePref = prefs.getBool(_prefsKeyOnboardingDone);
      if (hasExistingUserData) {
        // Never overwrite existing local SQLite data even if prefs reset during an upgrade.
        onboardingCompleted = donePref ?? true;
        if (!initialized) {
          await prefs.setBool(_prefsKeyInitialized, true);
        }
        if (donePref == null) {
          await prefs.setBool(_prefsKeyOnboardingDone, true);
        }
      } else if (!initialized) {
        onboardingCompleted = donePref ?? false;
        await _seedSampleDataInternal();
        await prefs.setBool(_prefsKeyInitialized, true);
        _subscriptions = await _db.getSubscriptions();
        _payments = await _db.getPaymentRecords();
        _wallets = await _db.getWallets();
      } else {
        onboardingCompleted = donePref ?? true;
        if (donePref == null) {
          await prefs.setBool(_prefsKeyOnboardingDone, true);
        }
        // Unexpected empty DB after prior init: try restoring native auto-backup snapshot.
        final restored = await _tryRestoreAutoSafetyBackup();
        if (restored) {
          _subscriptions = await _db.getSubscriptions();
          _payments = await _db.getPaymentRecords();
          _wallets = await _db.getWallets();
        }
      }
      await processAutoRenewals();
    }

    isLoaded = true;
    notifyListeners();
    await _rescheduleNotifications();
    if (!_skipPrefs) {
      unawaited(HomeWidgetService.syncFromStore(this));
      if (ratesUpdatedAt == null ||
          DateTime.now().difference(ratesUpdatedAt!).inHours >= 6) {
        unawaited(syncLiveExchangeRates(silent: true));
      }
      unawaited(saveAutoSafetyBackup());
    }
  }

  Future<bool> saveAutoSafetyBackup({String tag = 'auto'}) async {
    if (_skipPrefs || kIsWeb) return false;
    if (_subscriptions.isEmpty && _payments.isEmpty && _wallets.isEmpty) {
      return false;
    }
    try {
      final ok = await _backupChannel.invokeMethod<bool>('saveAutoBackup', {
        'content': exportBackupJson(),
        'tag': tag,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _tryRestoreAutoSafetyBackup() async {
    if (_skipPrefs || kIsWeb) return false;
    try {
      final raw = await _backupChannel.invokeMethod<String>('readAutoBackup');
      if (raw == null || raw.trim().isEmpty) return false;
      final parsed = parseBackupJson(raw);
      if (parsed.subscriptions.isEmpty &&
          parsed.payments.isEmpty &&
          parsed.wallets.isEmpty) {
        return false;
      }
      await _db.replaceAll(
        subscriptions: parsed.subscriptions,
        payments: parsed.payments,
        wallets: parsed.wallets,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _seedSampleDataInternal() async {
    final now = DateTime.now();
    await _db.replaceAll(
      subscriptions: SampleData.createSubscriptions(now),
      payments: SampleData.createPaymentRecords(now),
      wallets: SampleData.createWallets(now),
    );
  }

  Future<void> resetWithSampleData() async {
    await _seedSampleDataInternal();
    _subscriptions = await _db.getSubscriptions();
    _payments = await _db.getPaymentRecords();
    _wallets = await _db.getWallets();
    notifyListeners();
    await _rescheduleNotifications();
    _syncHomeWidgets();
  }

  Future<void> markOnboardingCompleted() async {
    onboardingCompleted = true;
    notifyListeners();
    if (_skipPrefs) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsKeyOnboardingDone, true);
  }

  Future<void> clearAllData() async {
    await _db.replaceAll(subscriptions: [], payments: [], wallets: []);
    _subscriptions = [];
    _payments = [];
    _wallets = [];
    notifyListeners();
    await _rescheduleNotifications();
    _syncHomeWidgets();
  }

  Future<void> _savePrefs() async {
    if (_skipPrefs) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKeyCurrency, primaryCurrency);
    await prefs.setString(_prefsKeyRates, jsonEncode(exchangeRates));
    if (ratesUpdatedAt != null) {
      await prefs.setString(
        _prefsKeyRatesUpdatedAt,
        ratesUpdatedAt!.toIso8601String(),
      );
    } else {
      await prefs.remove(_prefsKeyRatesUpdatedAt);
    }
    await prefs.setString(_prefsKeyRatesSource, ratesSource);
    if (monthlyBudget != null && monthlyBudget! > 0) {
      await prefs.setDouble(_prefsKeyBudget, monthlyBudget!);
    } else {
      await prefs.remove(_prefsKeyBudget);
    }
    await prefs.setString(_prefsKeyTheme, themeMode.name);
    await prefs.setString(_prefsKeyLanguage, appLanguage.name);
    await prefs.setBool(_prefsKeyPrivacy, privacyMode);
    await prefs.setInt(_prefsKeyRemHour, defaultReminderHour);
    await prefs.setInt(_prefsKeyRemMin, defaultReminderMinute);
    await prefs.setString(_prefsKeyRemDays, jsonEncode(defaultReminderDays));
    await prefs.setString(_prefsKeyViewMode, walletViewMode.name);
  }

  Future<void> _rescheduleNotifications() async {
    if (_notifications == null) return;
    await _notifications.rescheduleAll(
      _subscriptions,
      primaryCurrency: primaryCurrency,
      exchangeRates: exchangeRates,
    );
  }

  void _syncHomeWidgets() {
    if (!_skipPrefs) {
      unawaited(HomeWidgetService.syncFromStore(this));
    }
  }

  // ---- Computed Aggregations ----

  /// Card Pack Hero: Monthly amortized total across active recurring subscriptions.
  double get monthlyAmortizedTotal {
    double sum = 0;
    for (final s in activeSubscriptions) {
      sum += s.monthlyEquivalentIn(primaryCurrency, exchangeRates);
    }
    return sum;
  }

  double get dailyAmortizedTotal => monthlyAmortizedTotal / 30.4375;

  double get yearlyAmortizedTotal => monthlyAmortizedTotal * 12.0;

  double get lifetimeSpendTotal {
    double sum = 0;
    for (final s in _subscriptions) {
      if (s.billingCycle == BillingCycle.lifetime &&
          s.status != SubscriptionStatus.wishlist) {
        sum += s.amountIn(primaryCurrency, exchangeRates);
      }
    }
    return sum;
  }

  /// Overview: Expected spend for a specific month based on actual billing dates.
  /// Yearly subscriptions count fully in their renewal month.
  double expectedSpendForMonth(int year, int month) {
    double sum = 0;
    for (final s in activeSubscriptions) {
      final dates = s.billingDatesInMonth(year, month);
      if (dates.isNotEmpty) {
        sum += s.amountIn(primaryCurrency, exchangeRates) * dates.length;
      }
    }
    return sum;
  }

  double recordedSpendForMonth(int year, int month) {
    double sum = 0;
    for (final p in _payments) {
      if (p.paidAt.year == year && p.paidAt.month == month) {
        sum += CurrencyService.convert(
          p.amount,
          p.currency,
          primaryCurrency,
          exchangeRates,
        );
      }
    }
    return sum;
  }

  double pendingSpendForMonth(int year, int month) {
    final expected = expectedSpendForMonth(year, month);
    final recorded = recordedSpendForMonth(year, month);
    final diff = expected - recorded;
    return diff > 0 ? diff : 0.0;
  }

  double expectedSpendForYear(int year) {
    double sum = 0;
    for (int m = 1; m <= 12; m++) {
      sum += expectedSpendForMonth(year, m);
    }
    return sum;
  }

  double recordedSpendForYear(int year) {
    double sum = 0;
    for (final p in _payments) {
      if (p.paidAt.year == year) {
        sum += CurrencyService.convert(
          p.amount,
          p.currency,
          primaryCurrency,
          exchangeRates,
        );
      }
    }
    return sum;
  }

  List<DuplicateGroup> get duplicateCategoryGroups {
    final map = <String, List<Subscription>>{};
    for (final s in activeSubscriptions) {
      map.putIfAbsent(s.category, () => []).add(s);
    }
    final groups = <DuplicateGroup>[];
    map.forEach((cat, subs) {
      if (subs.length >= 2) {
        final total = subs.fold<double>(
          0.0,
          (acc, s) => acc + s.monthlyEquivalentIn(primaryCurrency, exchangeRates),
        );
        groups.add(DuplicateGroup(
          category: cat,
          subscriptions: subs,
          monthlyTotalInPrimary: total,
        ));
      }
    });
    groups.sort((a, b) => b.monthlyTotalInPrimary.compareTo(a.monthlyTotalInPrimary));
    return groups;
  }

  Subscription? get nextUpcomingSubscription {
    final candidates = activeSubscriptions
        .where((s) => s.billingCycle != BillingCycle.lifetime)
        .toList();
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => a.nextBillingDate.compareTo(b.nextBillingDate));
    return candidates.first;
  }

  List<Subscription> sortedSubscriptions(List<Subscription> source) {
    final list = List<Subscription>.from(source);
    switch (sortMode) {
      case SubscriptionSortMode.nextBilling:
        list.sort((a, b) {
          if (a.billingCycle == BillingCycle.lifetime &&
              b.billingCycle != BillingCycle.lifetime) {
            return 1;
          }
          if (b.billingCycle == BillingCycle.lifetime &&
              a.billingCycle != BillingCycle.lifetime) {
            return -1;
          }
          return a.nextBillingDate.compareTo(b.nextBillingDate);
        });
        break;
      case SubscriptionSortMode.amountDesc:
        list.sort((a, b) => b
            .monthlyEquivalentIn(primaryCurrency, exchangeRates)
            .compareTo(a.monthlyEquivalentIn(primaryCurrency, exchangeRates)));
        break;
      case SubscriptionSortMode.nameAsc:
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        break;
      case SubscriptionSortMode.customOrder:
        list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        break;
    }
    return list;
  }

  List<Subscription> subscriptionsDueOnDate(DateTime date) {
    final res = <Subscription>[];
    for (final s in activeSubscriptions) {
      final dates = s.billingDatesInMonth(date.year, date.month);
      if (dates.any((d) => d.day == date.day)) {
        res.add(s);
      }
    }
    return res;
  }

  double actualPaidThisYearFor(String subscriptionId, [int? year]) {
    final targetYear = year ?? DateTime.now().year;
    double sum = 0;
    for (final p in _payments) {
      if (p.subscriptionId == subscriptionId && p.paidAt.year == targetYear) {
        sum += CurrencyService.convert(
          p.amount,
          p.currency,
          primaryCurrency,
          exchangeRates,
        );
      }
    }
    return sum;
  }

  List<PaymentRecord> paymentsForSubscription(String subscriptionId) {
    return _payments.where((p) => p.subscriptionId == subscriptionId).toList();
  }

  // ---- Mutations ----

  Future<void> addOrUpdateSubscription(Subscription sub) async {
    final isNew = !_subscriptions.any((e) => e.id == sub.id);
    final toSave = isNew && sub.sortOrder == 0
        ? sub.copyWith(sortOrder: _subscriptions.length)
        : sub;
    await _db.upsertSubscription(toSave);
    _subscriptions = await _db.getSubscriptions();
    notifyListeners();
    await _rescheduleNotifications();
    _syncHomeWidgets();
    unawaited(saveAutoSafetyBackup());
  }

  Future<void> deleteSubscription(String id) async {
    await _db.deleteSubscription(id);
    _subscriptions = await _db.getSubscriptions();
    notifyListeners();
    await _rescheduleNotifications();
    _syncHomeWidgets();
    unawaited(saveAutoSafetyBackup());
  }

  Future<void> setSubscriptionStatus(String id, SubscriptionStatus status) async {
    final idx = _subscriptions.indexWhere((s) => s.id == id);
    if (idx == -1) return;
    final updated = _subscriptions[idx].copyWith(status: status);
    await _db.upsertSubscription(updated);
    _subscriptions = await _db.getSubscriptions();
    notifyListeners();
    await _rescheduleNotifications();
    _syncHomeWidgets();
    unawaited(saveAutoSafetyBackup());
  }

  /// Advances active auto-renewing subscriptions whose billing date has already passed
  /// (before [referenceNow]'s calendar date), recording automatic payments and deducting wallets once per cycle.
  Future<int> processAutoRenewals([DateTime? referenceNow]) async {
    final now = referenceNow ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final workingPayments = List<PaymentRecord>.from(_payments);
    final workingWallets = List<PrepaidWallet>.from(_wallets);
    int rolledCount = 0;

    for (final sub in _subscriptions) {
      if (sub.status != SubscriptionStatus.active ||
          !sub.autoRenew ||
          sub.billingCycle == BillingCycle.lifetime) {
        continue;
      }

      var current = sub;
      var cycles = 0;
      while (cycles < 12) {
        final due = current.nextBillingDate;
        final dueDay = DateTime(due.year, due.month, due.day);
        if (!dueDay.isBefore(today)) {
          break;
        }

        final alreadyLogged = workingPayments.any(
          (p) =>
              p.subscriptionId == current.id &&
              p.paidAt.year == dueDay.year &&
              p.paidAt.month == dueDay.month &&
              p.paidAt.day == dueDay.day,
        );
        if (!alreadyLogged) {
          final amt = current.effectiveAmount;
          final record = PaymentRecord(
            id: _uuid.v4(),
            subscriptionId: current.id,
            subscriptionName: current.name,
            amount: amt,
            currency: current.currency,
            paidAt: DateTime(
              dueDay.year,
              dueDay.month,
              dueDay.day,
              current.reminderHour,
              current.reminderMinute,
            ),
            type: PaymentType.autoRenewal,
            walletId: current.walletId,
            note: '到期自动续费',
          );
          await _db.insertPaymentRecord(record);
          workingPayments.add(record);

          if (current.walletId != null) {
            final wIdx =
                workingWallets.indexWhere((w) => w.id == current.walletId);
            if (wIdx != -1) {
              final w = workingWallets[wIdx];
              final deductInWalletCurrency = CurrencyService.convert(
                amt,
                current.currency,
                w.currency,
                exchangeRates,
              );
              final updatedWallet = w.copyWith(
                balance: (w.balance - deductInWalletCurrency)
                    .clamp(-9999999.0, 9999999.0),
                updatedAt: now,
              );
              await _db.upsertWallet(updatedWallet);
              workingWallets[wIdx] = updatedWallet;
            }
          }
        }

        final nextDate = current.nextCycleDate();
        if (!nextDate.isAfter(due)) {
          break;
        }
        current = current.copyWith(nextBillingDate: nextDate);
        cycles++;
      }

      if (cycles > 0) {
        await _db.upsertSubscription(current);
        rolledCount++;
      }
    }

    if (rolledCount > 0) {
      _subscriptions = await _db.getSubscriptions();
      _payments = await _db.getPaymentRecords();
      _wallets = await _db.getWallets();
      notifyListeners();
      await _rescheduleNotifications();
      _syncHomeWidgets();
      unawaited(saveAutoSafetyBackup());
    }
    return rolledCount;
  }

  Future<void> recordPayment({
    required Subscription subscription,
    double? overrideAmount,
    DateTime? paidAt,
    PaymentType type = PaymentType.manual,
    bool advanceNextBillingDate = true,
    bool deductFromWallet = true,
    String note = '',
  }) async {
    final amt = overrideAmount ?? subscription.effectiveAmount;
    final now = paidAt ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final record = PaymentRecord(
      id: _uuid.v4(),
      subscriptionId: subscription.id,
      subscriptionName: subscription.name,
      amount: amt,
      currency: subscription.currency,
      paidAt: now,
      type: subscription.billingCycle == BillingCycle.lifetime
          ? PaymentType.lifetime
          : type,
      walletId: subscription.walletId,
      note: note.isEmpty ? '已记账' : note,
    );
    await _db.insertPaymentRecord(record);

    if (advanceNextBillingDate &&
        subscription.billingCycle != BillingCycle.lifetime) {
      var nextDate = subscription.nextCycleDate();
      var guard = 0;
      while (!DateTime(nextDate.year, nextDate.month, nextDate.day).isAfter(today) &&
          guard < 24) {
        final candidate = subscription.nextCycleDate(nextDate);
        if (!candidate.isAfter(nextDate)) break;
        nextDate = candidate;
        guard++;
      }
      final updatedSub = subscription.copyWith(
        nextBillingDate: nextDate,
      );
      await _db.upsertSubscription(updatedSub);
    }

    if (deductFromWallet && subscription.walletId != null) {
      final wIdx = _wallets.indexWhere((w) => w.id == subscription.walletId);
      if (wIdx != -1) {
        final w = _wallets[wIdx];
        final deductInWalletCurrency = CurrencyService.convert(
          amt,
          subscription.currency,
          w.currency,
          exchangeRates,
        );
        final updatedWallet = w.copyWith(
          balance: (w.balance - deductInWalletCurrency).clamp(-9999999.0, 9999999.0),
          updatedAt: DateTime.now(),
        );
        await _db.upsertWallet(updatedWallet);
      }
    }

    _subscriptions = await _db.getSubscriptions();
    _payments = await _db.getPaymentRecords();
    _wallets = await _db.getWallets();
    notifyListeners();
    await _rescheduleNotifications();
    _syncHomeWidgets();
    unawaited(saveAutoSafetyBackup());
  }

  Future<void> deletePaymentRecord(String id) async {
    await _db.deletePaymentRecord(id);
    _payments = await _db.getPaymentRecords();
    notifyListeners();
  }

  Future<void> upsertWallet(PrepaidWallet wallet) async {
    await _db.upsertWallet(wallet);
    _wallets = await _db.getWallets();
    notifyListeners();
    unawaited(saveAutoSafetyBackup());
  }

  Future<void> topUpWallet(String walletId, double delta) async {
    final idx = _wallets.indexWhere((w) => w.id == walletId);
    if (idx == -1) return;
    final w = _wallets[idx];
    await _db.upsertWallet(w.copyWith(
      balance: w.balance + delta,
      updatedAt: DateTime.now(),
    ));
    _wallets = await _db.getWallets();
    notifyListeners();
    unawaited(saveAutoSafetyBackup());
  }

  Future<void> deleteWallet(String walletId) async {
    await _db.deleteWallet(walletId);
    // Clear wallet references on subscriptions
    for (final s in _subscriptions) {
      if (s.walletId == walletId) {
        await _db.upsertSubscription(s.copyWith(clearWalletId: true));
      }
    }
    _subscriptions = await _db.getSubscriptions();
    _wallets = await _db.getWallets();
    notifyListeners();
    unawaited(saveAutoSafetyBackup());
  }

  // ---- Settings Mutations ----

  Future<void> setPrimaryCurrency(String code) async {
    primaryCurrency = code;
    notifyListeners();
    await _savePrefs();
    _syncHomeWidgets();
  }

  Future<void> setAppLanguage(AppLanguage lang) async {
    if (appLanguage == lang) return;
    appLanguage = lang;
    notifyListeners();
    await _savePrefs();
    _syncHomeWidgets();
  }

  Future<bool> syncLiveExchangeRates({bool silent = false}) async {
    if (isSyncingRates) return false;
    isSyncingRates = true;
    if (!silent) notifyListeners();
    try {
      final res = await CurrencyService.fetchLiveRates();
      if (res != null) {
        exchangeRates = res.ratesToCny;
        ratesSource = res.source;
        ratesUpdatedAt = res.updatedAt;
        await _savePrefs();
        _syncHomeWidgets();
        return true;
      }
      return false;
    } finally {
      isSyncingRates = false;
      notifyListeners();
    }
  }

  Future<void> updateExchangeRate(String code, double rateToCny) async {
    if (rateToCny <= 0) return;
    exchangeRates = {...exchangeRates, code: rateToCny};
    ratesSource = '手动微调 · ${DateTime.now().month}/${DateTime.now().day}';
    notifyListeners();
    await _savePrefs();
    _syncHomeWidgets();
  }

  Future<void> resetExchangeRates() async {
    exchangeRates = CurrencyService.defaultRatesMap();
    ratesSource = '内置参考汇率';
    ratesUpdatedAt = null;
    notifyListeners();
    await _savePrefs();
    _syncHomeWidgets();
  }

  Future<void> setMonthlyBudget(double? budget) async {
    monthlyBudget = (budget != null && budget > 0) ? budget : null;
    notifyListeners();
    await _savePrefs();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    notifyListeners();
    await _savePrefs();
    _syncHomeWidgets();
  }

  Future<void> togglePrivacyMode() async {
    privacyMode = !privacyMode;
    notifyListeners();
    await _savePrefs();
    _syncHomeWidgets();
  }

  Future<void> setSortMode(SubscriptionSortMode mode) async {
    sortMode = mode;
    notifyListeners();
  }

  Future<void> setWalletViewMode(WalletViewMode mode) async {
    if (walletViewMode == mode) return;
    walletViewMode = mode;
    immersiveNotifier.value = false;
    notifyListeners();
    await _savePrefs();
  }

  Future<void> cycleWalletViewMode() async {
    final nextIdx =
        (WalletViewMode.values.indexOf(walletViewMode) + 1) %
            WalletViewMode.values.length;
    await setWalletViewMode(WalletViewMode.values[nextIdx]);
  }

  void setImmersiveScrolling(bool value) {
    if (immersiveNotifier.value == value) return;
    immersiveNotifier.value = value;
  }

  @override
  void dispose() {
    immersiveNotifier.dispose();
    super.dispose();
  }

  Future<void> setDefaultReminder({
    required int hour,
    required int minute,
    required List<int> days,
  }) async {
    defaultReminderHour = hour;
    defaultReminderMinute = minute;
    defaultReminderDays = List<int>.from(days);
    notifyListeners();
    await _savePrefs();
  }

  // ---- Backup Export / Import ----

  String exportBackupJson() {
    final payload = {
      'app': 'Subly',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': {
        'primaryCurrency': primaryCurrency,
        'monthlyBudget': monthlyBudget,
        'exchangeRates': exchangeRates,
        'appLanguage': appLanguage.name,
      },
      'subscriptions': _subscriptions.map((s) => s.toJson()).toList(),
      'payments': _payments.map((p) => p.toJson()).toList(),
      'wallets': _wallets.map((w) => w.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static String _cleanRawJson(String rawInput) {
    var s = rawInput
        .replaceAll('\uFEFF', '')
        .replaceAll('\u200B', '')
        .replaceAll('\u200C', '')
        .replaceAll('\u200D', '')
        .trim();
    if (s.startsWith('```')) {
      final nl = s.indexOf('\n');
      if (nl != -1) {
        s = s.substring(nl + 1).trim();
      }
      if (s.endsWith('```')) {
        s = s.substring(0, s.length - 3).trim();
      }
    }
    return s;
  }

  static BackupParsePreview parseBackupJson(String rawInput) {
    final cleaned = _cleanRawJson(rawInput);
    if (cleaned.isEmpty) {
      throw const FormatException('Empty JSON backup');
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(cleaned);
    } catch (_) {
      final objStart = cleaned.indexOf('{');
      final objEnd = cleaned.lastIndexOf('}');
      final arrStart = cleaned.indexOf('[');
      final arrEnd = cleaned.lastIndexOf(']');
      String? extracted;
      if (objStart >= 0 &&
          objEnd > objStart &&
          (arrStart < 0 || objStart < arrStart)) {
        extracted = cleaned.substring(objStart, objEnd + 1);
      } else if (arrStart >= 0 && arrEnd > arrStart) {
        extracted = cleaned.substring(arrStart, arrEnd + 1);
      }
      if (extracted == null) rethrow;
      decoded = jsonDecode(extracted);
    }

    late final Map<String, dynamic> root;
    if (decoded is List) {
      root = {'subscriptions': decoded};
    } else if (decoded is Map) {
      final rawMap = Map<String, dynamic>.from(decoded);
      if (rawMap['data'] is Map &&
          rawMap['subscriptions'] == null &&
          rawMap['payments'] == null &&
          rawMap['wallets'] == null) {
        root = Map<String, dynamic>.from(rawMap['data'] as Map);
      } else {
        root = rawMap;
      }
    } else {
      throw const FormatException('Expected a JSON object or array');
    }

    final hasExpectedKey = root.containsKey('subscriptions') ||
        root.containsKey('payments') ||
        root.containsKey('wallets');
    if (!hasExpectedKey) {
      throw const FormatException(
        'Not a valid Subly backup JSON (missing subscriptions/wallets/payments)',
      );
    }

    final subMaps = (root['subscriptions'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final payMaps = (root['payments'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final walletMaps = (root['wallets'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final subById = <String, Subscription>{};
    for (final m in subMaps) {
      final s = Subscription.fromMap(m);
      subById[s.id] = s;
    }
    final payById = <String, PaymentRecord>{};
    for (final m in payMaps) {
      final p = PaymentRecord.fromMap(m);
      payById[p.id] = p;
    }
    final walletById = <String, PrepaidWallet>{};
    for (final m in walletMaps) {
      final w = PrepaidWallet.fromMap(m);
      walletById[w.id] = w;
    }

    final rawSettings = root['settings'];
    final settings =
        rawSettings is Map ? Map<String, dynamic>.from(rawSettings) : null;

    return BackupParsePreview(
      subscriptions: subById.values.toList(),
      payments: payById.values.toList(),
      wallets: walletById.values.toList(),
      settings: settings,
    );
  }

  Future<int> importBackupJson(String jsonStr) async {
    final parsed = parseBackupJson(jsonStr);

    final settings = parsed.settings;
    if (settings != null) {
      final curr = settings['primaryCurrency']?.toString().trim() ?? '';
      if (curr.isNotEmpty) {
        primaryCurrency = curr;
      }
      final lang = settings['appLanguage']?.toString().trim() ?? '';
      if (lang.isNotEmpty) {
        appLanguage = AppLanguage.fromName(lang);
      }
      final rawBudget = settings['monthlyBudget'];
      final budgetVal = rawBudget is num
          ? rawBudget.toDouble()
          : double.tryParse(rawBudget?.toString().trim() ?? '');
      if (budgetVal != null && budgetVal > 0) {
        monthlyBudget = budgetVal;
      }
      final rawRates = settings['exchangeRates'];
      if (rawRates is Map) {
        final nextRates = Map<String, double>.from(exchangeRates);
        rawRates.forEach((k, v) {
          final parsedRate = v is num
              ? v.toDouble()
              : double.tryParse(v?.toString().trim() ?? '');
          if (parsedRate != null && parsedRate > 0) {
            nextRates[k.toString()] = parsedRate;
          }
        });
        exchangeRates = nextRates;
      }
    }

    await _db.replaceAll(
      subscriptions: parsed.subscriptions,
      payments: parsed.payments,
      wallets: parsed.wallets,
    );
    _subscriptions = await _db.getSubscriptions();
    _payments = await _db.getPaymentRecords();
    _wallets = await _db.getWallets();
    notifyListeners();
    await _savePrefs();
    await _rescheduleNotifications();
    _syncHomeWidgets();
    unawaited(saveAutoSafetyBackup());
    return _subscriptions.length;
  }

  // ---- Helper formatting ----

  String fmt(double amount, [String? currencyCode]) {
    return CurrencyService.format(
      amount,
      currencyCode ?? primaryCurrency,
      masked: privacyMode,
    );
  }
}
