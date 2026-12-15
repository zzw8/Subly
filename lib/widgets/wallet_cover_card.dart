import 'package:flutter/material.dart';

import '../l10n/app_l10n.dart';
import '../models/wallet.dart';
import '../services/currency_service.dart';
import '../theme/app_theme.dart';

class WalletCoverCard extends StatelessWidget {
  final PrepaidWallet wallet;
  final bool privacyMode;
  final int linkedCount;
  final VoidCallback? onTap;
  final VoidCallback? onTopUp;
  final bool compact;

  const WalletCoverCard({
    super.key,
    required this.wallet,
    required this.privacyMode,
    this.linkedCount = 0,
    this.onTap,
    this.onTopUp,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final cover = AppTheme.getWalletCover(wallet.coverId);
    final l10n = AppL10n.of(context);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: compact ? 236 : double.infinity,
        padding: EdgeInsets.all(compact ? 14 : 20),
        decoration: BoxDecoration(
          gradient: cover.gradient,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: cover.endColor.withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Decorative wallet clasp/stitch accent
            Positioned(
              right: -6,
              top: -6,
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: cover.accentColor.withValues(alpha: 0.22),
                    width: 1.5,
                  ),
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        cover.styleTag,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: cover.accentColor,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (onTopUp != null)
                      InkWell(
                        onTap: onTopUp,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                size: 14,
                                color: cover.textColor,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                l10n.t('充值', '儲值', 'Top Up'),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: cover.textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: compact ? 10 : 18),
                Text(
                  wallet.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 14 : 16,
                    fontWeight: FontWeight.w700,
                    color: cover.textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  CurrencyService.format(
                    wallet.balance,
                    wallet.currency,
                    masked: privacyMode,
                  ),
                  style: TextStyle(
                    fontSize: compact ? 22 : 28,
                    fontWeight: FontWeight.w800,
                    color: cover.textColor,
                    letterSpacing: -0.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.isEn
                      ? '${wallet.currency} · $linkedCount linked'
                      : l10n.isHant
                          ? '${wallet.currency} · 關聯 $linkedCount 項訂閱'
                          : '${wallet.currency} · 关联 $linkedCount 项订阅',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: cover.accentColor.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
