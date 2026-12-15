import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_l10n.dart';
import '../models/subscription.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_badge.dart';
import 'subscription_detail_screen.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  bool _isYearView = false;
  late DateTime _focusedMonth;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
    _selectedDate = DateTime(now.year, now.month, now.day);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + delta, 1);
      _selectedDate = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    });
  }

  void _jumpToday() {
    final now = DateTime.now();
    setState(() {
      _focusedMonth = DateTime(now.year, now.month, 1);
      _selectedDate = DateTime(now.year, now.month, now.day);
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final l10n = AppL10n.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final nextSub = store.nextUpcomingSubscription;

    final monthSubsCount = _countSubsInMonth(store, _focusedMonth.year, _focusedMonth.month);
    final monthExpected =
        store.expectedSpendForMonth(_focusedMonth.year, _focusedMonth.month);
    final selectedDaySubs = store.subscriptionsDueOnDate(_selectedDate);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 118),
        children: [
          // Top Header
          Row(
            children: [
              Flexible(
                child: Text(
                  _isYearView
                      ? l10n.formatYearTitle(_focusedMonth.year)
                      : l10n.formatMonthTitle(
                          _focusedMonth.year, _focusedMonth.month),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
              ),
              const Spacer(),
              CupertinoSlidingSegmentedControl<bool>(
                groupValue: _isYearView,
                children: {
                  false: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(l10n.t('月', '月', 'Mo'),
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                  true: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(l10n.t('年', '年', 'Yr'),
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                },
                onValueChanged: (v) {
                  if (v != null) setState(() => _isYearView = v);
                },
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Navigation row: < 今天 >
          Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => _shiftMonth(_isYearView ? -12 : -1),
                icon: const Icon(CupertinoIcons.chevron_left, size: 18),
              ),
              Expanded(
                child: Center(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _jumpToday,
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      child: Text(
                        l10n.t('今天', '今天', 'Today'),
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => _shiftMonth(_isYearView ? 12 : 1),
                icon: const Icon(CupertinoIcons.chevron_right, size: 18),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Live Countdown Hero Card ("下一笔")
          if (nextSub != null) _buildCountdownHero(store, l10n, nextSub, isDark),

          const SizedBox(height: 14),

          if (_isYearView)
            _buildYearGrid(context, store, l10n, isDark)
          else ...[
            _buildMonthGrid(context, store, l10n, isDark),
            const SizedBox(height: 14),
            // Month summary line
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.isEn
                        ? '${l10n.formatMonthTitle(_focusedMonth.year, _focusedMonth.month)} · $monthSubsCount due · ${store.fmt(monthExpected)}'
                        : '${_focusedMonth.month}月 $monthSubsCount 笔 · ${store.fmt(monthExpected)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.formatShortDate(_selectedDate),
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (selectedDaySubs.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.event_available_rounded,
                        size: 18, color: Colors.grey.shade500),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.t('这一天没有待扣费的订阅', '這一天沒有待扣費的訂閱',
                            'No bills due on this date'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13.5, color: Colors.grey.shade600),
                      ),
                    ),
                  ],
                ),
              )
            else
              ...selectedDaySubs.map(
                (sub) => _buildSelectedDaySubBlock(context, store, l10n, sub, isDark),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildCountdownHero(
    AppStore store,
    AppL10n l10n,
    Subscription nextSub,
    bool isDark,
  ) {
    final now = DateTime.now();
    final targetDateTime = DateTime(
      nextSub.nextBillingDate.year,
      nextSub.nextBillingDate.month,
      nextSub.nextBillingDate.day,
      nextSub.reminderHour,
      nextSub.reminderMinute,
    );

    final progress = nextSub.cycleProgress(now);
    final convertedAmt = nextSub.amountIn(
      store.primaryCurrency,
      store.exchangeRates,
    );

    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () {
        Navigator.of(context).push(
          CupertinoPageRoute(
            builder: (_) => SubscriptionDetailScreen(subscriptionId: nextSub.id),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.heroDarkStart, AppTheme.heroDarkEnd],
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: AppTheme.softShadow(isDark),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.t('下一笔', '下一筆', 'Next Billing'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white60, fontSize: 12.5),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.countdownBadge(nextSub, now),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    store.privacyMode
                        ? '•••• ${l10n.t('订阅', '訂閱', 'Sub')}'
                        : nextSub.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  store.fmt(convertedAmt),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              l10n.isEn
                  ? 'Auto-record at ${nextSub.autoRecordTime}'
                  : l10n.isHant
                      ? '距 ${nextSub.autoRecordTime} 自動記帳'
                      : '距 ${nextSub.autoRecordTime} 自动记账',
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: _LiveCountdownText(
                targetDateTime: targetDateTime,
                isEn: l10n.isEn,
              ),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: progress.fraction,
                minHeight: 5,
                backgroundColor: Colors.white12,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppTheme.limeAccent),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.isEn
                  ? 'Cycle elapsed ${progress.elapsedDays} / ${progress.totalDays}d'
                  : l10n.isHant
                      ? '本期已過 ${progress.elapsedDays} / ${progress.totalDays} 天'
                      : '本期已过 ${progress.elapsedDays} / ${progress.totalDays} 天',
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthGrid(
      BuildContext context, AppStore store, AppL10n l10n, bool isDark) {
    final firstDay = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    // Sunday-first grid like screenshot: 日 一 二 三 四 五 六
    final startOffset = firstDay.weekday % 7;
    final totalCells = ((startOffset + daysInMonth + 6) ~/ 7) * 7;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Map day -> subscriptions due
    final dayMap = <int, List<Subscription>>{};
    for (final s in store.activeSubscriptions) {
      final dates =
          s.billingDatesInMonth(_focusedMonth.year, _focusedMonth.month);
      for (final d in dates) {
        dayMap.putIfAbsent(d.day, () => []).add(s);
      }
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).dividerColor),
        boxShadow: AppTheme.softShadow(isDark),
      ),
      child: Column(
        children: [
          Row(
            children: l10n.weekdayHeaders
                .map(
                  (w) => Expanded(
                    child: Center(
                      child: Text(
                        w,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 0.85,
            ),
            itemBuilder: (context, idx) {
              final dayNum = idx - startOffset + 1;
              if (dayNum < 1 || dayNum > daysInMonth) {
                return const SizedBox.shrink();
              }
              final cellDate =
                  DateTime(_focusedMonth.year, _focusedMonth.month, dayNum);
              final isSelected = _selectedDate.year == cellDate.year &&
                  _selectedDate.month == cellDate.month &&
                  _selectedDate.day == cellDate.day;
              final isToday = today.year == cellDate.year &&
                  today.month == cellDate.month &&
                  today.day == cellDate.day;
              final subs = dayMap[dayNum] ?? const <Subscription>[];

              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _selectedDate = cellDate),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (isDark
                                ? AppTheme.limeAccent
                                : const Color(0xFF111315))
                            : Colors.transparent,
                        shape: BoxShape.circle,
                        border: isToday && !isSelected
                            ? Border.all(
                                color: Theme.of(context).colorScheme.primary,
                                width: 1.5,
                              )
                            : null,
                      ),
                      child: Text(
                        '$dayNum',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: isSelected || subs.isNotEmpty
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected
                              ? (isDark ? const Color(0xFF111315) : Colors.white)
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      height: 14,
                      child: subs.isEmpty
                          ? null
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: subs.take(2).map((s) {
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 1),
                                  child: BrandBadge(
                                    brandKey: s.brandKey,
                                    name: s.name,
                                    size: 13,
                                  ),
                                );
                              }).toList(),
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildYearGrid(
      BuildContext context, AppStore store, AppL10n l10n, bool isDark) {
    final year = _focusedMonth.year;
    final monthTotals = List.generate(
      12,
      (i) => store.expectedSpendForMonth(year, i + 1),
    );
    final maxMonth =
        monthTotals.fold<double>(0.0, (a, b) => a > b ? a : b);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 12,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.15,
      ),
      itemBuilder: (context, idx) {
        final month = idx + 1;
        final total = monthTotals[idx];
        final count = _countSubsInMonth(store, year, month);
        final intensity = maxMonth > 0 ? (total / maxMonth).clamp(0.0, 1.0) : 0.0;
        final now = DateTime.now();
        final isCurrent = now.year == year && now.month == month;

        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            setState(() {
              _focusedMonth = DateTime(year, month, 1);
              _selectedDate = DateTime(year, month, 1);
              _isYearView = false;
            });
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isCurrent
                    ? AppTheme.limeAccent
                    : Theme.of(context).dividerColor,
                width: isCurrent ? 2 : 1,
              ),
              boxShadow: AppTheme.softShadow(isDark),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      l10n.isEn ? 'M$month' : '$month月',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    Text(
                      l10n.isEn ? '$count' : '$count 笔',
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey.shade500),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  store.fmt(total),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: intensity,
                    minHeight: 4,
                    backgroundColor: Colors.grey.withValues(alpha: 0.15),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppTheme.limeAccent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSelectedDaySubBlock(
    BuildContext context,
    AppStore store,
    AppL10n l10n,
    Subscription sub,
    bool isDark,
  ) {
    final converted = sub.amountIn(store.primaryCurrency, store.exchangeRates);
    final yearPaid = store.actualPaidThisYearFor(sub.id);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: AppTheme.softShadow(isDark),
      ),
      child: Material(
        color: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
          ListTile(
            leading: BrandBadge(
              brandKey: sub.brandKey,
              name: sub.name,
              size: 36,
            ),
            title: Text(
              store.privacyMode
                  ? '•••• ${l10n.t('订阅', '訂閱', 'Sub')}'
                  : sub.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(l10n.cycleSummary(sub)),
            trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
            onTap: () {
              Navigator.of(context).push(
                CupertinoPageRoute(
                  builder: (_) =>
                      SubscriptionDetailScreen(subscriptionId: sub.id),
                ),
              );
            },
          ),
          const Divider(height: 1),
          _dayMetricRow(
            Icons.credit_card_rounded,
            const Color(0xFF3B82F6),
            l10n.t('本期金额', '本期金額', 'Current Bill'),
            store.fmt(converted),
          ),
          const Divider(height: 1, indent: 50),
          _dayMetricRow(
            Icons.bar_chart_rounded,
            AppTheme.limeAccent,
            l10n.t('今年实付', '今年實付', 'Paid YTD'),
            store.fmt(yearPaid),
          ),
          const Divider(height: 1, indent: 50),
          _dayMetricRow(
            Icons.calendar_month_rounded,
            const Color(0xFF6366F1),
            l10n.t('首次订阅至今', '首次訂閱至今', 'Since Start'),
            l10n.isEn
                ? '${sub.monthsSinceStart()} mo'
                : l10n.isHant
                    ? '${sub.monthsSinceStart()} 個月'
                    : '${sub.monthsSinceStart()} 个月',
          ),
        ],
      ),
    ),
    );
  }

  Widget _dayMetricRow(
      IconData icon, Color color, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  int _countSubsInMonth(AppStore store, int year, int month) {
    int count = 0;
    for (final s in store.activeSubscriptions) {
      count += s.billingDatesInMonth(year, month).length;
    }
    return count;
  }
}

class _LiveCountdownText extends StatefulWidget {
  final DateTime targetDateTime;
  final bool isEn;

  const _LiveCountdownText({
    required this.targetDateTime,
    required this.isEn,
  });

  @override
  State<_LiveCountdownText> createState() => _LiveCountdownTextState();
}

class _LiveCountdownTextState extends State<_LiveCountdownText> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !TickerMode.of(context)) return;
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diff = widget.targetDateTime.difference(_now);
    final remaining = diff.isNegative ? Duration.zero : diff;
    final days = remaining.inDays;
    final hours = remaining.inHours % 24;
    final mins = remaining.inMinutes % 60;
    final secs = remaining.inSeconds % 60;
    final hms =
        '${hours.toString().padLeft(2, '0')}:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    final countdownStr =
        days > 0 ? '$days${widget.isEn ? 'd' : '天'} $hms' : hms;

    return Text(
      countdownStr,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 40,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.5,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
  }
}
