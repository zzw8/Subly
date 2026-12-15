import 'dart:convert';
import '../services/currency_service.dart';

enum BillingCycle {
  weekly('每周', '周', 7),
  monthly('每月', '月', 30),
  quarterly('每季', '季', 91),
  semiAnnual('每半年', '半年', 182),
  yearly('每年', '年', 365),
  customDays('自定义天数', '期', 30),
  lifetime('永久买断', '买断', 0);

  final String label;
  final String shortUnit;
  final int approxDays;

  const BillingCycle(this.label, this.shortUnit, this.approxDays);

  static BillingCycle fromName(String? value) {
    return BillingCycle.values.firstWhere(
      (e) => e.name == value,
      orElse: () => BillingCycle.monthly,
    );
  }
}

enum SubscriptionStatus {
  active('活跃中'),
  paused('已暂停'),
  archived('已归档'),
  wishlist('心愿单');

  final String label;
  const SubscriptionStatus(this.label);

  static SubscriptionStatus fromName(String? value) {
    return SubscriptionStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => SubscriptionStatus.active,
    );
  }
}

class CycleProgress {
  final int elapsedDays;
  final int totalDays;
  final double fraction;

  const CycleProgress({
    required this.elapsedDays,
    required this.totalDays,
    required this.fraction,
  });
}

class Subscription {
  final String id;
  final String name;
  final String planName;
  final String category;
  final double amount;
  final String currency;
  final BillingCycle billingCycle;
  final int customCycleDays;
  final DateTime startDate;
  final DateTime nextBillingDate;
  final bool isTrial;
  final DateTime? trialEndDate;
  final SubscriptionStatus status;
  final bool autoRenew;
  final String autoRecordTime;
  final List<int> reminderDaysList;
  final int reminderHour;
  final int reminderMinute;
  final String cardSkinId;
  final String brandKey;
  final String? walletId;
  final String paymentMethod;
  final List<String> tags;
  final Map<String, String> customFields;
  final String notes;
  final int sortOrder;
  final bool isFamilyShare;
  final int familyTotalSeats;
  final int familyMySeats;
  final List<String> familyMembers;

  const Subscription({
    required this.id,
    required this.name,
    this.planName = '',
    this.category = '效率办公',
    required this.amount,
    this.currency = 'CNY',
    this.billingCycle = BillingCycle.monthly,
    this.customCycleDays = 30,
    required this.startDate,
    required this.nextBillingDate,
    this.isTrial = false,
    this.trialEndDate,
    this.status = SubscriptionStatus.active,
    this.autoRenew = true,
    this.autoRecordTime = '09:00',
    this.reminderDaysList = const [1],
    this.reminderHour = 9,
    this.reminderMinute = 0,
    this.cardSkinId = 'alabaster',
    this.brandKey = '',
    this.walletId,
    this.paymentMethod = '默认支付',
    this.tags = const [],
    this.customFields = const {},
    this.notes = '',
    this.sortOrder = 0,
    this.isFamilyShare = false,
    this.familyTotalSeats = 1,
    this.familyMySeats = 1,
    this.familyMembers = const [],
  });

  int get normalizedTotalSeats => familyTotalSeats < 2 ? 2 : familyTotalSeats;

  int get normalizedMySeats => familyMySeats.clamp(1, normalizedTotalSeats);

  bool get hasActiveFamilySplit => isFamilyShare && familyTotalSeats >= 2;

  /// Effective out-of-pocket amount after Family/Carpool AA split.
  double get effectiveAmount => hasActiveFamilySplit
      ? amount * (normalizedMySeats / normalizedTotalSeats)
      : amount;

  double amountIn(String targetCurrency, Map<String, double> rates) {
    return CurrencyService.convert(effectiveAmount, currency, targetCurrency, rates);
  }

  double fullAmountIn(String targetCurrency, Map<String, double> rates) {
    return CurrencyService.convert(amount, currency, targetCurrency, rates);
  }

  /// Monthly amortized cost in target currency.
  /// Lifetime subscriptions return 0 here (shown separately as lifetime spend).
  double monthlyEquivalentIn(String targetCurrency, Map<String, double> rates) {
    final converted = amountIn(targetCurrency, rates);
    switch (billingCycle) {
      case BillingCycle.weekly:
        return converted * 52.0 / 12.0;
      case BillingCycle.monthly:
        return converted;
      case BillingCycle.quarterly:
        return converted / 3.0;
      case BillingCycle.semiAnnual:
        return converted / 6.0;
      case BillingCycle.yearly:
        return converted / 12.0;
      case BillingCycle.customDays:
        final days = customCycleDays <= 0 ? 30 : customCycleDays;
        return converted * (30.4375 / days);
      case BillingCycle.lifetime:
        return 0.0;
    }
  }

  /// Daily amortized cost in target currency.
  /// Lifetime subscriptions amortize from startDate until [now] (at least 1 day).
  double dailyEquivalentIn(
    String targetCurrency,
    Map<String, double> rates, {
    DateTime? now,
  }) {
    if (billingCycle == BillingCycle.lifetime) {
      final ref = now ?? DateTime.now();
      final daysOwned =
          ref.difference(DateTime(startDate.year, startDate.month, startDate.day)).inDays;
      final divisor = daysOwned <= 0 ? 1 : daysOwned;
      return amountIn(targetCurrency, rates) / divisor;
    }
    return monthlyEquivalentIn(targetCurrency, rates) / 30.4375;
  }

  int daysUntilNextBilling([DateTime? now]) {
    if (billingCycle == BillingCycle.lifetime) return 0;
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final target = DateTime(
      nextBillingDate.year,
      nextBillingDate.month,
      nextBillingDate.day,
    );
    return target.difference(today).inDays;
  }

  String countdownBadgeText([DateTime? now]) {
    if (billingCycle == BillingCycle.lifetime) return '买断';
    if (status == SubscriptionStatus.paused) return '已暂停';
    if (status == SubscriptionStatus.archived) return '已归档';
    if (status == SubscriptionStatus.wishlist) return '心愿单';
    final d = daysUntilNextBilling(now);
    if (d < 0) return '已逾期 ${-d} 天';
    if (d == 0) return '今天';
    if (d == 1) return '明天';
    if (d == 2) return '后天';
    return '$d 天';
  }

  String cycleSummaryText() {
    if (billingCycle == BillingCycle.lifetime) {
      return planName.isNotEmpty ? '$planName · 永久买断' : '永久买断';
    }
    final cycleText = billingCycle == BillingCycle.customDays
        ? '每$customCycleDays天'
        : billingCycle.label;
    return planName.isNotEmpty ? '$planName · $cycleText' : cycleText;
  }

  /// Computes elapsed days and total days in the current billing cycle.
  CycleProgress cycleProgress([DateTime? now]) {
    final ref = now ?? DateTime.now();
    if (billingCycle == BillingCycle.lifetime) {
      return const CycleProgress(elapsedDays: 1, totalDays: 1, fraction: 1.0);
    }
    final today = DateTime(ref.year, ref.month, ref.day);
    final end = DateTime(
      nextBillingDate.year,
      nextBillingDate.month,
      nextBillingDate.day,
    );
    final prev = previousCycleDate(end);
    final total = end.difference(prev).inDays.clamp(1, 3660);
    final elapsed = today.difference(prev).inDays.clamp(0, total);
    return CycleProgress(
      elapsedDays: elapsed,
      totalDays: total,
      fraction: (elapsed / total).clamp(0.0, 1.0),
    );
  }

  DateTime previousCycleDate(DateTime from) {
    switch (billingCycle) {
      case BillingCycle.weekly:
        return from.subtract(const Duration(days: 7));
      case BillingCycle.monthly:
        return _addMonthsClamped(from, -1);
      case BillingCycle.quarterly:
        return _addMonthsClamped(from, -3);
      case BillingCycle.semiAnnual:
        return _addMonthsClamped(from, -6);
      case BillingCycle.yearly:
        return _addMonthsClamped(from, -12);
      case BillingCycle.customDays:
        return from.subtract(Duration(days: customCycleDays <= 0 ? 30 : customCycleDays));
      case BillingCycle.lifetime:
        return from;
    }
  }

  DateTime nextCycleDate([DateTime? from]) {
    final base = from ?? nextBillingDate;
    switch (billingCycle) {
      case BillingCycle.weekly:
        return base.add(const Duration(days: 7));
      case BillingCycle.monthly:
        return _addMonthsClamped(base, 1);
      case BillingCycle.quarterly:
        return _addMonthsClamped(base, 3);
      case BillingCycle.semiAnnual:
        return _addMonthsClamped(base, 6);
      case BillingCycle.yearly:
        return _addMonthsClamped(base, 12);
      case BillingCycle.customDays:
        return base.add(Duration(days: customCycleDays <= 0 ? 30 : customCycleDays));
      case BillingCycle.lifetime:
        return base;
    }
  }

  /// Returns all scheduled billing dates of this subscription falling inside [year]-[month].
  /// Yearly/quarterly/semiAnnual only trigger in their renewal months; weekly/customDays can
  /// trigger multiple times in a month.
  List<DateTime> billingDatesInMonth(int year, int month) {
    if (status != SubscriptionStatus.active || billingCycle == BillingCycle.lifetime) {
      return const [];
    }
    final monthStart = DateTime(year, month, 1);
    final monthEnd = DateTime(year, month + 1, 0);
    final anchor = DateTime(
      nextBillingDate.year,
      nextBillingDate.month,
      nextBillingDate.day,
    );
    final startBoundary = DateTime(startDate.year, startDate.month, startDate.day);

    final dates = <DateTime>[];

    // Walk backwards from anchor if anchor is after monthEnd (for past months)
    var cursor = anchor;
    var guard = 0;
    while (cursor.isAfter(monthEnd) && guard < 240) {
      final prev = previousCycleDate(cursor);
      if (!prev.isBefore(cursor)) break;
      cursor = prev;
      guard++;
    }

    // Walk forwards from cursor if cursor is before monthStart
    guard = 0;
    while (cursor.isBefore(monthStart) && guard < 240) {
      final next = nextCycleDate(cursor);
      if (!next.isAfter(cursor)) break;
      cursor = next;
      guard++;
    }

    // Collect all occurrences inside [monthStart, monthEnd]
    guard = 0;
    while (!cursor.isAfter(monthEnd) && guard < 40) {
      if (!cursor.isBefore(monthStart) && !cursor.isBefore(startBoundary)) {
        dates.add(cursor);
      }
      final next = nextCycleDate(cursor);
      if (!next.isAfter(cursor)) break;
      cursor = next;
      guard++;
    }

    return dates;
  }

  int monthsSinceStart([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final diffMonths = (ref.year - startDate.year) * 12 + (ref.month - startDate.month);
    return diffMonths < 1 ? 1 : diffMonths;
  }

  static DateTime _addMonthsClamped(DateTime date, int monthsToAdd) {
    final totalMonths = date.year * 12 + (date.month - 1) + monthsToAdd;
    final newYear = totalMonths ~/ 12;
    final newMonth = (totalMonths % 12) + 1;
    final lastDayOfMonth = DateTime(newYear, newMonth + 1, 0).day;
    final clampedDay = date.day > lastDayOfMonth ? lastDayOfMonth : date.day;
    return DateTime(newYear, newMonth, clampedDay, date.hour, date.minute);
  }

  /// Computes the next billing date from [startDate] and [billingCycle], rolling forward
  /// by full cycles anchored to [startDate] until the result is >= today.
  static DateTime computeNextBillingDate({
    required DateTime startDate,
    required BillingCycle billingCycle,
    int customCycleDays = 30,
    DateTime? referenceNow,
  }) {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    if (billingCycle == BillingCycle.lifetime) {
      return start;
    }
    final ref = referenceNow ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final safeCustomDays = customCycleDays <= 0 ? 30 : customCycleDays;

    DateTime candidate(int step) {
      switch (billingCycle) {
        case BillingCycle.weekly:
          return start.add(Duration(days: 7 * step));
        case BillingCycle.monthly:
          return _addMonthsClamped(start, 1 * step);
        case BillingCycle.quarterly:
          return _addMonthsClamped(start, 3 * step);
        case BillingCycle.semiAnnual:
          return _addMonthsClamped(start, 6 * step);
        case BillingCycle.yearly:
          return _addMonthsClamped(start, 12 * step);
        case BillingCycle.customDays:
          return start.add(Duration(days: safeCustomDays * step));
        case BillingCycle.lifetime:
          return start;
      }
    }

    var step = 1;
    var next = candidate(step);
    while (next.isBefore(today) && step < 600) {
      step++;
      next = candidate(step);
    }
    return next;
  }

  Subscription copyWith({
    String? id,
    String? name,
    String? planName,
    String? category,
    double? amount,
    String? currency,
    BillingCycle? billingCycle,
    int? customCycleDays,
    DateTime? startDate,
    DateTime? nextBillingDate,
    bool? isTrial,
    DateTime? trialEndDate,
    bool clearTrialEndDate = false,
    SubscriptionStatus? status,
    bool? autoRenew,
    String? autoRecordTime,
    List<int>? reminderDaysList,
    int? reminderHour,
    int? reminderMinute,
    String? cardSkinId,
    String? brandKey,
    String? walletId,
    bool clearWalletId = false,
    String? paymentMethod,
    List<String>? tags,
    Map<String, String>? customFields,
    String? notes,
    int? sortOrder,
    bool? isFamilyShare,
    int? familyTotalSeats,
    int? familyMySeats,
    List<String>? familyMembers,
  }) {
    return Subscription(
      id: id ?? this.id,
      name: name ?? this.name,
      planName: planName ?? this.planName,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      billingCycle: billingCycle ?? this.billingCycle,
      customCycleDays: customCycleDays ?? this.customCycleDays,
      startDate: startDate ?? this.startDate,
      nextBillingDate: nextBillingDate ?? this.nextBillingDate,
      isTrial: isTrial ?? this.isTrial,
      trialEndDate: clearTrialEndDate ? null : (trialEndDate ?? this.trialEndDate),
      status: status ?? this.status,
      autoRenew: autoRenew ?? this.autoRenew,
      autoRecordTime: autoRecordTime ?? this.autoRecordTime,
      reminderDaysList: reminderDaysList ?? this.reminderDaysList,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      cardSkinId: cardSkinId ?? this.cardSkinId,
      brandKey: brandKey ?? this.brandKey,
      walletId: clearWalletId ? null : (walletId ?? this.walletId),
      paymentMethod: paymentMethod ?? this.paymentMethod,
      tags: tags ?? this.tags,
      customFields: customFields ?? this.customFields,
      notes: notes ?? this.notes,
      sortOrder: sortOrder ?? this.sortOrder,
      isFamilyShare: isFamilyShare ?? this.isFamilyShare,
      familyTotalSeats: familyTotalSeats ?? this.familyTotalSeats,
      familyMySeats: familyMySeats ?? this.familyMySeats,
      familyMembers: familyMembers ?? this.familyMembers,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'plan_name': planName,
      'category': category,
      'amount': amount,
      'currency': currency,
      'billing_cycle': billingCycle.name,
      'custom_cycle_days': customCycleDays,
      'start_date': startDate.toIso8601String(),
      'next_billing_date': nextBillingDate.toIso8601String(),
      'is_trial': isTrial ? 1 : 0,
      'trial_end_date': trialEndDate?.toIso8601String(),
      'status': status.name,
      'auto_renew': autoRenew ? 1 : 0,
      'auto_record_time': autoRecordTime,
      'reminder_days_json': jsonEncode(reminderDaysList),
      'reminder_hour': reminderHour,
      'reminder_minute': reminderMinute,
      'card_skin_id': cardSkinId,
      'brand_key': brandKey,
      'wallet_id': walletId,
      'payment_method': paymentMethod,
      'tags_json': jsonEncode(tags),
      'custom_fields_json': jsonEncode(customFields),
      'notes': notes,
      'sort_order': sortOrder,
      'is_family_share': isFamilyShare ? 1 : 0,
      'family_total_seats': familyTotalSeats,
      'family_my_seats': familyMySeats,
      'family_members_json': jsonEncode(familyMembers),
    };
  }

  static double _asDouble(dynamic v, [double fallback = 0.0]) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString().trim() ?? '') ?? fallback;
  }

  static int _asInt(dynamic v, [int fallback = 0]) {
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString().trim() ?? '') ?? fallback;
  }

  static bool _asBool(dynamic v, [bool fallback = false]) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    final s = v?.toString().trim().toLowerCase() ?? '';
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
    return fallback;
  }

  static DateTime _asDate(dynamic v, DateTime fallback) {
    final s = v?.toString().trim() ?? '';
    if (s.isEmpty) return fallback;
    return DateTime.tryParse(s) ?? fallback;
  }

  static DateTime? _asNullableDate(dynamic v) {
    final s = v?.toString().trim() ?? '';
    if (s.isEmpty) return null;
    return DateTime.tryParse(s);
  }

  static List<int> _asIntList(dynamic raw, List<int> fallback) {
    if (raw is List) {
      final out = raw.map((e) => _asInt(e, -1)).where((e) => e >= 0).toList();
      return out.isNotEmpty ? out : fallback;
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final out =
              decoded.map((e) => _asInt(e, -1)).where((e) => e >= 0).toList();
          if (out.isNotEmpty) return out;
        }
      } catch (_) {}
    }
    return fallback;
  }

  static List<String> _asStringList(dynamic raw) {
    if (raw is List) {
      return raw
          .map((e) => e?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .map((e) => e?.toString() ?? '')
              .where((s) => s.isNotEmpty)
              .toList();
        }
      } catch (_) {}
    }
    return const [];
  }

  static Map<String, String> _asStringMap(dynamic raw) {
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return decoded
              .map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
        }
      } catch (_) {}
    }
    return const {};
  }

  factory Subscription.fromMap(Map<String, dynamic> map) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final name = (map['name'] ?? map['title'])?.toString() ?? '';
    final startDate = _asDate(map['start_date'] ?? map['startDate'], today);
    final nextBillingDate = _asDate(
      map['next_billing_date'] ?? map['nextBillingDate'],
      startDate.add(const Duration(days: 30)),
    );
    final rawId = map['id']?.toString().trim() ?? '';
    final currency = map['currency']?.toString().trim() ?? '';
    final category = map['category']?.toString().trim() ?? '';
    final autoRec =
        (map['auto_record_time'] ?? map['autoRecordTime'])?.toString().trim() ??
            '';
    final skin =
        (map['card_skin_id'] ?? map['cardSkinId'])?.toString().trim() ?? '';
    final payMethod =
        (map['payment_method'] ?? map['paymentMethod'])?.toString().trim() ?? '';

    return Subscription(
      id: rawId.isNotEmpty
          ? rawId
          : 'sub_${name.hashCode}_${startDate.millisecondsSinceEpoch}',
      name: name,
      planName: (map['plan_name'] ?? map['planName'])?.toString() ?? '',
      category: category.isNotEmpty ? category : '效率办公',
      amount: _asDouble(map['amount']),
      currency: currency.isNotEmpty ? currency : 'CNY',
      billingCycle: BillingCycle.fromName(
          (map['billing_cycle'] ?? map['billingCycle'])?.toString()),
      customCycleDays:
          _asInt(map['custom_cycle_days'] ?? map['customCycleDays'], 30),
      startDate: startDate,
      nextBillingDate: nextBillingDate,
      isTrial: _asBool(map['is_trial'] ?? map['isTrial']),
      trialEndDate: _asNullableDate(map['trial_end_date'] ?? map['trialEndDate']),
      status: SubscriptionStatus.fromName(map['status']?.toString()),
      autoRenew: _asBool(map['auto_renew'] ?? map['autoRenew'], true),
      autoRecordTime: autoRec.isNotEmpty ? autoRec : '09:00',
      reminderDaysList: _asIntList(
          map['reminder_days_json'] ?? map['reminderDaysList'], const [1]),
      reminderHour:
          _asInt(map['reminder_hour'] ?? map['reminderHour'], 9),
      reminderMinute:
          _asInt(map['reminder_minute'] ?? map['reminderMinute'], 0),
      cardSkinId: skin.isNotEmpty ? skin : 'alabaster',
      brandKey: (map['brand_key'] ?? map['brandKey'])?.toString() ?? '',
      walletId: (map['wallet_id'] ?? map['walletId'])?.toString(),
      paymentMethod: payMethod.isNotEmpty ? payMethod : '默认支付',
      tags: _asStringList(map['tags_json'] ?? map['tags']),
      customFields:
          _asStringMap(map['custom_fields_json'] ?? map['customFields']),
      notes: map['notes']?.toString() ?? '',
      sortOrder: _asInt(map['sort_order'] ?? map['sortOrder'], 0),
      isFamilyShare:
          _asBool(map['is_family_share'] ?? map['isFamilyShare']),
      familyTotalSeats:
          _asInt(map['family_total_seats'] ?? map['familyTotalSeats'], 1),
      familyMySeats:
          _asInt(map['family_my_seats'] ?? map['familyMySeats'], 1),
      familyMembers:
          _asStringList(map['family_members_json'] ?? map['familyMembers']),
    );
  }

  Map<String, dynamic> toJson() => toMap();
  factory Subscription.fromJson(Map<String, dynamic> json) => Subscription.fromMap(json);
}
