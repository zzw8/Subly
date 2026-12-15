import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_l10n.dart';
import '../providers/app_store.dart';
import '../services/backup_file_service.dart';
import '../services/currency_service.dart';
import '../services/home_widget_service.dart';
import '../services/notification_service.dart';
import '../services/update_service.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/tactile_press.dart';
import '../widgets/update_dialog.dart';
import 'price_monitor_screen.dart';
import 'wallets_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final l10n = AppL10n.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 118),
        children: [
          Text(
            l10n.t('设置', '設定', 'Settings'),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            l10n.t(
              '订记 Subly · 全部 Pro 能力永久免费',
              '訂記 Subly · 全部 Pro 能力永久免費',
              'Subly · All Pro features free forever',
            ),
            style: TextStyle(
              fontSize: 13,
              color: isDark
                  ? AppTheme.textSecondaryDark
                  : AppTheme.textSecondaryLight,
            ),
          ),

          const SizedBox(height: 16),

          // Free Forever Brand Banner with bespoke Subly App Icon
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.heroDarkStart, AppTheme.heroDarkEnd],
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: AppTheme.softShadow(isDark),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset(
                    'assets/icons/app_icon.png',
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppTheme.limeAccent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
                        color: Color(0xFF111315),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.t('订记 Pro 已永久免费解锁', '訂記 Pro 已永久免費解鎖',
                            'Subly Pro · Unlocked Forever'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l10n.t(
                          '无广告 · 无追踪 · 本地存储 · 全功能开放',
                          '無廣告 · 無追蹤 · 本地儲存 · 全功能開放',
                          'Ad-free · Zero tracking · Local SQLite · Unlimited',
                        ),
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          _groupCard(
            context,
            title: l10n.t('外观、语言与显示', '外觀、語言與顯示', 'Appearance & Display'),
            children: [
              ListTile(
                leading: _iosBadge(
                    CupertinoIcons.paintbrush_fill, const Color(0xFF007AFF)),
                title: Text(l10n.t('主题外观', '主題外觀', 'Appearance')),
                subtitle: Text(_themeLabel(store.themeMode, l10n)),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
                onTap: () => _pickTheme(context, store, l10n),
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading: _iosBadge(
                    CupertinoIcons.globe, const Color(0xFF0A84FF)),
                title: Text(l10n.t('应用语言', '應用程式語言', 'Language')),
                subtitle: Text(l10n.languageName(store.appLanguage)),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
                onTap: () => _pickLanguage(context, store, l10n),
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading: _iosBadge(CupertinoIcons.square_grid_2x2_fill,
                    const Color(0xFF30B0C7)),
                title: Text(l10n.t('安卓桌面小组件', 'Android 桌面小工具', 'Home Widgets')),
                subtitle: Text(l10n.t(
                  '3 款液态玻璃桌面卡片 · 一键添加到桌面',
                  '3 款液態玻璃桌面小工具 · 一鍵新增到桌面',
                  '3 Liquid Glass widget sizes · Pin to home screen',
                )),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
                onTap: () => _showWidgetGallery(context, store, l10n),
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading: _iosBadge(CupertinoIcons.money_dollar_circle_fill,
                    const Color(0xFF34C759)),
                title: Text(l10n.t('主显示币种', '主顯示幣種', 'Primary Currency')),
                subtitle: Text(
                  '${store.primaryCurrency} (${l10n.currencyName(store.primaryCurrency)})',
                ),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
                onTap: () => _pickCurrency(context, store, l10n),
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading: _iosBadge(
                    CupertinoIcons.arrow_2_circlepath, const Color(0xFF5856D6)),
                title: Text(l10n.t('官方实时汇率', '官方即時匯率', 'Live Exchange Rates')),
                subtitle: Text(
                  '${store.ratesSource} · ${CurrencyService.supportedCurrencies.length} ${l10n.t('种货币', '種貨幣', 'currencies')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
                onTap: () => _showRatesDialog(context, store),
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading: _iosBadge(
                    CupertinoIcons.eye_slash_fill, const Color(0xFF636366)),
                title: Text(l10n.t('隐私遮挡模式', '隱私遮罩模式', 'Privacy Mask')),
                subtitle: Text(l10n.t(
                  '隐藏金额与敏感订阅名称',
                  '隱藏金額與敏感訂閱名稱',
                  'Mask amounts and subscription names',
                )),
                trailing: CupertinoSwitch(
                  activeTrackColor: AppTheme.iosGreen,
                  value: store.privacyMode,
                  onChanged: (_) => store.togglePrivacyMode(),
                ),
                onTap: store.togglePrivacyMode,
              ),
            ],
          ),

          const SizedBox(height: 14),

          _groupCard(
            context,
            title: l10n.t('财务、钱包与提醒', '財務、錢包與提醒', 'Finance, Wallets & Alerts'),
            children: [
              ListTile(
                leading: _iosBadge(
                    CupertinoIcons.creditcard_fill, const Color(0xFFFF9500)),
                title: Text(l10n.t('多预存钱包管理', '多預存錢包管理', 'Prepaid Wallets')),
                subtitle: Text(l10n.t(
                  '已创建 ${store.wallets.length} 个预存钱包',
                  '已建立 ${store.wallets.length} 個預存錢包',
                  '${store.wallets.length} prepaid wallets',
                )),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
                onTap: () {
                  Navigator.of(context).push(
                    CupertinoPageRoute(builder: (_) => const WalletsScreen()),
                  );
                },
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading: _iosBadge(
                    CupertinoIcons.chart_pie_fill, const Color(0xFFAF52DE)),
                title: Text(l10n.t('月度订阅预算', '月度訂閱預算', 'Monthly Budget')),
                subtitle: Text(
                  store.monthlyBudget == null
                      ? l10n.t('未设置', '未設定', 'Not set')
                      : store.fmt(store.monthlyBudget!),
                ),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
                onTap: () => _editBudget(context, store, l10n),
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading: _iosBadge(
                    CupertinoIcons.graph_square_fill, const Color(0xFF34C759)),
                title: Text(l10n.t('价格监控与跨区比价', '價格監控與跨區比價', 'Price Watch & Regions')),
                subtitle: Text(l10n.t(
                  '官网实时抓取 · 历史日期查价 · 15 大低价区',
                  '官網即時抓取 · 歷史日期查價 · 15 大低價區',
                  'Live web prices · Historical lookup · 15 low-price regions',
                )),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
                onTap: () {
                  Navigator.of(context).push(
                    CupertinoPageRoute(
                        builder: (_) => const PriceMonitorScreen()),
                  );
                },
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading:
                    _iosBadge(CupertinoIcons.bell_fill, const Color(0xFFFF3B30)),
                title: Text(l10n.t('默认提醒时间', '預設提醒時間', 'Default Reminder Time')),
                subtitle: Text(
                  '${store.defaultReminderHour.toString().padLeft(2, '0')}:${store.defaultReminderMinute.toString().padLeft(2, '0')} · ${l10n.t('提前', '提前', 'Before')} ${store.defaultReminderDays.join(', ')} ${l10n.t('天', '天', 'd')}',
                ),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
                onTap: () => _editDefaultReminderTime(context, store),
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading: _iosBadge(
                    CupertinoIcons.paperplane_fill, const Color(0xFF007AFF)),
                title: Text(l10n.t('发送测试续费通知', '發送測試續費通知', 'Test Notification')),
                subtitle: Text(l10n.t(
                  '验证 Android 本地通知权限与提醒通道',
                  '驗證 Android 本地通知權限與提醒通道',
                  'Verify Android local notification channel',
                )),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
                onTap: () async {
                  final ok =
                      await NotificationService.instance.sendTestNotification();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? l10n.t('测试通知已发送，请查看系统通知栏',
                                  '測試通知已發送，請查看系統通知列', 'Test notification sent')
                              : l10n.t(
                                  '当前为桌面/Web 预览环境，打包安装 Android APK 后可体验系统通知',
                                  '目前為桌面/Web 預覽環境，安裝 Android APK 後可體驗系統通知',
                                  'Web preview mode — install Android APK to test system notifications',
                                ),
                        ),
                      ),
                    );
                  }
                },
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading: _iosBadge(
                    CupertinoIcons.sparkles, const Color(0xFF111315)),
                title: Text(l10n.t('体验续费灵动胶囊', '體驗續費靈動膠囊',
                    'Preview Renewal Dynamic Island')),
                subtitle: Text(l10n.t(
                  '续费当天在灵动岛/实时胶囊同屏展示全部待续费应用图标',
                  '續費當天在靈動島/即時膠囊同屏展示全部待續費應用圖示',
                  'Shows all due app icons together in a Live Updates capsule on renewal day',
                )),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
                onTap: () async {
                  final notifications = NotificationService.instance;
                  if (notifications.supportsOverlaySettings &&
                      !await notifications.canDrawOverlays()) {
                    if (!context.mounted) return;
                    final grant = await showDialog<bool>(
                      context: context,
                      builder: (dialog) => AlertDialog(
                        title: Text(l10n.t('开启顶部胶囊', '開啟頂部膠囊', 'Enable top capsule')),
                        content: Text(l10n.t(
                          '允许订记显示在其他应用上层，即可在屏幕顶部查看续费应用和金额。也可以仅预览通知。',
                          '允許訂記顯示在其他應用程式上層，即可在螢幕頂部查看續費項目和金額。也可以僅預覽通知。',
                          'Allow Subly to display over other apps to see renewals and amounts at the top of your screen.',
                        )),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialog, false),
                            child: Text(l10n.t('仅预览通知', '僅預覽通知', 'Notification only')),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(dialog, true),
                            child: Text(l10n.t('去授权', '前往授權', 'Open settings')),
                          ),
                        ],
                      ),
                    );
                    if (grant == null) return;
                    if (grant) await notifications.requestOverlayPermission();
                  }
                  if (!context.mounted) return;
                  final ok = await notifications.sendTestLiveIsland(
                    store.subscriptions,
                    primaryCurrency: store.primaryCurrency,
                    exchangeRates: store.exchangeRates,
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? l10n.t(
                                  '已发送灵动胶囊通知，请在系统灵动岛或通知栏查看多应用图标展示',
                                  '已發送靈動膠囊通知，請在系統靈動島或通知列查看多應用圖示展示',
                                  'Dynamic Island capsule sent — check your status bar / shade',
                                )
                              : l10n.t(
                                  '当前为桌面/Web 预览环境，打包安装 Android APK 后可体验灵动胶囊',
                                  '目前為桌面/Web 預覽環境，安裝 Android APK 後可體驗靈動膠囊',
                                  'Web preview mode — install Android APK to preview Live Island',
                                ),
                        ),
                      ),
                    );
                  }
                },
              ),
            ],
          ),

          const SizedBox(height: 14),

          _groupCard(
            context,
            title: l10n.t('数据备份与管理', '資料備份與管理', 'Backup & Data'),
            children: [
              ListTile(
                leading:
                    _iosBadge(CupertinoIcons.share_up, const Color(0xFF007AFF)),
                title: Text(l10n.t('导出 JSON 备份', '匯出 JSON 備份', 'Export JSON Backup')),
                subtitle: Text(l10n.t(
                  '导出 .json 备份文件或复制完整备份原文',
                  '匯出 .json 備份檔或複製完整備份原文',
                  'Save .json file or copy full backup',
                )),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
                onTap: () => _exportBackup(context, store, l10n),
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading: _iosBadge(CupertinoIcons.arrow_down_doc_fill,
                    const Color(0xFF34C759)),
                title: Text(l10n.t('从 JSON 恢复数据', '從 JSON 恢復資料', 'Restore from JSON')),
                subtitle: Text(l10n.t(
                  '支持选择 .json 文件或从剪贴板一键恢复',
                  '支援選擇 .json 檔案或從剪貼簿一鍵恢復',
                  'Pick .json file or paste JSON backup',
                )),
                trailing: const Icon(CupertinoIcons.chevron_forward, size: 16),
                onTap: () => _importBackup(context, store, l10n),
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading: _iosBadge(
                    CupertinoIcons.arrow_clockwise, const Color(0xFFFF9500)),
                title: Text(l10n.t('恢复内置示例数据', '恢復內建範例資料', 'Reset Sample Data')),
                subtitle: Text(l10n.t(
                  '重新载入示例订阅与预存钱包',
                  '重新載入範例訂閱與預存錢包',
                  'Reload sample subscriptions and wallets',
                )),
                onTap: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(l10n.t(
                        '确认恢复示例数据',
                        '確認恢復範例資料',
                        'Restore Sample Data?',
                      )),
                      content: Text(l10n.t(
                        '此操作将用内置示例订阅与钱包覆盖当前全部记录，建议先导出备份。确定继续吗？',
                        '此操作將使用內建範例訂閱與錢包覆蓋目前全部記錄，建議先匯出備份。確定繼續嗎？',
                        'This overwrites your current subscriptions and wallets with sample items. Export a backup first if needed.',
                      )),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: Text(l10n.t('取消', '取消', 'Cancel')),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text(l10n.t('确认恢复', '確認恢復', 'Reset')),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await store.resetWithSampleData();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(l10n.t(
                              '已恢复示例数据', '已恢復範例資料', 'Sample data restored')),
                        ),
                      );
                    }
                  }
                },
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading:
                    _iosBadge(CupertinoIcons.trash_fill, AppTheme.dangerColor),
                title: Text(
                  l10n.t('清空全部数据', '清空全部資料', 'Clear All Data'),
                  style: const TextStyle(color: AppTheme.dangerColor),
                ),
                onTap: () => _confirmClearAll(context, store, l10n),
              ),
            ],
          ),

          const SizedBox(height: 14),

          _groupCard(
            context,
            title: l10n.t('关于订记 Subly', '關於訂記 Subly', 'About Subly'),
            children: [
              AnimatedBuilder(
                animation: UpdateService.instance,
                builder: (context, _) {
                  final updater = UpdateService.instance;
                  final release = updater.availableRelease;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: _iosBadge(CupertinoIcons.info_circle_fill,
                            const Color(0xFF007AFF)),
                        title: Text(l10n.t(
                          '版本 v${updater.currentVersionName} · 订记 Subly',
                          '版本 v${updater.currentVersionName} · 訂記 Subly',
                          'Version v${updater.currentVersionName} · Subly',
                        )),
                        subtitle: Text(l10n.t(
                          '本地 SQLite / 隐私零上传 / 100% 免费',
                          '本地 SQLite / 隱私零上傳 / 100% 免費',
                          'Local SQLite / Zero upload / 100% Free',
                        )),
                      ),
                      const Divider(height: 0.5, indent: 58),
                      ListTile(
                        leading: _iosBadge(CupertinoIcons.arrow_down_circle_fill,
                            const Color(0xFF34C759)),
                        title: Text(l10n.t('检查更新', '檢查更新', 'Check for Updates')),
                        subtitle: Text(
                          updater.isChecking
                              ? l10n.t('正在检查最新版本...', '正在檢查最新版本...',
                                  'Checking...')
                              : release != null
                                  ? l10n.t(
                                      '发现新版本 v${release.versionName} · 点击查看并更新',
                                      '發現新版本 v${release.versionName} · 點擊查看並更新',
                                      'v${release.versionName} available · Tap to update',
                                    )
                                  : l10n.t(
                                      '自动获取官方新版与变更日志',
                                      '自動取得官方新版與變更日誌',
                                      'Fetch latest release & changelog',
                                    ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (release != null)
                              Container(
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.dangerColor,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'NEW',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            updater.isChecking
                                ? const CupertinoActivityIndicator()
                                : const Icon(CupertinoIcons.chevron_forward,
                                    size: 16),
                          ],
                        ),
                        onTap: updater.isChecking
                            ? null
                            : () async {
                                final found =
                                    await updater.checkForUpdate(manual: true);
                                if (!context.mounted) return;
                                if (found != null) {
                                  await showUpdateSheet(context, found);
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        updater.lastError ??
                                            l10n.t(
                                              '当前已是最新版本 v${updater.currentVersionName}',
                                              '目前已是最新版本 v${updater.currentVersionName}',
                                              'Already up to date (v${updater.currentVersionName})',
                                            ),
                                      ),
                                    ),
                                  );
                                }
                              },
                      ),
                    ],
                  );
                },
              ),
              const Divider(height: 0.5, indent: 58),
              ListTile(
                leading:
                    _iosBadge(CupertinoIcons.sparkles, const Color(0xFFAF52DE)),
                title: Text(l10n.t('核心特性一览', '核心特性一覽', 'Highlights')),
                subtitle: Text(l10n.t(
                  '3D 液态玻璃卡包 · 家庭组拼车 AA 分摊 · Cloudflare Worker 历史查价 · 26 国官方汇率 · 3 款 Android 桌面小组件 · 三语适配',
                  '3D 液態玻璃卡包 · 家庭組拼車 AA 分攤 · Cloudflare Worker 歷史查價 · 26 國官方匯率 · 3 款 Android 桌面小工具 · 三語適配',
                  '3D Liquid Glass cards · Family AA split · CF Worker price history · 26 official FX rates · 3 Android widgets · Trilingual UI',
                )),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _iosBadge(IconData icon, Color color) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 17, color: Colors.white),
    );
  }

  Widget _groupCard(
    BuildContext context, {
    required String title,
    required List<Widget> children,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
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

  String _themeLabel(ThemeMode m, AppL10n l10n) {
    switch (m) {
      case ThemeMode.system:
        return l10n.t('跟随系统', '跟隨系統', 'Follow System');
      case ThemeMode.light:
        return l10n.t('浅色纯净', '淺色純淨', 'Light Porcelain');
      case ThemeMode.dark:
        return l10n.t('深色曜石', '深色曜石', 'Dark Obsidian');
    }
  }

  Future<void> _pickLanguage(
      BuildContext context, AppStore store, AppL10n l10n) async {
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
                          l10n.t('应用语言', '應用程式語言', 'App Language'),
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
                      for (int i = 0; i < AppLanguage.values.length; i++) ...[
                        if (i > 0) const Divider(height: 0.5, indent: 16),
                        InkWell(
                          onTap: () async {
                            await store.setAppLanguage(AppLanguage.values[i]);
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            color: store.appLanguage == AppLanguage.values[i]
                                ? AppTheme.iosBlue
                                    .withValues(alpha: isDark ? 0.16 : 0.08)
                                : Colors.transparent,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    l10n.languageName(AppLanguage.values[i]),
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: store.appLanguage ==
                                              AppLanguage.values[i]
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                                if (store.appLanguage == AppLanguage.values[i])
                                  const Icon(CupertinoIcons.checkmark_alt,
                                      size: 18, color: AppTheme.iosBlue),
                              ],
                            ),
                          ),
                        ),
                      ],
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

  Future<void> _showWidgetGallery(
      BuildContext context, AppStore store, AppL10n l10n) async {
    final payload = HomeWidgetService.buildPayload(store, l10n);
    final upcoming =
        (payload['upcomingItems'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>();

    Future<void> handlePin(BuildContext sheetCtx, String type) async {
      final supported = await HomeWidgetService.isPinSupported();
      final requested = supported ? await HomeWidgetService.requestPinWidget(type) : false;
      if (!context.mounted) return;
      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            requested
                ? l10n.t('已在系统桌面弹出小组件添加确认', '已在系統桌面彈出小工具新增確認',
                    'System widget pin prompt opened')
                : l10n.t(
                    '请长按手机桌面空白处 -> 小组件 -> 搜索「订记」拖放添加',
                    '請長按手機桌面空白處 -> 小工具 -> 搜尋「訂記」拖放新增',
                    'Long-press Android home screen -> Widgets -> Search "Subly"',
                  ),
          ),
        ),
      );
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final glassStart = isDark ? const Color(0xFF1D2129) : const Color(0xFFF7FAFF);
        final glassEnd = isDark ? const Color(0xFF13161C) : const Color(0xFFEDF3FC);
        final stroke = isDark ? const Color(0xFF303744) : const Color(0xFFDDE6F3);
        final trayBg = isDark ? const Color(0xFF242934) : const Color(0xFFEBF1FA);
        final pillBg = isDark ? const Color(0xFF1F3352) : const Color(0xFFE4EEFF);
        final pillText = isDark ? const Color(0xFF64B5FF) : const Color(0xFF0066D6);
        final textPrimary = isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0F172A);
        final textSecondary = isDark ? const Color(0xFFA6B0C2) : const Color(0xFF5B6576);

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.85,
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
                          l10n.t('安卓液态玻璃桌面小组件', 'Android 液態玻璃桌面小工具',
                              'Liquid Glass Widgets'),
                          style: const TextStyle(
                              fontSize: 16.5, fontWeight: FontWeight.w700),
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
                const SizedBox(height: 6),
                Text(
                  l10n.t(
                    '随系统深浅色自适应 · 实时显示折算月均账单、下次扣费与 AA 徽章',
                    '隨系統深淺色自適應 · 即時顯示換算月均帳單、下次扣費與 AA 徽章',
                    'Auto light/dark glass · Live monthly spend, due countdown & AA badges',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. 4x1 Capsule Strip Preview
                        _widgetSectionHeader(
                          l10n.t('4×1 下次扣费胶囊', '4×1 下次扣費膠囊', '4×1 Next-Due Capsule'),
                          l10n.t('添加到桌面', '新增到桌面', 'Pin'),
                          () => handlePin(ctx, 'strip'),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [glassStart, glassEnd],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: stroke),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(7),
                                child: Image.asset('assets/icons/app_icon.png',
                                    width: 24, height: 24,
                                    errorBuilder: (_, __, ___) =>
                                        const Icon(CupertinoIcons.creditcard)),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          '${payload['nextLabel']}',
                                          style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: textSecondary),
                                        ),
                                        if ('${payload['nextAaLabel']}'.isNotEmpty) ...[
                                          const SizedBox(width: 5),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 5, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: AppTheme.iosGreen
                                                  .withValues(alpha: 0.15),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              '${payload['nextAaLabel']}',
                                              style: const TextStyle(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppTheme.iosGreen),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    Text(
                                      '${payload['nextName']}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: textPrimary),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        '${payload['nextPrice']}',
                                        style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: textPrimary),
                                      ),
                                      if ('${payload['nextDue']}'.isNotEmpty) ...[
                                        const SizedBox(width: 5),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: pillBg,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            '${payload['nextDue']}',
                                            style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: pillText),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  Text(
                                    '${payload['monthlyTitle']} ${payload['monthlyAmount']}',
                                    style: TextStyle(
                                        fontSize: 10, color: textSecondary),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // 2. 2x2 Compact Card Preview
                        _widgetSectionHeader(
                          l10n.t('2×2 月度账单卡', '2×2 月度帳單卡', '2×2 Monthly Spend'),
                          l10n.t('添加到桌面', '新增到桌面', 'Pin'),
                          () => handlePin(ctx, 'compact'),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: 178,
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [glassStart, glassEnd],
                              ),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: stroke),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: Image.asset(
                                          'assets/icons/app_icon.png',
                                          width: 18,
                                          height: 18,
                                          errorBuilder: (_, __, ___) =>
                                              const SizedBox.shrink()),
                                    ),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        '${payload['monthlyTitle']}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: textSecondary),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: pillBg,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${payload['countPill']}',
                                        style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: pillText),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 18),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${payload['monthlyAmount']}',
                                    style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: textPrimary),
                                  ),
                                ),
                                Text(
                                  '${payload['dailyText']}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 10.5, color: textSecondary),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: trayBg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: stroke),
                                  ),
                                  child: Text(
                                    '${payload['nextLine']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: textPrimary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // 3. 4x2 Upcoming Dashboard Preview
                        _widgetSectionHeader(
                          l10n.t('4×2 续费倒计时看板', '4×2 續費倒數看板', '4×2 Upcoming Bills'),
                          l10n.t('添加到桌面', '新增到桌面', 'Pin'),
                          () => handlePin(ctx, 'medium'),
                        ),
                        Container(
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [glassStart, glassEnd],
                            ),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: stroke),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 10,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(6),
                                          child: Image.asset(
                                              'assets/icons/app_icon.png',
                                              width: 18,
                                              height: 18,
                                              errorBuilder: (_, __, ___) =>
                                                  const SizedBox.shrink()),
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            '${payload['monthlyTitle']}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: textSecondary),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '${payload['monthlyAmount']}',
                                        style: TextStyle(
                                            fontSize: 21,
                                            fontWeight: FontWeight.w800,
                                            color: textPrimary),
                                      ),
                                    ),
                                    Text(
                                      '${payload['dailyText']}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 10.5, color: textSecondary),
                                    ),
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: pillBg,
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: Text(
                                        '${payload['countPill']}',
                                        style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: pillText),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 14,
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: trayBg,
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(color: stroke),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${payload['upcomingHeader']}',
                                        style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: textSecondary),
                                      ),
                                      const SizedBox(height: 6),
                                      if (upcoming.isEmpty)
                                        Text(
                                          '${payload['emptyHint']}',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: textSecondary),
                                        )
                                      else
                                        ...upcoming.map((row) {
                                          final urgent = row['isUrgent'] == true;
                                          return Padding(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 3),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    '${row['name']}',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: textPrimary),
                                                  ),
                                                ),
                                                if ('${row['aaLabel']}'.isNotEmpty) ...[
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    'AA',
                                                    style: const TextStyle(
                                                        fontSize: 9,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color:
                                                            AppTheme.iosGreen),
                                                  ),
                                                ],
                                                const SizedBox(width: 5),
                                                Text(
                                                  '${row['due']}',
                                                  style: TextStyle(
                                                      fontSize: 9.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: urgent
                                                          ? AppTheme.dangerColor
                                                          : textSecondary),
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  '${row['price']}',
                                                  style: TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: textPrimary),
                                                ),
                                              ],
                                            ),
                                          );
                                        }),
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
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _widgetSectionHeader(
      String title, String actionLabel, VoidCallback onAction) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          GestureDetector(
            onTap: onAction,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.iosBlue.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.iosBlue,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickTheme(
      BuildContext context, AppStore store, AppL10n l10n) async {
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
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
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
                          l10n.t('主题外观', '主題外觀', 'Appearance'),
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
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _themeOptionCard(
                        ctx,
                        mode: ThemeMode.system,
                        label: _themeLabel(ThemeMode.system, l10n),
                        selected: store.themeMode == ThemeMode.system,
                        onTap: () async {
                          await store.setThemeMode(ThemeMode.system);
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _themeOptionCard(
                        ctx,
                        mode: ThemeMode.light,
                        label: _themeLabel(ThemeMode.light, l10n),
                        selected: store.themeMode == ThemeMode.light,
                        onTap: () async {
                          await store.setThemeMode(ThemeMode.light);
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _themeOptionCard(
                        ctx,
                        mode: ThemeMode.dark,
                        label: _themeLabel(ThemeMode.dark, l10n),
                        selected: store.themeMode == ThemeMode.dark,
                        onTap: () async {
                          await store.setThemeMode(ThemeMode.dark);
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _themeOptionCard(
    BuildContext context, {
    required ThemeMode mode,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TactilePress(
      pressedScale: 0.94,
      useLightImpact: true,
      onTap: onTap,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 112,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected
                    ? AppTheme.iosBlue
                    : (isDark
                        ? const Color(0xFF2C2C2E)
                        : const Color(0xFFE5E5EA)),
                width: selected ? 2.2 : 1,
              ),
              boxShadow: [
                if (selected)
                  BoxShadow(
                    color: AppTheme.iosBlue.withValues(alpha: 0.22),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  if (mode == ThemeMode.system)
                    Row(
                      children: [
                        Expanded(child: _miniPhonePreview(false)),
                        Expanded(child: _miniPhonePreview(true)),
                      ],
                    )
                  else
                    _miniPhonePreview(mode == ThemeMode.dark),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: selected
                            ? AppTheme.iosBlue
                            : Colors.black.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.9),
                          width: 1.5,
                        ),
                      ),
                      child: selected
                          ? const Icon(CupertinoIcons.checkmark_alt,
                              size: 13, color: Colors.white)
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppTheme.iosBlue : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniPhonePreview(bool dark) {
    final bg = dark ? const Color(0xFF121316) : const Color(0xFFF2F2F7);
    final card = dark ? const Color(0xFF24262B) : Colors.white;
    final bar = dark ? const Color(0xFF3A3D45) : const Color(0xFFE5E5EA);
    return Container(
      color: bg,
      padding: const EdgeInsets.all(9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 7,
            width: 26,
            decoration: BoxDecoration(
              color: bar,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 7),
          Container(
            height: 30,
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: 22,
            decoration: BoxDecoration(
              color: const Color(0xFF007AFF).withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(7),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickCurrency(
      BuildContext context, AppStore store, AppL10n l10n) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.72,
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
                          l10n.t('主显示币种', '主顯示幣種', 'Primary Currency'),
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
                      borderRadius: BorderRadius.circular(22),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: CurrencyService.supportedCurrencies.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 0.5, indent: 58),
                      itemBuilder: (_, idx) {
                        final c = CurrencyService.supportedCurrencies[idx];
                        final selected = c.code == store.primaryCurrency;
                        return InkWell(
                          onTap: () async {
                            await store.setPrimaryCurrency(c.code);
                            if (ctx.mounted) Navigator.pop(ctx);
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
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        c.code,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        l10n.currencyName(c.code),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (c.isLowPriceRegion) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppTheme.iosBlue
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      l10n.t('低价区', '低價區', 'Low'),
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.iosBlue,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                if (selected)
                                  const Icon(
                                    CupertinoIcons.checkmark_alt,
                                    size: 18,
                                    color: AppTheme.iosBlue,
                                  ),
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

  Future<void> _showRatesDialog(BuildContext context, AppStore store) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Consumer<AppStore>(
          builder: (ctx, liveStore, _) {
            final l10n = AppL10n.of(ctx);
            final isDark = Theme.of(ctx).brightness == Brightness.dark;
            final common = CurrencyService.supportedCurrencies
                .where((c) => c.code != 'CNY' && !c.isLowPriceRegion)
                .toList();
            final lowPrice = CurrencyService.supportedCurrencies
                .where((c) => c.isLowPriceRegion)
                .toList();
            final updatedStr = liveStore.ratesUpdatedAt != null
                ? '${liveStore.ratesUpdatedAt!.month}/${liveStore.ratesUpdatedAt!.day} ${liveStore.ratesUpdatedAt!.hour.toString().padLeft(2, '0')}:${liveStore.ratesUpdatedAt!.minute.toString().padLeft(2, '0')}'
                : l10n.t('尚未同步', '尚未同步', 'Not synced');

            Widget buildRateRow(CurrencyInfo c) {
              final rate = liveStore.exchangeRates[c.code] ?? c.rateToCny;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: Text('1 ${c.code} · ${l10n.currencyName(c.code)}'),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF2C2C2E)
                            : const Color(0xFFF2F2F7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '≈ ¥${rate.toStringAsFixed(4)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                    onTap: () async {
                      final ctrl = TextEditingController(text: rate.toString());
                      final newVal = await showDialog<double>(
                        context: ctx,
                        builder: (dCtx) => AlertDialog(
                          title: Text(
                              '${l10n.t('修改', '修改', 'Edit')} ${c.code} ${l10n.t('汇率', '匯率', 'Rate')}'),
                          content: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF2C2C2E)
                                  : const Color(0xFFF2F2F7),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: TextField(
                              controller: ctrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: InputDecoration(
                                hintText: l10n.t(
                                    '1 单位外币等于多少 CNY',
                                    '1 單位外幣等於多少 CNY',
                                    'Value of 1 unit in CNY'),
                                border: InputBorder.none,
                                isDense: true,
                              ),
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dCtx),
                              child: Text(l10n.t('取消', '取消', 'Cancel')),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                  backgroundColor: AppTheme.iosBlue),
                              onPressed: () => Navigator.pop(
                                  dCtx, double.tryParse(ctrl.text.trim())),
                              child: Text(l10n.t('保存', '儲存', 'Save')),
                            ),
                          ],
                        ),
                      );
                      if (newVal != null && newVal > 0) {
                        await liveStore.updateExchangeRate(c.code, newVal);
                      }
                    },
                  ),
                  const Divider(height: 0.5, indent: 16),
                ],
              );
            }

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.80,
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF141416) : const Color(0xFFF2F2F7),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () async {
                            await liveStore.resetExchangeRates();
                          },
                          child: Text(l10n.t('重置', '重設', 'Reset')),
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              l10n.t('官方实时汇率（CNY）', '官方即時匯率（CNY）',
                                  'Live FX Rates (CNY)'),
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700),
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
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  liveStore.ratesSource,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  '${l10n.t('最近同步', '最近同步', 'Updated')}: $updatedStr',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade500),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: liveStore.isSyncingRates
                                ? null
                                : () async {
                                    final ok = await liveStore
                                        .syncLiveExchangeRates();
                                    if (ctx.mounted) {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(
                                          content: Text(ok
                                              ? l10n.t(
                                                  '26 国官方汇率已同步',
                                                  '26 國官方匯率已同步',
                                                  '26 official FX rates synced',
                                                )
                                              : l10n.t(
                                                  '网络同步失败，请稍后重试',
                                                  '網路同步失敗，請稍後重試',
                                                  'Sync failed; try again',
                                                )),
                                        ),
                                      );
                                    }
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.iosBlue,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: liveStore.isSyncingRates
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white),
                                  )
                                : const Icon(CupertinoIcons.arrow_2_circlepath,
                                    size: 14),
                            label: Text(
                              l10n.t('立即同步', '立即同步', 'Sync Now'),
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: Material(
                        color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22)),
                        clipBehavior: Clip.antiAlias,
                        child: ListView(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                              child: Text(
                                l10n.t('常用商店货币', '常用商店貨幣', 'Common Currencies'),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ),
                            ...common.map(buildRateRow),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                              child: Text(
                                l10n.t('热门低价区货币（15 国）', '熱門低價區貨幣（15 國）',
                                    'Low-Price Regions (15)'),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.iosBlue,
                                ),
                              ),
                            ),
                            ...lowPrice.map(buildRateRow),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _editBudget(
      BuildContext context, AppStore store, AppL10n l10n) async {
    final ctrl = TextEditingController(
      text: store.monthlyBudget?.toStringAsFixed(0) ?? '',
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.t('设置月度预算', '設定月度預算', 'Monthly Budget'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7),
            borderRadius: BorderRadius.circular(14),
          ),
          child: TextField(
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              hintText: l10n.t(
                '月预算 (${store.primaryCurrency})，留空关闭',
                '月預算 (${store.primaryCurrency})，留空關閉',
                'Budget (${store.primaryCurrency}), blank to clear',
              ),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await store.setMonthlyBudget(null);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(l10n.t('清除', '清除', 'Clear')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.iosBlue),
            onPressed: () async {
              await store.setMonthlyBudget(double.tryParse(ctrl.text.trim()));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(l10n.t('保存', '儲存', 'Save')),
          ),
        ],
      ),
    );
  }

  Future<void> _editDefaultReminderTime(
      BuildContext context, AppStore store) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: store.defaultReminderHour,
        minute: store.defaultReminderMinute,
      ),
    );
    if (picked != null) {
      await store.setDefaultReminder(
        hour: picked.hour,
        minute: picked.minute,
        days: store.defaultReminderDays,
      );
    }
  }

  Future<void> _exportBackup(
      BuildContext context, AppStore store, AppL10n l10n) async {
    final jsonStr = store.exportBackupJson();
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (!context.mounted) return;
    final kb = (jsonStr.length / 1024).toStringAsFixed(1);
    final summary = l10n.t(
      '${store.subscriptions.length} 项订阅 · ${store.payments.length} 条付款 · ${store.wallets.length} 个钱包 · $kb KB',
      '${store.subscriptions.length} 項訂閱 · ${store.payments.length} 筆付款 · ${store.wallets.length} 個錢包 · $kb KB',
      '${store.subscriptions.length} subs · ${store.payments.length} payments · ${store.wallets.length} wallets · $kb KB',
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.t('备份已复制到剪贴板', '備份已複製到剪貼簿', 'Backup Copied')),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                summary,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 200,
                child: SingleChildScrollView(
                  child: SelectableText(
                    jsonStr,
                    style:
                        const TextStyle(fontSize: 11.5, fontFamily: 'monospace'),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (BackupFileService.isFileBackupSupported)
            TextButton.icon(
              onPressed: () async {
                final saved = await BackupFileService.saveJsonFile(jsonStr);
                if (context.mounted && saved) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(l10n.t('已保存 .json 备份文件',
                          '已儲存 .json 備份檔案', 'Saved .json backup file')),
                    ),
                  );
                }
              },
              icon: const Icon(CupertinoIcons.folder_badge_plus, size: 16),
              label: Text(l10n.t('保存为 .json 文件', '儲存為 .json 檔案', 'Save .json')),
            ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.iosBlue),
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.t('完成', '完成', 'Done')),
          ),
        ],
      ),
    );
  }

  Future<void> _importBackup(
      BuildContext context, AppStore store, AppL10n l10n) async {
    final ctrl = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    BackupParsePreview? preview;
    String? inlineError;
    bool isRestoring = false;

    void revalidate(String text, void Function(void Function()) setModalState) {
      final trimmed = text.trim();
      if (trimmed.isEmpty) {
        setModalState(() {
          preview = null;
          inlineError = null;
        });
        return;
      }
      try {
        final parsed = AppStore.parseBackupJson(trimmed);
        setModalState(() {
          preview = parsed;
          inlineError = null;
        });
      } catch (e) {
        setModalState(() {
          preview = null;
          inlineError = l10n.t(
            'JSON 解析失败：$e',
            'JSON 解析失敗：$e',
            'Invalid JSON: $e',
          );
        });
      }
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(l10n.t('恢复 JSON 备份', '恢復 JSON 備份', 'Restore JSON Backup')),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ActionChip(
                      avatar: const Icon(CupertinoIcons.doc_on_clipboard,
                          size: 15),
                      label: Text(
                        l10n.t('从剪贴板粘贴', '從剪貼簿貼上', 'Paste Clipboard'),
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: isRestoring
                          ? null
                          : () async {
                              final data =
                                  await Clipboard.getData(Clipboard.kTextPlain);
                              final txt = data?.text ?? '';
                              ctrl.text = txt;
                              revalidate(txt, setModalState);
                            },
                    ),
                    if (BackupFileService.isFileBackupSupported)
                      ActionChip(
                        avatar: const Icon(CupertinoIcons.folder, size: 15),
                        label: Text(
                          l10n.t('选择 .json 文件', '選擇 .json 檔案', 'Pick .json File'),
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: isRestoring
                            ? null
                            : () async {
                                final fileText =
                                    await BackupFileService.pickJsonFile();
                                if (fileText != null && fileText.isNotEmpty) {
                                  ctrl.text = fileText;
                                  revalidate(fileText, setModalState);
                                }
                              },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF2C2C2E)
                        : const Color(0xFFF2F2F7),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: TextField(
                    controller: ctrl,
                    maxLines: 6,
                    onChanged: (val) => revalidate(val, setModalState),
                    decoration: InputDecoration(
                      hintText: l10n.t(
                        '粘贴导出的订记 JSON 备份，或点击上方读取文件/剪贴板...',
                        '貼上匯出的訂記 JSON 備份，或點選上方讀取檔案/剪貼簿...',
                        'Paste JSON backup or pick a .json file above...',
                      ),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                if (preview != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppTheme.iosGreen.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      l10n.t(
                        '校验通过：${preview!.subscriptions.length} 项订阅 · ${preview!.payments.length} 条付款 · ${preview!.wallets.length} 个钱包',
                        '校驗通過：${preview!.subscriptions.length} 項訂閱 · ${preview!.payments.length} 筆付款 · ${preview!.wallets.length} 個錢包',
                        'Valid backup: ${preview!.subscriptions.length} subs · ${preview!.payments.length} payments · ${preview!.wallets.length} wallets',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.iosGreen,
                      ),
                    ),
                  ),
                ] else if (inlineError != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppTheme.dangerColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      inlineError!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.dangerColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isRestoring ? null : () => Navigator.pop(ctx),
              child: Text(l10n.t('取消', '取消', 'Cancel')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppTheme.iosBlue),
              onPressed: isRestoring
                  ? null
                  : () async {
                      setModalState(() {
                        isRestoring = true;
                        inlineError = null;
                      });
                      try {
                        final count =
                            await store.importBackupJson(ctrl.text.trim());
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(l10n.t(
                                '成功恢复 $count 项订阅记录',
                                '成功恢復 $count 項訂閱記錄',
                                'Restored $count subscriptions',
                              )),
                            ),
                          );
                        }
                      } catch (e) {
                        setModalState(() {
                          isRestoring = false;
                          inlineError = l10n.t(
                            '恢复失败：$e',
                            '恢復失敗：$e',
                            'Restore failed: $e',
                          );
                        });
                      }
                    },
              child: isRestoring
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : Text(l10n.t('恢复', '恢復', 'Restore')),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  Future<void> _confirmClearAll(
      BuildContext context, AppStore store, AppL10n l10n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.t('清空全部数据', '清空全部資料', 'Clear All Data')),
        content: Text(l10n.t(
          '将删除全部订阅、付款记录和预存钱包，且不可撤销。建议先导出备份。',
          '將刪除全部訂閱、付款記錄與預存錢包，且無法復原。建議先匯出備份。',
          'This removes all subscriptions, records, and wallets permanently.',
        )),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.t('取消', '取消', 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.dangerColor),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.t('确认清空', '確認清空', 'Delete All')),
          ),
        ],
      ),
    );
    if (ok == true) {
      await store.clearAllData();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.t('已清空全部数据', '已清空全部資料', 'All data cleared')),
          ),
        );
      }
    }
  }
}
