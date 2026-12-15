import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../l10n/app_l10n.dart';
import '../models/subscription.dart';
import '../providers/app_store.dart';
import '../services/currency_service.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_badge.dart';
import '../widgets/liquid_glass_menu.dart';
import 'add_edit_subscription_screen.dart';
import 'price_monitor_screen.dart';

class SubscriptionDetailScreen extends StatefulWidget {
  final String subscriptionId;

  const SubscriptionDetailScreen({super.key, required this.subscriptionId});

  @override
  State<SubscriptionDetailScreen> createState() =>
      _SubscriptionDetailScreenState();
}

class _SubscriptionDetailScreenState extends State<SubscriptionDetailScreen> {
  double _tiltX = 0.04;
  double _tiltY = -0.05;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final subIndex =
        store.subscriptions.indexWhere((s) => s.id == widget.subscriptionId);
    if (subIndex == -1) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
            child: Text(AppL10n.of(context)
                .t('订阅已被删除', '訂閱已被刪除', 'Subscription deleted'))),
      );
    }
    final sub = store.subscriptions[subIndex];
    final l10n = AppL10n.of(context);
    final skin = AppTheme.getSkin(sub.cardSkinId);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progress = sub.cycleProgress();
    final yearPaid = store.actualPaidThisYearFor(sub.id);
    final subPayments = store.paymentsForSubscription(sub.id);
    final monthlyPrimary = sub.monthlyEquivalentIn(
      store.primaryCurrency,
      store.exchangeRates,
    );
    final dailyPrimary = sub.dailyEquivalentIn(
      store.primaryCurrency,
      store.exchangeRates,
    );
    final convertedAmount = sub.amountIn(
      store.primaryCurrency,
      store.exchangeRates,
    );
    final fullConvertedAmount = sub.fullAmountIn(
      store.primaryCurrency,
      store.exchangeRates,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          store.privacyMode
              ? '•••• ${l10n.t('订阅', '訂閱', 'Sub')}'
              : sub.name,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        actions: [
          IconButton(
            tooltip: l10n.t('编辑', '編輯', 'Edit'),
            icon: const Icon(CupertinoIcons.pencil, size: 20),
            onPressed: () {
              Navigator.of(context).push(
                CupertinoPageRoute(
                  builder: (_) => AddEditSubscriptionScreen(existing: sub),
                ),
              );
            },
          ),
          Builder(
            builder: (menuCtx) => IconButton(
              tooltip: l10n.t('更多操作', '更多操作', 'More'),
              icon: const Icon(CupertinoIcons.ellipsis_circle, size: 21),
              onPressed: () async {
                final value = await showLiquidGlassMenu<String>(
                  anchorContext: menuCtx,
                  width: 184,
                  entries: [
                    LiquidMenuItem<String>(
                      value: 'pause',
                      label: sub.status == SubscriptionStatus.paused
                          ? l10n.t('恢复订阅', '恢復訂閱', 'Resume')
                          : l10n.t('暂停订阅', '暫停訂閱', 'Pause'),
                      icon: sub.status == SubscriptionStatus.paused
                          ? CupertinoIcons.play_circle
                          : CupertinoIcons.pause_circle,
                    ),
                    LiquidMenuItem<String>(
                      value: 'archive',
                      label: l10n.t('归档订阅', '封存訂閱', 'Archive'),
                      icon: CupertinoIcons.archivebox,
                    ),
                    const LiquidMenuDivider(),
                    LiquidMenuItem<String>(
                      value: 'delete',
                      label: l10n.t('删除订阅', '刪除訂閱', 'Delete'),
                      icon: CupertinoIcons.trash,
                      destructive: true,
                    ),
                  ],
                );
                if (value == null || !context.mounted) return;
                if (value == 'pause') {
                  final target = sub.status == SubscriptionStatus.paused
                      ? SubscriptionStatus.active
                      : SubscriptionStatus.paused;
                  await store.setSubscriptionStatus(sub.id, target);
                } else if (value == 'archive') {
                  await store.setSubscriptionStatus(
                    sub.id,
                    SubscriptionStatus.archived,
                  );
                } else if (value == 'delete') {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(l10n.t('删除订阅', '刪除訂閱', 'Delete Subscription')),
                      content: Text(l10n.t(
                        '确定删除「${sub.name}」吗？历史付款记录仍会保留。',
                        '確定刪除「${sub.name}」嗎？歷史付款記錄仍會保留。',
                        'Delete "${sub.name}"? Past payment logs will remain.',
                      )),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: Text(l10n.t('取消', '取消', 'Cancel')),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.dangerColor,
                          ),
                          child: Text(l10n.t('删除', '刪除', 'Delete')),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await store.deleteSubscription(sub.id);
                    if (context.mounted) Navigator.pop(context);
                  }
                }
              },
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          // Top 3D interactive floating card
          GestureDetector(
            onPanUpdate: (details) {
              setState(() {
                _tiltY = (_tiltY + details.delta.dx * 0.004).clamp(-0.24, 0.24);
                _tiltX = (_tiltX - details.delta.dy * 0.004).clamp(-0.20, 0.20);
              });
            },
            onPanEnd: (_) {
              setState(() {
                _tiltX = 0.04;
                _tiltY = -0.05;
              });
            },
            child: TweenAnimationBuilder<Offset>(
              tween: Tween<Offset>(
                begin: const Offset(0.04, -0.05),
                end: Offset(_tiltX, _tiltY),
              ),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              builder: (context, tilt, child) {
                final matrix = Matrix4.identity()
                  ..setEntry(3, 2, 0.0014)
                  ..rotateX(tilt.dx)
                  ..rotateY(tilt.dy);
                return Transform(
                  alignment: Alignment.center,
                  transform: matrix,
                  child: child,
                );
              },
              child: Container(
                height: 196,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: skin.gradient,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: skin.borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.14),
                      blurRadius: 26,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: 2,
                      bottom: 2,
                      child: BrandBadge(
                        brandKey: sub.brandKey,
                        name: sub.name,
                        size: 70,
                        color: skin.textColor,
                        isWatermark: true,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: skin.textColor.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${l10n.category(sub.category)} · ${l10n.statusLabel(sub.status)}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: skin.textColor,
                                ),
                              ),
                            ),
                            if (sub.hasActiveFamilySplit) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppTheme.iosGreen.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  l10n.familyBadge(
                                    sub.normalizedMySeats,
                                    sub.normalizedTotalSeats,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.iosGreen,
                                  ),
                                ),
                              ),
                            ],
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: skin.badgeBgColor,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                l10n.countdownBadge(sub),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: skin.badgeTextColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          store.fmt(convertedAmount),
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            color: skin.textColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sub.billingCycle == BillingCycle.lifetime
                              ? '${l10n.t('永久买断 · 日均摊销', '永久買斷 · 日均攤銷', 'Lifetime · Daily avg')} ${store.fmt(dailyPrimary)}'
                              : '${l10n.cycleSummary(sub)} · ${l10n.t('月均', '月均', 'Mo')} ${store.fmt(monthlyPrimary)} · ${l10n.t('日均', '日均', 'Day')} ${store.fmt(dailyPrimary)}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: skin.subTextColor),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Cycle progress card
          if (sub.billingCycle != BillingCycle.lifetime)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF171917),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        l10n.t('本期周期进度', '本期週期進度', 'Cycle Progress'),
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const Spacer(),
                      Text(
                        '${l10n.t('下次扣费', '下次扣費', 'Next')} ${l10n.formatFullDate(sub.nextBillingDate)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress.fraction,
                      minHeight: 7,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppTheme.limeAccent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.isEn
                        ? '${progress.elapsedDays} / ${progress.totalDays} days elapsed'
                        : l10n.isHant
                            ? '本期已過 ${progress.elapsedDays} / ${progress.totalDays} 天'
                            : '本期已过 ${progress.elapsedDays} / ${progress.totalDays} 天',
                    style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 14),

          if (sub.hasActiveFamilySplit) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: AppTheme.iosGreen.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(CupertinoIcons.person_2_fill,
                          size: 18, color: AppTheme.iosGreen),
                      const SizedBox(width: 8),
                      Text(
                        l10n.t('家庭组 / 拼车 AA 分摊', '家庭組 / 拼車 AA 分攤', 'Family / Group AA Split'),
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.iosGreen.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          l10n.familyBadge(
                            sub.normalizedMySeats,
                            sub.normalizedTotalSeats,
                          ),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.iosGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _infoPair(
                    l10n.t('我的 AA 实付', '我的 AA 實付', 'My AA Share'),
                    store.fmt(convertedAmount),
                  ),
                  _infoPair(
                    l10n.t('家庭组总价', '家庭組總價', 'Group Total'),
                    store.fmt(fullConvertedAmount),
                  ),
                  _infoPair(
                    l10n.t('人均单价', '人均單價', 'Per Seat'),
                    store.fmt(fullConvertedAmount / sub.normalizedTotalSeats),
                  ),
                  if (sub.familyMembers.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: sub.familyMembers
                          .map(
                            (m) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .dividerColor
                                    .withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                m,
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // 3 key metrics matching screenshot 3
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: Column(
              children: [
                _metricRow(
                  icon: Icons.credit_card_rounded,
                  iconColor: const Color(0xFF3B82F6),
                  title: l10n.t('本期金额', '本期金額', 'Current Period'),
                  value: store.fmt(convertedAmount),
                ),
                const Divider(height: 1, indent: 54),
                _metricRow(
                  icon: Icons.bar_chart_rounded,
                  iconColor: AppTheme.limeAccent,
                  title: l10n.t('今年实付', '今年實付', 'Paid This Year'),
                  value: store.fmt(yearPaid),
                ),
                const Divider(height: 1, indent: 54),
                _metricRow(
                  icon: Icons.calendar_month_rounded,
                  iconColor: const Color(0xFF6366F1),
                  title: l10n.t('首次订阅至今', '首次訂閱至今', 'Subscribed For'),
                  value: l10n.isEn
                      ? '${sub.monthsSinceStart()} mo'
                      : l10n.isHant
                          ? '${sub.monthsSinceStart()} 個月'
                          : '${sub.monthsSinceStart()} 个月',
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Record payment action button
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    await store.recordPayment(subscription: sub);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            sub.billingCycle == BillingCycle.lifetime
                                ? l10n.t('已记入买断付款', '已記入買斷付款', 'Recorded lifetime payment')
                                : '${l10n.t('已记账', '已記帳', 'Recorded')} ${CurrencyService.format(sub.effectiveAmount, sub.currency)}',
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: Text(
                    sub.billingCycle == BillingCycle.lifetime
                        ? l10n.t('补记买断付款', '補記買斷付款', 'Record Lifetime')
                        : l10n.t('立即记一笔并推进下期', '立即記一筆並推進下期', 'Record Payment & Advance'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        isDark ? Colors.white : const Color(0xFF111315),
                    foregroundColor: isDark ? Colors.black : Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  CupertinoPageRoute(
                    builder: (_) => PriceMonitorScreen(initialSearch: sub.name),
                  ),
                );
              },
              icon: const Icon(CupertinoIcons.graph_square, size: 18),
              label: Text(l10n.t(
                  '查看价格波动与跨区比价', '查看價格波動與跨區比價', 'View Price Watch & Regions')),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Metadata details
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
                Text(l10n.t('订阅详情', '訂閱詳情', 'Details'),
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                _infoPair(
                  l10n.t('原币种金额', '原幣種金額', 'Original Price'),
                  sub.hasActiveFamilySplit
                      ? '${CurrencyService.format(sub.effectiveAmount, sub.currency, masked: store.privacyMode)} (${l10n.t('总价', '總價', 'Total')} ${CurrencyService.format(sub.amount, sub.currency, masked: store.privacyMode)})'
                      : CurrencyService.format(
                          sub.amount,
                          sub.currency,
                          masked: store.privacyMode,
                        ),
                ),
                _infoPair(l10n.t('付款方式', '付款方式', 'Payment Method'),
                    sub.paymentMethod),
                _infoPair(
                    l10n.t('自动续费', '自動續費', 'Auto-Renew'),
                    sub.autoRenew
                        ? l10n.t('开启', '開啟', 'On')
                        : l10n.t('关闭', '關閉', 'Off')),
                _infoPair(
                  l10n.t('提醒设置', '提醒設定', 'Reminders'),
                  sub.reminderDaysList
                          .map((d) => d == 0
                              ? l10n.t('当天', '當天', 'Same day')
                              : (l10n.isEn ? '-${d}d' : '提前$d天'))
                          .join('、') +
                      ' ${sub.reminderHour.toString().padLeft(2, '0')}:${sub.reminderMinute.toString().padLeft(2, '0')}',
                ),
                if (sub.tags.isNotEmpty)
                  _infoPair(l10n.t('标签', '標籤', 'Tags'), sub.tags.join(' · ')),
                if (sub.notes.isNotEmpty)
                  _infoPair(l10n.t('备注', '備註', 'Notes'), sub.notes),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Payment history for this subscription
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
                  '${l10n.t('历史付款记录', '歷史付款記錄', 'Payment History')} (${subPayments.length})',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                if (subPayments.isEmpty)
                  Text(
                    l10n.t(
                      '暂无该订阅的付款记录，点击上方按钮即可快速记账。',
                      '暫無該訂閱的付款記錄，點擊上方按鈕即可快速記帳。',
                      'No payments logged yet. Tap the button above to record one.',
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                    ),
                  )
                else
                  ...subPayments.map(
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
                                  .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.receipt_long_rounded, size: 18),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.type.label,
                                  style: const TextStyle(
                                      fontSize: 13.5, fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  DateFormat('yyyy-MM-dd HH:mm').format(p.paidAt),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.grey.shade600,
                                  ),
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
        ],
      ),
    );
  }

  Widget _metricRow({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 12),
          Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoPair(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
          ),
          Expanded(
            child: Text(
              val,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
