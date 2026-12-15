import 'package:flutter/material.dart';

import '../l10n/app_l10n.dart';
import '../models/subscription.dart';
import '../services/currency_service.dart';
import '../theme/app_theme.dart';
import 'brand_badge.dart';
import 'tactile_press.dart';

class SubscriptionCardDeck extends StatefulWidget {
  final List<Subscription> subscriptions;
  final String primaryCurrency;
  final Map<String, double> exchangeRates;
  final bool privacyMode;
  final ValueChanged<Subscription> onOpenDetail;

  const SubscriptionCardDeck({
    super.key,
    required this.subscriptions,
    required this.primaryCurrency,
    required this.exchangeRates,
    required this.privacyMode,
    required this.onOpenDetail,
  });

  @override
  State<SubscriptionCardDeck> createState() => _SubscriptionCardDeckState();
}

class _SubscriptionCardDeckState extends State<SubscriptionCardDeck> {
  String? _focusedId;

  @override
  void didUpdateWidget(covariant SubscriptionCardDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.subscriptions.isNotEmpty &&
        (_focusedId == null ||
            !widget.subscriptions.any((s) => s.id == _focusedId))) {
      _focusedId = widget.subscriptions.first.id;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.subscriptions.isEmpty) {
      return const SizedBox.shrink();
    }
    final activeId = _focusedId ?? widget.subscriptions.first.id;
    final focusedIndex = widget.subscriptions
        .indexWhere((s) => s.id == activeId)
        .clamp(0, widget.subscriptions.length - 1);

    // Order: focused card at top, then all others below in original order
    final ordered = <Subscription>[
      widget.subscriptions[focusedIndex],
      for (int i = 0; i < widget.subscriptions.length; i++)
        if (i != focusedIndex) widget.subscriptions[i],
    ];

    const double expandedHeight = 204.0;
    const double stripStep = 76.0;
    const double collapsedCardHeight = 148.0;
    final double totalHeight = ordered.length == 1
        ? expandedHeight
        : expandedHeight +
            14 +
            (ordered.length - 2) * stripStep +
            collapsedCardHeight;

    return SizedBox(
      height: totalHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (int i = 0; i < ordered.length; i++)
            _buildPositionedCard(
              sub: ordered[i],
              stackIndex: i,
              isFocused: i == 0,
              topOffset: i == 0
                  ? 0.0
                  : expandedHeight + 14 + (i - 1) * stripStep,
              cardHeight: i == 0 ? expandedHeight : collapsedCardHeight,
            ),
        ],
      ),
    );
  }

  Widget _buildPositionedCard({
    required Subscription sub,
    required int stackIndex,
    required bool isFocused,
    required double topOffset,
    required double cardHeight,
  }) {
    final l10n = AppL10n.of(context);
    final skin = AppTheme.getSkin(sub.cardSkinId);
    final convertedPrimary = sub.amountIn(
      widget.primaryCurrency,
      widget.exchangeRates,
    );
    final monthlyPrimary = sub.monthlyEquivalentIn(
      widget.primaryCurrency,
      widget.exchangeRates,
    );
    final nextDateText = sub.billingCycle == BillingCycle.lifetime
        ? l10n.t('永久有效', '永久有效', 'Lifetime')
        : '${l10n.t('下次扣费', '下次扣費', 'Next')} ${l10n.formatShortDate(sub.nextBillingDate)}';

    return AnimatedPositioned(
      key: ValueKey('deck_${sub.id}'),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      top: topOffset,
      left: 0,
      right: 0,
      height: cardHeight,
      child: GestureDetector(
        onTap: () {
          if (isFocused) {
            widget.onOpenDetail(sub);
          } else {
            setState(() => _focusedId = sub.id);
          }
        },
        child: Container(
          decoration: BoxDecoration(
            gradient: skin.gradient,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: skin.borderColor.withValues(alpha: 0.9),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isFocused ? 0.10 : 0.14),
                blurRadius: isFocused ? 20 : 14,
                offset: const Offset(0, -2),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Subtle top inner sheen
              Positioned(
                top: 0,
                left: 20,
                right: 20,
                child: Container(
                  height: 1.2,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.0),
                        Colors.white.withValues(alpha: skin.isLight ? 0.7 : 0.35),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              ClipRect(
                child: isFocused
                    ? OverflowBox(
                        alignment: Alignment.topLeft,
                        minHeight: 204,
                        maxHeight: 204,
                        child: _buildExpandedContent(
                            l10n, sub, skin, convertedPrimary, nextDateText),
                      )
                    : _buildCollapsedStrip(l10n, sub, skin, monthlyPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExpandedContent(
    AppL10n l10n,
    Subscription sub,
    CardSkin skin,
    double convertedPrimary,
    String nextDateText,
  ) {
    final amountText = CurrencyService.format(
      convertedPrimary,
      widget.primaryCurrency,
      masked: widget.privacyMode,
    );
    final originalDiffers = sub.currency != widget.primaryCurrency;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Stack(
        children: [
          Positioned(
            right: 2,
            bottom: 2,
            child: BrandBadge(
              brandKey: sub.brandKey,
              name: sub.name,
              size: 68,
              color: skin.textColor.withValues(alpha: skin.isLight ? 0.86 : 0.92),
              isWatermark: true,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.privacyMode
                          ? '•••• ${l10n.t('订阅', '訂閱', 'Sub')}'
                          : sub.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: skin.textColor,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  if (sub.hasActiveFamilySplit) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.iosGreen.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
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
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: skin.textColor.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      l10n.countdownBadge(sub),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: skin.textColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      l10n.cycleSummary(sub),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: skin.subTextColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (originalDiffers && !widget.privacyMode) ...[
                    const SizedBox(width: 6),
                    Text(
                      '(${CurrencyService.format(sub.effectiveAmount, sub.currency)})',
                      style: TextStyle(
                        fontSize: 12,
                        color: skin.subTextColor.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ],
              ),
              const Spacer(),
              Text(
                amountText,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: skin.textColor,
                  letterSpacing: -0.8,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                nextDateText,
                style: TextStyle(
                  fontSize: 12.5,
                  color: skin.subTextColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 12),
              TactilePress(
                pressedScale: 0.93,
                onTap: () => widget.onOpenDetail(sub),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: skin.badgeBgColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.t('详情', '詳情', 'Details'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: skin.badgeTextColor,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: skin.badgeTextColor,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCollapsedStrip(
    AppL10n l10n,
    Subscription sub,
    CardSkin skin,
    double monthlyPrimary,
  ) {
    final priceLabel = sub.billingCycle == BillingCycle.lifetime
        ? '${CurrencyService.format(sub.amountIn(widget.primaryCurrency, widget.exchangeRates), widget.primaryCurrency, masked: widget.privacyMode)} ${l10n.t('买断', '買斷', 'Once')}'
        : '${CurrencyService.format(monthlyPrimary, widget.primaryCurrency, masked: widget.privacyMode)}/${l10n.t('月', '月', 'mo')} · ${l10n.formatShortDate(sub.nextBillingDate)} ${l10n.t('扣费', '扣費', 'Due')}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 15, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              BrandBadge(
                brandKey: sub.brandKey,
                name: sub.name,
                size: 22,
                color: skin.textColor,
                isWatermark: true,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.privacyMode
                      ? '•••• ${l10n.t('订阅', '訂閱', 'Sub')}'
                      : sub.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: skin.textColor,
                  ),
                ),
              ),
              if (sub.hasActiveFamilySplit) ...[
                const SizedBox(width: 6),
                Text(
                  l10n.familyBadge(sub.normalizedMySeats, sub.normalizedTotalSeats),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.iosGreen,
                  ),
                ),
              ],
              const SizedBox(width: 6),
              Text(
                l10n.countdownBadge(sub),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: skin.subTextColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            priceLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              color: skin.subTextColor,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
