import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_l10n.dart';
import '../providers/app_store.dart';
import '../services/backup_file_service.dart';
import '../theme/app_theme.dart';

Future<void> showOnboardingDialog(
  BuildContext context,
  AppStore store,
) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _OnboardingWelcomeDialog(store: store),
  );
}

class _OnboardingWelcomeDialog extends StatefulWidget {
  final AppStore store;

  const _OnboardingWelcomeDialog({required this.store});

  @override
  State<_OnboardingWelcomeDialog> createState() =>
      _OnboardingWelcomeDialogState();
}

class _OnboardingWelcomeDialogState extends State<_OnboardingWelcomeDialog> {
  bool _busy = false;
  bool _restoreMode = false;
  final _jsonCtrl = TextEditingController();
  String? _errorText;
  BackupParsePreview? _preview;

  @override
  void dispose() {
    _jsonCtrl.dispose();
    super.dispose();
  }

  void _validateRaw(String raw, AppL10n l10n) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _preview = null;
        _errorText = null;
      });
      return;
    }
    try {
      final p = AppStore.parseBackupJson(trimmed);
      setState(() {
        _preview = p;
        _errorText = null;
      });
    } catch (e) {
      setState(() {
        _preview = null;
        _errorText = l10n.t(
          'JSON 格式有误或不完整：${e.toString().replaceFirst('FormatException: ', '')}',
          'JSON 格式有誤或不完整：${e.toString().replaceFirst('FormatException: ', '')}',
          'Invalid JSON: ${e.toString().replaceFirst('FormatException: ', '')}',
        );
      });
    }
  }

  Future<void> _pickFile(AppL10n l10n) async {
    try {
      final content = await BackupFileService.pickJsonFile();
      if (content == null || !mounted) return;
      _jsonCtrl.text = content;
      _validateRaw(content, l10n);
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = e.toString());
      }
    }
  }

  Future<void> _pasteClipboard(AppL10n l10n) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (!mounted) return;
    if (text.trim().isEmpty) {
      setState(() {
        _errorText = l10n.t('剪贴板为空', '剪貼簿為空', 'Clipboard is empty');
      });
      return;
    }
    _jsonCtrl.text = text;
    _validateRaw(text, l10n);
  }

  Future<void> _finishWithSample() async {
    if (_busy) return;
    setState(() => _busy = true);
    await widget.store.markOnboardingCompleted();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _finishBlank() async {
    if (_busy) return;
    setState(() => _busy = true);
    await widget.store.clearAllData();
    await widget.store.markOnboardingCompleted();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _confirmRestore(AppL10n l10n) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final count = await widget.store.importBackupJson(_jsonCtrl.text);
      await widget.store.markOnboardingCompleted();
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.t(
              '已恢复 $count 条订阅数据',
              '已恢復 $count 條訂閱資料',
              'Restored $count subscriptions',
            )),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errorText = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        content: SingleChildScrollView(
          child: _restoreMode
              ? _buildRestoreView(l10n, isDark)
              : _buildWelcomeView(l10n, isDark),
        ),
      ),
    );
  }

  Widget _buildWelcomeView(AppL10n l10n, bool isDark) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Image.asset(
            'assets/icons/app_icon.png',
            width: 58,
            height: 58,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: AppTheme.iosBlue,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(CupertinoIcons.layers_alt_fill,
                  color: Colors.white, size: 28),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.t('欢迎使用 订记 Subly', '歡迎使用 訂記 Subly', 'Welcome to Subly'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.t(
            '每一笔订阅，都心中有数 · 永久免费无广告\n请选择初始使用方式：',
            '每一筆訂閱，都心中有數 · 永久免費無廣告\n請選擇初始使用方式：',
            'Every subscription, clear at a glance.\nChoose how you want to start:',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.45,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 16),
        _optionCard(
          isDark: isDark,
          highlighted: true,
          icon: CupertinoIcons.sparkles,
          iconColor: AppTheme.iosBlue,
          title: l10n.t('先逛逛演示数据（推荐）', '先逛逛範例資料（推薦）', 'Explore Demo Data'),
          subtitle: l10n.t(
            '内置 3D 卡片、拼车 AA 与预存钱包示例，随时可一键清空',
            '內建 3D 卡片、拼車 AA 與預存錢包範例，隨時可一鍵清空',
            'Preview cards, Family AA & wallets; clear anytime in Settings',
          ),
          onTap: _busy ? null : _finishWithSample,
        ),
        const SizedBox(height: 10),
        _optionCard(
          isDark: isDark,
          icon: CupertinoIcons.add_circled,
          iconColor: AppTheme.iosGreen,
          title: l10n.t('从空白开始', '從空白開始', 'Start Fresh (Empty)'),
          subtitle: l10n.t(
            '直接清空演示数据，亲手录入自己的第一笔订阅',
            '直接清空範例資料，親手錄入自己的第一筆訂閱',
            'Clear demo items and add your own subscriptions',
          ),
          onTap: _busy ? null : _finishBlank,
        ),
        const SizedBox(height: 10),
        _optionCard(
          isDark: isDark,
          icon: CupertinoIcons.arrow_down_doc_fill,
          iconColor: const Color(0xFFFF9500),
          title: l10n.t('从 JSON 备份恢复', '從 JSON 備份恢復', 'Restore JSON Backup'),
          subtitle: l10n.t(
            '换机迁移？直接导入 .json 备份文件或剪贴板数据',
            '換機遷移？直接匯入 .json 備份檔或剪貼簿資料',
            'Import a .json backup file or paste backup JSON',
          ),
          onTap: _busy ? null : () => setState(() => _restoreMode = true),
        ),
      ],
    );
  }

  Widget _buildRestoreView(AppL10n l10n, bool isDark) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: _busy ? null : () => setState(() => _restoreMode = false),
              icon: const Icon(CupertinoIcons.chevron_left, size: 18),
            ),
            Expanded(
              child: Text(
                l10n.t('从 JSON 恢复数据', '從 JSON 恢復資料', 'Restore JSON Backup'),
                style:
                    const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _pickFile(l10n),
                icon: const Icon(CupertinoIcons.folder_open, size: 16),
                label: Text(l10n.t('选 .json 文件', '選 .json 檔案', 'Pick .json')),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _pasteClipboard(l10n),
                icon: const Icon(CupertinoIcons.doc_on_clipboard, size: 16),
                label: Text(l10n.t('粘贴剪贴板', '貼上剪貼簿', 'Paste')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _jsonCtrl,
          maxLines: 5,
          onChanged: (v) => _validateRaw(v, l10n),
          style: const TextStyle(fontSize: 12),
          decoration: InputDecoration(
            hintText: l10n.t(
              '在此粘贴或加载导出的 JSON 备份内容...',
              '在此貼上或載入匯出的 JSON 備份內容...',
              'Paste or load JSON backup here...',
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        if (_preview != null) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.iosGreen.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              l10n.t(
                '校验通过：${_preview!.subscriptions.length} 条订阅 · ${_preview!.payments.length} 条付款 · ${_preview!.wallets.length} 个钱包',
                '校驗通過：${_preview!.subscriptions.length} 條訂閱 · ${_preview!.payments.length} 條付款 · ${_preview!.wallets.length} 個錢包',
                'Valid: ${_preview!.subscriptions.length} subs, ${_preview!.payments.length} payments, ${_preview!.wallets.length} wallets',
              ),
              style: const TextStyle(
                color: AppTheme.iosGreen,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
        if (_errorText != null) ...[
          const SizedBox(height: 8),
          Text(
            _errorText!,
            style: const TextStyle(
              color: AppTheme.dangerColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: FilledButton(
            onPressed: (_busy || _preview == null)
                ? null
                : () => _confirmRestore(l10n),
            child: Text(l10n.t('确认恢复并进入', '確認恢復並進入', 'Restore & Enter')),
          ),
        ),
      ],
    );
  }

  Widget _optionCard({
    required bool isDark,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    bool highlighted = false,
  }) {
    return Material(
      color: highlighted
          ? AppTheme.iosBlue.withValues(alpha: isDark ? 0.16 : 0.08)
          : (isDark ? const Color(0xFF232528) : const Color(0xFFF6F7FA)),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: highlighted
                  ? AppTheme.iosBlue.withValues(alpha: 0.45)
                  : Colors.grey.withValues(alpha: 0.2),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(CupertinoIcons.chevron_forward, size: 15),
            ],
          ),
        ),
      ),
    );
  }
}
