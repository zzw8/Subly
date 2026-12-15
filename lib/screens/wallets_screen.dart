import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_l10n.dart';
import '../models/wallet.dart';
import '../providers/app_store.dart';
import '../services/currency_service.dart';
import '../theme/app_theme.dart';
import '../widgets/wallet_cover_card.dart';

class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final l10n = AppL10n.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.t('预存钱包', '預存錢包', 'Prepaid Wallets'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        actions: [
          IconButton(
            tooltip: l10n.t('新建钱包', '新建錢包', 'New Wallet'),
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _showWalletEditor(context, l10n),
          ),
        ],
      ),
      body: store.wallets.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.account_balance_wallet_outlined,
                      size: 54, color: Colors.grey),
                  const SizedBox(height: 12),
                  Text(l10n.t('还没有预存钱包', '還沒有預存錢包', 'No Prepaid Wallets'),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(
                      l10n.t('记录礼品卡、平台充值余额，记账时自动扣减',
                          '記錄禮品卡、平台儲值餘額，記帳時自動扣減',
                          'Track gift cards & prepaid balances'),
                      style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => _showWalletEditor(context, l10n),
                    icon: const Icon(Icons.add),
                    label: Text(l10n.t('创建预存钱包', '建立預存錢包', 'Create Wallet')),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
              itemCount: store.wallets.length,
              separatorBuilder: (_, __) => const SizedBox(height: 14),
              itemBuilder: (context, idx) {
                final wallet = store.wallets[idx];
                final linkedSubs = store.subscriptions
                    .where((s) => s.walletId == wallet.id)
                    .toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WalletCoverCard(
                      wallet: wallet,
                      privacyMode: store.privacyMode,
                      linkedCount: linkedSubs.length,
                      onTap: () =>
                          _showWalletEditor(context, l10n, existing: wallet),
                      onTopUp: () => _showTopUpDialog(context, l10n, wallet),
                    ),
                    if (linkedSubs.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: linkedSubs
                              .map(
                                (s) => Chip(
                                  label: Text(
                                    store.privacyMode ? '••••' : s.name,
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
    );
  }

  Future<void> _showTopUpDialog(
      BuildContext context, AppL10n l10n, PrepaidWallet wallet) async {
    final ctrl = TextEditingController();
    final isTopUp = ValueNotifier<bool>(true);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
            '${wallet.name} · ${l10n.t('调整余额', '調整餘額', 'Adjust Balance')}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: isTopUp,
              builder: (_, topUp, __) => SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                      value: true,
                      label: Text(l10n.t('充值 (+)', '儲值 (+)', 'Top Up (+)'))),
                  ButtonSegment(
                      value: false,
                      label: Text(l10n.t('扣减 (-)', '扣減 (-)', 'Deduct (-)'))),
                ],
                selected: {topUp},
                onSelectionChanged: (s) => isTopUp.value = s.first,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: InputDecoration(
                labelText: '${l10n.t('金额', '金額', 'Amount')} (${wallet.currency})',
                hintText: '100.00',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.t('取消', '取消', 'Cancel'))),
          FilledButton(
            onPressed: () async {
              final amt = double.tryParse(ctrl.text.trim()) ?? 0;
              if (amt > 0) {
                final delta = isTopUp.value ? amt : -amt;
                await context.read<AppStore>().topUpWallet(wallet.id, delta);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(l10n.t('确定', '確定', 'Confirm')),
          ),
        ],
      ),
    );
    ctrl.dispose();
    isTopUp.dispose();
  }

  Future<void> _showWalletEditor(BuildContext context, AppL10n l10n,
      {PrepaidWallet? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final balCtrl = TextEditingController(
      text: existing != null ? existing.balance.toStringAsFixed(2) : '0.00',
    );
    String currency = existing?.currency ?? 'CNY';
    String coverId = existing?.coverId ?? AppTheme.walletCovers.first.id;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      existing == null
                          ? l10n.t('新建预存钱包', '新建預存錢包', 'New Prepaid Wallet')
                          : l10n.t('编辑钱包', '編輯錢包', 'Edit Wallet'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    if (existing != null)
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: AppTheme.dangerColor),
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: ctx,
                            builder: (dCtx) => AlertDialog(
                              title: Text(l10n.t(
                                '删除预存钱包',
                                '刪除預存錢包',
                                'Delete Prepaid Wallet',
                              )),
                              content: Text(l10n.t(
                                '确定删除「${existing.name}」吗？关联订阅将自动解除绑定。',
                                '確定刪除「${existing.name}」嗎？關聯訂閱將自動解除綁定。',
                                'Delete "${existing.name}"? Linked subscriptions will be unlinked.',
                              )),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dCtx, false),
                                  child: Text(l10n.t('取消', '取消', 'Cancel')),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppTheme.dangerColor,
                                  ),
                                  onPressed: () => Navigator.pop(dCtx, true),
                                  child: Text(l10n.t('删除', '刪除', 'Delete')),
                                ),
                              ],
                            ),
                          );
                          if (ok == true && ctx.mounted) {
                            await context
                                .read<AppStore>()
                                .deleteWallet(existing.id);
                            if (ctx.mounted) Navigator.pop(ctx);
                          }
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.t('钱包名称', '錢包名稱', 'Wallet Name'),
                    hintText: l10n.t('例如：App Store 礼品卡 / 美区余额',
                        '例如：App Store 禮品卡 / 美區餘額', 'e.g. App Store Gift Card'),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: balCtrl,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                            labelText: l10n.t('当前余额', '目前餘額', 'Balance')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: currency,
                        decoration: InputDecoration(
                            labelText: l10n.t('币种', '幣種', 'Currency')),
                        items: CurrencyService.supportedCurrencies
                            .map((c) => DropdownMenuItem(
                                  value: c.code,
                                  child: Text(c.code),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => currency = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(l10n.t('选择钱包封面', '選擇錢包封面', 'Select Cover'),
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: AppTheme.walletCovers.map((c) {
                    final selected = c.id == coverId;
                    return GestureDetector(
                      onTap: () => setModalState(() => coverId = c.id),
                      child: Container(
                        width: 102,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(
                          gradient: c.gradient,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected ? AppTheme.limeAccent : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: c.textColor,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: () async {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      final bal = double.tryParse(balCtrl.text.trim()) ?? 0.0;
                      final wallet = PrepaidWallet(
                        id: existing?.id ?? const Uuid().v4(),
                        name: name,
                        balance: bal,
                        currency: currency,
                        coverId: coverId,
                        updatedAt: DateTime.now(),
                      );
                      await context.read<AppStore>().upsertWallet(wallet);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Text(l10n.t('保存钱包', '儲存錢包', 'Save Wallet')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    balCtrl.dispose();
  }
}
