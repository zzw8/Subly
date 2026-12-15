import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../l10n/app_l10n.dart';
import '../models/subscription.dart';
import '../services/currency_service.dart';
import '../theme/app_theme.dart';
import 'brand_badge.dart';
import 'tactile_press.dart';

class SpiralCardView extends StatefulWidget {
  final List<Subscription> subscriptions;
  final String primaryCurrency;
  final Map<String, double> exchangeRates;
  final bool privacyMode;
  final ValueChanged<Subscription> onOpenDetail;
  final double topContentPadding;

  const SpiralCardView({
    super.key,
    required this.subscriptions,
    required this.primaryCurrency,
    required this.exchangeRates,
    required this.privacyMode,
    required this.onOpenDetail,
    this.topContentPadding = 12.0,
  });

  @override
  State<SpiralCardView> createState() => _SpiralCardViewState();
}

class _SpiralCardViewState extends State<SpiralCardView> {
  late final ScrollController _scrollController;
  static const double _itemExtent = 210.0;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _focusCard(int index) async {
    if (!_scrollController.hasClients) return;
    final target = (index * _itemExtent).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    await _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleCardTap(int index, Subscription sub) {
    final scrollOffset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;
    final centerIndex = scrollOffset / _itemExtent;
    final isCentered = (index - centerIndex).abs() < 0.48;
    if (isCentered) {
      widget.onOpenDetail(sub);
    } else {
      _focusCard(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.subscriptions.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 520.0;
        final bottomPad = math.max(130.0, viewportHeight * 0.34);

        return SingleChildScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: EdgeInsets.only(
            top: widget.topContentPadding,
            bottom: bottomPad,
            left: 18,
            right: 18,
          ),
          child: Column(
            children: List.generate(widget.subscriptions.length, (index) {
              final sub = widget.subscriptions[index];
              return _SpiralCardSlot(
                key: ValueKey('spiral_slot_${sub.id}'),
                subscription: sub,
                index: index,
                itemExtent: _itemExtent,
                topOffset: widget.topContentPadding,
                scrollController: _scrollController,
                primaryCurrency: widget.primaryCurrency,
                exchangeRates: widget.exchangeRates,
                privacyMode: widget.privacyMode,
                onCardTap: () => _handleCardTap(index, sub),
                onDetailTap: () => widget.onOpenDetail(sub),
              );
            }),
          ),
        );
      },
    );
  }
}

/// Caches the card subtree in [State] so [BrandBadge] is built ONLY when
/// subscription data changes, never during scroll ticks.
class _SpiralCardSlot extends StatefulWidget {
  final Subscription subscription;
  final int index;
  final double itemExtent;
  final double topOffset;
  final ScrollController scrollController;
  final String primaryCurrency;
  final Map<String, double> exchangeRates;
  final bool privacyMode;
  final VoidCallback onCardTap;
  final VoidCallback onDetailTap;

  const _SpiralCardSlot({
    super.key,
    required this.subscription,
    required this.index,
    required this.itemExtent,
    required this.topOffset,
    required this.scrollController,
    required this.primaryCurrency,
    required this.exchangeRates,
    required this.privacyMode,
    required this.onCardTap,
    required this.onDetailTap,
  });

  @override
  State<_SpiralCardSlot> createState() => _SpiralCardSlotState();
}

class _SpiralCardSlotState extends State<_SpiralCardSlot> {
  late Widget _cachedCard;

  @override
  void didUpdateWidget(covariant _SpiralCardSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.subscription != widget.subscription ||
        oldWidget.primaryCurrency != widget.primaryCurrency ||
        oldWidget.privacyMode != widget.privacyMode ||
        oldWidget.exchangeRates != widget.exchangeRates) {
      _cachedCard = RepaintBoundary(child: _buildStaticCard(AppL10n.of(context)));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cachedCard = RepaintBoundary(child: _buildStaticCard(AppL10n.of(context)));
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.itemExtent,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: AnimatedBuilder(
          animation: widget.scrollController,
          child: _cachedCard,
          builder: (context, child) {
            final scrollOffset = widget.scrollController.hasClients
                ? widget.scrollController.offset
                : 0.0;
            final centerIndex = scrollOffset / widget.itemExtent;
            final delta = (widget.index - centerIndex).clamp(-3.0, 3.0);
            final absDelta = delta.abs();

            final double scale = (1.0 - (absDelta * 0.062)).clamp(0.85, 1.0);
            final double rotateX = (-delta * 0.09).clamp(-0.20, 0.20);
            final double rotateY = math.sin(delta * 0.65) * 0.12;
            final double rotateZ = delta * 0.020;
            final double translateX = math.sin(delta * 0.85) * 13.0;

            final matrix = Matrix4.identity()
              ..setEntry(3, 2, 0.00075)
              ..translateByDouble(translateX, 0.0, 0.0, 1.0)
              ..rotateX(rotateX)
              ..rotateY(rotateY)
              ..rotateZ(rotateZ)
              ..scaleByDouble(scale, scale, 1.0, 1.0);

            return Transform(
              alignment: Alignment.center,
              transform: matrix,
              child: child,
            );
          },
        ),
      ),
    );
  }

  Widget _buildStaticCard(AppL10n l10n) {
    final sub = widget.subscription;
    final skin = AppTheme.getSkin(sub.cardSkinId);
    final convertedPrimary = sub.amountIn(
      widget.primaryCurrency,
      widget.exchangeRates,
    );
    final nextDateText = sub.billingCycle == BillingCycle.lifetime
        ? l10n.t('永久有效', '永久有效', 'Lifetime')
        : '${l10n.t('下次扣费', '下次扣費', 'Next')} ${l10n.formatShortDate(sub.nextBillingDate)}';
    final amountText = CurrencyService.format(
      convertedPrimary,
      widget.primaryCurrency,
      masked: widget.privacyMode,
    );
    final originalDiffers = sub.currency != widget.primaryCurrency;
    final watermarkColor =
        skin.textColor.withValues(alpha: skin.isLight ? 0.86 : 0.92);

    return TactilePress(
      pressedScale: 0.98,
      pressedOpacity: 0.94,
      useLightImpact: true,
      onTap: widget.onCardTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: skin.gradient,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: skin.borderColor,
            width: 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.11),
              blurRadius: 18,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Stack(
            children: [
              // Subtle top specular highlight
              Positioned(
                top: 0,
                left: 22,
                right: 22,
                child: Container(
                  height: 1.3,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.0),
                        Colors.white.withValues(
                            alpha: skin.isLight ? 0.75 : 0.38),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              // Watermark brand icon (0 saveLayers via ColorMapper)
              Positioned(
                right: 16,
                bottom: 14,
                child: BrandBadge(
                  brandKey: sub.brandKey,
                  name: sub.name,
                  size: 68,
                  color: watermarkColor,
                  isWatermark: true,
                ),
              ),
              // Card content
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 17, 20, 17),
                child: Column(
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
                              horizontal: 8,
                              vertical: 3,
                            ),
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
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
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
                        fontSize: 31,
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
                    const SizedBox(height: 10),
                    TactilePress(
                      pressedScale: 0.93,
                      onTap: widget.onDetailTap,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}
