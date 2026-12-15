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
  final double? familyAmount;
  final int familySeats;

  const RegionalQuote({
    required this.region,
    required this.amount,
    required this.currency,
    this.isLowPriceRegion = false,
    this.isLiveFetched = false,
    this.familyAmount,
    this.familySeats = 0,
  });

  bool get supportsFamily => familyAmount != null && familyAmount! > 0 && familySeats >= 2;

  double? get perSeatFamilyAmount =>
      supportsFamily ? familyAmount! / familySeats : null;

  double convertedTo(String targetCurrency, Map<String, double> rates) {
    return CurrencyService.convert(amount, currency, targetCurrency, rates);
  }

  double? familyConvertedTo(String targetCurrency, Map<String, double> rates) {
    if (familyAmount == null) return null;
    return CurrencyService.convert(familyAmount!, currency, targetCurrency, rates);
  }

  double? perSeatFamilyConvertedTo(
      String targetCurrency, Map<String, double> rates) {
    final perSeat = perSeatFamilyAmount;
    if (perSeat == null) return null;
    return CurrencyService.convert(perSeat, currency, targetCurrency, rates);
  }

  Map<String, dynamic> toJson() => {
        'region': region,
        'amount': amount,
        'currency': currency,
        'tier': isLowPriceRegion ? 'low' : 'common',
        'live': isLiveFetched,
        if (familyAmount != null) 'familyAmount': familyAmount,
        if (familySeats > 0) 'familySeats': familySeats,
      };

  factory RegionalQuote.fromJson(Map<String, dynamic> json) {
    final currency = (json['currency'] as String?) ?? 'USD';
    final tier = json['tier'] as String?;
    final rawFam = json['familyAmount'];
    final famAmt = rawFam is num ? rawFam.toDouble() : double.tryParse(rawFam?.toString() ?? '');
    final rawSeats = json['familySeats'];
    final seats = rawSeats is num ? rawSeats.toInt() : int.tryParse(rawSeats?.toString() ?? '') ?? 0;

    return RegionalQuote(
      region: (json['region'] as String?) ?? '',
      amount: (json['amount'] as num).toDouble(),
      currency: currency,
      isLowPriceRegion: tier == 'low' ||
          json['isLowPriceRegion'] == true ||
          CurrencyService.infoFor(currency).isLowPriceRegion,
      isLiveFetched: json['live'] == true || json['isLiveFetched'] == true,
      familyAmount: famAmt,
      familySeats: seats,
    );
  }
}

List<String> _sourceNames(Object? value) => value is List
    ? value.whereType<String>().map((s) => s.trim()).where((s) => s.isNotEmpty).toSet().toList()
    : const [];

class PriceWatchItem {
  final List<String> sourcesUsed;
  final String id;
  final String name;
  final String brandKey;
  final String planName;
  final String sourceLabel;
  final String currency;
  final int familySeats;
  final List<PricePoint> history;
  final List<RegionalQuote> regionalQuotes;
  final Map<String, List<PricePoint>> regionHistory;

  const PriceWatchItem({
    required this.id,
    required this.name,
    required this.brandKey,
    required this.planName,
    this.sourceLabel = '官网网页版',
    required this.currency,
    this.familySeats = 1,
    required this.history,
    required this.regionalQuotes,
    this.sourcesUsed = const [],
    this.regionHistory = const {},
  });

  bool get supportsFamilyPricing =>
      familySeats >= 2 && regionalQuotes.any((q) => q.supportsFamily);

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

  bool hasCountry(String country) {
    if (country.isEmpty) return true;
    return regionalQuotes.any(
      (q) => q.region == country || q.region.startsWith('$country '),
    );
  }

  RegionalQuote? quoteForCountry(String country) {
    for (final q in regionalQuotes) {
      if (q.region == country || q.region.startsWith('$country ')) return q;
    }
    return null;
  }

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

  /// Returns the effective price point on [targetDate] from [pointsOverride] or primary [history].
  PricePoint pricePointOnDate(
    DateTime targetDate, {
    List<PricePoint>? pointsOverride,
  }) {
    final source = pointsOverride ?? history;
    if (source.isEmpty) {
      return PricePoint(date: targetDate, price: currentPrice);
    }
    final sorted = List<PricePoint>.from(source)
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

  static List<PricePoint> _filterPointsByDays(List<PricePoint> raw, int? days) {
    final sorted = List<PricePoint>.from(raw)
      ..sort((a, b) => a.date.compareTo(b.date));
    if (days == null || sorted.length <= 2) return sorted;
    final cutoff = (sorted.isNotEmpty ? sorted.last.date : DateTime.now())
        .subtract(Duration(days: days));
    final filtered = sorted.where((p) => !p.date.isBefore(cutoff)).toList();
    if (filtered.length >= 2) return filtered;
    return sorted.length >= 2 ? sorted.sublist(sorted.length - 2) : sorted;
  }

  List<PricePoint> historyInDays(int? days) => _filterPointsByDays(history, days);

  List<PricePoint> historyForRegion(String? region, {int? days}) {
    if (region == null || region.isEmpty) {
      return historyInDays(days);
    }
    List<PricePoint>? raw = regionHistory[region];
    if (raw == null || raw.isEmpty) {
      for (final entry in regionHistory.entries) {
        if (entry.key == region || entry.key.startsWith('$region ')) {
          raw = entry.value;
          break;
        }
      }
    }
    if (raw != null && raw.length >= 2) {
      return _filterPointsByDays(raw, days);
    }
    if (raw != null && raw.length == 1) {
      final only = raw.first;
      return [
        PricePoint(
          date: only.date.subtract(const Duration(days: 60)),
          price: only.price,
          note: '历史基准',
          isLive: false,
        ),
        only,
      ];
    }
    final q = quoteForCountry(region);
    if (q != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      return [
        PricePoint(
          date: today.subtract(const Duration(days: 90)),
          price: q.amount,
          note: '基准参考价',
          isLive: false,
        ),
        PricePoint(
          date: today,
          price: q.amount,
          note: q.isLiveFetched ? '官网实时抓取' : '当前报价',
          isLive: q.isLiveFetched,
        ),
      ];
    }
    return historyInDays(days);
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
      familySeats: familySeats,
      sourcesUsed: sourcesUsed,
      history: next,
      regionalQuotes: regionalQuotes,
      regionHistory: regionHistory,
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

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final iso =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

    final rawPrimary = liveService['primaryAmount'];
    if (rawPrimary is num &&
        rawPrimary > 0 &&
        nextQuotes.any((q) => q.isLiveFetched)) {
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

    // Merge per-region historical snapshots
    final mergedRegHist = <String, List<PricePoint>>{
      for (final e in regionHistory.entries)
        e.key: List<PricePoint>.from(e.value),
    };
    final rawRegHist = liveService['regionHistory'];
    if (rawRegHist is Map<String, dynamic>) {
      rawRegHist.forEach((reg, ptsRaw) {
        if (ptsRaw is List) {
          final byDate = <String, PricePoint>{
            for (final oldPt in (mergedRegHist[reg] ?? const <PricePoint>[]))
              oldPt.isoDate: oldPt,
          };
          for (final entry in ptsRaw) {
            if (entry is Map<String, dynamic>) {
              try {
                final pt = PricePoint.fromJson(entry);
                final existing = byDate[pt.isoDate];
                if (existing == null || (!existing.isLive && pt.isLive)) {
                  byDate[pt.isoDate] = pt;
                }
              } catch (_) {}
            }
          }
          if (byDate.isNotEmpty) {
            final list = byDate.values.toList()
              ..sort((a, b) => a.date.compareTo(b.date));
            mergedRegHist[reg] = list;
          }
        }
      });
    }

    // Ensure today's regional quote is reflected in mergedRegHist
    for (final q in nextQuotes) {
      if (q.region.isEmpty) continue;
      final list = mergedRegHist.putIfAbsent(q.region, () => []);
      final idx = list.indexWhere((p) => p.isoDate == iso);
      final pt = PricePoint(
        date: today,
        price: q.amount,
        note: q.isLiveFetched ? '官网实时抓取' : '参考基准',
        isLive: q.isLiveFetched,
      );
      if (idx >= 0) {
        if (!list[idx].isLive && pt.isLive) list[idx] = pt;
      } else {
        list.add(pt);
        list.sort((a, b) => a.date.compareTo(b.date));
      }
    }

    final nextHistory = mergedHistoryMap.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final nextSeats =
        (liveService['familySeats'] as num?)?.toInt() ?? familySeats;

    return PriceWatchItem(
      id: id,
      name: name,
      brandKey: brandKey,
      planName: planName,
      sourceLabel: (liveService['sourceLabel'] as String?) ?? sourceLabel,
      currency: currency,
      sourcesUsed: liveService['sourcesUsed'] is List
          ? _sourceNames(liveService['sourcesUsed'])
          : sourcesUsed,
      familySeats: nextSeats,
      history: nextHistory,
      regionalQuotes: nextQuotes,
      regionHistory: mergedRegHist,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'brandKey': brandKey,
        'planName': planName,
        'sourceLabel': sourceLabel,
        'currency': currency,
        'familySeats': familySeats,
        'history': history.map((e) => e.toJson()).toList(),
        'regionalQuotes': regionalQuotes.map((e) => e.toJson()).toList(),
        'sourcesUsed': sourcesUsed,
        'regionHistory': regionHistory.map(
          (k, v) => MapEntry(k, v.map((e) => e.toJson()).toList()),
        ),
      };

  factory PriceWatchItem.fromJson(Map<String, dynamic> json) {
    final histRaw = json['history'] as List<dynamic>? ?? const [];
    final quotesRaw = json['regionalQuotes'] as List<dynamic>? ?? const [];
    final regHistRaw = json['regionHistory'];
    final regHist = <String, List<PricePoint>>{};
    if (regHistRaw is Map<String, dynamic>) {
      regHistRaw.forEach((k, v) {
        if (v is List) {
          final pts = v
              .whereType<Map<String, dynamic>>()
              .map(PricePoint.fromJson)
              .toList()
            ..sort((a, b) => a.date.compareTo(b.date));
          if (pts.isNotEmpty) regHist[k] = pts;
        }
      });
    }

    return PriceWatchItem(
      id: json['id'] as String,
      name: json['name'] as String,
      brandKey: json['brandKey'] as String,
      planName: json['planName'] as String,
      sourceLabel: (json['sourceLabel'] as String?) ?? '官网网页版',
      currency: json['currency'] as String,
      familySeats: (json['familySeats'] as num?)?.toInt() ?? 1,
      history: histRaw
          .whereType<Map<String, dynamic>>()
          .map(PricePoint.fromJson)
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date)),
      regionalQuotes: quotesRaw
          .whereType<Map<String, dynamic>>()
          .map(RegionalQuote.fromJson)
          .toList(),
      sourcesUsed: _sourceNames(json['sourcesUsed']),
      regionHistory: regHist,
    );
  }
}

class LivePriceSyncResult {
  final Map<String, Map<String, dynamic>> servicesById;
  final String source;
  final DateTime updatedAt;
  final int liveQuoteCount;
  final int totalQuoteCount;
  final List<String> dataSources;
  final int officialLiveCount;
  final int auxLiveCount;
  final bool kvEnabled;

  const LivePriceSyncResult({
    required this.servicesById,
    required this.source,
    required this.updatedAt,
    required this.liveQuoteCount,
    this.totalQuoteCount = 0,
    this.dataSources = const [],
    this.officialLiveCount = 0,
    this.auxLiveCount = 0,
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

  /// Complete 26-country/region coverage matching all 26 supported currencies.
  static const List<String> allCountries = [
    '土耳其',
    '菲律宾',
    '尼日利亚',
    '印度',
    '埃及',
    '巴基斯坦',
    '越南',
    '印尼',
    '泰国',
    '马来西亚',
    '巴西',
    '乌克兰',
    '阿根廷',
    '南非',
    '哥伦比亚',
    '中国大陆',
    '香港',
    '台湾',
    '美国',
    '日本',
    '韩国',
    '新加坡',
    '英国',
    '欧洲区',
    '加拿大',
    '澳大利亚',
  ];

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
        dataSources: _sourceNames(decoded['dataSources']),
        officialLiveCount: (decoded['officialLiveCount'] as num?)?.toInt() ?? 0,
        auxLiveCount: (decoded['auxLiveCount'] as num?)?.toInt() ?? 0,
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
    DateTime date, {
    String? region,
  }) async {
    final iso =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final regQuery = (region != null && region.isNotEmpty)
        ? '&region=${Uri.encodeQueryComponent(region)}'
        : '';
    final url =
        '$historyEndpoint?service=${Uri.encodeQueryComponent(serviceId)}&date=$iso$regQuery';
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
          planName: 'Plus 月费 · 15 区对照',
          sourceLabel: 'OpenAI 官网网页版',
          currency: 'USD',
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 20.00, note: 'Plus 网页定价'),
            PricePoint(date: DateTime(2026, 4, 20), price: 20.00, note: 'Q2 官网稳定价'),
            PricePoint(date: DateTime(2026, 9, 15), price: 20.00, note: '秋季常规价'),
            PricePoint(date: DateTime(2026, 12, 1), price: 20.00, note: '当前官网月费'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '美国', amount: 20.00, currency: 'USD'),
            RegionalQuote(region: '日本', amount: 3000, currency: 'JPY'),
            RegionalQuote(region: '香港', amount: 158.00, currency: 'HKD'),
            RegionalQuote(region: '欧洲区', amount: 23.00, currency: 'EUR'),
            RegionalQuote(region: '英国', amount: 20.00, currency: 'GBP'),
            RegionalQuote(region: '新加坡', amount: 29.98, currency: 'SGD'),
            RegionalQuote(region: '澳大利亚', amount: 30.00, currency: 'AUD'),
            RegionalQuote(region: '菲律宾', amount: 1190, currency: 'PHP', isLowPriceRegion: true),
            RegionalQuote(region: '越南', amount: 529000, currency: 'VND', isLowPriceRegion: true),
            RegionalQuote(region: '泰国', amount: 699, currency: 'THB', isLowPriceRegion: true),
            RegionalQuote(region: '印度', amount: 1999, currency: 'INR', isLowPriceRegion: true),
            RegionalQuote(region: '巴西', amount: 109.90, currency: 'BRL', isLowPriceRegion: true),
            RegionalQuote(region: '印尼', amount: 319000, currency: 'IDR', isLowPriceRegion: true),
            RegionalQuote(region: '马来西亚', amount: 99.90, currency: 'MYR', isLowPriceRegion: true),
            RegionalQuote(region: '土耳其', amount: 799.99, currency: 'TRY', isLowPriceRegion: true),
          ],
        ),
        PriceWatchItem(
          id: 'pw_chatgpt_go',
          name: 'ChatGPT Go',
          brandKey: 'chatgpt_go',
          planName: 'Go 入门月付 · 16 国对照',
          sourceLabel: 'OpenAI 官网网页版',
          currency: 'USD',
          history: [
            PricePoint(date: DateTime(2026, 1, 20), price: 8.00, note: 'Go 档上线官网定价'),
            PricePoint(date: DateTime(2026, 5, 1), price: 8.00, note: '年中常规月费'),
            PricePoint(date: DateTime(2026, 9, 1), price: 8.00, note: '秋季网页稳定价'),
            PricePoint(date: DateTime(2026, 12, 1), price: 8.00, note: '当前官网月费'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '美国', amount: 8.00, currency: 'USD'),
            RegionalQuote(region: '香港', amount: 62.00, currency: 'HKD'),
            RegionalQuote(region: '日本', amount: 1200, currency: 'JPY'),
            RegionalQuote(region: '新加坡', amount: 11.00, currency: 'SGD'),
            RegionalQuote(region: '英国', amount: 8.00, currency: 'GBP'),
            RegionalQuote(region: '欧洲区', amount: 9.00, currency: 'EUR'),
            RegionalQuote(region: '加拿大', amount: 11.00, currency: 'CAD'),
            RegionalQuote(region: '澳大利亚', amount: 12.00, currency: 'AUD'),
            RegionalQuote(region: '印度', amount: 399, currency: 'INR', isLowPriceRegion: true),
            RegionalQuote(region: '印尼', amount: 75000, currency: 'IDR', isLowPriceRegion: true),
            RegionalQuote(region: '菲律宾', amount: 499, currency: 'PHP', isLowPriceRegion: true),
            RegionalQuote(region: '越南', amount: 132000, currency: 'VND', isLowPriceRegion: true),
            RegionalQuote(region: '泰国', amount: 259, currency: 'THB', isLowPriceRegion: true),
            RegionalQuote(region: '马来西亚', amount: 38.99, currency: 'MYR', isLowPriceRegion: true),
            RegionalQuote(region: '巴西', amount: 39.90, currency: 'BRL', isLowPriceRegion: true),
            RegionalQuote(region: '土耳其', amount: 299, currency: 'TRY', isLowPriceRegion: true),
          ],
        ),
        PriceWatchItem(
          id: 'pw_chatgpt_business',
          name: 'ChatGPT Business',
          brandKey: 'chatgpt_business',
          planName: 'Business 团队席位 (2人起) · 18 国对照',
          sourceLabel: r'OpenAI Business 官方定价 (月付 $25/席 · 年付 $20/席)',
          currency: 'USD',
          familySeats: 2,
          history: [
            PricePoint(date: DateTime(2026, 1, 15), price: 25.00, note: r'Business 月付单席 $25'),
            PricePoint(date: DateTime(2026, 5, 1), price: 25.00, note: r'年付折算 $20/席/月'),
            PricePoint(date: DateTime(2026, 9, 15), price: 25.00, note: '工作区标准席位价'),
            PricePoint(date: DateTime(2026, 12, 1), price: 25.00, note: '当前官网月付席位价'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '美国', amount: 25.00, currency: 'USD', familyAmount: 50.00, familySeats: 2),
            RegionalQuote(region: '香港', amount: 195.00, currency: 'HKD', familyAmount: 390.00, familySeats: 2),
            RegionalQuote(region: '台湾', amount: 790, currency: 'TWD', familyAmount: 1580, familySeats: 2),
            RegionalQuote(region: '日本', amount: 3750, currency: 'JPY', familyAmount: 7500, familySeats: 2),
            RegionalQuote(region: '韩国', amount: 35000, currency: 'KRW', familyAmount: 70000, familySeats: 2),
            RegionalQuote(region: '新加坡', amount: 34.00, currency: 'SGD', familyAmount: 68.00, familySeats: 2),
            RegionalQuote(region: '英国', amount: 23.00, currency: 'GBP', familyAmount: 46.00, familySeats: 2),
            RegionalQuote(region: '欧洲区', amount: 28.00, currency: 'EUR', familyAmount: 56.00, familySeats: 2),
            RegionalQuote(region: '加拿大', amount: 34.00, currency: 'CAD', familyAmount: 68.00, familySeats: 2),
            RegionalQuote(region: '澳大利亚', amount: 38.00, currency: 'AUD', familyAmount: 76.00, familySeats: 2),
            RegionalQuote(region: '印度', amount: 2099, currency: 'INR', isLowPriceRegion: true, familyAmount: 4198, familySeats: 2),
            RegionalQuote(region: '巴西', amount: 135.00, currency: 'BRL', isLowPriceRegion: true, familyAmount: 270.00, familySeats: 2),
            RegionalQuote(region: '菲律宾', amount: 1450, currency: 'PHP', isLowPriceRegion: true, familyAmount: 2900, familySeats: 2),
            RegionalQuote(region: '越南', amount: 640000, currency: 'VND', isLowPriceRegion: true, familyAmount: 1280000, familySeats: 2),
            RegionalQuote(region: '泰国', amount: 850, currency: 'THB', isLowPriceRegion: true, familyAmount: 1700, familySeats: 2),
            RegionalQuote(region: '印尼', amount: 399000, currency: 'IDR', isLowPriceRegion: true, familyAmount: 798000, familySeats: 2),
            RegionalQuote(region: '马来西亚', amount: 112.00, currency: 'MYR', isLowPriceRegion: true, familyAmount: 224.00, familySeats: 2),
            RegionalQuote(region: '土耳其', amount: 899, currency: 'TRY', isLowPriceRegion: true, familyAmount: 1798, familySeats: 2),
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
            PricePoint(date: DateTime(2026, 6, 1), price: 20.00, note: '年中网页价'),
            PricePoint(date: DateTime(2026, 9, 1), price: 20.00, note: '官网直付原价'),
            PricePoint(date: DateTime(2026, 12, 1), price: 20.00, note: '当前官网月费'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '美国 (月付)', amount: 20.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: '美国 (年付折算)', amount: 17.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: 'Max 月付 (官网)', amount: 100.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: '香港', amount: 158.00, currency: 'HKD'),
            RegionalQuote(region: '新加坡', amount: 27.98, currency: 'SGD'),
            RegionalQuote(region: '日本', amount: 3000, currency: 'JPY'),
            RegionalQuote(region: '英国', amount: 18.00, currency: 'GBP'),
            RegionalQuote(region: '欧洲区', amount: 20.00, currency: 'EUR'),
            RegionalQuote(region: '菲律宾', amount: 1150, currency: 'PHP', isLowPriceRegion: true),
            RegionalQuote(region: '马来西亚', amount: 89.90, currency: 'MYR', isLowPriceRegion: true),
            RegionalQuote(region: '印度', amount: 1799, currency: 'INR', isLowPriceRegion: true),
            RegionalQuote(region: '巴西', amount: 110.00, currency: 'BRL', isLowPriceRegion: true),
          ],
        ),
        PriceWatchItem(
          id: 'pw_spotify',
          name: 'Spotify Premium',
          brandKey: 'spotify',
          planName: '个人 & 家庭组 6 席 · 24 国实抓',
          sourceLabel: 'Spotify 官网网页版',
          currency: 'USD',
          familySeats: 6,
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 11.99, note: 'US 调价前月费'),
            PricePoint(date: DateTime(2026, 5, 10), price: 11.99, note: '调价前最后一期'),
            PricePoint(date: DateTime(2026, 8, 15), price: 12.99, note: r'北美上调至 $12.99'),
            PricePoint(date: DateTime(2026, 12, 1), price: 12.99, note: '当前网页版定价'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '美国', amount: 12.99, currency: 'USD', isLiveFetched: true, familyAmount: 19.99, familySeats: 6),
            RegionalQuote(region: '香港', amount: 78.00, currency: 'HKD', isLiveFetched: true, familyAmount: 128.00, familySeats: 6),
            RegionalQuote(region: '台湾', amount: 149, currency: 'TWD', isLiveFetched: true, familyAmount: 268, familySeats: 6),
            RegionalQuote(region: '日本', amount: 1080, currency: 'JPY', isLiveFetched: true, familyAmount: 1880, familySeats: 6),
            RegionalQuote(region: '韩国', amount: 10900, currency: 'KRW', isLiveFetched: true, familyAmount: 16350, familySeats: 6),
            RegionalQuote(region: '新加坡', amount: 11.98, currency: 'SGD', isLiveFetched: true, familyAmount: 18.98, familySeats: 6),
            RegionalQuote(region: '英国', amount: 12.99, currency: 'GBP', isLiveFetched: true, familyAmount: 19.99, familySeats: 6),
            RegionalQuote(region: '欧洲区', amount: 12.99, currency: 'EUR', isLiveFetched: true, familyAmount: 21.99, familySeats: 6),
            RegionalQuote(region: '加拿大', amount: 12.69, currency: 'CAD', isLiveFetched: true, familyAmount: 20.99, familySeats: 6),
            RegionalQuote(region: '澳大利亚', amount: 13.99, currency: 'AUD', isLiveFetched: true, familyAmount: 23.99, familySeats: 6),
            RegionalQuote(region: '尼日利亚', amount: 1300, currency: 'NGN', isLowPriceRegion: true, familyAmount: 2600, familySeats: 6),
            RegionalQuote(region: '埃及', amount: 79, currency: 'EGP', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 135, familySeats: 6),
            RegionalQuote(region: '巴基斯坦', amount: 379, currency: 'PKR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 629, familySeats: 6),
            RegionalQuote(region: '印度', amount: 139, currency: 'INR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 229, familySeats: 6),
            RegionalQuote(region: '土耳其', amount: 115.00, currency: 'TRY', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 195.00, familySeats: 6),
            RegionalQuote(region: '越南', amount: 65000, currency: 'VND', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 99000, familySeats: 6),
            RegionalQuote(region: '菲律宾', amount: 169, currency: 'PHP', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 279, familySeats: 6),
            RegionalQuote(region: '印尼', amount: 59900, currency: 'IDR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 95000, familySeats: 6),
            RegionalQuote(region: '乌克兰', amount: 4.99, currency: 'USD', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 7.99, familySeats: 6),
            RegionalQuote(region: '泰国', amount: 149, currency: 'THB', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 239, familySeats: 6),
            RegionalQuote(region: '马来西亚', amount: 17.50, currency: 'MYR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 27.90, familySeats: 6),
            RegionalQuote(region: '南非', amount: 69.99, currency: 'ZAR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 119.99, familySeats: 6),
            RegionalQuote(region: '巴西', amount: 23.90, currency: 'BRL', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 39.90, familySeats: 6),
            RegionalQuote(region: '哥伦比亚', amount: 18500, currency: 'COP', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 29900, familySeats: 6),
          ],
        ),
        PriceWatchItem(
          id: 'pw_apple_music',
          name: 'Apple Music',
          brandKey: 'apple_music',
          planName: '个人 & 家庭组 6 席 · 23 国实抓',
          sourceLabel: 'Apple Music 官网网页版',
          currency: 'CNY',
          familySeats: 6,
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 11.00, note: '国区原个人月费'),
            PricePoint(date: DateTime(2026, 6, 1), price: 12.00, note: '国区同步调至 ¥12'),
            PricePoint(date: DateTime(2026, 12, 1), price: 12.00, note: '当前官网标准价'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '中国大陆', amount: 12.00, currency: 'CNY', isLiveFetched: true, familyAmount: 20.00, familySeats: 6),
            RegionalQuote(region: '香港', amount: 78.00, currency: 'HKD', isLiveFetched: true, familyAmount: 128.00, familySeats: 6),
            RegionalQuote(region: '台湾', amount: 165, currency: 'TWD', isLiveFetched: true, familyAmount: 295, familySeats: 6),
            RegionalQuote(region: '美国', amount: 11.99, currency: 'USD', isLiveFetched: true, familyAmount: 19.99, familySeats: 6),
            RegionalQuote(region: '日本', amount: 1180, currency: 'JPY', isLiveFetched: true, familyAmount: 1980, familySeats: 6),
            RegionalQuote(region: '韩国', amount: 8900, currency: 'KRW', isLiveFetched: true, familyAmount: 13500, familySeats: 6),
            RegionalQuote(region: '新加坡', amount: 11.98, currency: 'SGD', isLiveFetched: true, familyAmount: 20.98, familySeats: 6),
            RegionalQuote(region: '英国', amount: 11.99, currency: 'GBP', isLiveFetched: true, familyAmount: 19.99, familySeats: 6),
            RegionalQuote(region: '欧洲区', amount: 10.99, currency: 'EUR', isLiveFetched: true, familyAmount: 16.99, familySeats: 6),
            RegionalQuote(region: '加拿大', amount: 10.99, currency: 'CAD', isLiveFetched: true, familyAmount: 16.99, familySeats: 6),
            RegionalQuote(region: '澳大利亚', amount: 12.99, currency: 'AUD', isLiveFetched: true, familyAmount: 19.99, familySeats: 6),
            RegionalQuote(region: '土耳其', amount: 89.99, currency: 'TRY', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 149.99, familySeats: 6),
            RegionalQuote(region: '印度', amount: 139, currency: 'INR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 229, familySeats: 6),
            RegionalQuote(region: '菲律宾', amount: 169, currency: 'PHP', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 279, familySeats: 6),
            RegionalQuote(region: '印尼', amount: 59000, currency: 'IDR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 99000, familySeats: 6),
            RegionalQuote(region: '马来西亚', amount: 17.90, currency: 'MYR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 27.90, familySeats: 6),
            RegionalQuote(region: '泰国', amount: 149, currency: 'THB', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 249, familySeats: 6),
            RegionalQuote(region: '越南', amount: 65000, currency: 'VND', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 99000, familySeats: 6),
            RegionalQuote(region: '巴西', amount: 23.90, currency: 'BRL', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 40.90, familySeats: 6),
            RegionalQuote(region: '尼日利亚', amount: 1300, currency: 'NGN', isLowPriceRegion: true, familyAmount: 2100, familySeats: 6),
            RegionalQuote(region: '埃及', amount: 79.99, currency: 'EGP', isLowPriceRegion: true, familyAmount: 129.99, familySeats: 6),
            RegionalQuote(region: '南非', amount: 69.99, currency: 'ZAR', isLowPriceRegion: true, familyAmount: 109.99, familySeats: 6),
            RegionalQuote(region: '巴基斯坦', amount: 349, currency: 'PKR', isLowPriceRegion: true, familyAmount: 549, familySeats: 6),
          ],
        ),
        PriceWatchItem(
          id: 'pw_youtube',
          name: 'YouTube Premium',
          brandKey: 'youtube',
          planName: '个人 & 家庭组 6 席 · 23 区参考',
          sourceLabel: 'YouTube 官网定价参考',
          currency: 'USD',
          familySeats: 6,
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 13.99, note: 'US 网页版基准价'),
            PricePoint(date: DateTime(2026, 6, 15), price: 13.99, note: '年中网页价'),
            PricePoint(date: DateTime(2026, 12, 1), price: 13.99, note: '当前网页版价'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '香港', amount: 78.00, currency: 'HKD', familyAmount: 138.00, familySeats: 6),
            RegionalQuote(region: '台湾', amount: 199, currency: 'TWD', familyAmount: 479, familySeats: 6),
            RegionalQuote(region: '日本', amount: 1280, currency: 'JPY', familyAmount: 2280, familySeats: 6),
            RegionalQuote(region: '美国', amount: 13.99, currency: 'USD', familyAmount: 22.99, familySeats: 6),
            RegionalQuote(region: '韩国', amount: 14900, currency: 'KRW', familyAmount: 14900, familySeats: 1),
            RegionalQuote(region: '新加坡', amount: 11.98, currency: 'SGD', familyAmount: 23.98, familySeats: 6),
            RegionalQuote(region: '英国', amount: 12.99, currency: 'GBP', familyAmount: 19.99, familySeats: 6),
            RegionalQuote(region: '欧洲区', amount: 12.99, currency: 'EUR', familyAmount: 23.99, familySeats: 6),
            RegionalQuote(region: '尼日利亚', amount: 1700, currency: 'NGN', isLowPriceRegion: true, familyAmount: 2800, familySeats: 6),
            RegionalQuote(region: '阿根廷', amount: 3899, currency: 'ARS', isLowPriceRegion: true, familyAmount: 6999, familySeats: 6),
            RegionalQuote(region: '土耳其', amount: 79.99, currency: 'TRY', isLowPriceRegion: true, familyAmount: 159.99, familySeats: 6),
            RegionalQuote(region: '印度', amount: 149, currency: 'INR', isLowPriceRegion: true, familyAmount: 299, familySeats: 6),
            RegionalQuote(region: '乌克兰', amount: 99, currency: 'UAH', isLowPriceRegion: true, familyAmount: 149, familySeats: 6),
            RegionalQuote(region: '巴基斯坦', amount: 479, currency: 'PKR', isLowPriceRegion: true, familyAmount: 899, familySeats: 6),
            RegionalQuote(region: '菲律宾', amount: 189, currency: 'PHP', isLowPriceRegion: true, familyAmount: 379, familySeats: 6),
            RegionalQuote(region: '埃及', amount: 89.99, currency: 'EGP', isLowPriceRegion: true, familyAmount: 149.99, familySeats: 6),
            RegionalQuote(region: '印尼', amount: 69000, currency: 'IDR', isLowPriceRegion: true, familyAmount: 139000, familySeats: 6),
            RegionalQuote(region: '马来西亚', amount: 20.90, currency: 'MYR', isLowPriceRegion: true, familyAmount: 41.90, familySeats: 6),
            RegionalQuote(region: '泰国', amount: 179, currency: 'THB', isLowPriceRegion: true, familyAmount: 359, familySeats: 6),
            RegionalQuote(region: '越南', amount: 79000, currency: 'VND', isLowPriceRegion: true, familyAmount: 149000, familySeats: 6),
            RegionalQuote(region: '巴西', amount: 26.90, currency: 'BRL', isLowPriceRegion: true, familyAmount: 53.90, familySeats: 6),
            RegionalQuote(region: '南非', amount: 71.99, currency: 'ZAR', isLowPriceRegion: true, familyAmount: 109.99, familySeats: 6),
            RegionalQuote(region: '哥伦比亚', amount: 20900, currency: 'COP', isLowPriceRegion: true, familyAmount: 41900, familySeats: 6),
          ],
        ),
        PriceWatchItem(
          id: 'pw_netflix',
          name: 'Netflix 4K 高级版',
          brandKey: 'netflix',
          planName: '4K Premium 4 车位 · 25 国实抓',
          sourceLabel: 'Netflix 官网帮助中心',
          currency: 'USD',
          familySeats: 4,
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 22.99, note: '北美 4K 调价前月费'),
            PricePoint(date: DateTime(2026, 4, 15), price: 24.99, note: '春季北美上调档'),
            PricePoint(date: DateTime(2026, 8, 1), price: 26.99, note: 'US 4K Premium 官网标准价'),
            PricePoint(date: DateTime(2026, 12, 1), price: 26.99, note: '当前官网月费'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '香港', amount: 118.00, currency: 'HKD', isLiveFetched: true, familyAmount: 118.00, familySeats: 4),
            RegionalQuote(region: '台湾', amount: 460, currency: 'TWD', isLiveFetched: true, familyAmount: 460, familySeats: 4),
            RegionalQuote(region: '美国', amount: 26.99, currency: 'USD', isLiveFetched: true, familyAmount: 26.99, familySeats: 4),
            RegionalQuote(region: '日本', amount: 2590, currency: 'JPY', isLiveFetched: true, familyAmount: 2590, familySeats: 4),
            RegionalQuote(region: '韩国', amount: 17000, currency: 'KRW', isLiveFetched: true, familyAmount: 17000, familySeats: 4),
            RegionalQuote(region: '新加坡', amount: 25.98, currency: 'SGD', isLiveFetched: true, familyAmount: 25.98, familySeats: 4),
            RegionalQuote(region: '英国', amount: 18.99, currency: 'GBP', isLiveFetched: true, familyAmount: 18.99, familySeats: 4),
            RegionalQuote(region: '欧洲区', amount: 19.99, currency: 'EUR', isLiveFetched: true, familyAmount: 19.99, familySeats: 4),
            RegionalQuote(region: '加拿大', amount: 23.99, currency: 'CAD', isLiveFetched: true, familyAmount: 23.99, familySeats: 4),
            RegionalQuote(region: '澳大利亚', amount: 28.99, currency: 'AUD', isLiveFetched: true, familyAmount: 28.99, familySeats: 4),
            RegionalQuote(region: '巴基斯坦', amount: 1100, currency: 'PKR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 1100, familySeats: 4),
            RegionalQuote(region: '埃及', amount: 270, currency: 'EGP', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 270, familySeats: 4),
            RegionalQuote(region: '尼日利亚', amount: 8500, currency: 'NGN', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 8500, familySeats: 4),
            RegionalQuote(region: '土耳其', amount: 499.99, currency: 'TRY', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 499.99, familySeats: 4),
            RegionalQuote(region: '印度', amount: 649, currency: 'INR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 649, familySeats: 4),
            RegionalQuote(region: '阿根廷', amount: 18999, currency: 'ARS', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 18999, familySeats: 4),
            RegionalQuote(region: '乌克兰', amount: 9.99, currency: 'EUR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 9.99, familySeats: 4),
            RegionalQuote(region: '巴西', amount: 59.90, currency: 'BRL', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 59.90, familySeats: 4),
            RegionalQuote(region: '菲律宾', amount: 619, currency: 'PHP', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 619, familySeats: 4),
            RegionalQuote(region: '越南', amount: 318000, currency: 'VND', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 318000, familySeats: 4),
            RegionalQuote(region: '南非', amount: 229, currency: 'ZAR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 229, familySeats: 4),
            RegionalQuote(region: '哥伦比亚', amount: 50900, currency: 'COP', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 50900, familySeats: 4),
            RegionalQuote(region: '印尼', amount: 186000, currency: 'IDR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 186000, familySeats: 4),
            RegionalQuote(region: '泰国', amount: 419, currency: 'THB', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 419, familySeats: 4),
            RegionalQuote(region: '马来西亚', amount: 69.90, currency: 'MYR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 69.90, familySeats: 4),
          ],
        ),
        PriceWatchItem(
          id: 'pw_disney_plus',
          name: 'Disney+ Premium',
          brandKey: 'disney_plus',
          planName: '4 人同屏拼车 · 12 区参考',
          sourceLabel: 'Disney+ 官网参考',
          currency: 'USD',
          familySeats: 4,
          history: [
            PricePoint(date: DateTime(2026, 1, 15), price: 13.99, note: 'US 调价前月费'),
            PricePoint(date: DateTime(2026, 10, 1), price: 15.99, note: 'Premium 官网标准价'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '香港', amount: 98.00, currency: 'HKD', familyAmount: 98.00, familySeats: 4),
            RegionalQuote(region: '台湾', amount: 320, currency: 'TWD', familyAmount: 320, familySeats: 4),
            RegionalQuote(region: '美国', amount: 15.99, currency: 'USD', familyAmount: 15.99, familySeats: 4),
            RegionalQuote(region: '日本', amount: 1320, currency: 'JPY', familyAmount: 1320, familySeats: 4),
            RegionalQuote(region: '韩国', amount: 13900, currency: 'KRW', familyAmount: 13900, familySeats: 4),
            RegionalQuote(region: '新加坡', amount: 15.98, currency: 'SGD', familyAmount: 15.98, familySeats: 4),
            RegionalQuote(region: '英国', amount: 12.99, currency: 'GBP', familyAmount: 12.99, familySeats: 4),
            RegionalQuote(region: '欧洲区', amount: 13.99, currency: 'EUR', familyAmount: 13.99, familySeats: 4),
            RegionalQuote(region: '土耳其', amount: 349.90, currency: 'TRY', isLowPriceRegion: true, familyAmount: 349.90, familySeats: 4),
            RegionalQuote(region: '菲律宾', amount: 519, currency: 'PHP', isLowPriceRegion: true, familyAmount: 519, familySeats: 4),
            RegionalQuote(region: '泰国', amount: 289, currency: 'THB', isLowPriceRegion: true, familyAmount: 289, familySeats: 4),
            RegionalQuote(region: '巴西', amount: 62.90, currency: 'BRL', isLowPriceRegion: true, familyAmount: 62.90, familySeats: 4),
          ],
        ),
        PriceWatchItem(
          id: 'pw_icloud',
          name: 'iCloud+ 200GB / 2TB',
          brandKey: 'icloud',
          planName: '200GB 个人 & 2TB 家庭 6 席 · 24 国实抓',
          sourceLabel: 'Apple 全球网页定价',
          currency: 'CNY',
          familySeats: 6,
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 21.00, note: '国区 200GB 官网月费'),
            PricePoint(date: DateTime(2026, 6, 15), price: 21.00, note: '年中苹果定价稳定'),
            PricePoint(date: DateTime(2026, 12, 1), price: 21.00, note: '当前官网月费'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '中国大陆', amount: 21.00, currency: 'CNY', isLiveFetched: true, familyAmount: 68.00, familySeats: 6),
            RegionalQuote(region: '香港', amount: 23.00, currency: 'HKD', isLiveFetched: true, familyAmount: 78.00, familySeats: 6),
            RegionalQuote(region: '台湾', amount: 90, currency: 'TWD', isLiveFetched: true, familyAmount: 300, familySeats: 6),
            RegionalQuote(region: '美国', amount: 2.99, currency: 'USD', isLiveFetched: true, familyAmount: 9.99, familySeats: 6),
            RegionalQuote(region: '日本', amount: 540, currency: 'JPY', isLiveFetched: true, familyAmount: 1700, familySeats: 6),
            RegionalQuote(region: '韩国', amount: 4400, currency: 'KRW', isLiveFetched: true, familyAmount: 14000, familySeats: 6),
            RegionalQuote(region: '新加坡', amount: 3.98, currency: 'SGD', isLiveFetched: true, familyAmount: 13.98, familySeats: 6),
            RegionalQuote(region: '英国', amount: 2.99, currency: 'GBP', isLiveFetched: true, familyAmount: 8.99, familySeats: 6),
            RegionalQuote(region: '欧洲区', amount: 2.99, currency: 'EUR', isLiveFetched: true, familyAmount: 9.99, familySeats: 6),
            RegionalQuote(region: '加拿大', amount: 3.99, currency: 'CAD', isLiveFetched: true, familyAmount: 12.99, familySeats: 6),
            RegionalQuote(region: '澳大利亚', amount: 4.49, currency: 'AUD', isLiveFetched: true, familyAmount: 14.99, familySeats: 6),
            RegionalQuote(region: '埃及', amount: 179.99, currency: 'EGP', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 549.99, familySeats: 6),
            RegionalQuote(region: '土耳其', amount: 169.99, currency: 'TRY', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 519.99, familySeats: 6),
            RegionalQuote(region: '尼日利亚', amount: 4500, currency: 'NGN', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 14900, familySeats: 6),
            RegionalQuote(region: '印度', amount: 219, currency: 'INR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 749, familySeats: 6),
            RegionalQuote(region: '阿根廷', amount: 2.99, currency: 'USD', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 9.99, familySeats: 6),
            RegionalQuote(region: '越南', amount: 89000, currency: 'VND', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 249000, familySeats: 6),
            RegionalQuote(region: '巴西', amount: 19.90, currency: 'BRL', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 66.90, familySeats: 6),
            RegionalQuote(region: '泰国', amount: 99, currency: 'THB', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 349, familySeats: 6),
            RegionalQuote(region: '马来西亚', amount: 11.90, currency: 'MYR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 44.90, familySeats: 6),
            RegionalQuote(region: '印尼', amount: 59000, currency: 'IDR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 199000, familySeats: 6),
            RegionalQuote(region: '菲律宾', amount: 199, currency: 'PHP', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 599, familySeats: 6),
            RegionalQuote(region: '哥伦比亚', amount: 12900, currency: 'COP', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 44900, familySeats: 6),
            RegionalQuote(region: '南非', amount: 59.99, currency: 'ZAR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 199.99, familySeats: 6),
          ],
        ),
        PriceWatchItem(
          id: 'pw_google_ai',
          name: 'Google AI Pro',
          brandKey: 'google_ai',
          planName: '2TB 云盘家庭共享 + Gemini · 14 区',
          sourceLabel: 'Google One 官网参考',
          currency: 'USD',
          familySeats: 6,
          history: [
            PricePoint(date: DateTime(2025, 12, 1), price: 19.99, note: 'Google One AI Premium'),
            PricePoint(date: DateTime(2026, 7, 1), price: 19.99, note: '年中官网标准价'),
            PricePoint(date: DateTime(2026, 12, 1), price: 19.99, note: '当前官网月费'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '美国', amount: 19.99, currency: 'USD', familyAmount: 19.99, familySeats: 6),
            RegionalQuote(region: '香港', amount: 158.00, currency: 'HKD', familyAmount: 158.00, familySeats: 6),
            RegionalQuote(region: '台湾', amount: 650, currency: 'TWD', familyAmount: 650, familySeats: 6),
            RegionalQuote(region: '日本', amount: 2900, currency: 'JPY', familyAmount: 2900, familySeats: 6),
            RegionalQuote(region: '英国', amount: 18.99, currency: 'GBP', familyAmount: 18.99, familySeats: 6),
            RegionalQuote(region: '欧洲区', amount: 21.99, currency: 'EUR', familyAmount: 21.99, familySeats: 6),
            RegionalQuote(region: '土耳其', amount: 719.99, currency: 'TRY', isLowPriceRegion: true, familyAmount: 719.99, familySeats: 6),
            RegionalQuote(region: '尼日利亚', amount: 28500, currency: 'NGN', isLowPriceRegion: true, familyAmount: 28500, familySeats: 6),
            RegionalQuote(region: '菲律宾', amount: 1100, currency: 'PHP', isLowPriceRegion: true, familyAmount: 1100, familySeats: 6),
            RegionalQuote(region: '印尼', amount: 309000, currency: 'IDR', isLowPriceRegion: true, familyAmount: 309000, familySeats: 6),
            RegionalQuote(region: '泰国', amount: 750, currency: 'THB', isLowPriceRegion: true, familyAmount: 750, familySeats: 6),
            RegionalQuote(region: '马来西亚', amount: 97.99, currency: 'MYR', isLowPriceRegion: true, familyAmount: 97.99, familySeats: 6),
            RegionalQuote(region: '印度', amount: 1950, currency: 'INR', isLowPriceRegion: true, familyAmount: 1950, familySeats: 6),
            RegionalQuote(region: '巴西', amount: 96.99, currency: 'BRL', isLowPriceRegion: true, familyAmount: 96.99, familySeats: 6),
          ],
        ),
        PriceWatchItem(
          id: 'pw_microsoft_365',
          name: 'Microsoft 365',
          brandKey: 'onedrive',
          planName: '个人 & 家庭组 6 席 6TB · 14 区实抓',
          sourceLabel: 'Microsoft 官网网页版',
          currency: 'CNY',
          familySeats: 6,
          history: [
            PricePoint(date: DateTime(2026, 1, 15), price: 39.80, note: '国区个人标准月费'),
            PricePoint(date: DateTime(2026, 8, 1), price: 39.80, note: '官网标准订阅价'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '中国大陆', amount: 39.80, currency: 'CNY', isLiveFetched: true, familyAmount: 49.80, familySeats: 6),
            RegionalQuote(region: '香港', amount: 63.00, currency: 'HKD', isLiveFetched: true, familyAmount: 82.00, familySeats: 6),
            RegionalQuote(region: '台湾', amount: 219, currency: 'TWD', familyAmount: 319, familySeats: 6),
            RegionalQuote(region: '美国', amount: 9.99, currency: 'USD', isLiveFetched: true, familyAmount: 12.99, familySeats: 6),
            RegionalQuote(region: '日本', amount: 1490, currency: 'JPY', isLiveFetched: true, familyAmount: 2100, familySeats: 6),
            RegionalQuote(region: '英国', amount: 8.49, currency: 'GBP', isLiveFetched: true, familyAmount: 10.49, familySeats: 6),
            RegionalQuote(region: '欧洲区', amount: 10.00, currency: 'EUR', isLiveFetched: true, familyAmount: 13.00, familySeats: 6),
            RegionalQuote(region: '印度', amount: 489, currency: 'INR', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 619, familySeats: 6),
            RegionalQuote(region: '土耳其', amount: 259.99, currency: 'TRY', isLowPriceRegion: true, isLiveFetched: true, familyAmount: 329.99, familySeats: 6),
            RegionalQuote(region: '菲律宾', amount: 349, currency: 'PHP', isLowPriceRegion: true, familyAmount: 469, familySeats: 6),
            RegionalQuote(region: '马来西亚', amount: 27, currency: 'MYR', isLowPriceRegion: true, familyAmount: 36, familySeats: 6),
            RegionalQuote(region: '巴西', amount: 36, currency: 'BRL', isLowPriceRegion: true, familyAmount: 45, familySeats: 6),
            RegionalQuote(region: '尼日利亚', amount: 6500, currency: 'NGN', isLowPriceRegion: true, familyAmount: 8900, familySeats: 6),
            RegionalQuote(region: '印尼', amount: 95900, currency: 'IDR', isLowPriceRegion: true, familyAmount: 129900, familySeats: 6),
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
            PricePoint(date: DateTime(2026, 8, 1), price: 20.00, note: '全球统一 USD 结算'),
            PricePoint(date: DateTime(2026, 12, 1), price: 8.00, note: r'官网上线 Plus $8/月档'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: 'Plus (官网网页版)', amount: 8.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: 'Pro (官网网页版)', amount: 20.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: 'Super (官网网页版)', amount: 100.00, currency: 'USD', isLiveFetched: true),
          ],
        ),
        PriceWatchItem(
          id: 'pw_copilot',
          name: 'GitHub Copilot',
          brandKey: 'copilot',
          planName: 'Pro / Business · 官网实抓',
          sourceLabel: 'GitHub 官网定价页',
          currency: 'USD',
          history: [
            PricePoint(date: DateTime(2026, 1, 10), price: 10.00, note: 'GitHub Copilot Pro 月费'),
            PricePoint(date: DateTime(2026, 9, 1), price: 10.00, note: '官网个人订阅价'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: 'Pro 个人版 (美国)', amount: 10.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: 'Business (美国)', amount: 19.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: 'Pro+ 高级版 (美国)', amount: 39.00, currency: 'USD', isLiveFetched: true),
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
            PricePoint(date: DateTime(2026, 5, 1), price: 4.00, note: r'推出 $4/月 Standard 档'),
            PricePoint(date: DateTime(2026, 12, 1), price: 4.00, note: '当前官网最低档'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: 'Sync 年付折算', amount: 4.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: 'Sync 按月付费', amount: 5.00, currency: 'USD', isLiveFetched: true),
          ],
        ),
        PriceWatchItem(
          id: 'pw_onepassword',
          name: '1Password',
          brandKey: 'onepassword',
          planName: '个人 & 家庭组 5 席 · 官网实抓',
          sourceLabel: '1Password 官网网页版',
          currency: 'USD',
          familySeats: 5,
          history: [
            PricePoint(date: DateTime(2026, 1, 15), price: 2.99, note: 'Individual 年付折算'),
            PricePoint(date: DateTime(2026, 9, 15), price: 2.99, note: '官网标准月均价'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '美国', amount: 2.99, currency: 'USD', isLiveFetched: true, familyAmount: 4.49, familySeats: 5),
            RegionalQuote(region: '加拿大', amount: 3.56, currency: 'CAD', isLiveFetched: true, familyAmount: 5.24, familySeats: 5),
            RegionalQuote(region: '欧洲区', amount: 2.65, currency: 'EUR', familyAmount: 4.75, familySeats: 5),
            RegionalQuote(region: '英国', amount: 2.49, currency: 'GBP', familyAmount: 4.25, familySeats: 5),
          ],
        ),
        PriceWatchItem(
          id: 'pw_notion',
          name: 'Notion',
          brandKey: 'notion',
          planName: 'Plus / Business · 官网实抓',
          sourceLabel: 'Notion 官网网页版',
          currency: 'USD',
          history: [
            PricePoint(date: DateTime(2026, 1, 15), price: 10.00, note: 'Plus 年付折算价'),
            PricePoint(date: DateTime(2026, 9, 15), price: 10.00, note: '官网标准定价'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '美国 (Plus)', amount: 10.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: '美国 (Business)', amount: 15.00, currency: 'USD', isLiveFetched: true),
            RegionalQuote(region: '日本 (Plus)', amount: 1650, currency: 'JPY', isLiveFetched: true),
            RegionalQuote(region: '香港 (Plus)', amount: 78.00, currency: 'HKD'),
          ],
        ),
        PriceWatchItem(
          id: 'pw_dropbox',
          name: 'Dropbox Plus / Family',
          brandKey: 'dropbox',
          planName: 'Plus 2TB & Family 6 席 · 官网实抓',
          sourceLabel: 'Dropbox 官网网页版',
          currency: 'USD',
          familySeats: 6,
          history: [
            PricePoint(date: DateTime(2026, 1, 15), price: 9.99, note: 'Plus 2TB 年付折算'),
            PricePoint(date: DateTime(2026, 9, 15), price: 9.99, note: '官网个人标准价'),
          ],
          regionalQuotes: const [
            RegionalQuote(region: '美国', amount: 9.99, currency: 'USD', isLiveFetched: true, familyAmount: 16.99, familySeats: 6),
            RegionalQuote(region: '日本', amount: 1200, currency: 'JPY', isLiveFetched: true, familyAmount: 2000, familySeats: 6),
            RegionalQuote(region: '欧洲区', amount: 9.99, currency: 'EUR', familyAmount: 16.99, familySeats: 6),
            RegionalQuote(region: '英国', amount: 7.99, currency: 'GBP', familyAmount: 14.99, familySeats: 6),
          ],
        ),
      ];
}
