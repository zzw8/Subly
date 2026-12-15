import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_l10n.dart';
import '../providers/app_store.dart';
import '../services/update_service.dart';
import '../theme/app_theme.dart';
import 'liquid_glass.dart';

Future<void> showUpdateSheet(
  BuildContext context,
  AppReleaseInfo release,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _UpdateBottomSheet(release: release),
  );
}

class _UpdateBottomSheet extends StatefulWidget {
  final AppReleaseInfo release;

  const _UpdateBottomSheet({required this.release});

  @override
  State<_UpdateBottomSheet> createState() => _UpdateBottomSheetState();
}

class _UpdateBottomSheetState extends State<_UpdateBottomSheet> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final updater = UpdateService.instance;

    return AnimatedBuilder(
      animation: updater,
      builder: (context, _) {
        final r = widget.release;
        final downloading = updater.isDownloading;
        final pendingPath = updater.pendingInstallFilePath;
        final needsPerm = updater.needsInstallPermission;
        final err = updater.lastError;
        final progressValue =
            (updater.downloadPercent.clamp(0, 100)) / 100.0;
        final rxMb =
            (updater.downloadedBytes / (1024 * 1024)).toStringAsFixed(1);
        final totBytes = updater.totalBytes > 0
            ? updater.totalBytes
            : r.fileSizeBytes;
        final totMb = totBytes > 0
            ? (totBytes / (1024 * 1024)).toStringAsFixed(1)
            : '--';

        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF141416) : const Color(0xFFF2F2F7),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 26),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        'assets/icons/app_icon.png',
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppTheme.iosBlue,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            CupertinoIcons.arrow_down_circle_fill,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.t(
                              '发现新版本 v${r.versionName}',
                              '發現新版本 v${r.versionName}',
                              'Update Available · v${r.versionName}',
                            ),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            l10n.t(
                              '当前 v${updater.currentVersionName} → 最新 v${r.versionName} · ${r.formattedSize}',
                              '目前 v${updater.currentVersionName} → 最新 v${r.versionName} · ${r.formattedSize}',
                              'v${updater.currentVersionName} → v${r.versionName} · ${r.formattedSize}',
                            ),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    LiquidGlassCircle(
                      size: 32,
                      onTap: () => Navigator.of(context).pop(),
                      child: const Icon(CupertinoIcons.xmark, size: 15),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                LiquidGlassContainer(
                  borderRadius: 20,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.t('更新内容', '更新內容', "What's New"),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        r.changelogFor(l10n),
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.55,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.88)
                              : const Color(0xFF1F2328),
                        ),
                      ),
                    ],
                  ),
                ),
                if (downloading) ...[
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.t('正在下载安装包...', '正在下載安裝包...', 'Downloading APK...'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${updater.downloadPercent}% · $rxMb / $totMb MB',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progressValue > 0 ? progressValue : null,
                      minHeight: 7,
                      backgroundColor: Colors.grey.withValues(alpha: 0.2),
                      valueColor:
                          const AlwaysStoppedAnimation<Color>(AppTheme.iosBlue),
                    ),
                  ),
                ],
                if (needsPerm && pendingPath != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF9500).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFFFF9500).withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      l10n.t(
                        '安装包已校验完成。请在系统设置中允许「订记」安装应用后，点击下方「继续安装」即可直接完成更新。',
                        '安裝包已校驗完成。請在系統設定中允許「訂記」安裝應用程式後，點擊下方「繼續安裝」。',
                        'APK verified. Allow unknown app installs in Settings, then tap Continue Install below.',
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
                if (err != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.dangerColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      err,
                      style: const TextStyle(
                        color: AppTheme.dangerColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFF34C759).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        CupertinoIcons.shield_lefthalf_fill,
                        size: 16,
                        color: Color(0xFF28A745),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.t(
                            '覆盖安装将保留全部本地订阅与设置，安装前已自动生成安全快照',
                            '覆蓋安裝將保留全部本地訂閱與設定，安裝前已自動生成安全快照',
                            'In-place update preserves all local data · Auto-backup saved before install',
                          ),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF1F7A34),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: downloading
                        ? null
                        : () async {
                            if (pendingPath != null && needsPerm) {
                              await updater.retryPendingInstall();
                            } else {
                              try {
                                await context
                                    .read<AppStore>()
                                    .saveAutoSafetyBackup(tag: 'pre_update');
                              } catch (_) {}
                              await updater.downloadAndInstall(r);
                            }
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          isDark ? Colors.white : const Color(0xFF111315),
                      foregroundColor: isDark ? Colors.black : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      downloading
                          ? l10n.t('下载中...', '下載中...', 'Downloading...')
                          : (pendingPath != null && needsPerm)
                              ? l10n.t('继续安装已下载的安装包', '繼續安裝已下載的安裝包',
                                  'Continue Install')
                              : l10n.t('立即下载并安装', '立即下載並安裝',
                                  'Download & Install'),
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () {
                        updater.openExternalDownload(r.fallbackUrl);
                      },
                      child: Text(
                        l10n.t('用浏览器下载', '用瀏覽器下載', 'Browser Download'),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        await updater.skipVersion(r.versionCode);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      child: Text(
                        l10n.t('忽略此版本', '忽略此版本', 'Skip Version'),
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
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
}
