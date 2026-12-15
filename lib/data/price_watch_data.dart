import 'dart:convert';

import '../services/currency_service.dart';
import '../services/http_fetcher.dart';

class PricePoint {
  final DateTime date;
  final double price;
  final String note;
  final bool isLive;

  const PricePoint({
    required this.date,
    required this.price,
    this.note = '',
    this.isLive = false,
  });

  String get isoDate =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
        'date': isoDate,
        'price': price,
        'note': note,
        'live': isLive,
      };

  factory PricePoint.fromJson(Map<String, dynamic> json) {
    final rawDate = (json['date'] as String?) ?? '';
    final parsed = DateTime.tryParse(rawDate) ?? DateTime.now();
    return PricePoint(
      date: DateTime(parsed.year, parsed.month, parsed.day),
      price: (json['price'] as num).toDouble(),
      note: (json['note'] as String?) ?? '',
      isLive: json['live'] == true,
    );
  }
}

class RegionalQuote {
  final String region;
  final double amount;
  final String currency;
  final bool isLowPriceRegion;
  final bool isLiveFetched;

  const RegionalQuote({
    required this.region,
    required this.amount,
    required this.currency,
    this.isLowPriceRegion = false,
    this.isLiveFetched = false,
  });

  double convertedTo(String targetCurrency, Map<String, double> rates) {
    return CurrencyService.convert(amount, currency, targetCurrency, rates);
  }

  Map<String, dynamic> toJson() => {
        'region': region,
        'amount': amount,
        'currency': currency,
        'tier': isLowPriceRegion ? 'low' : 'common',
        'live': isLiveFetched,
      };

  factory RegionalQuote.fromJson(Map<String, dynamic> json) {
    final currency = (json['currency'] as String?) ?? 'USD';
    final tier = json['tier'] as String?;
    return RegionalQuote(
      region: (json['region'] as String?) ?? '',
      amount: (json['amount'] as num).toDouble(),
      currency: currency,
      isLowPriceRegion: tier == 'low' ||
          json['isLowPriceRegion'] == true ||
          CurrencyService.infoFor(currency).isLowPriceRegion,
      isLiveFetched: json['live'] == true || json['isLiveFetched'] == true,
    );
  }
}

class PriceWatchItem {
  final String id;
  final String name;
  final String brandKey;
  final String planName;
  final String sourceLabel;
  final String currency;
  final List<PricePoint> history;
  final List<RegionalQuote> regionalQuotes;

  const PriceWatchItem({
    required this.id,
    required this.name,
    required this.brandKey,
    required this.planName,
    this.sourceLabel = '官网网页版',
    required this.currency,
    required this.history,
    required this.regionalQuotes,
  });

  List<double> get priceHistory => history.map((e) => e.price).toList();

  double get currentPrice => history.isNotEmpty ? history.last.price : 0.0;

  double get previousPrice =>
      history.length >= 2 ? history[history.length - 2].price : currentPrice;

  bool get isPriceDropped => currentPrice < previousPrice - 0.001;
  bool get isPriceIncreased => currentPrice > previousPrice + 0.001;

  bool get hasLiveQuotes => regionalQuotes.any((q) => q.isLiveFetched);

  int get liveQuoteCount =>
      regionalQuotes.where((q) => q.isLiveFetched).length;

  int get totalQuoteCount => regionalQuotes.length;

  PricePoint get lowestPoint {
    if (history.isEmpty) {
      return PricePoint(date: DateTime.now(), price: 0.0);
    }
    return history.reduce((a, b) => a.price <= b.price ? a : b);
  }

  PricePoint get highestPoint {
    if (history.isEmpty) {
      return PricePoint(date: DateTime.now(), price: 0.0);
    }
    return history.reduce((a, b) => a.price >= b.price ? a : b);
  }

  /// Returns the effective price point on [targetDate] (latest point <= targetDate,
  /// or earliest available point if [targetDate] predates all recorded snapshots).
  PricePoint pricePointOnDate(DateTime targetDate) {
    if (history.isEmpty) {
      return PricePoint(date: targetDate, price: currentPrice);
    }
    final sorted = List<PricePoint>.from(history)
      ..sort((a, b) => a.date.compareTo(b.date));
    final day = DateTime(targetDate.year, targetDate.month, targetDate.day);
    var matched = sorted.first;
    for (final pt in sorted) {
      final ptDay = DateTime(pt.date.year, pt.date.month, pt.date.day);
      if (!ptDay.isAfter(day)) {
        matched = pt;
      } else {
        break;
      }
    }
    return matched;
  }

  List<PricePoint> historyInDays(int? days) {
    final sorted = List<PricePoint>.from(history)
      ..sort((a, b) => a.date.compareTo(b.date));
    if (days == null || sorted.length <= 2) return sorted;
    final cutoff = (sorted.isNotEmpty ? sorted.last.date : DateTime.now())
        .subtract(Duration(days: days));
    final filtered = sorted.where((p) => !p.date.isBefore(cutoff)).toList();
    if (filtered.length >= 2) return filtered;
    return sorted.length >= 2 ? sorted.sublist(sorted.length - 2) : sorted;
  }

  PriceWatchItem copyWithPrice(double newPrice, {String note = '手动录入最新价'}) {
    final now = DateTime.now();
    return copyWithPoint(
      PricePoint(
        date: DateTime(now.year, now.month, now.day),
        price: newPrice,
        note: note,
      ),
    );
  }

  PriceWatchItem copyWithPoint(PricePoint point) {
    final next = List<PricePoint>.from(history);
    final idx = next.indexWhere((p) => p.isoDate == point.isoDate);
    if (idx >= 0) {
      next[idx] = point;
    } else {
      next.add(point);
    }
    next.sort((a, b) => a.date.compareTo(b.date));
    return PriceWatchItem(
      id: id,
      name: name,
      brandKey: brandKey,
      planName: planName,
      sourceLabel: sourceLabel,
      currency: currency,
      history: next,
      regionalQuotes: regionalQuotes,
    );
  }

  PriceWatchItem mergeLivePayload(Map<String, dynamic> liveService) {
    final rawQuotes = liveService['quotes'];
    final nextQuotes = <RegionalQuote>[...regionalQuotes];
    if (rawQuotes is List) {
      final parsed = rawQuotes
          .whereType<Map<String, dynamic>>()
          .map(RegionalQuote.fromJson)
          .toList();
      if (parsed.isNotEmpty) {
        nextQuotes
          ..clear()
          ..addAll(parsed);
      }
    }

    final mergedHistoryMap = <String, PricePoint>{
      for (final p in history) p.isoDate: p,
    };
    final rawHist = liveService['history'];
    if (rawHist is List) {
      for (final entry in rawHist) {
        if (entry is Map<String, dynamic>) {
          try {
            final pt = PricePoint.fromJson(entry);
            final existing = mergedHistoryMap[pt.isoDate];
            if (existing == null || (!existing.isLive && pt.isLive)) {
              mergedHistoryMap[pt.isoDate] = pt;
            }
          } catch (_) {}
        }
      }
    }

    final rawPrimary = liveService['primaryAmount'];
    if (rawPrimary is num &&
        rawPrimary > 0 &&
        nextQuotes.any((q) => q.isLiveFetched)) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final iso =
          '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
      final existing = mergedHistoryMap[iso];
      if (existing == null ||
          (existing.price - rawPrimary.toDouble()).abs() > 0.001) {
        mergedHistoryMap[iso] = PricePoint(
          date: today,
          price: rawPrimary.toDouble(),
          note: '官网实时抓取',
          isLive: true,
        );
      }
    }

    final nextHistory = mergedHistoryMap.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    return PriceWatchItem(
      id: id,
      name: name,
      brandKey: brandKey,
      planName: planName,
      sourceLabel: (liveService['sourceLabel'] as String?) ?? sourceLabel,
      currency: currency,
      history: nextHistory,
      regionalQuotes: nextQuotes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'brandKey': brandKey,
        'planName': planName,
        'sourceLabel': sourceLabel,
        'currency': currency,
        'history': history.map((e) => e.toJson()).toList(),
        'regionalQuotes': regionalQuotes.map((e) => e.toJson()).toList(),
      };

  factory PriceWatchItem.fromJson(Map<String, dynamic> json) {
    final histRaw = json['history'] as List<dynamic>? ?? const [];
    final quotesRaw = json['regionalQuotes'] as List<dynamic>? ?? const [];
    return PriceWatchItem(
      id: json['id'] as String,
      name: json['name'] as String,
      brandKey: json['brandKey'] as String,
      planName: json['planName'] as String,
      sourceLabel: (json['sourceLabel'] as String?) ?? '官网网页版',
      currency: json['currency'] as String,
      history: histRaw
          .whereType<Map<String, dynamic>>()
          .map(PricePoint.fromJson)
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date)),
      regionalQuotes: quotesRaw
          .whereType<Map<String, dynamic>>()
          .map(RegionalQuote.fromJson)
          .toList(),
    );
  }
}

class LivePriceSyncResult {
  final Map<String, Map<String, dynamic>> servicesById;
  final String source;
  final DateTime updatedAt;
  final int liveQuoteCount;
  final int totalQuoteCount;
  final bool kvEnabled;

  const LivePriceSyncResult({
    required this.servicesById,
    required this.source,
    required this.updatedAt,
    required this.liveQuoteCount,
    this.totalQuoteCount = 0,
    required this.kvEnabled,
  });
}

class HistoricalPriceLookupResult {
  final PricePoint point;
  final PricePoint latestPoint;
  final double diffAmount;
  final double diffPercent;
  final bool isFromServer;

  const HistoricalPriceLookupResult({
    required this.point,
    required this.latestPoint,
    required this.diffAmount,
    required this.diffPercent,
    required this.isFromServer,
  });
}

class PriceMonitorService {
  static const String primaryPricesUrl =
      'https://prices.subly.abits.top/api/prices';
  static const String fallbackPricesUrl = 'https://subly.abits.top/api/prices';
  static const String historyEndpoint =
      'https://prices.subly.abits.top/api/prices/history';

  static LivePriceSyncResult? parsePricesResponse(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;
      final servicesById = <String, Map<String, dynamic>>{};

      final rawServices = decoded['services'];
      if (rawServices is Map<String, dynamic>) {
        rawServices.forEach((k, v) {
          if (v is Map<String, dynamic>) {
            servicesById[k] = v;
          }
        });
      }
      final rawItems = decoded['items'];
      if (rawItems is List) {
        for (final entry in rawItems) {
          if (entry is Map<String, dynamic>) {
            final id = entry['id'] as String?;
            if (id != null && id.isNotEmpty) {
              servicesById.putIfAbsent(id, () => entry);
            }
          }
        }
      }
      if (servicesById.isEmpty) return null;

      final updatedRaw =
          (decoded['updatedAt'] ?? decoded['fetchedAt']) as String?;
      final updatedAt = updatedRaw != null
          ? (DateTime.tryParse(updatedRaw) ?? DateTime.now())
          : DateTime.now();
      return LivePriceSyncResult(
        servicesById: servicesById,
        source: (decoded['source'] as String?) ?? '官网网页版实时抓取',
        updatedAt: updatedAt,
        liveQuoteCount: (decoded['liveQuoteCount'] as num?)?.toInt() ?? 0,
        totalQuoteCount: (decoded['totalQuoteCount'] as num?)?.toInt() ?? 0,
        kvEnabled: decoded['kvEnabled'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<LivePriceSyncResult?> fetchLivePrices({
    bool forceFresh = false,
  }) async {
    final endpoints = [
      if (forceFresh) '$primaryPricesUrl?fresh=1' else primaryPricesUrl,
      fallbackPricesUrl,
    ];
    for (final endpoint in endpoints) {
      final body = await fetchText(
        endpoint,
        timeout: const Duration(seconds: 9),
      );
      if (body != null && body.isNotEmpty) {
        final parsed = parsePricesResponse(body);
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  static Future<HistoricalPriceLookupResult?> fetchHistoryForDate(
    String serviceId,
    DateTime date,
  ) async {
    final iso =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final url =
        '$historyEndpoint?service=${Uri.encodeQueryComponent(serviceId)}&date=$iso';
    final body = await fetchText(url, timeout: const Duration(seconds: 6));
    if (body == null || body.isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic> || decoded['ok'] != true) {
        return null;
      }
      final ptMap = decoded['point'] as Map<String, dynamic>?;
      final latestMap = decoded['latestPoint'] as Map<String, dynamic>?;
      if (ptMap == null || latestMap == null) return null;
      return HistoricalPriceLookupResult(
        point: PricePoint.fromJson(ptMap),
        latestPoint: PricePoint.fromJson(latestMap),
        diffAmount: (decoded['diffAmount'] as num?)?.toDouble() ?? 0.0,
        diffPercent: (decoded['diffPercent'] as num?)?.toDouble() ?? 0.0,
        isFromServer: true,
      );
    } catch (_) {
      return null;
    }
  }
}

class PriceWatchPresets {
  static List<PriceWatchItem> initialItems() => [
        PriceWatchItem(
          id: 'pw_chatgpt_plus',
          name: 'ChatGPT Plus',
          brandKey: 'chatgpt_plus',
          planName: 'Plus 月费 · 官网网页版',
          sourceLabel: 'OpenAI 官网网页版',
          currency: 'USD',
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 20.00, note: 'Plus 网页定价'),
            PricePoint(date: DateTime(2026, 2, 15), price: 20.00, note: '网页直付原价'),
            PricePoint(date: DateTime(2026, 4, 20), price: 20.00, note: 'Q2 官网稳定价'),
            PricePoint(date: DateTime(2026, 7, 1), price: 20.00, note: '免苹果内购加价'),
            PricePoint(date: DateTime(2026, 9, 15), price: 20.00, note: '秋季常规价'),
            PricePoint(date: DateTime(2026, 12, 1), price: 20.00, note: '当前官网月费'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '美国', amount: 20.00, currency: 'USD'),
            RegionalQuote(region: '日本', amount: 3000, currency: 'JPY'),
            RegionalQuote(region: '欧洲区', amount: 23.00, currency: 'EUR'),
            RegionalQuote(region: '菲律宾', amount: 1190, currency: 'PHP', isLowPriceRegion: true),
            RegionalQuote(region: '越南', amount: 529000, currency: 'VND', isLowPriceRegion: true),
            RegionalQuote(region: '泰国', amount: 699, currency: 'THB', isLowPriceRegion: true),
            RegionalQuote(region: '印度', amount: 1999, currency: 'INR', isLowPriceRegion: true),
            RegionalQuote(region: '巴西', amount: 109.90, currency: 'BRL', isLowPriceRegion: true),
          ],
        ),
        PriceWatchItem(
          id: 'pw_claude',
          name: 'Claude Pro',
          brandKey: 'claude',
          planName: 'Pro / Max 月费 · 官网实时抓取',
          sourceLabel: 'Anthropic 官网网页版',
          currency: 'USD',
          history: [
            PricePoint(date: DateTime(2025, 12, 10), price: 20.00, note: 'Pro 网页月费'),
            PricePoint(date: DateTime(2026, 3, 1), price: 20.00, note: '春季稳定价'),
            PricePoint(date: DateTime(2026, 6, 1), price: 20.00, note: '年中网页价'),
            PricePoint(date: DateTime(2026, 9, 1), price: 20.00, note: '官网直付原价'),
            PricePoint(date: DateTime(2026, 12, 1), price: 20.00, note: '当前官网月费'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '美国 (月付)', amount: 20.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: '美国 (年付折算)', amount: 17.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: 'Max 月付 (官网)', amount: 100.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: '新加坡', amount: 27.98, currency: 'SGD'),
            RegionalQuote(region: '日本', amount: 3000, currency: 'JPY'),
            RegionalQuote(region: '菲律宾', amount: 1150, currency: 'PHP', isLowPriceRegion: true),
            RegionalQuote(region: '马来西亚', amount: 89.90, currency: 'MYR', isLowPriceRegion: true),
            RegionalQuote(region: '印度', amount: 1799, currency: 'INR', isLowPriceRegion: true),
          ],
        ),
        PriceWatchItem(
          id: 'pw_spotify',
          name: 'Spotify Premium',
          brandKey: 'spotify',
          planName: 'Individual 月费 · 18 区官网实抓',
          sourceLabel: 'Spotify 官网网页版',
          currency: 'USD',
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 11.99, note: 'US 调价前月费'),
            PricePoint(date: DateTime(2026, 3, 1), price: 11.99, note: 'Q1 官网原价'),
            PricePoint(date: DateTime(2026, 5, 10), price: 11.99, note: '调价前最后一期'),
            PricePoint(date: DateTime(2026, 8, 15), price: 12.99, note: r'北美上调至 $12.99'),
            PricePoint(date: DateTime(2026, 10, 10), price: 12.99, note: '官网稳态价格'),
            PricePoint(date: DateTime(2026, 12, 1), price: 12.99, note: '当前网页版定价'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '美国', amount: 12.99, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: '香港', amount: 78.00, currency: 'HKD', isLiveFetched: true),
            RegionalQuote(region: '日本', amount: 1080, currency: 'JPY', isLiveFetched: true),
            RegionalQuote(region: '新加坡', amount: 11.98, currency: 'SGD', isLiveFetched: true),
            RegionalQuote(region: '尼日利亚', amount: 1300, currency: 'NGN', isLowPriceRegion: true),
            RegionalQuote(region: '埃及', amount: 79, currency: 'EGP', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '巴基斯坦', amount: 379, currency: 'PKR', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '印度', amount: 139, currency: 'INR', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '土耳其', amount: 115.00, currency: 'TRY', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '越南', amount: 65000, currency: 'VND', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '菲律宾', amount: 169, currency: 'PHP', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '印尼', amount: 59900, currency: 'IDR', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '乌克兰', amount: 4.99, currency: 'USD', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '泰国', amount: 149, currency: 'THB', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '马来西亚', amount: 17.50, currency: 'MYR', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '南非', amount: 69.99, currency: 'ZAR', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '巴西', amount: 23.90, currency: 'BRL', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '哥伦比亚', amount: 18500, currency: 'COP', isLowPriceRegion: true, isLiveFetched: true),
          ],
        ),
        PriceWatchItem(
          id: 'pw_youtube',
          name: 'YouTube Premium',
          brandKey: 'youtube',
          planName: '个人月费 · 15 区参考对比',
          sourceLabel: 'YouTube 官网定价参考',
          currency: 'USD',
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 13.99, note: 'US 网页版基准价'),
            PricePoint(date: DateTime(2026, 3, 15), price: 13.99, note: '避开 iOS 30% 税价'),
            PricePoint(date: DateTime(2026, 6, 15), price: 13.99, note: '年中网页价'),
            PricePoint(date: DateTime(2026, 9, 15), price: 13.99, note: '多区里拉/比索微调'),
            PricePoint(date: DateTime(2026, 12, 1), price: 13.99, note: '当前网页版价'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '香港', amount: 78.00, currency: 'HKD'),
            RegionalQuote(region: '日本', amount: 1280, currency: 'JPY'),
            RegionalQuote(region: '美国', amount: 13.99, currency: 'USD'),
            RegionalQuote(region: '台湾', amount: 199, currency: 'TWD'),
            RegionalQuote(region: '尼日利亚', amount: 1700, currency: 'NGN', isLowPriceRegion: true),
            RegionalQuote(region: '埃及', amount: 89.99, currency: 'EGP', isLowPriceRegion: true),
            RegionalQuote(region: '土耳其', amount: 79.99, currency: 'TRY', isLowPriceRegion: true),
            RegionalQuote(region: '印度', amount: 149, currency: 'INR', isLowPriceRegion: true),
            RegionalQuote(region: '巴基斯坦', amount: 479, currency: 'PKR', isLowPriceRegion: true),
            RegionalQuote(region: '越南', amount: 79000, currency: 'VND', isLowPriceRegion: true),
            RegionalQuote(region: '菲律宾', amount: 189, currency: 'PHP', isLowPriceRegion: true),
            RegionalQuote(region: '印尼', amount: 69000, currency: 'IDR', isLowPriceRegion: true),
            RegionalQuote(region: '马来西亚', amount: 20.90, currency: 'MYR', isLowPriceRegion: true),
            RegionalQuote(region: '泰国', amount: 179, currency: 'THB', isLowPriceRegion: true),
            RegionalQuote(region: '哥伦比亚', amount: 20900, currency: 'COP', isLowPriceRegion: true),
          ],
        ),
        PriceWatchItem(
          id: 'pw_netflix',
          name: 'Netflix 4K 高级版',
          brandKey: 'netflix',
          planName: '4K Premium 月费 · 16 区官网实抓',
          sourceLabel: 'Netflix 官网帮助中心',
          currency: 'USD',
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 22.99, note: '北美 4K 调价前月费'),
            PricePoint(date: DateTime(2026, 2, 1), price: 22.99, note: 'Q1 原价稳定'),
            PricePoint(date: DateTime(2026, 4, 15), price: 24.99, note: '春季北美上调档'),
            PricePoint(date: DateTime(2026, 8, 1), price: 26.99, note: 'US 4K Premium 官网标准价'),
            PricePoint(date: DateTime(2026, 10, 1), price: 26.99, note: '官网帮助中心公开价'),
            PricePoint(date: DateTime(2026, 12, 1), price: 26.99, note: '当前官网月费'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '香港', amount: 118.00, currency: 'HKD', isLiveFetched: true),
            RegionalQuote(region: '日本', amount: 2590, currency: 'JPY', isLiveFetched: true),
            RegionalQuote(region: '美国', amount: 26.99, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: '台湾', amount: 460, currency: 'TWD', isLiveFetched: true),
            RegionalQuote(region: '巴基斯坦', amount: 1100, currency: 'PKR', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '埃及', amount: 270, currency: 'EGP', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '尼日利亚', amount: 8500, currency: 'NGN', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '土耳其', amount: 499.99, currency: 'TRY', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '印度', amount: 649, currency: 'INR', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '菲律宾', amount: 619, currency: 'PHP', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '越南', amount: 318000, currency: 'VND', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '南非', amount: 229, currency: 'ZAR', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '哥伦比亚', amount: 50900, currency: 'COP', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '印尼', amount: 186000, currency: 'IDR', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '泰国', amount: 419, currency: 'THB', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '马来西亚', amount: 69.90, currency: 'MYR', isLowPriceRegion: true, isLiveFetched: true),
          ],
        ),
        PriceWatchItem(
          id: 'pw_icloud',
          name: 'iCloud+ 200GB',
          brandKey: 'icloud',
          planName: '家庭共享云存储 · 17 区官网实抓',
          sourceLabel: 'Apple 全球网页定价',
          currency: 'CNY',
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 21.00, note: '国区 200GB 官网月费'),
            PricePoint(date: DateTime(2026, 3, 1), price: 21.00, note: '价格平稳'),
            PricePoint(date: DateTime(2026, 6, 15), price: 21.00, note: '年中苹果定价稳定'),
            PricePoint(date: DateTime(2026, 9, 15), price: 21.00, note: '多区随汇率小幅浮动'),
            PricePoint(date: DateTime(2026, 12, 1), price: 21.00, note: '当前官网月费'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '中国大陆', amount: 21.00, currency: 'CNY', isLiveFetched: true),
            RegionalQuote(region: '香港', amount: 23.00, currency: 'HKD', isLiveFetched: true),
            RegionalQuote(region: '美国', amount: 2.99, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: '日本', amount: 540, currency: 'JPY', isLiveFetched: true),
            RegionalQuote(region: '台湾', amount: 90, currency: 'TWD', isLiveFetched: true),
            RegionalQuote(region: '埃及', amount: 179.99, currency: 'EGP', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '土耳其', amount: 169.99, currency: 'TRY', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '尼日利亚', amount: 4500, currency: 'NGN', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '印度', amount: 219, currency: 'INR', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '越南', amount: 89000, currency: 'VND', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '巴西', amount: 19.90, currency: 'BRL', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '泰国', amount: 99, currency: 'THB', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '马来西亚', amount: 11.90, currency: 'MYR', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '印尼', amount: 59000, currency: 'IDR', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '菲律宾', amount: 199, currency: 'PHP', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '哥伦比亚', amount: 12900, currency: 'COP', isLowPriceRegion: true, isLiveFetched: true),
            RegionalQuote(region: '南非', amount: 59.99, currency: 'ZAR', isLowPriceRegion: true, isLiveFetched: true),
          ],
        ),
        PriceWatchItem(
          id: 'pw_google_ai',
          name: 'Google AI Pro',
          brandKey: 'google_ai',
          planName: '2TB 云盘 + Gemini Advanced 月费',
          sourceLabel: 'Google One 官网参考',
          currency: 'USD',
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 19.99, note: 'Google One AI Premium'),
            PricePoint(date: DateTime(2026, 3, 1), price: 19.99, note: '更名 AI Pro 同价'),
            PricePoint(date: DateTime(2026, 7, 1), price: 19.99, note: '年中官网标准价'),
            PricePoint(date: DateTime(2026, 10, 1), price: 19.99, note: '网页直付价'),
            PricePoint(date: DateTime(2026, 12, 1), price: 19.99, note: '当前官网月费'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '美国', amount: 19.99, currency: 'USD'),
            RegionalQuote(region: '日本', amount: 2900, currency: 'JPY'),
            RegionalQuote(region: '香港', amount: 158.00, currency: 'HKD'),
            RegionalQuote(region: '土耳其', amount: 719.99, currency: 'TRY', isLowPriceRegion: true),
            RegionalQuote(region: '菲律宾', amount: 1100, currency: 'PHP', isLowPriceRegion: true),
            RegionalQuote(region: '印尼', amount: 309000, currency: 'IDR', isLowPriceRegion: true),
            RegionalQuote(region: '泰国', amount: 750, currency: 'THB', isLowPriceRegion: true),
            RegionalQuote(region: '马来西亚', amount: 97.99, currency: 'MYR', isLowPriceRegion: true),
            RegionalQuote(region: '印度', amount: 1950, currency: 'INR', isLowPriceRegion: true),
          ],
        ),
        PriceWatchItem(
          id: 'pw_cursor',
          name: 'Cursor 会员',
          brandKey: 'cursor',
          planName: '官网网页版多档实时抓取',
          sourceLabel: 'Cursor 官网网页版',
          currency: 'USD',
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 20.00, note: 'Pro 全球统一定价'),
            PricePoint(date: DateTime(2026, 4, 1), price: 20.00, note: '月付原价'),
            PricePoint(date: DateTime(2026, 8, 1), price: 20.00, note: '全球统一 USD 结算'),
            PricePoint(date: DateTime(2026, 12, 1), price: 8.00, note: r'官网上线 Plus $8/月档'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: 'Plus (官网网页版)', amount: 8.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: 'Premium (官网网页版)', amount: 30.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: 'Super (官网网页版)', amount: 100.00, currency: 'USD', isLiveFetched: true),
          ],
        ),
        PriceWatchItem(
          id: 'pw_obsidian',
          name: 'Obsidian Sync',
          brandKey: 'obsidian',
          planName: 'Sync 云同步 · 官网实时抓取',
          sourceLabel: 'Obsidian 官网网页版',
          currency: 'USD',
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 8.00, note: '旧版 Sync 月付'),
            PricePoint(date: DateTime(2026, 3, 1), price: 8.00, note: '降价前原价'),
            PricePoint(date: DateTime(2026, 5, 1), price: 4.00, note: r'推出 $4/月 Standard 档'),
            PricePoint(date: DateTime(2026, 8, 15), price: 4.00, note: '网页直付长期价'),
            PricePoint(date: DateTime(2026, 12, 1), price: 4.00, note: '当前官网最低档'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: 'Sync 年付折算', amount: 4.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: 'Sync 按月付费', amount: 5.00, currency: 'USD', isLiveFetched: true),
          ],
        ),
      ];
}
