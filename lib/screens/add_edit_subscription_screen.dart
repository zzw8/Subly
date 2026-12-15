import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../data/brand_presets.dart';
import '../l10n/app_l10n.dart';
import '../models/subscription.dart';
import '../providers/app_store.dart';
import '../services/currency_service.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_badge.dart';
import '../widgets/liquid_glass.dart';

class AddEditSubscriptionScreen extends StatefulWidget {
  final Subscription? existing;
  final String? initialName;
  final String? initialBrandKey;
  final String? initialPlanName;
  final String? initialCurrency;
  final double? initialAmount;
  final bool initialIsFamilyShare;
  final int? initialFamilySeats;

  const AddEditSubscriptionScreen({
    super.key,
    this.existing,
    this.initialName,
    this.initialBrandKey,
    this.initialPlanName,
    this.initialCurrency,
    this.initialAmount,
    this.initialIsFamilyShare = false,
    this.initialFamilySeats,
  });

  @override
  State<AddEditSubscriptionScreen> createState() =>
      _AddEditSubscriptionScreenState();
}

class _AddEditSubscriptionScreenState extends State<AddEditSubscriptionScreen> {
  final _presetSearchCtrl = TextEditingController();

  late TextEditingController _nameCtrl;
  late TextEditingController _planCtrl;
  late TextEditingController _amountCtrl;
  late TextEditingController _customDaysCtrl;
  late TextEditingController _paymentMethodCtrl;
  late TextEditingController _notesCtrl;
  late TextEditingController _tagsCtrl;
  late TextEditingController _familyMembersCtrl;

  late String _category;
  late String _currency;
  late BillingCycle _billingCycle;
  late DateTime _startDate;
  late DateTime _nextBillingDate;
  late bool _isTrial;
  DateTime? _trialEndDate;
  late SubscriptionStatus _status;
  late bool _autoRenew;
  late List<int> _reminderDays;
  late int _reminderHour;
  late int _reminderMinute;
  late String _cardSkinId;
  late String _brandKey;
  String? _walletId;

  late bool _isFamilyShare;
  late int _familyTotalSeats;
  late int _familyMySeats;

  String _presetFilter = '';
  String _presetCategory = '全部';
  String? _nameError;
  String? _amountError;
  bool _nextDateManuallyEdited = false;

  bool get isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final store = context.read<AppStore>();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final prefillBrand = (e == null &&
            widget.initialBrandKey != null &&
            widget.initialBrandKey!.isNotEmpty)
        ? BrandPresets.findByKey(widget.initialBrandKey!)
        : null;
    final prefillAmount = e?.amount ?? widget.initialAmount;
    final resolvedCurrency = e?.currency ??
        widget.initialCurrency ??
        prefillBrand?.defaultCurrency ??
        store.primaryCurrency;

    const zeroDecimalCurrencies = {
      'JPY', 'KRW', 'IDR', 'VND', 'COP', 'NGN', 'PKR', 'INR', 'THB', 'TWD'
    };

    _nameCtrl = TextEditingController(
        text: e?.name ?? widget.initialName ?? '');
    _planCtrl = TextEditingController(
        text: e?.planName ?? widget.initialPlanName ?? '');
    _amountCtrl = TextEditingController(
      text: prefillAmount != null
          ? prefillAmount.toStringAsFixed(
              zeroDecimalCurrencies.contains(resolvedCurrency) ? 0 : 2)
          : '',
    );
    _customDaysCtrl = TextEditingController(
      text: (e?.customCycleDays ?? 30).toString(),
    );
    _paymentMethodCtrl = TextEditingController(
      text: e?.paymentMethod ?? '默认支付',
    );
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _tagsCtrl = TextEditingController(text: (e?.tags ?? []).join(', '));
    _familyMembersCtrl =
        TextEditingController(text: (e?.familyMembers ?? []).join(', '));

    _category =
        e?.category ?? prefillBrand?.category ?? BrandPresets.categories.first;
    _currency = resolvedCurrency;
    _billingCycle = e?.billingCycle ?? prefillBrand?.defaultCycle ?? BillingCycle.monthly;
    _startDate = e?.startDate ?? today;
    _nextDateManuallyEdited = e != null;
    _nextBillingDate = e?.nextBillingDate ??
        Subscription.computeNextBillingDate(
          startDate: _startDate,
          billingCycle: _billingCycle,
          customCycleDays: int.tryParse(_customDaysCtrl.text.trim()) ?? 30,
          referenceNow: today,
        );
    _customDaysCtrl.addListener(_onCustomDaysChanged);
    _isTrial = e?.isTrial ?? false;
    _trialEndDate = e?.trialEndDate ?? today.add(const Duration(days: 7));
    _status = e?.status ?? SubscriptionStatus.active;
    _autoRenew = e?.autoRenew ?? true;
    _reminderDays = List<int>.from(e?.reminderDaysList ?? store.defaultReminderDays);
    _reminderHour = e?.reminderHour ?? store.defaultReminderHour;
    _reminderMinute = e?.reminderMinute ?? store.defaultReminderMinute;
    _cardSkinId = e?.cardSkinId ?? prefillBrand?.skinId ?? 'alabaster';
    _brandKey = e?.brandKey ?? widget.initialBrandKey ?? '';
    _walletId = e?.walletId;

    _isFamilyShare = e?.isFamilyShare ?? widget.initialIsFamilyShare;
    _familyTotalSeats = (e != null && e.familyTotalSeats >= 2)
        ? e.familyTotalSeats
        : (widget.initialFamilySeats != null && widget.initialFamilySeats! >= 2
            ? widget.initialFamilySeats!
            : BrandPresets.defaultFamilySeatsForKey(_brandKey));
    _familyMySeats = (e?.familyMySeats ?? 1).clamp(1, _familyTotalSeats);
  }

  void _onCustomDaysChanged() {
    if (!mounted || _billingCycle != BillingCycle.customDays) return;
    setState(_recalculateNextBillingDate);
  }

  void _recalculateNextBillingDate() {
    final customDays = int.tryParse(_customDaysCtrl.text.trim()) ?? 30;
    _nextBillingDate = Subscription.computeNextBillingDate(
      startDate: _startDate,
      billingCycle: _billingCycle,
      customCycleDays: customDays,
    );
    _nextDateManuallyEdited = false;
  }

  @override
  void dispose() {
    _customDaysCtrl.removeListener(_onCustomDaysChanged);
    _presetSearchCtrl.dispose();
    _nameCtrl.dispose();
    _planCtrl.dispose();
    _amountCtrl.dispose();
    _customDaysCtrl.dispose();
    _paymentMethodCtrl.dispose();
    _notesCtrl.dispose();
    _tagsCtrl.dispose();
    _familyMembersCtrl.dispose();
    super.dispose();
  }

  void _applyPreset(BrandPreset preset) {
    setState(() {
      _nameCtrl.text = preset.name;
      _planCtrl.text = preset.defaultPlan;
      _amountCtrl.text = preset.defaultAmount.toStringAsFixed(2);
      _currency = preset.defaultCurrency;
      _category = preset.category;
      _billingCycle = preset.defaultCycle;
      _cardSkinId = preset.skinId;
      _brandKey = preset.key;
      if (preset.supportsFamily) {
        _familyTotalSeats = preset.defaultFamilySeats;
        if (_familyMySeats > _familyTotalSeats) {
          _familyMySeats = 1;
        }
      } else if (!isEditing) {
        _isFamilyShare = false;
        _familyMySeats = 1;
      }
      _nameError = null;
      _amountError = null;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      _startDate = today;
      _recalculateNextBillingDate();
    });
  }

  Future<void> _pickDate({required bool isNextBilling, bool isTrialEnd = false}) async {
    final initial = isTrialEnd
        ? (_trialEndDate ?? DateTime.now().add(const Duration(days: 7)))
        : isNextBilling
            ? _nextBillingDate
            : _startDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2015),
      lastDate: DateTime(2040),
    );
    if (picked != null) {
      setState(() {
        if (isTrialEnd) {
          _trialEndDate = picked;
        } else if (isNextBilling) {
          _nextBillingDate = picked;
          _nextDateManuallyEdited = true;
        } else {
          _startDate = picked;
          _recalculateNextBillingDate();
        }
      });
    }
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _reminderHour, minute: _reminderMinute),
    );
    if (picked != null) {
      setState(() {
        _reminderHour = picked.hour;
        _reminderMinute = picked.minute;
      });
    }
  }

  Future<void> _pickCategorySheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF141416) : const Color(0xFFF2F2F7),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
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
                    const SizedBox(width: 32),
                    Expanded(
                      child: Center(
                        child: Text(
                          AppL10n.of(context)
                              .t('选择订阅分类', '選擇訂閱分類', 'Select Category'),
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700),
                        ),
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
                Flexible(
                  child: Material(
                    color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22)),
                    clipBehavior: Clip.antiAlias,
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: BrandPresets.categories.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 0.5, indent: 20),
                      itemBuilder: (_, idx) {
                        final cat = BrandPresets.categories[idx];
                        final selected = cat == _category;
                        return InkWell(
                          onTap: () {
                            setState(() => _category = cat);
                            Navigator.pop(ctx);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 13),
                            color: selected
                                ? AppTheme.iosBlue
                                    .withValues(alpha: isDark ? 0.16 : 0.08)
                                : Colors.transparent,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    AppL10n.of(context).category(cat),
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                                if (selected)
                                  const Icon(CupertinoIcons.checkmark_alt,
                                      size: 18, color: AppTheme.iosBlue),
                              ],
                            ),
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
  }

  Future<void> _pickCurrencySheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.7,
          ),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF141416) : const Color(0xFFF2F2F7),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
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
                    const SizedBox(width: 32),
                    Expanded(
                      child: Center(
                        child: Text(
                          AppL10n.of(context)
                              .t('选择结算币种', '選擇結算幣種', 'Select Currency'),
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700),
                        ),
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
                Flexible(
                  child: Material(
                    color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22)),
                    clipBehavior: Clip.antiAlias,
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: CurrencyService.supportedCurrencies.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 0.5, indent: 58),
                      itemBuilder: (_, idx) {
                        final c = CurrencyService.supportedCurrencies[idx];
                        final selected = c.code == _currency;
                        return InkWell(
                          onTap: () {
                            setState(() => _currency = c.code);
                            Navigator.pop(ctx);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 11),
                            color: selected
                                ? AppTheme.iosBlue
                                    .withValues(alpha: isDark ? 0.16 : 0.08)
                                : Colors.transparent,
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppTheme.iosBlue
                                        : (isDark
                                            ? const Color(0xFF2C2C2E)
                                            : const Color(0xFFF2F2F7)),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    c.symbol,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: selected ? Colors.white : null,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    '${c.code} · ${AppL10n.of(context).currencyName(c.code)}',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                                if (selected)
                                  const Icon(CupertinoIcons.checkmark_alt,
                                      size: 18, color: AppTheme.iosBlue),
                              ],
                            ),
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
  }

  Future<void> _pickWalletSheet(AppStore store) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF141416) : const Color(0xFFF2F2F7),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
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
                    const SizedBox(width: 32),
                    Expanded(
                      child: Center(
                        child: Text(
                          AppL10n.of(context)
                              .t('关联预存钱包', '關聯預存錢包', 'Prepaid Wallet'),
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700),
                        ),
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
                Material(
                  color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22)),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        title: Text(AppL10n.of(context)
                            .t('不关联预存钱包', '不關聯預存錢包', 'None')),
                        trailing: _walletId == null
                            ? const Icon(CupertinoIcons.checkmark_alt,
                                color: AppTheme.iosBlue)
                            : null,
                        onTap: () {
                          setState(() => _walletId = null);
                          Navigator.pop(ctx);
                        },
                      ),
                      ...store.wallets.map((w) {
                        final selected = _walletId == w.id;
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Divider(height: 0.5, indent: 20),
                            ListTile(
                              title: Text(w.name),
                              subtitle: Text(
                                '${AppL10n.of(context).t('余额', '餘額', 'Balance')} ${CurrencyService.format(w.balance, w.currency)}',
                              ),
                              trailing: selected
                                  ? const Icon(CupertinoIcons.checkmark_alt,
                                      color: AppTheme.iosBlue)
                                  : null,
                              onTap: () {
                                setState(() => _walletId = w.id);
                                Navigator.pop(ctx);
                              },
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _save() async {
    final l10n = AppL10n.of(context);
    final trimmedName = _nameCtrl.text.trim();
    final parsedAmount = double.tryParse(_amountCtrl.text.trim());
    setState(() {
      _nameError = trimmedName.isEmpty
          ? l10n.t('请输入订阅名称', '請輸入訂閱名稱', 'Please enter a name')
          : null;
      _amountError = (parsedAmount == null || parsedAmount < 0)
          ? l10n.t('请输入有效金额', '請輸入有效金額', 'Enter a valid amount')
          : null;
    });
    if (_nameError != null || _amountError != null) return;

    final store = context.read<AppStore>();
    final customDays = int.tryParse(_customDaysCtrl.text.trim()) ?? 30;
    final tags = _tagsCtrl.text
        .split(RegExp(r'[,，]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final familyMembers = _familyMembersCtrl.text
        .split(RegExp(r'[,，、]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final sub = Subscription(
      id: widget.existing?.id ?? const Uuid().v4(),
      name: trimmedName,
      planName: _planCtrl.text.trim(),
      category: _category,
      amount: parsedAmount!,
      currency: _currency,
      billingCycle: _billingCycle,
      customCycleDays: customDays <= 0 ? 30 : customDays,
      startDate: _startDate,
      nextBillingDate: _nextBillingDate,
      isTrial: _isTrial,
      trialEndDate: _isTrial ? _trialEndDate : null,
      status: _status,
      autoRenew: _autoRenew,
      autoRecordTime:
          '${_reminderHour.toString().padLeft(2, '0')}:${_reminderMinute.toString().padLeft(2, '0')}',
      reminderDaysList: _reminderDays.isEmpty ? [1] : _reminderDays,
      reminderHour: _reminderHour,
      reminderMinute: _reminderMinute,
      cardSkinId: _cardSkinId,
      brandKey: _brandKey,
      walletId: _walletId,
      paymentMethod: _paymentMethodCtrl.text.trim().isEmpty
          ? l10n.t('默认支付', '預設支付', 'Default')
          : _paymentMethodCtrl.text.trim(),
      tags: tags,
      notes: _notesCtrl.text.trim(),
      sortOrder: widget.existing?.sortOrder ?? store.subscriptions.length,
      isFamilyShare: _isFamilyShare,
      familyTotalSeats: _isFamilyShare ? _familyTotalSeats : 1,
      familyMySeats:
          _isFamilyShare ? _familyMySeats.clamp(1, _familyTotalSeats) : 1,
      familyMembers: _isFamilyShare ? familyMembers : const [],
    );

    await store.addOrUpdateSubscription(sub);
    if (mounted) {
      Navigator.of(context).pop(sub);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final l10n = AppL10n.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final skin = AppTheme.getSkin(_cardSkinId);
    final parsedAmt = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final effectivePreviewAmt = _isFamilyShare && _familyTotalSeats >= 2
        ? parsedAmt * (_familyMySeats.clamp(1, _familyTotalSeats) / _familyTotalSeats)
        : parsedAmt;
    final currInfo = CurrencyService.infoFor(_currency);
    final supportsFamily = BrandPresets.supportsFamilyKey(_brandKey);
    final showExpandedFamily = supportsFamily || _isFamilyShare;
    final selectedWalletName = _walletId == null
        ? '不关联'
        : store.wallets
                .where((w) => w.id == _walletId)
                .map((w) => w.name)
                .firstOrNull ??
            '不关联';

    final filteredPresets = BrandPresets.all.where((p) {
      if (_presetCategory != '全部' && p.category != _presetCategory) {
        return false;
      }
      if (_presetFilter.isEmpty) return true;
      final q = _presetFilter.toLowerCase();
      return p.name.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
    }).toList();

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
          isEditing
              ? l10n.t('编辑订阅', '編輯訂閱', 'Edit Subscription')
              : l10n.t('添加订阅', '新增訂閱', 'Add Subscription'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: GestureDetector(
                onTap: _save,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppTheme.iosBlue,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    l10n.t('保存', '儲存', 'Save'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 42),
        children: [
          // Live Card Preview
          Container(
            height: 162,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: skin.gradient,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: skin.borderColor),
              boxShadow: AppTheme.softShadow(isDark),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: BrandBadge(
                    brandKey: _brandKey,
                    name: _nameCtrl.text.isEmpty ? 'C' : _nameCtrl.text,
                    size: 64,
                    color: skin.textColor,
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
                            _nameCtrl.text.isEmpty
                                ? l10n.t('订阅名称预览', '訂閱名稱預覽', 'Subscription Name')
                                : _nameCtrl.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: skin.textColor,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: skin.textColor.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _billingCycle == BillingCycle.lifetime
                                ? l10n.t('买断', '買斷', 'Once')
                                : l10n.cycle(_billingCycle),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: skin.textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _planCtrl.text.isEmpty
                          ? l10n.category(_category)
                          : '${_planCtrl.text} · ${l10n.category(_category)}',
                      style: TextStyle(fontSize: 12.5, color: skin.subTextColor),
                    ),
                    const Spacer(),
                    Text(
                      CurrencyService.format(effectivePreviewAmt, _currency),
                      style: TextStyle(
                        fontSize: 29,
                        fontWeight: FontWeight.w800,
                        color: skin.textColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _billingCycle == BillingCycle.lifetime
                                ? l10n.t('永久买断', '永久買斷', 'Lifetime')
                                : '${l10n.t('下次扣费', '下次扣費', 'Next')} ${l10n.formatShortDate(_nextBillingDate)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: skin.subTextColor),
                          ),
                        ),
                        if (_isFamilyShare && _familyTotalSeats >= 2)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: skin.badgeBgColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              l10n.familyBadge(_familyMySeats, _familyTotalSeats),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: skin.badgeTextColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (!isEditing) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    l10n.t('热门服务模板', '熱門服務範本', 'Templates'),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                const Spacer(),
                Container(
                  width: 158,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: TextField(
                    controller: _presetSearchCtrl,
                    onChanged: (v) => setState(() => _presetFilter = v),
                    style: const TextStyle(fontSize: 12.5),
                    decoration: InputDecoration(
                      hintText: l10n.t('搜索模板...', '搜尋範本...', 'Search...'),
                      prefixIcon: const Icon(CupertinoIcons.search, size: 14),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 7),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 32,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: ['全部', ...BrandPresets.categories].map((cat) {
                  final active = _presetCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () => setState(() => _presetCategory = cat),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: active
                              ? (isDark ? Colors.white : const Color(0xFF111315))
                              : Theme.of(context).cardColor,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          l10n.category(cat),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                            color: active
                                ? (isDark ? Colors.black : Colors.white)
                                : null,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 92,
              child: GridView.builder(
                scrollDirection: Axis.horizontal,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.30,
                ),
                itemCount: filteredPresets.length,
                itemBuilder: (context, idx) {
                  final preset = filteredPresets[idx];
                  final selected = _brandKey == preset.key;
                  return GestureDetector(
                    onTap: () => _applyPreset(preset),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppTheme.iosBlue.withValues(alpha: 0.14)
                            : Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? AppTheme.iosBlue
                              : Theme.of(context).dividerColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          BrandBadge(
                            brandKey: preset.key,
                            name: preset.name,
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              preset.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],

          const SizedBox(height: 20),

          // ---- 基础信息 (iOS Inset-Grouped Form) ----
          _iosGroup(
            context,
            title: l10n.t('基础信息', '基礎資訊', 'Basic Info'),
            children: [
              _iosInputRow(
                context,
                label: l10n.t('名称', '名稱', 'Name'),
                requiredDot: true,
                controller: _nameCtrl,
                hintText: 'ChatGPT Pro / Spotify',
                errorText: _nameError,
                fontWeight: FontWeight.w700,
                onChanged: (_) {
                  setState(() {
                    if (_nameError != null && _nameCtrl.text.trim().isNotEmpty) {
                      _nameError = null;
                    }
                  });
                },
              ),
              _iosDivider(),
              _iosInputRow(
                context,
                label: l10n.t('套餐规格', '方案規格', 'Plan'),
                controller: _planCtrl,
                hintText: l10n.t('如 Pro / 家庭组 / 200GB', '如 Pro / 家庭組 / 200GB', 'e.g. Pro / Family / 200GB'),
                onChanged: (_) => setState(() {}),
              ),
              _iosDivider(),
              _iosTapRow(
                context,
                label: l10n.t('所属分类', '所屬分類', 'Category'),
                trailing: _iosPillBadge(
                  context,
                  text: l10n.category(_category),
                  icon: CupertinoIcons.chevron_up_chevron_down,
                ),
                onTap: _pickCategorySheet,
              ),
              _iosDivider(),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.t('扣费金额', '扣費金額', 'Amount'),
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '*',
                              style: TextStyle(
                                color: AppTheme.dangerColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _amountCtrl,
                            textAlign: TextAlign.right,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            onChanged: (_) {
                              setState(() {
                                if (_amountError != null) _amountError = null;
                              });
                            },
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                            decoration: const InputDecoration(
                              hintText: '0.00',
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: _pickCurrencySheet,
                          child: _iosPillBadge(
                            context,
                            text: '${currInfo.code} ${currInfo.symbol}',
                            icon: CupertinoIcons.chevron_down,
                            highlighted: true,
                          ),
                        ),
                      ],
                    ),
                    if (_amountError != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        _amountError!,
                        style: const TextStyle(
                          color: AppTheme.dangerColor,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // ---- 周期与扣费日 ----
          _iosGroup(
            context,
            title: l10n.t('周期与扣费日', '週期與扣費日', 'Billing Cycle'),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: BillingCycle.values.map((c) {
                    final selected = _billingCycle == c;
                    return _iosSelectablePill(
                      context,
                      label: l10n.cycle(c),
                      selected: selected,
                      onTap: () => setState(() {
                        _billingCycle = c;
                        _recalculateNextBillingDate();
                      }),
                    );
                  }).toList(),
                ),
              ),
              if (_billingCycle == BillingCycle.customDays) ...[
                _iosDivider(),
                _iosInputRow(
                  context,
                  label: l10n.t('自定义天数', '自訂天數', 'Custom Days'),
                  controller: _customDaysCtrl,
                  hintText: '30',
                  keyboardType: TextInputType.number,
                  suffixText: l10n.t('天', '天', 'd'),
                ),
              ],
              _iosDivider(),
              _iosTapRow(
                context,
                label: l10n.t('首次订阅日', '首次訂閱日', 'Start Date'),
                trailing: _iosPillBadge(context,
                    text: l10n.formatFullDate(_startDate)),
                onTap: () => _pickDate(isNextBilling: false),
              ),
              if (_billingCycle != BillingCycle.lifetime) ...[
                _iosDivider(),
                InkWell(
                  onTap: () => _pickDate(isNextBilling: true),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.t('下次扣费日', '下次扣費日', 'Next Billing'),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              if (!_nextDateManuallyEdited)
                                Text(
                                  l10n.t(
                                    '已按「${l10n.cycle(_billingCycle)}」自动推算',
                                    '已按「${l10n.cycle(_billingCycle)}」自動推算',
                                    'Auto-calculated (${l10n.cycle(_billingCycle)})',
                                  ),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.grey.shade600,
                                  ),
                                )
                              else
                                GestureDetector(
                                  onTap: () => setState(_recalculateNextBillingDate),
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.iosBlue.withValues(
                                          alpha: isDark ? 0.2 : 0.1,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        l10n.t(
                                          '按周期重算',
                                          '按週期重算',
                                          'Recalculate by cycle',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.iosBlue,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _iosPillBadge(
                          context,
                          text: l10n.formatFullDate(_nextBillingDate),
                          highlighted: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              _iosDivider(),
              _iosSwitchRow(
                label: l10n.t('开启自动续费', '開啟自動續費', 'Auto-Renew'),
                value: _autoRenew,
                onChanged: (v) => setState(() => _autoRenew = v),
              ),
              _iosDivider(),
              _iosSwitchRow(
                label: l10n.t('处于免费试用期 (Trial)', '處於免費試用期 (Trial)', 'Free Trial'),
                value: _isTrial,
                onChanged: (v) => setState(() => _isTrial = v),
              ),
              if (_isTrial) ...[
                _iosDivider(),
                _iosTapRow(
                  context,
                  label: l10n.t('试用结束日', '試用結束日', 'Trial Ends'),
                  trailing: _iosPillBadge(
                    context,
                    text: _trialEndDate != null
                        ? l10n.formatFullDate(_trialEndDate!)
                        : l10n.t('选择日期', '選擇日期', 'Select Date'),
                  ),
                  onTap: () => _pickDate(isNextBilling: false, isTrialEnd: true),
                ),
              ],
            ],
          ),

          const SizedBox(height: 18),

          // ---- 家庭组 / 拼车 AA 分摊 (Smart Adaptive Section) ----
          _buildFamilyShareSection(
            context,
            l10n: l10n,
            isDark: isDark,
            supportsFamily: supportsFamily,
            showExpandedFamily: showExpandedFamily,
            rawAmount: parsedAmt,
            effectiveAmount: effectivePreviewAmt,
          ),

          const SizedBox(height: 18),

          // ---- 多时点提醒与状态 ----
          _iosGroup(
            context,
            title: l10n.t('多时点提醒与状态', '多時點提醒與狀態', 'Alerts & Status'),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.t('扣费前提醒（免费多选）', '扣費前提醒（免費多選）', 'Pre-billing Reminders'),
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final entry in {
                          0: l10n.t('当天', '當天', 'Same day'),
                          1: l10n.t('提前1天', '提前1天', '1d before'),
                          3: l10n.t('提前3天', '提前3天', '3d before'),
                          7: l10n.t('提前7天', '提前7天', '7d before'),
                        }.entries)
                          _iosSelectablePill(
                            context,
                            label: entry.value,
                            selected: _reminderDays.contains(entry.key),
                            onTap: () {
                              setState(() {
                                if (_reminderDays.contains(entry.key)) {
                                  _reminderDays.remove(entry.key);
                                } else {
                                  _reminderDays.add(entry.key);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              _iosDivider(),
              _iosTapRow(
                context,
                label: l10n.t('提醒时间', '提醒時間', 'Reminder Time'),
                trailing: _iosPillBadge(
                  context,
                  text:
                      '${_reminderHour.toString().padLeft(2, '0')}:${_reminderMinute.toString().padLeft(2, '0')}',
                  highlighted: true,
                ),
                onTap: _pickReminderTime,
              ),
              _iosDivider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.t('订阅状态', '訂閱狀態', 'Status'),
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: SubscriptionStatus.values.map((s) {
                        return _iosSelectablePill(
                          context,
                          label: l10n.statusLabel(s),
                          selected: _status == s,
                          onTap: () => setState(() => _status = s),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // ---- 卡面皮肤 ----
          _iosGroup(
            context,
            title: l10n.t('卡面皮肤（10 款免费任选）', '卡面外觀（10 款免費任選）', 'Card Skin (10 Free)'),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: AppTheme.cardSkins.map((s) {
                    final selected = s.id == _cardSkinId;
                    return GestureDetector(
                      onTap: () => setState(() => _cardSkinId = s.id),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 52,
                            height: 36,
                            decoration: BoxDecoration(
                              gradient: s.gradient,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: selected
                                    ? AppTheme.iosBlue
                                    : s.borderColor,
                                width: selected ? 2.4 : 1,
                              ),
                              boxShadow: [
                                if (selected)
                                  BoxShadow(
                                    color:
                                        AppTheme.iosBlue.withValues(alpha: 0.25),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                              ],
                            ),
                            child: selected
                                ? Icon(CupertinoIcons.checkmark_alt,
                                    size: 17, color: s.textColor)
                                : null,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            s.name,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // ---- 预存钱包、标签与备注 ----
          _iosGroup(
            context,
            title: l10n.t('预存钱包与备注', '預存錢包與備註', 'Wallet & Notes'),
            children: [
              if (store.wallets.isNotEmpty) ...[
                _iosTapRow(
                  context,
                  label: l10n.t('关联预存钱包', '關聯預存錢包', 'Prepaid Wallet'),
                  trailing: _iosPillBadge(
                    context,
                    text: _walletId == null
                        ? l10n.t('不关联', '不關聯', 'None')
                        : selectedWalletName,
                    icon: CupertinoIcons.chevron_up_chevron_down,
                  ),
                  onTap: () => _pickWalletSheet(store),
                ),
                _iosDivider(),
              ],
              _iosInputRow(
                context,
                label: l10n.t('付款方式', '付款方式', 'Payment Method'),
                controller: _paymentMethodCtrl,
                hintText: l10n.t('支付宝 / 微信 / Visa', '支付寶 / 微信 / Visa', 'Alipay / Apple Pay / Visa'),
              ),
              _iosDivider(),
              _iosInputRow(
                context,
                label: l10n.t('自定义标签', '自訂標籤', 'Tags'),
                controller: _tagsCtrl,
                hintText: l10n.t('逗号分隔，如：高频, 可合租', '逗號分隔，如：高頻, 可合租', 'Comma-separated'),
              ),
              _iosDivider(),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: TextField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 14.5),
                  decoration: InputDecoration(
                    hintText: l10n.t(
                      '添加备注（账号邮箱、退订方式等）',
                      '新增備註（帳號信箱、退訂方式等）',
                      'Notes (account email, cancel instructions...)',
                    ),
                    hintStyle: TextStyle(
                        fontSize: 13.5, color: Colors.grey.shade500),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                backgroundColor: isDark ? Colors.white : const Color(0xFF111315),
                foregroundColor: isDark ? Colors.black : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: Text(
                isEditing
                    ? l10n.t('保存修改', '儲存修改', 'Save Changes')
                    : l10n.t('保存到卡包', '儲存到卡包', 'Save to Wallet'),
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iosGroup(
    BuildContext context, {
    required String title,
    required List<Widget> children,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 10, bottom: 7),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade600,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: AppTheme.softShadow(isDark),
          ),
          child: Material(
            color: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: Theme.of(context).dividerColor, width: 0.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(children: children),
          ),
        ),
      ],
    );
  }

  Widget _iosDivider() => const Divider(height: 0.5, indent: 16);

  Widget _iosInputRow(
    BuildContext context, {
    required String label,
    required TextEditingController controller,
    String? hintText,
    String? errorText,
    String? suffixText,
    bool requiredDot = false,
    FontWeight fontWeight = FontWeight.w500,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                  if (requiredDot) ...[
                    const SizedBox(width: 3),
                    const Text(
                      '*',
                      style: TextStyle(
                        color: AppTheme.dangerColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: TextField(
                  controller: controller,
                  textAlign: TextAlign.right,
                  keyboardType: keyboardType,
                  onChanged: onChanged,
                  style: TextStyle(fontSize: 15.5, fontWeight: fontWeight),
                  decoration: InputDecoration(
                    hintText: hintText,
                    hintStyle: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w400,
                      color: Colors.grey.shade400,
                    ),
                    suffixText: suffixText,
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ],
          ),
          if (errorText != null) ...[
            const SizedBox(height: 4),
            Text(
              errorText,
              style: const TextStyle(
                color: AppTheme.dangerColor,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _iosTapRow(
    BuildContext context, {
    required String label,
    required Widget trailing,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
            ),
            const Spacer(),
            trailing,
          ],
        ),
      ),
    );
  }

  Widget _iosSwitchRow({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
              ),
            ),
            CupertinoSwitch(
              activeTrackColor: AppTheme.iosGreen,
              value: value,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }

  Widget _iosPillBadge(
    BuildContext context, {
    required String text,
    IconData? icon,
    bool highlighted = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = highlighted
        ? AppTheme.iosBlue.withValues(alpha: isDark ? 0.22 : 0.11)
        : (isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7));
    final fgColor = highlighted
        ? AppTheme.iosBlue
        : (isDark ? Colors.white : const Color(0xFF1C1C1E));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: fgColor,
            ),
          ),
          if (icon != null) ...[
            const SizedBox(width: 4),
            Icon(icon, size: 13, color: fgColor),
          ],
        ],
      ),
    );
  }

  Widget _iosSelectablePill(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? Colors.white : const Color(0xFF111315))
              : (isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? (isDark ? Colors.black : Colors.white)
                : (isDark ? Colors.white70 : const Color(0xFF3C3C43)),
          ),
        ),
      ),
    );
  }

  Widget _buildFamilyShareSection(
    BuildContext context, {
    required AppL10n l10n,
    required bool isDark,
    required bool supportsFamily,
    required bool showExpandedFamily,
    required double rawAmount,
    required double effectiveAmount,
  }) {
    if (!showExpandedFamily) {
      return _iosGroup(
        context,
        title: l10n.t('家庭组 / 拼车 AA', '家庭組 / 拼車 AA', 'Family / Group AA'),
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _isFamilyShare = true;
                if (_familyTotalSeats < 2) _familyTotalSeats = 2;
                _familyMySeats = 1;
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  Icon(
                    CupertinoIcons.person_2,
                    size: 18,
                    color: Colors.grey.shade500,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.t(
                        '该服务暂无官方家庭组 · 如需多人拼车 AA 可点此开启',
                        '該服務暫無官方家庭組 · 如需多人拼車 AA 可點此開啟',
                        'No official family plan · Tap to enable custom AA split',
                      ),
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _iosPillBadge(
                    context,
                    text: l10n.t('开启', '開啟', 'Enable'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final perSeatAmount =
        _familyTotalSeats > 0 ? rawAmount / _familyTotalSeats : rawAmount;

    return _iosGroup(
      context,
      title: l10n.t('家庭组 / 拼车 AA 分摊', '家庭組 / 拼車 AA 分攤', 'Family / Group AA Split'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            l10n.t('启用拼车 AA 分摊', '啟用拼車 AA 分攤', 'Split Cost (AA)'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: (supportsFamily
                                    ? AppTheme.iosGreen
                                    : AppTheme.iosBlue)
                                .withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            supportsFamily
                                ? l10n.t('支持家庭组', '支援家庭組', 'Family Plan')
                                : l10n.t('自定义拼车', '自訂拼車', 'Custom Split'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: supportsFamily
                                  ? AppTheme.iosGreen
                                  : AppTheme.iosBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.t(
                        '账单统计、卡面与提醒均按你实际承担的份数计算',
                        '帳單統計、卡面與提醒均按你實際承擔的份數計算',
                        'Totals, cards & alerts reflect only your share',
                      ),
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              CupertinoSwitch(
                activeTrackColor: AppTheme.iosGreen,
                value: _isFamilyShare,
                onChanged: (v) {
                  setState(() {
                    _isFamilyShare = v;
                    if (v && _familyTotalSeats < 2) {
                      _familyTotalSeats =
                          BrandPresets.defaultFamilySeatsForKey(_brandKey);
                    }
                    _familyMySeats = _familyMySeats.clamp(1, _familyTotalSeats);
                  });
                },
              ),
            ],
          ),
        ),
        if (_isFamilyShare) ...[
          _iosDivider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.t('总车位人数', '總車位人數', 'Total Group Seats'),
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [2, 3, 4, 5, 6, 8].map((seats) {
                    return _iosSelectablePill(
                      context,
                      label: l10n.isEn ? '$seats seats' : '$seats 人车',
                      selected: _familyTotalSeats == seats,
                      onTap: () {
                        setState(() {
                          _familyTotalSeats = seats;
                          if (_familyMySeats > seats) {
                            _familyMySeats = seats;
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      l10n.t('我占份数', '我佔份數', 'My Seats'),
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w500),
                    ),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _familyMySeats > 1
                          ? () => setState(() => _familyMySeats--)
                          : null,
                      icon: const Icon(CupertinoIcons.minus_circle, size: 22),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '$_familyMySeats / $_familyTotalSeats',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _familyMySeats < _familyTotalSeats
                          ? () => setState(() => _familyMySeats++)
                          : null,
                      icon: const Icon(CupertinoIcons.plus_circle, size: 22),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.iosGreen
                        .withValues(alpha: isDark ? 0.14 : 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.t('我的 AA 实付', '我的 AA 實付', 'My AA Share'),
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              CurrencyService.format(effectiveAmount, _currency),
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.iosGreen,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${l10n.t('原总价', '原總價', 'Total')} ${CurrencyService.format(rawAmount, _currency)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${l10n.t('人均', '人均', 'Per seat')} ${CurrencyService.format(perSeatAmount, _currency)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _iosDivider(),
          _iosInputRow(
            context,
            label: l10n.t('车友备注', '車友備註', 'Members'),
            controller: _familyMembersCtrl,
            hintText: l10n.t('如：我, 小明, 小红', '如：我, 小明, 小紅', 'e.g. Me, Alex, Sam'),
          ),
        ],
      ],
    );
  }
}
