import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../l10n/app_l10n.dart';
import '../providers/app_store.dart';
import '../services/currency_service.dart';
import '../theme/app_theme.dart';
import '../widgets/bill_share_sheet.dart';
import '../widgets/brand_badge.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/tactile_press.dart';
import '../widgets/wallet_cover_card.dart';
import 'add_edit_subscription_screen.dart';
import 'price_monitor_screen.dart';
import 'subscription_detail_screen.dart';
import 'wallets_screen.dart';

class OverviewScreen extends StatefulWidget {
  const OverviewScreen({super.key});

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  bool _isYearlyMode = false;
  int _selectedDayIndex = 0; // 0..6 for upcoming 7 days

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final l10n = AppL10n.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final expectedTotal = _isYearlyMode
        ? store.expectedSpendForYear(now.year)
        : store.expectedSpendForMonth(now.year, now.month);
    final recordedTotal = _isYearlyMode
        ? store.recordedSpendForYear(now.year)
        : store.recordedSpendForMonth(now.year, now.month);
    final pendingTotal =
        (expectedTotal - recordedTotal).clamp(0.0, double.infinity);

    final daysInPeriod = _isYearlyMode
        ? 365
        : DateTime(now.year, now.month + 1, 0).day;
    final periodDailyAvg = expectedTotal / daysInPeriod;

    final budgetTarget = _isYearlyMode && store.monthlyBudget != null
        ? store.monthlyBudget! * 12
        : store.monthlyBudget;
    final budgetRatio = (budgetTarget != null && budgetTarget > 0)
        ? (expectedTotal / budgetTarget).clamp(0.0, 1.5)
        : 0.0;

    final scheduleDays = List.generate(7, (i) => today.add(Duration(days: i)));
    final selectedDate = scheduleDays[_selectedDayIndex];
    final dueOnSelectedDate = store.subscriptionsDueOnDate(selectedDate);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 118),
        children: [
          // Header
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.t('概览', '總覽', 'Overview'),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.t('每一笔订阅，都心中有数', '每一筆訂閱，都心中有數',
                          'Every subscription, clear at a glance'),
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark
                            ? AppTheme.textSecondaryDark
                            : AppTheme.textSecondaryLight,
                      ),
                    ),
                  ],
                ),
              ),
              LiquidGlassCircle(
                size: 38,
                onTap: () =>
                    showBillShareSheet(context, initialYearly: _isYearlyMode),
                child: const Icon(CupertinoIcons.share, size: 18),
              ),
              const SizedBox(width: 8),
              LiquidGlassCircle(
                size: 38,
                onTap: () {
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                      builder: (_) => const AddEditSubscriptionScreen(),
                    ),
                  );
                },
                child: const Icon(CupertinoIcons.add, size: 20),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Dark Hero Card ("支出概览")
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppTheme.heroDarkStart, AppTheme.heroDarkEnd],
              ),
              borderRadius: BorderRadius.circular(26),
              boxShadow: AppTheme.softShadow(isDark),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.pie_chart_outline_rounded,
                      size: 16,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        l10n.t('支出概览', '支出總覽', 'Spend Summary'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _isYearlyMode = !_isYearlyMode),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _isYearlyMode
                                  ? l10n.t('本年', '本年', 'Year')
                                  : l10n.t('本月', '本月', 'Month'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.unfold_more_rounded,
                              size: 14,
                              color: Colors.white70,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.t('预计总支出', '預計總支出', 'Estimated Total'),
                  style: const TextStyle(color: Colors.white60, fontSize: 12.5),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    store.fmt(expectedTotal),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.t('按扣款日计算，年付在续费当月一次计入',
                      '按扣款日計算，年付在續費當月一次計入',
                      'By billing date; annual plans count in their renewal month'),
                  style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    _heroStatCol(l10n.t('已记账', '已記帳', 'Paid'), store.fmt(recordedTotal)),
                    _heroStatCol(l10n.t('待记账', '待記帳', 'Pending'), store.fmt(pendingTotal)),
                    _heroStatCol(l10n.t('日均', '日均', 'Daily'), store.fmt(periodDailyAvg)),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(color: Colors.white12, height: 1),
                const SizedBox(height: 12),
                // Budget Row
                InkWell(
                  onTap: () => _showBudgetDialog(context, store, l10n),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            l10n.t('预算', '預算', 'Budget'),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                budgetTarget == null
                                    ? l10n.t('设置预算', '設定預算', 'Set Budget')
                                    : '${store.fmt(expectedTotal)} / ${store.fmt(budgetTarget)}',
                                style: TextStyle(
                                  color: budgetRatio > 1.0
                                      ? AppTheme.dangerColor
                                      : Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.tune_rounded,
                            size: 14,
                            color: Colors.white70,
                          ),
                        ],
                      ),
                      if (budgetTarget != null) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: LinearProgressIndicator(
                            value: budgetRatio.clamp(0.0, 1.0),
                            minHeight: 6,
                            backgroundColor: Colors.white12,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              budgetRatio > 1.0
                                  ? AppTheme.dangerColor
                                  : budgetRatio > 0.85
                                      ? AppTheme.warningColor
                                      : AppTheme.limeAccent,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(color: Colors.white12, height: 1),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l10n.t('活跃订阅', '活躍訂閱', 'Active'),
                              style: const TextStyle(
                                  color: Colors.white60, fontSize: 12)),
                          const SizedBox(height: 3),
                          Text(
                            '${store.activeSubscriptions.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(l10n.t('买断支出', '買斷支出', 'Lifetime'),
                              style: const TextStyle(
                                  color: Colors.white60, fontSize: 12)),
                          const SizedBox(height: 3),
                          Text(
                            store.fmt(store.lifetimeSpendTotal),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.t(
                    '已记账包含首笔付款、自动续费和手动记录；待记账来自后续计划，均按当前汇率换算。',
                    '已記帳包含首筆付款、自動續費與手動記錄；待記帳來自後續計畫，均按目前匯率換算。',
                    'Recorded includes auto-renewals & manual entries; converted at live FX rates.',
                  ),
                  style: const TextStyle(color: Colors.white38, fontSize: 11, height: 1.4),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Prepaid Wallets Quick Strip
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Theme.of(context).dividerColor),
              boxShadow: AppTheme.softShadow(isDark),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.t('预存钱包', '預存錢包', 'Prepaid Wallets'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        Navigator.of(context).push(
                          CupertinoPageRoute(
                              builder: (_) => const WalletsScreen()),
                        );
                      },
                      child: Text(
                        l10n.t('管理全部', '管理全部', 'Manage'),
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? AppTheme.textSecondaryDark
                              : AppTheme.textSecondaryLight,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (store.wallets.isEmpty)
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        CupertinoPageRoute(builder: (_) => const WalletsScreen()),
                      );
                    },
                    icon: const Icon(Icons.add),
                    label: Text(l10n.t('添加礼品卡 / 平台预存钱包',
                        '新增禮品卡 / 平台預存錢包', 'Add Gift Card / Wallet')),
                  )
                else
                  SizedBox(
                    height: 158,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: store.wallets.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, idx) {
                        final w = store.wallets[idx];
                        final count = store.subscriptions
                            .where((s) => s.walletId == w.id)
                            .length;
                        return WalletCoverCard(
                          wallet: w,
                          privacyMode: store.privacyMode,
                          linkedCount: count,
                          compact: true,
                          onTap: () {
                            Navigator.of(context).push(
                              CupertinoPageRoute(
                                  builder: (_) => const WalletsScreen()),
                            );
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Price Monitor & Multi-Region Store Comparison Entry Card
          TactilePress(
            pressedScale: 0.98,
            onTap: () {
              Navigator.of(context).push(
                CupertinoPageRoute(builder: (_) => const PriceMonitorScreen()),
              );
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                    color: Theme.of(context).dividerColor, width: 0.5),
                boxShadow: AppTheme.softShadow(isDark),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.t('价格监控与跨区比价', '價格監控與跨區比價', 'Price Watch & Regions'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE6F4EA),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          l10n.t('↘ 15 大低价区', '↘ 15 大低價區', '↘ 15 Low-Price'),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF137333),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(CupertinoIcons.chevron_forward,
                          size: 15, color: Colors.grey),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const BrandBadge(
                        brandKey: 'google_ai',
                        name: 'Google AI Pro',
                        size: 34,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Google AI Pro',
                              style: TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              l10n.t(
                                  '官网实时抓取 · 支持按任意日期查历史价',
                                  '官網即時抓取 · 支援按任意日期查歷史價',
                                  'Live web pricing · Lookup any historical date'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade500),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            store.privacyMode ? '¥••••' : '¥140.00',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          if (!store.privacyMode)
                            Text(
                              '¥158.00',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade500,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Recent Payment Records Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Theme.of(context).dividerColor),
              boxShadow: AppTheme.softShadow(isDark),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.t('付款记录', '付款記錄', 'Payments'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => _showAllPaymentsSheet(context, store, l10n),
                      child: Text(
                        l10n.t('查看全部', '查看全部', 'View All'),
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? AppTheme.textSecondaryDark
                              : AppTheme.textSecondaryLight,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (store.payments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      l10n.t('还没有付款记录', '還沒有付款記錄', 'No payment records yet'),
                      style: TextStyle(
                        fontSize: 14,
                        color: isDark
                            ? AppTheme.textSecondaryDark
                            : AppTheme.textSecondaryLight,
                      ),
                    ),
                  )
                else
                  ...store.payments.take(3).map(
                        (p) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primary
                                      .withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                    Icons.receipt_long_rounded,
                                    size: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      store.privacyMode
                                          ? '•••• ${l10n.t('账单', '帳單', 'Bill')}'
                                          : p.subscriptionName,
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600),
                                    ),
                                    Text(
                                      '${p.type.label} · ${l10n.formatShortDate(p.paidAt)}',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                CurrencyService.format(
                                  p.amount,
                                  p.currency,
                                  masked: store.privacyMode,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 7-Day Payment Schedule Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Theme.of(context).dividerColor),
              boxShadow: AppTheme.softShadow(isDark),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.t('付款日程', '付款日程', 'Upcoming Schedule'),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: scheduleDays.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, idx) {
                      final day = scheduleDays[idx];
                      final hasDue =
                          store.subscriptionsDueOnDate(day).isNotEmpty;
                      final selected = idx == _selectedDayIndex;
                      final label = l10n.weekdayLabel(day, today);
                      return InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => setState(() => _selectedDayIndex = idx),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: selected
                                ? (isDark
                                    ? AppTheme.limeAccent
                                    : const Color(0xFFDDEAFE))
                                : (isDark
                                    ? const Color(0xFF22252A)
                                    : const Color(0xFFF3F4F6)),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected
                                      ? const Color(0xFF111315)
                                      : null,
                                ),
                              ),
                              if (hasDue)
                                Container(
                                  margin: const EdgeInsets.only(top: 3),
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? const Color(0xFF111315)
                                        : AppTheme.warningColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
                if (dueOnSelectedDate.isEmpty)
                  Row(
                    children: [
                      Icon(Icons.check_circle_outline_rounded,
                          size: 18, color: Colors.grey.shade500),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          l10n.t('这一天没有待付款', '這一天沒有待付款', 'No payments due on this day'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  ...dueOnSelectedDate.map(
                    (s) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          BrandBadge(
                            brandKey: s.brandKey,
                            name: s.name,
                            size: 32,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                Navigator.of(context).push(
                                  CupertinoPageRoute(
                                    builder: (_) => SubscriptionDetailScreen(
                                      subscriptionId: s.id,
                                    ),
                                  ),
                                );
                              },
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    store.privacyMode
                                        ? '•••• ${l10n.t('订阅', '訂閱', 'Sub')}'
                                        : s.name,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    store.fmt(s.amountIn(
                                      store.primaryCurrency,
                                      store.exchangeRates,
                                    )),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          FilledButton.tonal(
                            onPressed: () async {
                              await store.recordPayment(subscription: s);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text(
                                          '${l10n.t('已记账', '已記帳', 'Recorded')}: ${s.name}')),
                                );
                              }
                            },
                            child: Text(l10n.t('记一笔', '記一筆', 'Record')),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroStatCol(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(color: Colors.white60, fontSize: 12)),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showBudgetDialog(
      BuildContext context, AppStore store, AppL10n l10n) async {
    final ctrl = TextEditingController(
      text: store.monthlyBudget?.toStringAsFixed(0) ?? '',
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.t('设置月度订阅预算', '設定月度訂閱預算', 'Monthly Budget'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(14),
          ),
          child: TextField(
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autofocus: true,
            decoration: InputDecoration(
              hintText: l10n.t('月预算 (${store.primaryCurrency})，如 2000',
                  '月預算 (${store.primaryCurrency})，如 2000',
                  'Budget (${store.primaryCurrency}), e.g. 2000'),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await store.setMonthlyBudget(null);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(l10n.t('清除预算', '清除預算', 'Clear')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.iosBlue),
            onPressed: () async {
              final val = double.tryParse(ctrl.text.trim());
              await store.setMonthlyBudget(val);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(l10n.t('保存', '儲存', 'Save')),
          ),
        ],
      ),
    );
  }

  void _showAllPaymentsSheet(
      BuildContext context, AppStore store, AppL10n l10n) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (_, controller) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(
                children: [
                  Text(
                    '${l10n.t('全部付款记录', '全部付款記錄', 'All Payments')} (${store.payments.length})',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            Expanded(
              child: store.payments.isEmpty
                  ? Center(child: Text(l10n.t('暂无记录', '暫無記錄', 'No records')))
                  : ListView.separated(
                      controller: controller,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      itemCount: store.payments.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, idx) {
                        final p = store.payments[idx];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(p.subscriptionName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                              '${p.type.label} · ${DateFormat('yyyy-MM-dd HH:mm').format(p.paidAt)}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                CurrencyService.format(
                                  p.amount,
                                  p.currency,
                                  masked: store.privacyMode,
                                ),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 18),
                                onPressed: () =>
                                    store.deletePaymentRecord(p.id),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
