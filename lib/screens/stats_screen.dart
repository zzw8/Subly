import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_l10n.dart';
import '../models/subscription.dart';
import '../providers/app_store.dart';
import '../services/currency_service.dart';
import '../theme/app_theme.dart';
import '../widgets/bill_share_sheet.dart';
import '../widgets/brand_badge.dart';
import 'subscription_detail_screen.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  bool _isYearly = false;

  static const List<Color> _palette = [
    Color(0xFF111315),
    Color(0xFF3B82F6),
    Color(0xFFE58A58),
    Color(0xFF7B49D2),
    Color(0xFF10B981),
    Color(0xFFE11D48),
    Color(0xFFF59E0B),
    Color(0xFF64748B),
  ];

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final l10n = AppL10n.of(context);
    final now = DateTime.now();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final active = store.activeSubscriptions;

    final monthlyTotal = store.monthlyAmortizedTotal;
    final yearlyTotal = store.yearlyAmortizedTotal;
    final dailyTotal = store.dailyAmortizedTotal;

    // Next 12 months projection
    final trendMonths = List.generate(12, (i) {
      final dt = DateTime(now.year, now.month + i, 1);
      final val = store.expectedSpendForMonth(dt.year, dt.month);
      return (month: dt.month, year: dt.year, amount: val);
    });
    final maxTrend = trendMonths.fold<double>(
      1.0,
      (prev, e) => e.amount > prev ? e.amount : prev,
    );

    // Category breakdown
    final catMap = <String, double>{};
    for (final s in active) {
      final cost = s.monthlyEquivalentIn(
        store.primaryCurrency,
        store.exchangeRates,
      );
      if (cost > 0) {
        final scaled = _isYearly ? cost * 12 : cost;
        catMap[s.category] = (catMap[s.category] ?? 0) + scaled;
      }
    }
    final catEntries = catMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final catSum = catEntries.fold<double>(0.0, (a, b) => a + b.value);

    // Top subscriptions sorted by monthly amortized cost
    final rankedSubs = List<Subscription>.from(active)
      ..sort((a, b) => b
          .monthlyEquivalentIn(store.primaryCurrency, store.exchangeRates)
          .compareTo(
              a.monthlyEquivalentIn(store.primaryCurrency, store.exchangeRates)));

    // Currency breakdown
    final currencyCounts = <String, int>{};
    for (final s in active) {
      currencyCounts[s.currency] = (currencyCounts[s.currency] ?? 0) + 1;
    }

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 118),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.t('统计', '統計', 'Stats'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CupertinoSlidingSegmentedControl<bool>(
                groupValue: _isYearly,
                children: {
                  false: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(l10n.t('月度', '月度', 'Monthly'),
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                  true: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(l10n.t('年度', '年度', 'Yearly'),
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                },
                onValueChanged: (v) {
                  if (v != null) setState(() => _isYearly = v);
                },
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: l10n.t('生成账单卡片', '產生帳單卡片', 'Share Bill Card'),
                onPressed: () =>
                    showBillShareSheet(context, initialYearly: _isYearly),
                icon: const Icon(CupertinoIcons.share, size: 20),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 4-Metric Grid
          GridView.count(
            padding: EdgeInsets.zero,
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.95,
            children: [
              _statMiniCard(
                context,
                title: _isYearly
                    ? l10n.t('年均平摊支出', '年均平攤支出', 'Annual Amortized')
                    : l10n.t('月均平摊支出', '月均平攤支出', 'Monthly Amortized'),
                value: store.fmt(_isYearly ? yearlyTotal : monthlyTotal),
                accent: isDark ? AppTheme.limeAccent : const Color(0xFF111315),
                isDark: isDark,
              ),
              _statMiniCard(
                context,
                title: l10n.t('日均订阅成本', '日均訂閱成本', 'Daily Cost'),
                value: store.fmt(dailyTotal),
                accent: const Color(0xFF3B82F6),
                isDark: isDark,
              ),
              _statMiniCard(
                context,
                title: l10n.t('活跃周期订阅', '活躍週期訂閱', 'Active Plans'),
                value: l10n.isEn
                    ? '${active.length}'
                    : (l10n.isHant ? '${active.length} 項' : '${active.length} 项'),
                accent: const Color(0xFF10B981),
                isDark: isDark,
              ),
              _statMiniCard(
                context,
                title: l10n.t('累计买断资产', '累計買斷資產', 'Lifetime Value'),
                value: store.fmt(store.lifetimeSpendTotal),
                accent: const Color(0xFFE58A58),
                isDark: isDark,
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 12-month spending forecast bar chart
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Theme.of(context).dividerColor),
              boxShadow: AppTheme.softShadow(isDark),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.t('未来 12 个月扣费趋势', '未來 12 個月扣費趨勢', '12-Month Forecast'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.t('按实际扣费日预测（含年付高峰月）',
                      '按實際扣費日預測（含年付高峰月）',
                      'Projected by actual renewal dates'),
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 185,
                  child: BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,
                      maxY: maxTrend * 1.18,
                      borderData: FlBorderData(show: false),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: Colors.grey.withValues(alpha: 0.15),
                          strokeWidth: 1,
                        ),
                      ),
                      barTouchData: BarTouchData(
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final item = trendMonths[group.x];
                            return BarTooltipItem(
                              '${item.year}年${item.month}月\n${store.fmt(item.amount)}',
                              const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            );
                          },
                        ),
                      ),
                      titlesData: FlTitlesData(
                        leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (val, meta) {
                              final idx = val.toInt();
                              if (idx < 0 || idx >= trendMonths.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  l10n.isEn
                                      ? '${trendMonths[idx].month}'
                                      : '${trendMonths[idx].month}月',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: idx == 0
                                        ? Theme.of(context).colorScheme.primary
                                        : Colors.grey.shade600,
                                    fontWeight: idx == 0
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: List.generate(trendMonths.length, (i) {
                        final isCurrent = i == 0;
                        return BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: trendMonths[i].amount,
                              width: 14,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6),
                              ),
                              color: isCurrent
                                  ? AppTheme.limeAccent
                                  : (isDark
                                      ? Colors.white.withValues(alpha: 0.72)
                                      : const Color(0xFF1E293B)),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Category Pie Chart + Breakdown
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Theme.of(context).dividerColor),
              boxShadow: AppTheme.softShadow(isDark),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isYearly
                      ? l10n.t('年度分类占比', '年度分類佔比', 'Annual Categories')
                      : l10n.t('月度分类占比', '月度分類佔比', 'Monthly Categories'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                if (catEntries.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(l10n.t('暂无可统计的周期订阅', '暫無可統計的週期訂閱',
                          'No recurring subscriptions yet')),
                    ),
                  )
                else ...[
                  SizedBox(
                    height: 165,
                    child: PieChart(
                      PieChartData(
                        centerSpaceRadius: 42,
                        sectionsSpace: 2,
                        sections: List.generate(catEntries.length, (i) {
                          final entry = catEntries[i];
                          final color = _palette[i % _palette.length];
                          final pct = catSum > 0 ? (entry.value / catSum * 100) : 0;
                          return PieChartSectionData(
                            value: entry.value,
                            color: color,
                            radius: 36,
                            title: pct >= 8 ? '${pct.toStringAsFixed(0)}%' : '',
                            titleStyle: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...List.generate(catEntries.length, (i) {
                    final entry = catEntries[i];
                    final color = _palette[i % _palette.length];
                    final ratio = catSum > 0 ? entry.value / catSum : 0.0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  l10n.category(entry.key),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 13.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${store.fmt(entry.value)} (${(ratio * 100).toStringAsFixed(1)}%)',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 5,
                              backgroundColor: Colors.grey.withValues(alpha: 0.14),
                              valueColor: AlwaysStoppedAnimation<Color>(color),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Top Subscriptions Ranking
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Theme.of(context).dividerColor),
              boxShadow: AppTheme.softShadow(isDark),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.t('订阅花费排行（月均）', '訂閱花費排行（月均）', 'Top Spend (Monthly)'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                if (rankedSubs.isEmpty)
                  Text(l10n.t('暂无活跃订阅', '暫無活躍訂閱', 'No active subscriptions'))
                else
                  ...rankedSubs.take(6).map((s) {
                    final mCost = s.monthlyEquivalentIn(
                      store.primaryCurrency,
                      store.exchangeRates,
                    );
                    final dCost = s.dailyEquivalentIn(
                      store.primaryCurrency,
                      store.exchangeRates,
                    );
                    final pct = monthlyTotal > 0 ? (mCost / monthlyTotal * 100) : 0;
                    return InkWell(
                      onTap: () {
                        Navigator.of(context).push(
                          CupertinoPageRoute(
                            builder: (_) =>
                                SubscriptionDetailScreen(subscriptionId: s.id),
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            BrandBadge(
                              brandKey: s.brandKey,
                              name: s.name,
                              size: 34,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    store.privacyMode
                                        ? '•••• ${l10n.t('订阅', '訂閱', 'Sub')}'
                                        : s.name,
                                    style: const TextStyle(
                                        fontSize: 14, fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    '${l10n.t('日均', '日均', 'Day')} ${store.fmt(dCost)} · ${pct.toStringAsFixed(1)}%',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade600),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${store.fmt(mCost)}/${l10n.t('月', '月', 'mo')}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),

          if (currencyCounts.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.t('原始结算币种分布', '原始結算幣種分佈', 'Currencies Used'),
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: currencyCounts.entries.map((e) {
                      final info = CurrencyService.infoFor(e.key);
                      return Chip(
                        label: Text(
                          '${info.code} ${l10n.currencyName(info.code)} · ${e.value}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statMiniCard(
    BuildContext context, {
    required String title,
    required String value,
    required Color accent,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).dividerColor),
        boxShadow: AppTheme.softShadow(isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
