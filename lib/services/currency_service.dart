import 'dart:convert';

import 'http_fetcher.dart';

class CurrencyInfo {
  final String code;
  final String symbol;
  final String name;
  final double rateToCny; // 1 unit of currency in CNY
  final bool isLowPriceRegion;

  const CurrencyInfo({
    required this.code,
    required this.symbol,
    required this.name,
    required this.rateToCny,
    this.isLowPriceRegion = false,
  });
}

class LiveRatesResult {
  final Map<String, double> ratesToCny;
  final String source;
  final DateTime updatedAt;
  final bool isOfficial;

  const LiveRatesResult({
    required this.ratesToCny,
    required this.source,
    required this.updatedAt,
    this.isOfficial = true,
  });
}

class CurrencyService {
  static const String primaryApiUrl = 'https://prices.subly.abits.top/api/rates';
  static const String secondaryApiUrl = 'https://subly.abits.top/api/rates';
  static const String frankfurterEcbUrl =
      'https://api.frankfurter.dev/v1/latest?base=CNY';
  static const String openErApiUrl = 'https://open.er-api.com/v6/latest/CNY';

  static const List<CurrencyInfo> supportedCurrencies = [
    // Common Regions (11)
    CurrencyInfo(code: 'CNY', symbol: '¥', name: '人民币', rateToCny: 1.0),
    CurrencyInfo(code: 'USD', symbol: r'$', name: '美元', rateToCny: 7.12),
    CurrencyInfo(code: 'HKD', symbol: r'HK$ ', name: '港币', rateToCny: 0.915),
    CurrencyInfo(code: 'JPY', symbol: 'JPY ', name: '日元', rateToCny: 0.047),
    CurrencyInfo(code: 'EUR', symbol: '€', name: '欧元', rateToCny: 7.72),
    CurrencyInfo(code: 'GBP', symbol: '£', name: '英镑', rateToCny: 9.05),
    CurrencyInfo(code: 'TWD', symbol: r'NT$ ', name: '新台币', rateToCny: 0.22),
    CurrencyInfo(code: 'KRW', symbol: 'KRW ', name: '韩元', rateToCny: 0.0052),
    CurrencyInfo(code: 'SGD', symbol: r'S$ ', name: '新加坡元', rateToCny: 5.32),
    CurrencyInfo(code: 'CAD', symbol: r'C$ ', name: '加元', rateToCny: 5.10),
    CurrencyInfo(code: 'AUD', symbol: r'A$ ', name: '澳元', rateToCny: 4.68),
    // Low-Price Subscription Regions (7)
    CurrencyInfo(
      code: 'TRY',
      symbol: 'TRY ',
      name: '土耳其里拉',
      rateToCny: 0.1305,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'NGN',
      symbol: 'NGN ',
      name: '尼日利亚奈拉',
      rateToCny: 0.0049,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'INR',
      symbol: 'INR ',
      name: '印度卢比',
      rateToCny: 0.0835,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'ARS',
      symbol: 'ARS ',
      name: '阿根廷比索',
      rateToCny: 0.0068,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'UAH',
      symbol: 'UAH ',
      name: '乌克兰格里夫纳',
      rateToCny: 0.172,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'BRL',
      symbol: 'BRL ',
      name: '巴西雷亚尔',
      rateToCny: 1.21,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'PKR',
      symbol: 'PKR ',
      name: '巴基斯坦卢比',
      rateToCny: 0.0255,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'PHP',
      symbol: 'PHP ',
      name: '菲律宾比索',
      rateToCny: 0.123,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'EGP',
      symbol: 'EGP ',
      name: '埃及镑',
      rateToCny: 0.145,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'IDR',
      symbol: 'IDR ',
      name: '印尼盾',
      rateToCny: 0.00044,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'MYR',
      symbol: 'MYR ',
      name: '马来西亚林吉特',
      rateToCny: 1.61,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'THB',
      symbol: 'THB ',
      name: '泰铢',
      rateToCny: 0.208,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'VND',
      symbol: 'VND ',
      name: '越南盾',
      rateToCny: 0.00028,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'ZAR',
      symbol: 'ZAR ',
      name: '南非兰特',
      rateToCny: 0.395,
      isLowPriceRegion: true,
    ),
    CurrencyInfo(
      code: 'COP',
      symbol: 'COP ',
      name: '哥伦比亚比索',
      rateToCny: 0.00172,
      isLowPriceRegion: true,
    ),
  ];

  static Map<String, double> defaultRatesMap() {
    return {for (final c in supportedCurrencies) c.code: c.rateToCny};
  }

  static CurrencyInfo infoFor(String code) {
    return supportedCurrencies.firstWhere(
      (c) => c.code == code,
      orElse: () => supportedCurrencies.first,
    );
  }

  static String symbolFor(String code) => infoFor(code).symbol;

  static double convert(
    double amount,
    String fromCurrency,
    String toCurrency,
    Map<String, double> ratesToCny,
  ) {
    if (fromCurrency == toCurrency) return amount;
    final fromRate = ratesToCny[fromCurrency] ?? infoFor(fromCurrency).rateToCny;
    final toRate = ratesToCny[toCurrency] ?? infoFor(toCurrency).rateToCny;
    if (toRate <= 0) return amount;
    final inCny = amount * fromRate;
    return inCny / toRate;
  }

  static String format(
    double amount,
    String currency, {
    bool masked = false,
    int decimals = 2,
    bool trimZeroDecimals = false,
  }) {
    final sym = symbolFor(currency);
    if (masked) {
      return '$sym••••';
    }
    final formatted = _formatNumberWithCommas(
      amount,
      trimZeroDecimals && amount % 1 == 0 ? 0 : decimals,
    );
    return '$sym$formatted';
  }

  static String _formatNumberWithCommas(double value, int decimals) {
    final isNeg = value < 0;
    final absStr = value.abs().toStringAsFixed(decimals);
    final parts = absStr.split('.');
    final intPart = parts[0];
    final buf = StringBuffer();
    for (int i = 0; i < intPart.length; i++) {
      final reverseIdx = intPart.length - i;
      if (i > 0 && reverseIdx % 3 == 0) {
        buf.write(',');
      }
      buf.write(intPart[i]);
    }
    final decimalPart = parts.length > 1 ? '.${parts[1]}' : '';
    return '${isNeg ? '-' : ''}${buf.toString()}$decimalPart';
  }

  static LiveRatesResult? parseSublyRatesApi(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;
      final rawRates = decoded['ratesToCny'];
      if (rawRates is! Map<String, dynamic>) return null;
      final parsed = <String, double>{...defaultRatesMap()};
      for (final c in supportedCurrencies) {
        final v = rawRates[c.code];
        if (v is num && v > 0) {
          parsed[c.code] = v.toDouble();
        }
      }
      parsed['CNY'] = 1.0;
      final updatedStr = decoded['updatedAt'] as String?;
      final updatedAt = updatedStr != null
          ? (DateTime.tryParse(updatedStr) ?? DateTime.now())
          : DateTime.now();
      final source =
          (decoded['source'] as String?) ?? '欧洲央行 ECB + Open ER-API';
      return LiveRatesResult(
        ratesToCny: parsed,
        source: source,
        updatedAt: updatedAt,
        isOfficial: true,
      );
    } catch (_) {
      return null;
    }
  }

  static Map<String, double> parseFrankfurterRates(String body) {
    final out = <String, double>{};
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return out;
      final rates = decoded['rates'];
      if (rates is! Map<String, dynamic>) return out;
      for (final c in supportedCurrencies) {
        if (c.code == 'CNY') continue;
        final val = rates[c.code];
        if (val is num && val > 0) {
          out[c.code] = 1.0 / val.toDouble();
        }
      }
    } catch (_) {
      // Ignore parse errors and return partial/empty map.
    }
    return out;
  }

  static Map<String, double> parseOpenErRates(String body) {
    final out = <String, double>{};
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return out;
      final rates = decoded['rates'];
      if (rates is! Map<String, dynamic>) return out;
      for (final c in supportedCurrencies) {
        if (c.code == 'CNY') continue;
        final val = rates[c.code];
        if (val is num && val > 0) {
          out[c.code] = 1.0 / val.toDouble();
        }
      }
    } catch (_) {
      // Ignore parse errors and return partial/empty map.
    }
    return out;
  }

  static Future<LiveRatesResult?> fetchLiveRates() async {
    // Primary: Cloudflare Worker endpoint, secondary: Vercel edge endpoint
    for (final endpoint in [primaryApiUrl, secondaryApiUrl]) {
      final body = await fetchText(
        endpoint,
        timeout: const Duration(seconds: 7),
      );
      if (body != null && body.isNotEmpty) {
        final res = parseSublyRatesApi(body);
        if (res != null) return res;
      }
    }

    // Fallback: direct ECB Frankfurter + Open ER-API
    final results = await Future.wait([
      fetchText(frankfurterEcbUrl, timeout: const Duration(seconds: 8)),
      fetchText(openErApiUrl, timeout: const Duration(seconds: 8)),
    ]);
    final ecbBody = results[0];
    final openBody = results[1];
    final merged = <String, double>{...defaultRatesMap()};
    var hasLive = false;

    if (openBody != null && openBody.isNotEmpty) {
      final openRates = parseOpenErRates(openBody);
      if (openRates.isNotEmpty) {
        merged.addAll(openRates);
        hasLive = true;
      }
    }
    if (ecbBody != null && ecbBody.isNotEmpty) {
      final ecbRates = parseFrankfurterRates(ecbBody);
      if (ecbRates.isNotEmpty) {
        merged.addAll(ecbRates);
        hasLive = true;
      }
    }
    if (!hasLive) return null;
    merged['CNY'] = 1.0;

    return LiveRatesResult(
      ratesToCny: merged,
      source: '欧洲央行 ECB + Open ER-API',
      updatedAt: DateTime.now(),
      isOfficial: true,
    );
  }
}
