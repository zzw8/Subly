import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../l10n/app_l10n.dart';
import '../models/subscription.dart';
import '../providers/app_store.dart';
import '../services/currency_service.dart';
import '../services/media_share_service.dart';
import '../theme/app_theme.dart';
import 'brand_badge.dart';
import 'liquid_glass.dart';

Future<void> showBillShareSheet(
  BuildContext context, {
  bool initialYearly = false,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _BillShareBottomSheet(initialYearly: initialYearly),
  );
}

class _BillShareBottomSheet extends StatefulWidget {
  final bool initialYearly;

  const _BillShareBottomSheet({required this.initialYearly});

  @override
  State<_BillShareBottomSheet> createState() => _BillShareBottomSheetState();
}

class _BillShareBottomSheetState extends State<_BillShareBottomSheet> {
  final GlobalKey _repaintKey = GlobalKey();
  late bool _isYearly;
  bool _obsidianStyle = false;
  bool _privacyMasked = false;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _isYearly = widget.initialYearly;
    _privacyMasked = context.read<AppStore>().privacyMode;
  }

  Future<Uint8List?> _capturePngBytes() async {
    try {
      final boundary = _repaintKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<void> _handleSave(AppL10n l10n) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final bytes = await _capturePngBytes();
      if (bytes == null || bytes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.t('生成账单卡片失败', '生成帳單卡片失敗', 'Failed to render card')),
            ),
          );
        }
        return;
      }
      final ts = DateTime.now().millisecondsSinceEpoch;
      final ok = await MediaShareService.saveImageToGallery(
        bytes,
        fileName: 'Subly-Bill-$ts.png',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? l10n.t(
                      '已保存到系统相册（Pictures/Subly）',
                      '已儲存至系統相簿（Pictures/Subly）',
                      'Saved to Gallery (Pictures/Subly)',
                    )
                  : l10n.t(
                      '当前环境不支持相册写入，请在 Android 设备使用',
                      '目前環境不支援相簿寫入，請在 Android 裝置使用',
                      'Gallery save requires Android device',
                    ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _handleShare(AppL10n l10n) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final bytes = await _capturePngBytes();
      if (bytes == null || bytes.isEmpty) return;
      final ts = DateTime.now().millisecondsSinceEpoch;
      final ok = await MediaShareService.shareImage(
        bytes,
        fileName: 'Subly-Bill-$ts.png',
        text: l10n.t(
          '我的订阅账单 · 订记 Subly',
          '我的訂閱帳單 · 訂記 Subly',
          'My Subscription Summary · Subly',
        ),
      );
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.t(
              '当前预览环境不支持系统分享，请在 Android 设备使用',
              '目前預覽環境不支援系統分享，請在 Android 裝置使用',
              'System share requires Android device',
            )),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final l10n = AppL10n.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF141416) : const Color(0xFFF2F2F7),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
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
                  const SizedBox(width: 32),
                  Expanded(
                    child: Center(
                      child: Text(
                        l10n.t('生成订阅账单卡片', '產生訂閱帳單卡片', 'Subscription Bill Card'),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  LiquidGlassCircle(
                    size: 32,
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(CupertinoIcons.xmark, size: 15),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    CupertinoSlidingSegmentedControl<bool>(
                      groupValue: _isYearly,
                      children: {
                        false: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(l10n.t('月度', '月度', 'Monthly'),
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ),
                        true: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(l10n.t('年度', '年度', 'Yearly'),
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ),
                      },
                      onValueChanged: (v) {
                        if (v != null) setState(() => _isYearly = v);
                      },
                    ),
                    const SizedBox(width: 8),
                    CupertinoSlidingSegmentedControl<bool>(
                      groupValue: _obsidianStyle,
                      children: {
                        false: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(l10n.t('液态浅白', '液態淺白', 'Light'),
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ),
                        true: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(l10n.t('曜石黑金', '曜石黑金', 'Obsidian'),
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ),
                      },
                      onValueChanged: (v) {
                        if (v != null) setState(() => _obsidianStyle = v);
                      },
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      selected: _privacyMasked,
                      onSelected: (v) => setState(() => _privacyMasked = v),
                      avatar: Icon(
                        _privacyMasked
                            ? CupertinoIcons.eye_slash_fill
                            : CupertinoIcons.eye,
                        size: 15,
                      ),
                      label: Text(
                        l10n.t('隐私脱敏', '隱私遮罩', 'Mask'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              RepaintBoundary(
                key: _repaintKey,
                child: BillShareCard(
                  store: store,
                  isYearly: _isYearly,
                  obsidianStyle: _obsidianStyle,
                  privacyMasked: _privacyMasked,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isBusy ? null : () => _handleSave(l10n),
                      icon: const Icon(CupertinoIcons.photo, size: 18),
                      label: Text(
                        l10n.t('保存到相册', '儲存到相簿', 'Save Image'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _isBusy ? null : () => _handleShare(l10n),
                      icon: const Icon(CupertinoIcons.share, size: 18),
                      label: Text(
                        l10n.t('分享卡片', '分享卡片', 'Share Card'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            isDark ? Colors.white : const Color(0xFF111315),
                        foregroundColor: isDark ? Colors.black : Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BillShareCard extends StatelessWidget {
  final AppStore store;
  final bool isYearly;
  final bool obsidianStyle;
  final bool privacyMasked;

  static const List<Color> _palette = [
    Color(0xFF3B82F6),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
    Color(0xFFE11D48),
  ];

  const BillShareCard({
    super.key,
    required this.store,
    required this.isYearly,
    required this.obsidianStyle,
    required this.privacyMasked,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final now = DateTime.now();
    final active = store.activeSubscriptions;
    final scale = isYearly ? 12.0 : 1.0;

    final mainTotal = store.monthlyAmortizedTotal * scale;
    final dailyTotal = store.dailyAmortizedTotal;

    // Family AA total savings in period
    double aaSavedTotal = 0.0;
    for (final s in active) {
      if (s.hasActiveFamilySplit) {
        final myMonthly =
            s.monthlyEquivalentIn(store.primaryCurrency, store.exchangeRates);
        final savedRatio =
            (s.normalizedTotalSeats - s.normalizedMySeats) /
                s.normalizedMySeats;
        aaSavedTotal += myMonthly * savedRatio * scale;
      }
    }

    // Category distribution
    final catMap = <String, double>{};
    for (final s in active) {
      final v =
          s.monthlyEquivalentIn(store.primaryCurrency, store.exchangeRates) *
              scale;
      if (v > 0) {
        catMap[s.category] = (catMap[s.category] ?? 0) + v;
      }
    }
    final catEntries = catMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final catSum = catEntries.fold<double>(0.0, (a, b) => a + b.value);

    // Top 4 subscriptions
    final topSubs = List<Subscription>.from(active)
      ..sort((a, b) => b
          .monthlyEquivalentIn(store.primaryCurrency, store.exchangeRates)
          .compareTo(a.monthlyEquivalentIn(
              store.primaryCurrency, store.exchangeRates)));
    final displaySubs = topSubs.take(4).toList();

    final periodTitle = isYearly
        ? l10n.t('${now.year} 年度订阅账单', '${now.year} 年度訂閱帳單',
            '${now.year} Annual Bill')
        : l10n.t('${now.year}年${now.month}月 订阅账单',
            '${now.year}年${now.month}月 訂閱帳單',
            '${now.year}-${now.month.toString().padLeft(2, '0')} Bill');

    final bgGradient = obsidianStyle
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF141619), Color(0xFF0A0B0D)],
          )
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFFFFF), Color(0xFFF3F6FC)],
          );

    final primaryText = obsidianStyle ? Colors.white : const Color(0xFF111315);
    final secondaryText =
        obsidianStyle ? Colors.white60 : const Color(0xFF64748B);
    final innerSurface = obsidianStyle
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.white.withValues(alpha: 0.85);
    final borderColor = obsidianStyle
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFFDCE4F2);
    final accentColor =
        obsidianStyle ? AppTheme.limeAccent : AppTheme.iosBlue;

    String fmtAmount(double value) => CurrencyService.format(
          value,
          store.primaryCurrency,
          masked: privacyMasked,
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: bgGradient,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: obsidianStyle ? 0.35 : 0.08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/icons/app_icon.png',
                  width: 30,
                  height: 30,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(CupertinoIcons.layers_alt_fill,
                        size: 16, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  l10n.t('订记 Subly', '訂記 Subly', 'Subly'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: primaryText,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: obsidianStyle ? 0.18 : 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    periodTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: accentColor,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Hero Total
          Text(
            isYearly
                ? l10n.t('年度订阅平摊总计', '年度訂閱平攤總計', 'Annual Amortized Total')
                : l10n.t('本月订阅平摊总计', '本月訂閱平攤總計', 'Monthly Amortized Total'),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: secondaryText,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              fmtAmount(mainTotal),
              style: TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                color: primaryText,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _badgeChip(
                text:
                    '${l10n.t('日均', '日均', 'Daily')} ${fmtAmount(dailyTotal)}',
                bg: innerSurface,
                fg: primaryText,
                border: borderColor,
              ),
              _badgeChip(
                text: l10n.isEn
                    ? '${active.length} active'
                    : '${active.length} ${l10n.t('项活跃', '項活躍', 'active')}',
                bg: innerSurface,
                fg: primaryText,
                border: borderColor,
              ),
              if (aaSavedTotal > 0.01)
                _badgeChip(
                  text:
                      '${l10n.t('AA 拼车已省', 'AA 拼車已省', 'AA Saved')} ${fmtAmount(aaSavedTotal)}',
                  bg: AppTheme.iosGreen.withValues(alpha: 0.16),
                  fg: AppTheme.iosGreen,
                  border: AppTheme.iosGreen.withValues(alpha: 0.35),
                ),
            ],
          ),

          if (catEntries.isNotEmpty && catSum > 0) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 8,
                child: Row(
                  children: List.generate(catEntries.take(5).length, (i) {
                    final e = catEntries[i];
                    final flex =
                        ((e.value / catSum) * 1000).round().clamp(20, 1000);
                    return Expanded(
                      flex: flex,
                      child: Container(
                        color: _palette[i % _palette.length],
                      ),
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: List.generate(catEntries.take(4).length, (i) {
                final e = catEntries[i];
                final pct = (e.value / catSum * 100).round();
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: _palette[i % _palette.length],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${l10n.category(e.key)} $pct%',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: secondaryText,
                      ),
                    ),
                  ],
                );
              }),
            ),
          ],

          if (displaySubs.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: innerSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor, width: 0.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.t('核心订阅清单', '核心訂閱清單', 'Top Subscriptions'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: secondaryText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (int i = 0; i < displaySubs.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 12,
                        thickness: 0.5,
                        color: borderColor,
                      ),
                    _buildSubRow(
                      displaySubs[i],
                      l10n,
                      scale,
                      catSum,
                      primaryText,
                      secondaryText,
                      accentColor,
                      fmtAmount,
                    ),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.t(
                    '订记 Subly · 免费开源安卓订阅管家',
                    '訂記 Subly · 免費開源 Android 訂閱管家',
                    'Subly · Free Open-Source Tracker',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: secondaryText,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'subly.abits.top',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: accentColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSubRow(
    Subscription sub,
    AppL10n l10n,
    double scale,
    double catSum,
    Color primaryText,
    Color secondaryText,
    Color accentColor,
    String Function(double) fmtAmount,
  ) {
    final cost =
        sub.monthlyEquivalentIn(store.primaryCurrency, store.exchangeRates) *
            scale;
    final pct = catSum > 0 ? (cost / catSum * 100).round() : 0;

    return Row(
      children: [
        BrandBadge(
          brandKey: sub.brandKey,
          name: sub.name,
          size: 28,
          color: accentColor,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sub.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: primaryText,
                ),
              ),
              Text(
                l10n.cycleSummary(sub),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: secondaryText,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          privacyMasked ? '$pct%' : fmtAmount(cost),
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: primaryText,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _badgeChip({
    required String text,
    required Color bg,
    required Color fg,
    required Color border,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border, width: 0.7),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}
