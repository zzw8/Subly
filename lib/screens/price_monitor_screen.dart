import 'dart:async' show unawaited;
import 'dart:convert';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/price_watch_data.dart';
import '../l10n/app_l10n.dart';
import '../providers/app_store.dart';
import '../services/currency_service.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_badge.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/tactile_press.dart';
import 'add_edit_subscription_screen.dart';

class PriceMonitorScreen extends StatefulWidget {
  final String? initialSearch;

  const PriceMonitorScreen({super.key, this.initialSearch});

  @override
  State<PriceMonitorScreen> createState() => _PriceMonitorScreenState();
}

class _PriceMonitorScreenState extends State<PriceMonitorScreen> {
  static const _prefsKeyWatch = 'cardnest_price_watch_v4';
  static const _prefsKeyWatchSync = 'cardnest_price_watch_sync_v4';
  static const _prefsKeyWatchSource = 'cardnest_price_watch_source_v4';

  late List<PriceWatchItem> _items;
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  int _filterIndex = 0; // 0: 全部, 1: 已订阅, 2: 已降价, 3: 低价区
  String? _selectedCountry;
  bool _isSyncing = false;
  DateTime? _lastSyncedAt;
  String _syncSource = '';
  int _liveQuoteCount = 0;
  int _totalQuoteCount = 0;
  int get _refCount => (_totalQuoteCount - _liveQuoteCount).clamp(0, 9999);

  @override
  void initState() {
    super.initState();
    if (widget.initialSearch != null && widget.initialSearch!.isNotEmpty) {
      _searchCtrl.text = widget.initialSearch!;
      _searchQuery = widget.initialSearch!.trim();
    }
    _items = _sortedBySearch(PriceWatchPresets.initialItems());
    _recountQuotes();
    unawaited(_loadCachedAndMaybeSync());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _recountQuotes() {
    _liveQuoteCount = _items.fold<int>(0, (acc, e) => acc + e.liveQuoteCount);
    _totalQuoteCount = _items.fold<int>(0, (acc, e) => acc + e.totalQuoteCount);
  }

  List<PriceWatchItem> _sortedBySearch(List<PriceWatchItem> source) {
    final list = List<PriceWatchItem>.from(source);
    if (widget.initialSearch != null && widget.initialSearch!.isNotEmpty) {
      final q = widget.initialSearch!.toLowerCase();
      list.sort((a, b) {
        final am = a.name.toLowerCase().contains(q) ? 0 : 1;
        final bm = b.name.toLowerCase().contains(q) ? 0 : 1;
        return am.compareTo(bm);
      });
    }
    return list;
  }

  Future<void> _loadCachedAndMaybeSync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKeyWatch);
      final syncStr = prefs.getString(_prefsKeyWatchSync);
      final src = prefs.getString(_prefsKeyWatchSource);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final cached = decoded
            .whereType<Map<String, dynamic>>()
            .map(PriceWatchItem.fromJson)
            .toList();
        if (cached.isNotEmpty && mounted) {
          final defaultById = {
            for (final d in PriceWatchPresets.initialItems()) d.id: d,
          };
          final cachedById = {for (final c in cached) c.id: c};
          final merged = <PriceWatchItem>[
            for (final entry in defaultById.entries)
              cachedById[entry.key] ?? entry.value,
          ];
          setState(() {
            _items = _sortedBySearch(merged);
            _lastSyncedAt = syncStr != null ? DateTime.tryParse(syncStr) : null;
            _syncSource = src ?? '';
            _recountQuotes();
          });
        }
      } else if (syncStr != null) {
        if (mounted) {
          setState(() => _lastSyncedAt = DateTime.tryParse(syncStr));
        }
      }
    } catch (_) {
      // Ignore cache read failures cleanly (e.g., unit tests without prefs).
    }

    if (!mounted) return;
    final stale = _lastSyncedAt == null ||
        DateTime.now().difference(_lastSyncedAt!).inMinutes >= 30;
    if (stale) {
      unawaited(_syncLiveAll(silent: true));
    }
  }

  Future<void> _persistCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKeyWatch,
        jsonEncode(_items.map((e) => e.toJson()).toList()),
      );
      if (_lastSyncedAt != null) {
        await prefs.setString(
          _prefsKeyWatchSync,
          _lastSyncedAt!.toIso8601String(),
        );
      }
      if (_syncSource.isNotEmpty) {
        await prefs.setString(_prefsKeyWatchSource, _syncSource);
      }
    } catch (_) {}
  }

  Future<void> _syncLiveAll({bool silent = false, bool forceFresh = false}) async {
    if (_isSyncing || !mounted) return;
    setState(() => _isSyncing = true);
    final store = context.read<AppStore>();
    final l10n = AppL10n.of(context);

    try {
      final results = await Future.wait<dynamic>([
        PriceMonitorService.fetchLivePrices(forceFresh: forceFresh),
        store.syncLiveExchangeRates(silent: true),
      ]);
      final priceRes = results[0] as LivePriceSyncResult?;
      final rateOk = results[1] as bool;

      if (!mounted) return;
      if (priceRes != null) {
        final updated = _items.map((item) {
          final liveSvc = priceRes.servicesById[item.id];
          return liveSvc != null ? item.mergeLivePayload(liveSvc) : item;
        }).toList();
        setState(() {
          _items = _sortedBySearch(updated);
          _lastSyncedAt = priceRes.updatedAt;
          _syncSource = priceRes.source;
          _recountQuotes();
        });
        unawaited(_persistCache());
      }

      if (!silent && mounted) {
        final msg = priceRes != null
            ? l10n.t(
                '已同步 ${priceRes.liveQuoteCount}/$_totalQuoteCount 条实时报价 · 26 国汇率已更新',
                '已同步 ${priceRes.liveQuoteCount}/$_totalQuoteCount 條即時報價 · 26 國匯率已更新',
                'Synced ${priceRes.liveQuoteCount}/$_totalQuoteCount live quotes & 26 FX rates',
              )
            : rateOk
                ? l10n.t('汇率已更新，价格沿用本地缓存', '匯率已更新，價格沿用本地快取',
                    'FX rates updated; using cached prices')
                : l10n.t('当前离线，已显示本地缓存价格', '目前離線，已顯示本地快取價格',
                    'Offline — showing cached prices');
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _recordNewPrice(int index) async {
    final item = _items[index];
    final l10n = AppL10n.of(context);
    final ctrl =
        TextEditingController(text: item.currentPrice.toStringAsFixed(2));
    final noteCtrl = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final res = await showDialog<(double, String)>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          l10n.t('更新「${item.name}」报价', '更新「${item.name}」報價',
              'Update ${item.name} Price'),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7),
                borderRadius: BorderRadius.circular(14),
              ),
              child: TextField(
                controller: ctrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                autofocus: true,
                decoration: InputDecoration(
                  hintText:
                      '${l10n.t('输入最新价格', '輸入最新價格', 'Price')} (${item.currency})',
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7),
                borderRadius: BorderRadius.circular(14),
              ),
              child: TextField(
                controller: noteCtrl,
                decoration: InputDecoration(
                  hintText: l10n.t(
                      '备注（如：黑五促销 / 官网调价）',
                      '備註（如：黑五促銷 / 官網調價）',
                      'Note (e.g. Web promo)'),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.t('取消', '取消', 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.iosBlue),
            onPressed: () {
              final val = double.tryParse(ctrl.text.trim());
              if (val != null && val > 0) {
                Navigator.pop(ctx, (val, noteCtrl.text.trim()));
              }
            },
            child: Text(l10n.t('记录报价', '記錄報價', 'Save')),
          ),
        ],
      ),
    );
    if (res != null && mounted) {
      setState(() {
        _items[index] = item.copyWithPrice(
          res.$1,
          note: res.$2.isEmpty
              ? l10n.t('手动记录报价', '手動記錄報價', 'Manual snapshot')
              : res.$2,
        );
      });
      unawaited(_persistCache());
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final l10n = AppL10n.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final queryLower = _searchQuery.trim().toLowerCase();

    bool isSubscribedItem(PriceWatchItem item) {
      final prefix = item.name.split(' ').first.toLowerCase();
      return store.subscriptions.any((s) =>
          (s.brandKey.isNotEmpty && s.brandKey == item.brandKey) ||
          s.name.toLowerCase().contains(prefix));
    }

    final displayed = _items.where((item) {
      if (queryLower.isNotEmpty) {
        final matchesName = item.name.toLowerCase().contains(queryLower) ||
            item.brandKey.toLowerCase().contains(queryLower) ||
            item.regionalQuotes.any((q) =>
                q.region.toLowerCase().contains(queryLower) ||
                q.currency.toLowerCase().contains(queryLower));
        if (!matchesName) return false;
      }
      if (_filterIndex == 1) return isSubscribedItem(item);
      if (_filterIndex == 2) return item.isPriceDropped;
      if (_filterIndex == 3) {
        return item.regionalQuotes.any((q) => q.isLowPriceRegion);
      }
      if (_selectedCountry != null && !item.hasCountry(_selectedCountry!)) {
        return false;
      }
      return true;
    }).toList();

    final syncText = _lastSyncedAt != null
        ? '${_lastSyncedAt!.month}/${_lastSyncedAt!.day} ${_lastSyncedAt!.hour.toString().padLeft(2, '0')}:${_lastSyncedAt!.minute.toString().padLeft(2, '0')}'
        : l10n.t('待同步', '待同步', 'Pending');

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 56,
        leading: Center(
          child: LiquidGlassCircle(
            size: 36,
            onTap: () => Navigator.of(context).pop(),
            child: const Icon(CupertinoIcons.back, size: 19),
          ),
        ),
        title: Text(
          l10n.t('价格监控与跨区比价', '價格監控與跨區比價', 'Price Watch & Regions'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: LiquidGlassCircle(
                size: 36,
                onTap: _isSyncing
                    ? null
                    : () => _syncLiveAll(silent: false, forceFresh: true),
                child: _isSyncing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(CupertinoIcons.arrow_2_circlepath, size: 17),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.t('官网网页价监控，历史可查', '官網網頁價監控，歷史可查',
                      'Live Web Prices & History'),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.t(
                    '拖动走势图查看不同日期报价，覆盖 15 大低价区并接入 26 国官方实时汇率。',
                    '拖動走勢圖查看不同日期報價，覆蓋 15 大低價區並接入 26 國官方即時匯率。',
                    'Drag chart to scrub dates · 15 low-price regions · 26 live ECB FX rates.',
                  ),
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Live status strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Theme.of(context).dividerColor, width: 0.5),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _isSyncing
                        ? AppTheme.iosBlue
                        : (_liveQuoteCount > 0 ? AppTheme.iosGreen : AppTheme.warningColor),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _isSyncing
                        ? l10n.t('正在同步官网网页报价与官方汇率...',
                            '正在同步官網網頁報價與官方匯率...', 'Syncing live web prices & FX...')
                        : '${_syncSource.isNotEmpty ? _syncSource : l10n.t('Cloudflare Worker + ECB 汇率', 'Cloudflare Worker + ECB 匯率', 'CF Worker + ECB FX')} · $syncText',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
                if (_totalQuoteCount > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.iosGreen.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      l10n.t(
                        '$_liveQuoteCount 实抓 · $_refCount 参考',
                        '$_liveQuoteCount 實抓 · $_refCount 參考',
                        '$_liveQuoteCount live · $_refCount reference',
                      ),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.iosGreen,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Search box
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFE9E9EE),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(CupertinoIcons.search,
                    size: 16, color: Colors.grey.shade500),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (val) => setState(() => _searchQuery = val),
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: l10n.t(
                        '搜索服务、地区或币种（如 Netflix / 土耳其）',
                        '搜尋服務、地區或幣種（如 Netflix / 土耳其）',
                        'Search service, region or currency...',
                      ),
                      hintStyle:
                          TextStyle(fontSize: 13, color: Colors.grey.shade500),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 9),
                    ),
                  ),
                ),
                if (_searchQuery.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _searchCtrl.clear();
                      setState(() => _searchQuery = '');
                    },
                    child: Icon(CupertinoIcons.clear_circled_solid,
                        size: 17, color: Colors.grey.shade500),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Filter segmented bar (4 tabs)
          CupertinoSlidingSegmentedControl<int>(
            groupValue: _filterIndex,
            children: {
              0: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(l10n.t('全部', '全部', 'All'),
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600)),
                ),
              ),
              1: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(l10n.t('已订阅', '已訂閱', 'Mine'),
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600)),
                ),
              ),
              2: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(l10n.t('已降价', '已降價', 'Drops'),
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600)),
                ),
              ),
              3: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(l10n.t('低价区', '低價區', 'Low'),
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600)),
                ),
              ),
            },
            onValueChanged: (v) {
              if (v != null) setState(() => _filterIndex = v);
            },
          ),

          const SizedBox(height: 10),

          // 26-country horizontal quick filter bar
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: PriceMonitorService.allCountries.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, idx) {
                final isAll = idx == 0;
                final country =
                    isAll ? null : PriceMonitorService.allCountries[idx - 1];
                final active =
                    isAll ? _selectedCountry == null : _selectedCountry == country;
                final label = isAll
                    ? l10n.t(
                        '全部国家 (${PriceMonitorService.allCountries.length})',
                        '全部國家 (${PriceMonitorService.allCountries.length})',
                        'All (${PriceMonitorService.allCountries.length})',
                      )
                    : l10n.regionName(country!);
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      if (isAll || _selectedCountry == country) {
                        _selectedCountry = null;
                      } else {
                        _selectedCountry = country;
                      }
                    });
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active
                          ? AppTheme.iosBlue
                          : (isDark
                              ? const Color(0xFF1C1C1E)
                              : const Color(0xFFE9E9EE)),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active
                            ? Colors.white
                            : (isDark ? Colors.white70 : Colors.black87),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 14),

          if (displayed.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Theme.of(context).dividerColor, width: 0.5),
              ),
              child: Column(
                children: [
                  Icon(CupertinoIcons.search,
                      size: 30, color: Colors.grey.shade400),
                  const SizedBox(height: 10),
                  Text(
                    l10n.t('没有匹配的监控项目', '沒有符合的監控項目', 'No matching watched services'),
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.t('可切换筛选标签或清空搜索关键词。', '可切換篩選標籤或清空搜尋關鍵字。',
                        'Try switching tabs or clearing your search query.'),
                    style: TextStyle(fontSize: 12.5, color: Colors.grey.shade500),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.tonal(
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {
                        _searchQuery = '';
                        _filterIndex = 0;
                        _selectedCountry = null;
                      });
                    },
                    child: Text(l10n.t('显示全部监控', '顯示全部監控', 'Show All')),
                  ),
                ],
              ),
            )
          else
            ...displayed.map((item) {
              final realIndex = _items.indexOf(item);
              return _PriceWatchCard(
                key: ValueKey('pw_card_${item.id}'),
                item: item,
                primaryCurrency: store.primaryCurrency,
                exchangeRates: store.exchangeRates,
                privacyMode: store.privacyMode,
                isDark: isDark,
                defaultLowPriceOnly: _filterIndex == 3,
                selectedCountry: _selectedCountry,
                onRecordPrice: () => _recordNewPrice(realIndex),
              );
            }),
          Builder(
            builder: (_) {
              final auxSet = <String>{};
              for (final it in _items) {
                for (final s in it.sourcesUsed) {
                  if (s != '官网直抓' && s != '参考基准' && s != 'Official' && s != 'Ref') {
                    auxSet.add(s);
                  }
                }
              }
              final auxHint = auxSet.isNotEmpty
                  ? auxSet.first
                  : l10n.t('AI价网', 'AI價網', 'AI Price');
              return Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  l10n.t(
                    '数据来源：官网直抓 · 辅助：$auxHint · ECB 汇率',
                    '資料來源：官網直抓 · 輔助：$auxHint · ECB 匯率',
                    'Sources: Official web · $auxHint · ECB FX',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.grey,
                    height: 1.3,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PriceWatchCard extends StatefulWidget {
  final PriceWatchItem item;
  final String primaryCurrency;
  final Map<String, double> exchangeRates;
  final bool privacyMode;
  final bool isDark;
  final bool defaultLowPriceOnly;
  final String? selectedCountry;
  final VoidCallback onRecordPrice;

  const _PriceWatchCard({
    super.key,
    required this.item,
    required this.primaryCurrency,
    required this.exchangeRates,
    required this.privacyMode,
    required this.isDark,
    required this.defaultLowPriceOnly,
    this.selectedCountry,
    required this.onRecordPrice,
  });

  @override
  State<_PriceWatchCard> createState() => _PriceWatchCardState();
}

class _PriceWatchCardState extends State<_PriceWatchCard> {
  int _rangeIndex = 2; // 0: 3M, 1: 6M, 2: All
  int _regionTier = 0; // 0: All, 1: Common, 2: Low-Price
  int? _scrubIndex;
  bool _showAllRegions = false;
  bool _showFamilyPerSeat = false;
  bool _convertChartCurrency = false;
  String? _selectedHistoryRegion;

  @override
  void initState() {
    super.initState();
    if (widget.selectedCountry != null &&
        widget.item.quoteForCountry(widget.selectedCountry!) != null) {
      _selectedHistoryRegion = widget.selectedCountry;
    }
    if (widget.defaultLowPriceOnly) {
      _regionTier = 2;
    }
  }

  @override
  void didUpdateWidget(covariant _PriceWatchCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.defaultLowPriceOnly && !oldWidget.defaultLowPriceOnly) {
      _regionTier = 2;
    } else if (!widget.defaultLowPriceOnly && oldWidget.defaultLowPriceOnly) {
      _regionTier = 0;
    }
    if (widget.selectedCountry != oldWidget.selectedCountry) {
      _scrubIndex = null;
      if (widget.selectedCountry != null &&
          widget.item.quoteForCountry(widget.selectedCountry!) != null) {
        _selectedHistoryRegion = widget.selectedCountry;
      } else if (widget.selectedCountry == null) {
        _selectedHistoryRegion = null;
      }
    }
  }

  Future<void> _openHistorySheet(
    BuildContext context,
    AppL10n l10n, {
    String? region,
  }) async {
    final item = widget.item;
    final activeRegion = region ?? _selectedHistoryRegion;
    final activeQuote =
        activeRegion != null ? item.quoteForCountry(activeRegion) : null;
    final activeCurrency = activeQuote?.currency ?? item.currency;
    final localHistory = activeRegion != null
        ? item.historyForRegion(activeRegion)
        : item.history;
    final firstDate = localHistory.isNotEmpty
        ? localHistory.first.date
        : DateTime.now().subtract(const Duration(days: 365));
    var selectedDate = localHistory.length >= 2
        ? localHistory[localHistory.length ~/ 2].date
        : DateTime.now().subtract(const Duration(days: 90));
    final latestLocalPrice =
        localHistory.isNotEmpty ? localHistory.last.price : item.currentPrice;
    final lowestLocalPoint = localHistory.isNotEmpty
        ? localHistory.reduce((a, b) => a.price <= b.price ? a : b)
        : item.lowestPoint;
    HistoricalPriceLookupResult? serverResult;
    bool queryingServer = false;

    Future<void> runServerLookup(
        DateTime d, void Function(void Function()) setModalState) async {
      setModalState(() => queryingServer = true);
      final res = await PriceMonitorService.fetchHistoryForDate(
        item.id,
        d,
        region: activeRegion,
      );
      if (context.mounted) {
        setModalState(() {
          serverResult = res;
          queryingServer = false;
        });
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final isDark = Theme.of(ctx).brightness == Brightness.dark;
            final localPoint = item.pricePointOnDate(
              selectedDate,
              pointsOverride: localHistory,
            );
            final displayPoint = serverResult?.point ?? localPoint;
            final latestPrice = serverResult?.latestPoint.price ?? latestLocalPrice;
            final diffPct = latestPrice > 0
                ? ((displayPoint.price - latestPrice) / latestPrice) * 100
                : 0.0;
            final convertedHist = CurrencyService.convert(
              displayPoint.price,
              activeCurrency,
              widget.primaryCurrency,
              widget.exchangeRates,
            );
            final sortedDesc = List<PricePoint>.from(localHistory)
              ..sort((a, b) => b.date.compareTo(a.date));

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.82,
              ),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141416) : const Color(0xFFF2F2F7),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        BrandBadge(
                          brandKey: item.brandKey,
                          name: item.name,
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            activeRegion != null
                                ? '${item.name} (${l10n.regionName(activeRegion)}) · ${l10n.t('历史查价', '歷史查價', 'History')}'
                                : '${item.name} · ${l10n.t('历史查价', '歷史查價', 'Price History')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w700),
                          ),
                        ),
                        LiquidGlassCircle(
                          size: 32,
                          onTap: () => Navigator.pop(ctx),
                          child: const Icon(CupertinoIcons.xmark, size: 15),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Interactive date lookup card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: AppTheme.iosBlue.withValues(alpha: 0.28)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                l10n.t('按日期查当时价格', '按日期查當時價格', 'Lookup by Date'),
                                style: const TextStyle(
                                    fontSize: 13.5, fontWeight: FontWeight.w700),
                              ),
                              const Spacer(),
                              GestureDetector(
                                onTap: () async {
                                  final picked = await showDatePicker(
                                    context: ctx,
                                    initialDate: selectedDate.isBefore(firstDate)
                                        ? firstDate
                                        : selectedDate,
                                    firstDate: DateTime(2024, 1, 1),
                                    lastDate: DateTime.now(),
                                  );
                                  if (picked != null) {
                                    setModalState(() {
                                      selectedDate = picked;
                                      serverResult = null;
                                    });
                                    unawaited(runServerLookup(picked, setModalState));
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 11, vertical: 6),
                                  decoration: BoxDecoration(
                                    color:
                                        AppTheme.iosBlue.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(CupertinoIcons.calendar,
                                          size: 14, color: AppTheme.iosBlue),
                                      const SizedBox(width: 5),
                                      Text(
                                        l10n.formatFullDate(selectedDate),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.iosBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final preset in [
                                (
                                  label: l10n.t('7天前', '7天前', '7D ago'),
                                  date: DateTime.now().subtract(const Duration(days: 7)),
                                ),
                                (
                                  label: l10n.t('30天前', '30天前', '30D ago'),
                                  date: DateTime.now().subtract(const Duration(days: 30)),
                                ),
                                (
                                  label: l10n.t('90天前', '90天前', '90D ago'),
                                  date: DateTime.now().subtract(const Duration(days: 90)),
                                ),
                                (
                                  label: l10n.t('史低日', '史低日', 'All-time low'),
                                  date: lowestLocalPoint.date,
                                ),
                              ])
                                GestureDetector(
                                  onTap: () {
                                    final d = DateTime(preset.date.year,
                                        preset.date.month, preset.date.day);
                                    setModalState(() {
                                      selectedDate = d;
                                      serverResult = null;
                                    });
                                    unawaited(runServerLookup(d, setModalState));
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 9, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF2C2C2E)
                                          : const Color(0xFFF2F2F7),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      preset.label,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.end,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                CurrencyService.format(
                                  displayPoint.price,
                                  activeCurrency,
                                  trimZeroDecimals: true,
                                  masked: widget.privacyMode,
                                ),
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              if (activeCurrency != widget.primaryCurrency &&
                                  !widget.privacyMode) ...[
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 3),
                                  child: Text(
                                    '≈ ${CurrencyService.format(convertedHist, widget.primaryCurrency, trimZeroDecimals: true)}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey.shade500,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: diffPct.abs() < 0.1
                                      ? Colors.grey.withValues(alpha: 0.14)
                                      : (diffPct < 0
                                          ? AppTheme.iosGreen
                                              .withValues(alpha: 0.14)
                                          : AppTheme.dangerColor
                                              .withValues(alpha: 0.14)),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  diffPct.abs() < 0.1
                                      ? l10n.t('与今日持平', '與今日持平', 'Same as today')
                                      : '${diffPct > 0 ? '+' : ''}${diffPct.toStringAsFixed(1)}% vs ${l10n.t('今日', '今日', 'Today')}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: diffPct.abs() < 0.1
                                        ? Colors.grey.shade600
                                        : (diffPct < 0
                                            ? AppTheme.iosGreen
                                            : AppTheme.dangerColor),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${l10n.t('生效节点', '生效節點', 'Effective')}: ${l10n.formatFullDate(displayPoint.date)} · ${displayPoint.note}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ),
                              if (queryingServer)
                                const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(strokeWidth: 1.6),
                                )
                              else if (serverResult != null)
                                Text(
                                  l10n.t('CF 历史库', 'CF 歷史庫', 'CF Archive'),
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.iosBlue,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 8),
                        child: Text(
                          l10n.t('历史调价时间线', '歷史調價時間線', 'Price Change Timeline'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ),

                    Flexible(
                      child: Material(
                        color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                        clipBehavior: Clip.antiAlias,
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: sortedDesc.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 0.5, indent: 16),
                          itemBuilder: (_, idx) {
                            final pt = sortedDesc[idx];
                            final prevPt = idx + 1 < sortedDesc.length
                                ? sortedDesc[idx + 1]
                                : pt;
                            final delta = pt.price - prevPt.price;
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 11),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              l10n.formatFullDate(pt.date),
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            if (pt.isLive) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 1),
                                                decoration: BoxDecoration(
                                                  color: AppTheme.iosGreen
                                                      .withValues(alpha: 0.14),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  l10n.t('实抓', '實抓', 'Live'),
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppTheme.iosGreen,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        if (pt.note.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            pt.note,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (delta.abs() >= 0.01) ...[
                                    Text(
                                      '${delta > 0 ? '+' : ''}${delta.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: delta < 0
                                            ? AppTheme.iosGreen
                                            : AppTheme.dangerColor,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Text(
                                    CurrencyService.format(
                                      pt.price,
                                      activeCurrency,
                                      trimZeroDecimals: true,
                                      masked: widget.privacyMode,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final item = widget.item;
    final dropped = item.isPriceDropped;
    final increased = item.isPriceIncreased;

    final badgeBg = dropped
        ? const Color(0xFFE6F4EA)
        : increased
            ? const Color(0xFFFEECEB)
            : (widget.isDark
                ? const Color(0xFF2C2C2E)
                : const Color(0xFFF2F2F7));
    final badgeFg = dropped
        ? const Color(0xFF137333)
        : increased
            ? const Color(0xFFD93025)
            : Colors.grey.shade600;
    final badgeText = dropped
        ? l10n.t('已降价', '已降價', 'Dropped')
        : increased
            ? l10n.t('已涨价', '已漲價', 'Raised')
            : l10n.t('价格平稳', '價格平穩', 'Stable');

    final daysFilter = _rangeIndex == 0 ? 90 : (_rangeIndex == 1 ? 180 : null);
    final activeRegionQuote = _selectedHistoryRegion != null
        ? item.quoteForCountry(_selectedHistoryRegion!)
        : null;
    final chartCurrency = activeRegionQuote?.currency ?? item.currency;
    final rawAllPoints = _selectedHistoryRegion != null
        ? item.historyForRegion(_selectedHistoryRegion!)
        : item.history;
    final rawPoints = _selectedHistoryRegion != null
        ? item.historyForRegion(_selectedHistoryRegion!, days: daysFilter)
        : item.historyInDays(daysFilter);

    double convertForChart(double price) {
      if (!_convertChartCurrency || chartCurrency == widget.primaryCurrency) {
        return price;
      }
      return CurrencyService.convert(
        price,
        chartCurrency,
        widget.primaryCurrency,
        widget.exchangeRates,
      );
    }

    final displayChartCurrency =
        _convertChartCurrency ? widget.primaryCurrency : chartCurrency;
    final points = [
      for (final p in rawPoints)
        PricePoint(
          date: p.date,
          price: convertForChart(p.price),
          note: p.note,
          isLive: p.isLive,
        ),
    ];
    final activeIdx = (_scrubIndex != null && _scrubIndex! < points.length)
        ? _scrubIndex!
        : null;
    final activePoint = activeIdx != null ? points[activeIdx] : null;
    final latestRawPrice = rawPoints.isNotEmpty
        ? rawPoints.last.price
        : (activeRegionQuote?.amount ?? item.currentPrice);
    final headlineRaw =
        activeIdx != null ? rawPoints[activeIdx].price : latestRawPrice;
    final headlinePrice = convertForChart(headlineRaw);
    final headlineConverted = CurrencyService.convert(
      headlineRaw,
      chartCurrency,
      widget.primaryCurrency,
      widget.exchangeRates,
    );
    final chartLowRaw = rawAllPoints.isNotEmpty
        ? rawAllPoints.reduce((a, b) => a.price <= b.price ? a : b).price
        : item.lowestPoint.price;
    final chartHighRaw = rawAllPoints.isNotEmpty
        ? rawAllPoints.reduce((a, b) => a.price >= b.price ? a : b).price
        : item.highestPoint.price;
    final prevRawPrice = rawAllPoints.length >= 2
        ? rawAllPoints[rawAllPoints.length - 2].price
        : item.previousPrice;

    final spots = List.generate(
      points.length,
      (i) => FlSpot(i.toDouble(), points[i].price),
    );
    final prices = points.map((p) => p.price).toList();
    final minP = prices.reduce((a, b) => a < b ? a : b);
    final maxP = prices.reduce((a, b) => a > b ? a : b);
    final pad = ((maxP - minP).abs() < 0.8) ? 3.5 : (maxP - minP) * 0.35;

    double effectiveRegionalConverted(RegionalQuote q) {
      if (_showFamilyPerSeat && q.supportsFamily) {
        return q.perSeatFamilyConvertedTo(
                widget.primaryCurrency, widget.exchangeRates) ??
            q.convertedTo(widget.primaryCurrency, widget.exchangeRates);
      }
      return q.convertedTo(widget.primaryCurrency, widget.exchangeRates);
    }

    double effectiveRegionalOrig(RegionalQuote q) {
      if (_showFamilyPerSeat && q.supportsFamily) {
        return q.perSeatFamilyAmount ?? q.amount;
      }
      return q.amount;
    }

    // Filter quotes by region tier & sort by converted cost ascending
    final allQuotes = List<RegionalQuote>.from(item.regionalQuotes);
    double? lowestConverted;
    String? lowestRegion;
    for (final q in allQuotes) {
      final val = effectiveRegionalConverted(q);
      if (lowestConverted == null || val < lowestConverted) {
        lowestConverted = val;
        lowestRegion = q.region;
      }
    }

    bool matchesSelectedCountry(RegionalQuote q) {
      final c = widget.selectedCountry;
      if (c == null) return false;
      return q.region == c || q.region.startsWith('$c ');
    }

    final visibleQuotes = allQuotes.where((q) {
      if (_regionTier == 1) return !q.isLowPriceRegion;
      if (_regionTier == 2) return q.isLowPriceRegion;
      return true;
    }).toList()
      ..sort((a, b) {
        final aPin = matchesSelectedCountry(a) ? 0 : 1;
        final bPin = matchesSelectedCountry(b) ? 0 : 1;
        if (aPin != bPin) return aPin.compareTo(bPin);
        return effectiveRegionalConverted(a)
            .compareTo(effectiveRegionalConverted(b));
      });

    // Compute benchmark price in primaryCurrency for savings percentage badge
    RegionalQuote? benchQuote;
    for (final q in allQuotes) {
      if (q.region == '美国' || q.region == '美国 (月付)' || q.region == '中国大陆') {
        benchQuote = q;
        break;
      }
    }
    final benchmarkConverted = benchQuote != null
        ? effectiveRegionalConverted(benchQuote)
        : CurrencyService.convert(item.currentPrice, item.currency,
            widget.primaryCurrency, widget.exchangeRates);

    final displayedQuotes = (!_showAllRegions && visibleQuotes.length > 4)
        ? visibleQuotes.take(4).toList()
        : visibleQuotes;

    final regionCurveChoices = <String>[];
    if (widget.selectedCountry != null &&
        item.quoteForCountry(widget.selectedCountry!) != null) {
      final matchedQ = item.quoteForCountry(widget.selectedCountry!)!;
      regionCurveChoices.add(matchedQ.region);
    }
    for (final q in allQuotes) {
      if (!regionCurveChoices.contains(q.region) &&
          regionCurveChoices.length < 5) {
        regionCurveChoices.add(q.region);
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Theme.of(context).dividerColor,
          width: 0.5,
        ),
        boxShadow: AppTheme.softShadow(widget.isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrandBadge(
                brandKey: item.brandKey,
                name: item.name,
                size: 38,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      item.planName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      dropped
                          ? CupertinoIcons.arrow_down_right
                          : increased
                              ? CupertinoIcons.arrow_up_right
                              : CupertinoIcons.minus,
                      size: 12,
                      color: badgeFg,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      badgeText,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: badgeFg,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Big Dynamic Scrub/Current Price + Actions
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              CurrencyService.format(
                                headlinePrice,
                                displayChartCurrency,
                                trimZeroDecimals: true,
                                masked: widget.privacyMode,
                              ),
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.8,
                                color: activePoint != null
                                    ? AppTheme.iosBlue
                                    : null,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (activePoint == null &&
                            _selectedHistoryRegion == null &&
                            (dropped || increased)) ...[
                          const SizedBox(width: 8),
                          Text(
                            CurrencyService.format(
                              convertForChart(prevRawPrice),
                              displayChartCurrency,
                              trimZeroDecimals: true,
                              masked: widget.privacyMode,
                            ),
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade500,
                              decoration: TextDecoration.lineThrough,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      activePoint != null
                          ? '${l10n.formatFullDate(activePoint.date)} · ≈ ${CurrencyService.format(headlineConverted, widget.primaryCurrency, masked: widget.privacyMode, trimZeroDecimals: true)} · ${activePoint.note}'
                          : '${_selectedHistoryRegion != null ? '${l10n.regionName(_selectedHistoryRegion!)} · ' : ''}${l10n.t('最低', '最低', 'Min')} ${CurrencyService.format(convertForChart(chartLowRaw), displayChartCurrency, masked: widget.privacyMode, trimZeroDecimals: true)} · ${l10n.t('最高', '最高', 'Max')} ${CurrencyService.format(convertForChart(chartHighRaw), displayChartCurrency, masked: widget.privacyMode, trimZeroDecimals: true)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: activePoint != null
                            ? AppTheme.iosBlue
                            : Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TactilePress(
                pressedScale: 0.94,
                onTap: () => _openHistorySheet(context, l10n),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: widget.isDark
                        ? const Color(0xFF2C2C2E)
                        : const Color(0xFFF2F2F7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(CupertinoIcons.clock, size: 13),
                      const SizedBox(width: 4),
                      Text(
                        l10n.t('历史查价', '歷史查價', 'History'),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              TactilePress(
                pressedScale: 0.94,
                onTap: widget.onRecordPrice,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.iosBlue.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    '+',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.iosBlue,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Range selector pills + scrub hint
          Row(
            children: [
              for (final entry in {
                0: l10n.t('近3月', '近3月', '3M'),
                1: l10n.t('近6月', '近6月', '6M'),
                2: l10n.t('全部', '全部', 'All'),
              }.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _rangeIndex = entry.key;
                      _scrubIndex = null;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: _rangeIndex == entry.key
                            ? AppTheme.iosBlue.withValues(alpha: 0.14)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        entry.value,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: _rangeIndex == entry.key
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _rangeIndex == entry.key
                              ? AppTheme.iosBlue
                              : Colors.grey.shade500,
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.t('拖动图表查看历史日期', '拖動圖表查看歷史日期', 'Drag chart to inspect'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Dual currency + Family AA + Per-region curve pills
          SizedBox(
            height: 28,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                if (chartCurrency != widget.primaryCurrency)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _convertChartCurrency = !_convertChartCurrency;
                        _scrubIndex = null;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _convertChartCurrency
                              ? AppTheme.iosBlue.withValues(alpha: 0.14)
                              : (widget.isDark
                                  ? const Color(0xFF2C2C2E)
                                  : const Color(0xFFF2F2F7)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _convertChartCurrency
                              ? l10n.t('折合 ${widget.primaryCurrency}',
                                  '折合 ${widget.primaryCurrency}',
                                  widget.primaryCurrency)
                              : l10n.t('原币 $chartCurrency',
                                  '原幣 $chartCurrency', chartCurrency),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: _convertChartCurrency
                                ? AppTheme.iosBlue
                                : Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (item.supportsFamilyPricing)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () => setState(
                          () => _showFamilyPerSeat = !_showFamilyPerSeat),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _showFamilyPerSeat
                              ? const Color(0xFFE6F4EA)
                              : (widget.isDark
                                  ? const Color(0xFF2C2C2E)
                                  : const Color(0xFFF2F2F7)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _showFamilyPerSeat
                              ? l10n.t(
                                  '家庭人均 (${item.familySeats}人)',
                                  '家庭人均 (${item.familySeats}人)',
                                  'Per-seat (${item.familySeats})',
                                )
                              : l10n.t('个人版', '個人版', 'Individual'),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: _showFamilyPerSeat
                                ? const Color(0xFF137333)
                                : Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _selectedHistoryRegion = null;
                      _scrubIndex = null;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _selectedHistoryRegion == null
                            ? (widget.isDark
                                ? Colors.white
                                : const Color(0xFF111315))
                            : (widget.isDark
                                ? const Color(0xFF2C2C2E)
                                : const Color(0xFFF2F2F7)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        l10n.t('主区曲线', '主區曲線', 'Primary'),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: _selectedHistoryRegion == null
                              ? (widget.isDark ? Colors.black : Colors.white)
                              : Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ),
                ),
                for (final reg in regionCurveChoices)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _selectedHistoryRegion =
                            _selectedHistoryRegion == reg ? null : reg;
                        _scrubIndex = null;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _selectedHistoryRegion == reg
                              ? AppTheme.iosBlue
                              : (widget.isDark
                                  ? const Color(0xFF2C2C2E)
                                  : const Color(0xFFF2F2F7)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          l10n.regionName(reg),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _selectedHistoryRegion == reg
                                ? Colors.white
                                : Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Interactive Step-Line Scrubbing Chart
          SizedBox(
            height: 86,
            child: LineChart(
              LineChartData(
                minY: (minP - pad).clamp(0, double.infinity),
                maxY: maxP + pad,
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: const FlTitlesData(show: false),
                lineTouchData: LineTouchData(
                  enabled: true,
                  handleBuiltInTouches: false,
                  touchCallback: (event, response) {
                    if (!event.isInterestedForInteractions ||
                        response == null ||
                        response.lineBarSpots == null ||
                        response.lineBarSpots!.isEmpty) {
                      if (_scrubIndex != null) {
                        setState(() => _scrubIndex = null);
                      }
                      return;
                    }
                    final nextIdx = response.lineBarSpots!.first.spotIndex;
                    if (nextIdx != _scrubIndex) {
                      HapticFeedback.selectionClick();
                      setState(() => _scrubIndex = nextIdx);
                    }
                  },
                  getTouchedSpotIndicator: (barData, spotIndexes) =>
                      spotIndexes.map((idx) {
                    return TouchedSpotIndicatorData(
                      FlLine(
                        color: AppTheme.iosBlue.withValues(alpha: 0.55),
                        strokeWidth: 1.4,
                        dashArray: const [3, 3],
                      ),
                      FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, barData, index) =>
                            FlDotCirclePainter(
                          radius: 5,
                          color: AppTheme.iosBlue,
                          strokeWidth: 2,
                          strokeColor: Theme.of(context).cardColor,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isStepLineChart: true,
                    lineChartStepData:
                        const LineChartStepData(stepDirection: 1.0),
                    color: const Color(0xFF4A7AB5),
                    barWidth: 2.2,
                    dotData: FlDotData(
                      show: true,
                      checkToShowDot: (spot, barData) => activeIdx != null
                          ? spot.x.toInt() == activeIdx
                          : spot.x == spots.last.x,
                      getDotPainter: (spot, percent, barData, index) =>
                          FlDotCirclePainter(
                        radius: activeIdx != null ? 5 : 4,
                        color: activeIdx != null
                            ? AppTheme.iosBlue
                            : const Color(0xFF4A7AB5),
                        strokeWidth: 2,
                        strokeColor: Theme.of(context).cardColor,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0xFF4A7AB5).withValues(alpha: 0.28),
                          const Color(0xFF4A7AB5).withValues(alpha: 0.01),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (points.length >= 2) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.formatFullDate(points.first.date),
                  style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500),
                ),
                Text(
                  l10n.formatFullDate(points.last.date),
                  style: TextStyle(fontSize: 10.5, color: Colors.grey.shade500),
                ),
              ],
            ),
          ],

          const Divider(height: 18),

          // Region Tier Switcher (All / Common / Low-Price)
          if (allQuotes.any((q) => q.isLowPriceRegion)) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.t('跨区报价', '跨區報價', 'Regions'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                for (final entry in {
                  0: l10n.t('全部', '全部', 'All'),
                  1: l10n.t('常用区', '常用區', 'Common'),
                  2: l10n.t('低价区', '低價區', 'Low-Price'),
                }.entries)
                  Padding(
                    padding: const EdgeInsets.only(left: 5),
                    child: GestureDetector(
                      onTap: () => setState(() => _regionTier = entry.key),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _regionTier == entry.key
                              ? (widget.isDark
                                  ? Colors.white
                                  : const Color(0xFF111315))
                              : (widget.isDark
                                  ? const Color(0xFF2C2C2E)
                                  : const Color(0xFFF2F2F7)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          entry.value,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: _regionTier == entry.key
                                ? (widget.isDark ? Colors.black : Colors.white)
                                : Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],

          // Multi-region comparison list
          ...displayedQuotes.map((q) {
            final converted = effectiveRegionalConverted(q);
            final displayAmt = effectiveRegionalOrig(q);
            final isFamilyMode = _showFamilyPerSeat && q.supportsFamily;
            final isLowest = q.region == lowestRegion;
            final diffCurrency = q.currency != widget.primaryCurrency;
            final savePct = benchmarkConverted > 0
                ? (((benchmarkConverted - converted) / benchmarkConverted) * 100)
                    .round()
                : 0;
            final origText = CurrencyService.format(
              displayAmt,
              q.currency,
              trimZeroDecimals: true,
              masked: widget.privacyMode,
            );
            final convText = CurrencyService.format(
              converted,
              widget.primaryCurrency,
              trimZeroDecimals: true,
              masked: widget.privacyMode,
            );

            return TactilePress(
              pressedScale: 0.985,
              onTap: () {
                final subAmount =
                    (isFamilyMode && q.familyAmount != null)
                        ? q.familyAmount!
                        : q.amount;
                final subPlan = isFamilyMode
                    ? '${l10n.regionName(q.region)} · ${l10n.t('家庭组', '家庭組', 'Family')}'
                    : l10n.regionName(q.region);
                Navigator.of(context).push(
                  CupertinoPageRoute<void>(
                    builder: (_) => AddEditSubscriptionScreen(
                      initialName: item.name,
                      initialBrandKey: item.brandKey,
                      initialPlanName: subPlan,
                      initialCurrency: q.currency,
                      initialAmount: subAmount,
                      initialIsFamilyShare: isFamilyMode,
                      initialFamilySeats: isFamilyMode ? q.familySeats : null,
                    ),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 5,
                        runSpacing: 3,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: q.isLiveFetched
                                  ? AppTheme.iosGreen
                                  : Colors.grey.shade400,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Text(
                            l10n.regionName(q.region),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight:
                                  isLowest ? FontWeight.w700 : FontWeight.w500,
                              color: isLowest
                                  ? null
                                  : (widget.isDark
                                      ? AppTheme.textSecondaryDark
                                      : AppTheme.textSecondaryLight),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: q.isLiveFetched
                                  ? AppTheme.iosGreen.withValues(alpha: 0.13)
                                  : Colors.grey.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              q.isLiveFetched
                                  ? l10n.t('实抓', '實抓', 'Live')
                                  : l10n.t('参考', '參考', 'Ref'),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: q.isLiveFetched
                                    ? AppTheme.iosGreen
                                    : Colors.grey.shade600,
                              ),
                            ),
                          ),
                          if (q.isLowPriceRegion)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: AppTheme.iosBlue.withValues(alpha: 0.11),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                l10n.t('低价', '低價', 'Low'),
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.iosBlue,
                                ),
                              ),
                            ),
                          if (savePct >= 10)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE6F4EA),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                l10n.t('省$savePct%', '省$savePct%',
                                    'Save $savePct%'),
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF137333),
                                ),
                              ),
                            ),
                          if (isLowest)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE6F4EA),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                l10n.t('最低', '最低', 'Lowest'),
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF137333),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isFamilyMode
                              ? '$origText${l10n.t('/人', '/人', '/seat')}'
                              : origText,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: isLowest ? const Color(0xFF137333) : null,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (diffCurrency && !widget.privacyMode)
                          Text(
                            isFamilyMode
                                ? '≈ $convText${l10n.t('/人', '/人', '/seat')}'
                                : '≈ $convText',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.grey.shade500,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 4),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedHistoryRegion = q.region;
                          _scrubIndex = null;
                        });
                        _openHistorySheet(context, l10n, region: q.region);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          CupertinoIcons.chart_bar_alt_fill,
                          size: 15,
                          color: _selectedHistoryRegion == q.region
                              ? AppTheme.iosBlue
                              : Colors.grey.shade400,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      CupertinoIcons.plus_circle,
                      size: 16,
                      color: Colors.grey.shade400,
                    ),
                  ],
                ),
              ),
            );
          }),

          if (visibleQuotes.length > 4) ...[
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => setState(() => _showAllRegions = !_showAllRegions),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: widget.isDark
                      ? const Color(0xFF2C2C2E)
                      : const Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _showAllRegions
                          ? l10n.t('收起地区列表', '收起地區列表', 'Collapse regions')
                          : l10n.t(
                              '展开全部 ${visibleQuotes.length} 个地区',
                              '展開全部 ${visibleQuotes.length} 個地區',
                              'Show all ${visibleQuotes.length} regions',
                            ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _showAllRegions
                          ? CupertinoIcons.chevron_up
                          : CupertinoIcons.chevron_down,
                      size: 13,
                      color: Colors.grey.shade600,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
