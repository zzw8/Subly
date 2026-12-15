import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../l10n/app_l10n.dart';
import '../models/subscription.dart';
import '../providers/app_store.dart';
import '../services/currency_service.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_badge.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/liquid_glass_menu.dart';
import '../widgets/spiral_card_view.dart';
import '../widgets/subscription_card_deck.dart';
import 'add_edit_subscription_screen.dart';
import 'subscription_detail_screen.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  String _selectedCategory = '全部';
  SubscriptionStatus _selectedStatus = SubscriptionStatus.active;
  bool _showSearch = false;
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();
  Timer? _immersiveTimer;

  @override
  void dispose() {
    _immersiveTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _handleScrollNotification(ScrollNotification notification, AppStore store) {
    if (store.walletViewMode == WalletViewMode.compactList) return;
    if (notification.metrics.axis != Axis.vertical) return;

    if (notification is UserScrollNotification &&
        notification.direction == ScrollDirection.idle) {
      _immersiveTimer?.cancel();
      _immersiveTimer = Timer(const Duration(milliseconds: 350), () {
        if (mounted) store.setImmersiveScrolling(false);
      });
      return;
    }

    if (notification is ScrollStartNotification ||
        notification is ScrollUpdateNotification) {
      if (notification is ScrollUpdateNotification &&
          (notification.scrollDelta?.abs() ?? 0) < 0.8) {
        return;
      }
      _immersiveTimer?.cancel();
      if (!store.isImmersiveScrolling) {
        store.setImmersiveScrolling(true);
      }
      _immersiveTimer = Timer(const Duration(milliseconds: 500), () {
        if (mounted) {
          store.setImmersiveScrolling(false);
        }
      });
    } else if (notification is ScrollEndNotification) {
      _immersiveTimer?.cancel();
      _immersiveTimer = Timer(const Duration(milliseconds: 360), () {
        if (mounted) {
          store.setImmersiveScrolling(false);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final l10n = AppL10n.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final statusFiltered = store.subscriptions
        .where((s) => s.status == _selectedStatus)
        .toList();

    final categoryCounts = <String, int>{};
    for (final s in statusFiltered) {
      categoryCounts[s.category] = (categoryCounts[s.category] ?? 0) + 1;
    }
    final categories = ['全部', ...categoryCounts.keys];
    if (!categories.contains(_selectedCategory)) {
      _selectedCategory = '全部';
    }

    final filtered = store.sortedSubscriptions(
      statusFiltered.where((s) {
        final matchCat =
            _selectedCategory == '全部' || s.category == _selectedCategory;
        if (!matchCat) return false;
        if (_searchQuery.trim().isEmpty) return true;
        final q = _searchQuery.trim().toLowerCase();
        return s.name.toLowerCase().contains(q) ||
            s.planName.toLowerCase().contains(q) ||
            s.category.toLowerCase().contains(q) ||
            s.tags.any((t) => t.toLowerCase().contains(q));
      }).toList(),
    );

    final dupGroups = store.duplicateCategoryGroups;
    final hasBanner = _selectedStatus == SubscriptionStatus.active &&
        (dupGroups.isNotEmpty || _showSearch);
    final headerHeightReserve =
        _showSearch ? 286.0 : (hasBanner ? 236.0 : 188.0);
    final useOverlayHeader =
        store.walletViewMode != WalletViewMode.compactList && filtered.isNotEmpty;

    final headerWidget = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.86, 1.0],
          colors: [
            Theme.of(context).scaffoldBackgroundColor,
            Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.94),
            Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.0),
          ],
        ),
      ),
      child: _buildHeaderSection(
        context,
        store,
        l10n,
        isDark,
        statusFiltered,
        categories,
        categoryCounts,
        dupGroups,
      ),
    );

    if (!useOverlayHeader) {
      return SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeaderSection(
              context,
              store,
              l10n,
              isDark,
              statusFiltered,
              categories,
              categoryCounts,
              dupGroups,
            ),
            Expanded(
              child: _buildBodyContent(context, store, l10n, filtered, 8.0),
            ),
          ],
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          _handleScrollNotification(n, store);
          return false;
        },
        child: Stack(
          children: [
            // Constant-height scroll gallery (zero LayoutBuilder resize on scroll)
            Positioned.fill(
              child: _buildBodyContent(
                context,
                store,
                l10n,
                filtered,
                headerHeightReserve,
              ),
            ),
            // Floating iOS Immersive Top Header
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ValueListenableBuilder<bool>(
                valueListenable: store.immersiveNotifier,
                child: headerWidget,
                builder: (context, isImmersive, child) {
                  return IgnorePointer(
                    ignoring: isImmersive,
                    child: AnimatedSlide(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      offset: isImmersive ? const Offset(0, -1.08) : Offset.zero,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: isImmersive ? 0.0 : 1.0,
                        child: child,
                      ),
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

  Widget _buildHeaderSection(
    BuildContext context,
    AppStore store,
    AppL10n l10n,
    bool isDark,
    List<Subscription> statusFiltered,
    List<String> categories,
    Map<String, int> categoryCounts,
    List<DuplicateGroup> dupGroups,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Bar
          Row(
            children: [
              _circleActionButton(
                context,
                icon: _showSearch ? CupertinoIcons.xmark : CupertinoIcons.search,
                onTap: () {
                  setState(() {
                    _showSearch = !_showSearch;
                    if (!_showSearch) {
                      _searchCtrl.clear();
                      _searchQuery = '';
                    }
                  });
                },
              ),
              Expanded(
                child: Center(
                  child: Text(
                    l10n.t('卡包', '卡包', 'Wallet'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ),
              LiquidGlassContainer(
                borderRadius: 24,
                blurSigma: 24,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      constraints:
                          const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: EdgeInsets.zero,
                      tooltip: store.privacyMode
                          ? l10n.t('显示金额', '顯示金額', 'Show Amounts')
                          : l10n.t('隐私遮挡', '隱私遮罩', 'Privacy Mask'),
                      icon: Icon(
                        store.privacyMode
                            ? CupertinoIcons.eye_slash
                            : CupertinoIcons.eye,
                        size: 18,
                      ),
                      onPressed: store.togglePrivacyMode,
                    ),
                    Builder(
                      builder: (menuCtx) => IconButton(
                        constraints:
                            const BoxConstraints(minWidth: 34, minHeight: 34),
                        padding: EdgeInsets.zero,
                        tooltip: l10n.t('视图与状态菜单', '檢視與狀態選單', 'View & Status'),
                        icon: const Icon(CupertinoIcons.ellipsis, size: 19),
                        onPressed: () async {
                          final value = await showLiquidGlassMenu<String>(
                            anchorContext: menuCtx,
                            width: 218,
                            entries: [
                              LiquidMenuHeader(l10n.t('卡片视图', '卡片檢視', 'Card View')),
                              ...WalletViewMode.values.map(
                                (m) => LiquidMenuItem<String>(
                                  value: 'view:${m.name}',
                                  label: l10n.viewMode(m.name),
                                  icon: _iconForViewMode(m),
                                  checked: store.walletViewMode == m,
                                ),
                              ),
                              const LiquidMenuDivider(),
                              LiquidMenuHeader(l10n.t('订阅状态', '訂閱狀態', 'Status')),
                              ...SubscriptionStatus.values.map(
                                (st) => LiquidMenuItem<String>(
                                  value: 'status:${st.name}',
                                  label:
                                      '${l10n.statusLabel(st)} · ${store.subscriptions.where((s) => s.status == st).length}',
                                  checked: _selectedStatus == st,
                                ),
                              ),
                            ],
                          );
                          if (value == null) return;
                          if (value.startsWith('view:')) {
                            store.setWalletViewMode(
                              WalletViewMode.fromName(value.substring(5)),
                            );
                          } else if (value.startsWith('status:')) {
                            setState(() => _selectedStatus =
                                SubscriptionStatus.fromName(value.substring(7)));
                          }
                        },
                      ),
                    ),
                    IconButton(
                      constraints:
                          const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: EdgeInsets.zero,
                      tooltip: l10n.t('添加订阅', '新增訂閱', 'Add Subscription'),
                      icon: const Icon(CupertinoIcons.add, size: 20),
                      onPressed: () => _openAddScreen(context),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (_showSearch) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _searchCtrl,
              autofocus: true,
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: l10n.t('搜索订阅名、套餐、分类或标签...', '搜尋訂閱名、方案、分類或標籤...', 'Search name, plan, category...'),
                prefixIcon: const Icon(Icons.search, size: 20),
                filled: true,
                fillColor: Theme.of(context).cardColor,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: Theme.of(context).dividerColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: Theme.of(context).dividerColor),
                ),
              ),
            ),
          ],

          const SizedBox(height: 14),

          // Monthly amortized headline + Currency switch
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.fmt(store.monthlyAmortizedTotal),
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.0,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${l10n.t('月均 · 年付已平摊 · 日均', '月均 · 年付已平攤 · 日均', 'Monthly · Yearly amortized · Daily')} ${store.fmt(store.dailyAmortizedTotal)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark
                            ? AppTheme.textSecondaryDark
                            : AppTheme.textSecondaryLight,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Builder(
                builder: (currCtx) => LiquidGlassContainer(
                  borderRadius: 16,
                  blurSigma: 20,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  onTap: () async {
                    final selected = await showLiquidGlassMenu<String>(
                      anchorContext: currCtx,
                      width: 220,
                      entries: [
                        LiquidMenuHeader(l10n.t('切换折算币种', '切換換算幣種', 'Display Currency')),
                        ...CurrencyService.supportedCurrencies.map(
                          (c) => LiquidMenuItem<String>(
                            value: c.code,
                            label: '${c.code} · ${l10n.currencyName(c.code)} (${c.symbol})',
                            checked: store.primaryCurrency == c.code,
                          ),
                        ),
                      ],
                    );
                    if (selected != null) {
                      store.setPrimaryCurrency(selected);
                    }
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        store.primaryCurrency,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(CupertinoIcons.chevron_down, size: 13),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Category pills + Quick View Mode Pill + Sort
          Row(
            children: [
              Expanded(
                child: ShaderMask(
                  shaderCallback: (rect) => const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    stops: [0.0, 0.88, 1.0],
                    colors: [Colors.white, Colors.white, Colors.transparent],
                  ).createShader(rect),
                  blendMode: BlendMode.dstIn,
                  child: SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.only(right: 14),
                      itemCount: categories.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (context, idx) {
                        final cat = categories[idx];
                        final count = cat == '全部'
                            ? statusFiltered.length
                            : (categoryCounts[cat] ?? 0);
                        final selected = cat == _selectedCategory;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedCategory = cat),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: selected
                                  ? (isDark
                                      ? Colors.white
                                      : const Color(0xFF111315))
                                  : (isDark
                                      ? const Color(0xFF1C1C1E)
                                      : Colors.white.withValues(alpha: 0.78)),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text(
                              '${l10n.category(cat)} $count',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight:
                                    selected ? FontWeight.w700 : FontWeight.w500,
                                color: selected
                                    ? (isDark ? Colors.black : Colors.white)
                                    : (isDark
                                        ? Colors.white70
                                        : const Color(0xFF3C3C43)),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Quick cycle button between 3D Spiral / Flat Deck / List
              LiquidGlassContainer(
                borderRadius: 16,
                blurSigma: 20,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                onTap: store.cycleWalletViewMode,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_iconForViewMode(store.walletViewMode), size: 15),
                    const SizedBox(width: 4),
                    Text(
                      l10n.viewMode(store.walletViewMode.name),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Builder(
                builder: (sortCtx) => IconButton(
                  tooltip: l10n.t('排序方式', '排序方式', 'Sort By'),
                  icon: const Icon(CupertinoIcons.slider_horizontal_3, size: 19),
                  onPressed: () async {
                    final selected = await showLiquidGlassMenu<SubscriptionSortMode>(
                      anchorContext: sortCtx,
                      width: 196,
                      entries: [
                        LiquidMenuHeader(l10n.t('排序方式', '排序方式', 'Sort By')),
                        ...SubscriptionSortMode.values.map(
                          (m) => LiquidMenuItem<SubscriptionSortMode>(
                            value: m,
                            label: l10n.sortMode(m.name),
                            icon: _iconForSortMode(m),
                            checked: store.sortMode == m,
                          ),
                        ),
                      ],
                    );
                    if (selected != null) {
                      store.setSortMode(selected);
                    }
                  },
                ),
              ),
            ],
          ),

          // Duplicate category check banner
          if (_selectedStatus == SubscriptionStatus.active &&
              dupGroups.isNotEmpty) ...[
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _showDuplicateSheet(context, dupGroups),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.layers_outlined, size: 17),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.isEn
                            ? '${dupGroups.length} duplicate categories to review'
                            : l10n.isHant
                                ? '有 ${dupGroups.length} 組同類訂閱可檢查'
                                : '有 ${dupGroups.length} 组同类订阅可检查',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ],

          if (_selectedStatus != SubscriptionStatus.active) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .secondaryContainer
                    .withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Text(
                    '${l10n.t('当前查看：', '目前檢視：', 'Viewing: ')}${l10n.statusLabel(_selectedStatus)}',
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(
                        () => _selectedStatus = SubscriptionStatus.active),
                    child: Text(l10n.t('返回活跃订阅', '返回活躍訂閱', 'Back to Active')),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBodyContent(
    BuildContext context,
    AppStore store,
    AppL10n l10n,
    List<Subscription> filtered,
    double topPadding,
  ) {
    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.credit_card_off_outlined,
                  size: 52, color: Colors.grey.shade400),
              const SizedBox(height: 12),
              Text(
                l10n.t('暂无符合条件的订阅卡片', '暫無符合條件的訂閱卡片', 'No matching subscriptions'),
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.t('点击右上角 + 添加你的第一份订阅', '點擊右上角 + 新增你的第一份訂閱', 'Tap + at top right to add one'),
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _openAddScreen(context),
                icon: const Icon(Icons.add),
                label: Text(l10n.t('添加订阅', '新增訂閱', 'Add Subscription')),
              ),
            ],
          ),
        ),
      );
    }

    switch (store.walletViewMode) {
      case WalletViewMode.spiral3d:
        return SpiralCardView(
          subscriptions: filtered,
          primaryCurrency: store.primaryCurrency,
          exchangeRates: store.exchangeRates,
          privacyMode: store.privacyMode,
          topContentPadding: topPadding,
          onOpenDetail: (sub) => _openDetail(context, sub),
        );
      case WalletViewMode.flatDeck:
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(18, topPadding, 18, 120),
          child: SubscriptionCardDeck(
            subscriptions: filtered,
            primaryCurrency: store.primaryCurrency,
            exchangeRates: store.exchangeRates,
            privacyMode: store.privacyMode,
            onOpenDetail: (sub) => _openDetail(context, sub),
          ),
        );
      case WalletViewMode.compactList:
        return ListView.separated(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(18, topPadding, 18, 120),
          itemCount: filtered.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, idx) {
            return _buildCompactListTile(context, store, l10n, filtered[idx]);
          },
        );
    }
  }

  IconData _iconForViewMode(WalletViewMode mode) {
    switch (mode) {
      case WalletViewMode.spiral3d:
        return Icons.cyclone_rounded;
      case WalletViewMode.flatDeck:
        return Icons.layers_outlined;
      case WalletViewMode.compactList:
        return Icons.view_agenda_outlined;
    }
  }

  IconData _iconForSortMode(SubscriptionSortMode mode) {
    switch (mode) {
      case SubscriptionSortMode.nextBilling:
        return CupertinoIcons.calendar;
      case SubscriptionSortMode.amountDesc:
        return CupertinoIcons.money_dollar_circle;
      case SubscriptionSortMode.nameAsc:
        return CupertinoIcons.textformat_abc;
      case SubscriptionSortMode.customOrder:
        return CupertinoIcons.line_horizontal_3_decrease;
    }
  }

  Widget _buildCompactListTile(
    BuildContext context,
    AppStore store,
    AppL10n l10n,
    Subscription sub,
  ) {
    final skin = AppTheme.getSkin(sub.cardSkinId);
    final monthly = sub.monthlyEquivalentIn(
      store.primaryCurrency,
      store.exchangeRates,
    );
    final nextText = sub.billingCycle == BillingCycle.lifetime
        ? l10n.t('永久买断', '永久買斷', 'Lifetime')
        : '${l10n.formatShortDate(sub.nextBillingDate)} ${l10n.t('扣费', '扣費', 'Due')}';

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => _openDetail(context, sub),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          gradient: skin.gradient,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: skin.borderColor),
        ),
        child: Row(
          children: [
            BrandBadge(
              brandKey: sub.brandKey,
              name: sub.name,
              size: 36,
              color: skin.textColor,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          store.privacyMode
                              ? '•••• ${l10n.t('订阅', '訂閱', 'Sub')}'
                              : sub.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: skin.textColor,
                          ),
                        ),
                      ),
                      if (sub.hasActiveFamilySplit) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.iosGreen.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            l10n.familyBadge(
                              sub.normalizedMySeats,
                              sub.normalizedTotalSeats,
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
                  const SizedBox(height: 2),
                  Text(
                    '${l10n.cycleSummary(sub)} · $nextText',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: skin.subTextColor),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  sub.billingCycle == BillingCycle.lifetime
                      ? store.fmt(sub.amountIn(
                          store.primaryCurrency, store.exchangeRates))
                      : '${store.fmt(monthly)}/${l10n.t('月', '月', 'mo')}',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: skin.textColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.countdownBadge(sub),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: skin.subTextColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _circleActionButton(
    BuildContext context, {
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return LiquidGlassCircle(
      size: 38,
      onTap: onTap,
      child: Icon(icon, size: 18),
    );
  }

  void _openAddScreen(BuildContext context) {
    Navigator.of(context).push(
      CupertinoPageRoute(builder: (_) => const AddEditSubscriptionScreen()),
    );
  }

  void _openDetail(BuildContext context, Subscription sub) {
    context.read<AppStore>().setImmersiveScrolling(false);
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => SubscriptionDetailScreen(subscriptionId: sub.id),
      ),
    );
  }

  void _showDuplicateSheet(BuildContext context, List<DuplicateGroup> groups) {
    final store = context.read<AppStore>();
    final l10n = AppL10n.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.t('同类订阅检查', '同類訂閱檢查', 'Duplicate Categories'),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.t('同一分类下存在多项活跃订阅，可评估是否保留或暂停冗余项。',
                  '同一分類下存在多項活躍訂閱，可評估是否保留或暫停冗餘項。',
                  'Multiple active subscriptions share the same category.'),
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            ...groups.map(
              (g) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                child: Material(
                  color: Theme.of(ctx).cardColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(color: Theme.of(ctx).dividerColor),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${l10n.category(g.category)} · ${g.subscriptions.length} ${l10n.t('项', '項', 'items')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${l10n.t('月均合计', '月均合計', 'Monthly')} ${store.fmt(g.monthlyTotalInPrimary)}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.warningColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...g.subscriptions.map(
                      (s) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: BrandBadge(
                          brandKey: s.brandKey,
                          name: s.name,
                          size: 28,
                        ),
                        title: Text(s.name,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          '${l10n.t('月均', '月均', 'Mo')} ${store.fmt(s.monthlyEquivalentIn(store.primaryCurrency, store.exchangeRates))}',
                        ),
                        trailing: TextButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _openDetail(context, s);
                          },
                          child: Text(l10n.t('查看', '檢視', 'View')),
                        ),
                      ),
                    ),
                  ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
