import 'dart:convert';
import 'package:flutter/foundation.dart'
    show ChangeNotifier, TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_l10n.dart';
import 'http_fetcher.dart';
import 'notification_service.dart';

class AbiApkAsset {
  final List<String> urls;
  final String sha256;
  final int fileSizeBytes;

  const AbiApkAsset({
    required this.urls,
    required this.sha256,
    required this.fileSizeBytes,
  });

  factory AbiApkAsset.fromJson(Map<String, dynamic> json) {
    final mirrors = json['urls'] ?? json['apkUrls'];
    final urls = {
      if (mirrors is List) ...mirrors.whereType<String>().map((s) => s.trim()),
      (json['apkUrl'] ?? json['url'] ?? '').toString().trim(),
    }..remove('');
    final size = json['fileSizeBytes'] ?? json['sizeBytes'];
    return AbiApkAsset(
      urls: urls.toList(),
      sha256: (json['sha256'] ?? '').toString().trim(),
      fileSizeBytes: size is num ? size.toInt() : int.tryParse('$size') ?? 0,
    );
  }
}

class AppReleaseInfo {
  final Map<String, AbiApkAsset> abiApks;
  final List<String> urls;
  final String versionName;
  final int versionCode;
  final String apkUrl;
  final String fallbackUrl;
  final String sha256;
  final int fileSizeBytes;
  final String changelogZhHans;
  final String changelogZhHant;
  final String changelogEn;
  final String publishedAt;

  const AppReleaseInfo({
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    this.abiApks = const {},
    this.urls = const [],
    this.fallbackUrl = 'https://subly.abits.top/',
    this.sha256 = '',
    this.fileSizeBytes = 0,
    this.changelogZhHans = '',
    this.changelogZhHant = '',
    this.changelogEn = '',
    this.publishedAt = '',
  });

  String changelogFor(AppL10n l10n) {
    final text = l10n.t(changelogZhHans, changelogZhHant, changelogEn).trim();
    if (text.isNotEmpty) return text;
    if (changelogZhHans.trim().isNotEmpty) return changelogZhHans.trim();
    if (changelogEn.trim().isNotEmpty) return changelogEn.trim();
    return l10n.t(
      '优化整体体验并修复已知问题',
      '優化整體體驗並修復已知問題',
      'Performance improvements and bug fixes',
    );
  }

  String get formattedSize {
    if (fileSizeBytes <= 0) return '--';
    return '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

class UpdateService extends ChangeNotifier {
  static final UpdateService instance = UpdateService._internal();

  UpdateService._internal() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _channel.setMethodCallHandler(_handleNativeCallback);
    }
  }

  static const MethodChannel _channel =
      MethodChannel('com.cardnest.cardnest/updater');

  static const String manifestUrl = 'https://subly.abits.top/version.json';
  static const String rawManifestUrl =
      'https://raw.githubusercontent.com/zzw8/Subly/main/version.json';
  static const String githubLatestUrl =
      'https://api.github.com/repos/zzw8/Subly/releases/latest';

  static const String _prefsKeyLastCheckMs = 'subly_update_last_check_ms';
  static const String _prefsKeySkippedCode = 'subly_update_skipped_code';
  static const String _prefsKeyNotifiedCode = 'subly_update_notified_code';

  static bool autoCheckEnabled = true;

  String currentVersionName = '1.3.1';
  int currentVersionCode = 7;
  List<String> _supportedAbis = const [];
  Future<void>? _versionLoad;

  AppReleaseInfo? availableRelease;
  bool isChecking = false;
  bool isDownloading = false;
  int downloadPercent = 0;
  int downloadedBytes = 0;
  int totalBytes = 0;
  String? pendingInstallFilePath;
  bool needsInstallPermission = false;
  String? lastError;

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<dynamic> _handleNativeCallback(MethodCall call) async {
    if (call.method == 'onDownloadProgress') {
      final args = call.arguments as Map<dynamic, dynamic>?;
      if (args != null) {
        downloadedBytes = (args['received'] as num?)?.toInt() ?? 0;
        totalBytes = (args['total'] as num?)?.toInt() ?? 0;
        downloadPercent = (args['percent'] as num?)?.toInt() ?? 0;
        notifyListeners();
      }
    }
    return null;
  }

  Future<void> loadCurrentVersion() => _versionLoad ??= _loadCurrentVersion();

  Future<void> _loadCurrentVersion() async {
    if (!_isAndroid) return;
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('getAppVersion');
      if (map != null) {
        final name = map['versionName']?.toString().trim();
        final code = (map['versionCode'] as num?)?.toInt();
        if (name != null && name.isNotEmpty) {
          currentVersionName = name;
        }
        if (code != null && code > 0) {
          currentVersionCode = code;
        }
        notifyListeners();
      }
    } catch (_) {
      // Fallback to compiled version defaults
    }
    try {
      _supportedAbis =
          await _channel.invokeListMethod<String>('getSupportedAbis') ?? const [];
    } on MissingPluginException {
      // Older platforms only support the universal APK.
    } on PlatformException {
      _supportedAbis = const [];
    }
    try {
      await _channel.invokeMethod<void>('cleanupApks');
    } catch (_) {
      // Cache maintenance should never prevent update checks.
    }
  }

  Future<AppReleaseInfo?> checkForUpdate({
    bool manual = false,
    bool notifyIfNew = true,
  }) async {
    if (isChecking) return availableRelease;
    if (!manual && !autoCheckEnabled) return null;

    await loadCurrentVersion();

    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      prefs = null;
    }

    if (!manual && prefs != null) {
      final lastMs = prefs.getInt(_prefsKeyLastCheckMs) ?? 0;
      if (lastMs > 0 &&
          DateTime.now().millisecondsSinceEpoch - lastMs < 24 * 3600 * 1000) {
        return null;
      }
    }

    isChecking = true;
    lastError = null;
    notifyListeners();

    try {
      AppReleaseInfo? remote;
      for (final url in [manifestUrl, rawManifestUrl]) {
        final raw = await fetchText(url);
        if (raw != null) {
          remote = parseManifestJson(raw, supportedAbis: _supportedAbis);
          if (remote != null) break;
        }
      }
      if (remote == null) {
        final ghRaw = await fetchText(githubLatestUrl);
        if (ghRaw != null && ghRaw.isNotEmpty) {
          remote = parseGithubReleaseJson(ghRaw);
        }
      }

      if (prefs != null) {
        await prefs.setInt(
          _prefsKeyLastCheckMs,
          DateTime.now().millisecondsSinceEpoch,
        );
      }

      if (remote == null) {
        if (manual) {
          lastError = '未能连接到更新服务器，请稍后再试或前往官网查看';
        }
        return null;
      }

      final hasUpdate = isNewerVersion(
        remote,
        currentCode: currentVersionCode,
        currentName: currentVersionName,
      );

      if (!hasUpdate) {
        availableRelease = null;
        return null;
      }

      if (!manual && prefs != null) {
        final skipped = prefs.getInt(_prefsKeySkippedCode) ?? 0;
        if (skipped > 0 && skipped == remote.versionCode) {
          return null;
        }
      }

      availableRelease = remote;

      if (notifyIfNew && !manual && prefs != null) {
        final notified = prefs.getInt(_prefsKeyNotifiedCode) ?? 0;
        if (notified != remote.versionCode) {
          await prefs.setInt(_prefsKeyNotifiedCode, remote.versionCode);
          await NotificationService.instance.showUpdateNotification(
            title: '订记 Subly v${remote.versionName} 已发布',
            body: remote.changelogZhHans.split('\n').first.trim().isNotEmpty
                ? remote.changelogZhHans.split('\n').first.trim()
                : '点击前往设置检查并安装最新版本',
          );
        }
      }

      return remote;
    } catch (e) {
      if (manual) {
        lastError = '检查更新失败: $e';
      }
      return null;
    } finally {
      isChecking = false;
      notifyListeners();
    }
  }

  Future<void> skipVersion(int versionCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefsKeySkippedCode, versionCode);
    } catch (_) {}
    if (availableRelease?.versionCode == versionCode) {
      availableRelease = null;
      notifyListeners();
    }
  }

  Future<String> downloadAndInstall([AppReleaseInfo? release]) async {
    final target = release ?? availableRelease;
    if (target == null) return 'NO_RELEASE';
    if (!_isAndroid) {
      await openExternalDownload(target.apkUrl.isNotEmpty ? target.apkUrl : target.fallbackUrl);
      return 'OPENED_BROWSER';
    }
    if (isDownloading) return 'BUSY';

    isDownloading = true;
    downloadPercent = 0;
    downloadedBytes = 0;
    totalBytes = target.fileSizeBytes;
    needsInstallPermission = false;
    lastError = null;
    notifyListeners();

    try {
      final fileName = 'Subly-v${target.versionName}.apk';
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'downloadAndInstallApk',
        {
          'url': target.apkUrl,
          'urls': target.urls,
          'fileSizeBytes': target.fileSizeBytes,
          'sha256': target.sha256,
          'fileName': fileName,
        },
      );
      final status = res?['status']?.toString() ?? 'FAILED';
      pendingInstallFilePath = res?['filePath']?.toString();
      if (status == 'PERMISSION_REQUIRED') {
        needsInstallPermission = true;
      } else if (status == 'CHECKSUM_MISMATCH') {
        lastError = '安装包 SHA-256 校验不一致，已阻止安装，请改用浏览器下载';
      }
      return status;
    } on PlatformException catch (e) {
      lastError = e.message ?? '下载失败';
      return 'ERROR';
    } catch (e) {
      lastError = e.toString();
      return 'ERROR';
    } finally {
      isDownloading = false;
      notifyListeners();
    }
  }

  Future<String> retryPendingInstall() async {
    final path = pendingInstallFilePath;
    if (!_isAndroid || path == null || path.isEmpty) {
      return 'MISSING_FILE';
    }
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'installLocalApk',
        {'filePath': path},
      );
      final status = res?['status']?.toString() ?? 'FAILED';
      needsInstallPermission = status == 'PERMISSION_REQUIRED';
      if (status == 'MISSING_FILE') {
        pendingInstallFilePath = null;
      }
      notifyListeners();
      return status;
    } catch (_) {
      return 'ERROR';
    }
  }

  Future<bool> openExternalDownload([String? url]) async {
    final target = (url != null && url.isNotEmpty)
        ? url
        : (availableRelease?.fallbackUrl ?? 'https://subly.abits.top/');
    if (!_isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('openUrl', {'url': target});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static AppReleaseInfo? parseManifestJson(
    String raw, {
    List<String> supportedAbis = const [],
  }) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final versionName = (decoded['versionName'] ?? decoded['version'] ?? '')
          .toString()
          .replaceFirst(RegExp(r'^v', caseSensitive: false), '')
          .trim();
      final abiApks = <String, AbiApkAsset>{};
      final assets = decoded['abiApks'];
      if (assets is Map<String, dynamic>) {
        for (final entry in assets.entries) {
          if (entry.value is! Map<String, dynamic>) continue;
          final asset = AbiApkAsset.fromJson(entry.value);
          if (asset.urls.isNotEmpty) abiApks[entry.key] = asset;
        }
      }
      final selected =
          supportedAbis.map((abi) => abiApks[abi]).nonNulls.firstOrNull ??
          abiApks['universal'] ??
          AbiApkAsset.fromJson(decoded);
      if (versionName.isEmpty || selected.urls.isEmpty) return null;

      final codeRaw = decoded['versionCode'];
      final versionCode = codeRaw is num
          ? codeRaw.toInt()
          : int.tryParse(codeRaw?.toString() ?? '') ?? 0;
      String zhHans = '';
      String zhHant = '';
      String en = '';
      final changelog = decoded['changelog'];
      if (changelog is Map<String, dynamic>) {
        zhHans = (changelog['zhHans'] ?? changelog['zh_hans'] ?? '').toString();
        zhHant = (changelog['zhHant'] ?? changelog['zh_hant'] ?? '').toString();
        en = (changelog['en'] ?? '').toString();
      } else if (changelog is String) {
        zhHans = changelog;
      }

      return AppReleaseInfo(
        versionName: versionName,
        versionCode: versionCode,
        apkUrl: selected.urls.first,
        urls: selected.urls,
        abiApks: abiApks,
        fallbackUrl: (decoded['fallbackUrl'] ?? 'https://subly.abits.top/')
            .toString()
            .trim(),
        sha256: selected.sha256,
        fileSizeBytes: selected.fileSizeBytes,
        changelogZhHans: zhHans,
        changelogZhHant: zhHant,
        changelogEn: en,
        publishedAt: (decoded['publishedAt'] ?? '').toString().trim(),
      );
    } catch (_) {
      return null;
    }
  }

  static AppReleaseInfo? parseGithubReleaseJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final tag = (decoded['tag_name'] ?? '').toString().trim();
      final versionName =
          tag.replaceFirst(RegExp(r'^v', caseSensitive: false), '').trim();
      if (versionName.isEmpty) return null;

      final body = (decoded['body'] ?? '').toString();
      final htmlUrl =
          (decoded['html_url'] ?? 'https://github.com/zzw8/Subly/releases')
              .toString();

      String apkUrl = '';
      String? assetDigest;
      int fileSizeBytes = 0;
      final assets = decoded['assets'];
      if (assets is List) {
        for (final asset in assets) {
          if (asset is Map<String, dynamic>) {
            final dl = (asset['browser_download_url'] ?? '').toString();
            if (dl.toLowerCase().endsWith('.apk')) {
              apkUrl = dl;
              assetDigest = RegExp(r'^sha256:([a-fA-F0-9]{64})$')
                  .firstMatch(asset['digest']?.toString() ?? '')?.group(1);
              fileSizeBytes = (asset['size'] as num?)?.toInt() ?? 0;
              break;
            }
          }
        }
      }
      if (apkUrl.isEmpty) {
        final match = RegExp(r'https://[^\s)]+\.apk').firstMatch(body);
        if (match != null) {
          apkUrl = match.group(0)!;
        }
      }
      if (apkUrl.isEmpty) apkUrl = htmlUrl;

      final shaMatch = RegExp(r'\b([a-f0-9]{64})\b', caseSensitive: false)
          .firstMatch(body);
      final sha = assetDigest ?? shaMatch?.group(1)?.toLowerCase() ?? '';

      return AppReleaseInfo(
        versionName: versionName,
        versionCode: 0,
        apkUrl: apkUrl,
        fallbackUrl: htmlUrl,
        sha256: sha,
        fileSizeBytes: fileSizeBytes,
        changelogZhHans: _cleanReleaseBody(body),
        changelogZhHant: _cleanReleaseBody(body),
        changelogEn: _cleanReleaseBody(body),
        publishedAt: (decoded['published_at'] ?? '').toString(),
      );
    } catch (_) {
      return null;
    }
  }

  static String _cleanReleaseBody(String body) {
    final lines = body
        .split('\n')
        .map((e) => e.trim())
        .where((e) =>
            e.isNotEmpty &&
            !e.startsWith('<') &&
            !e.startsWith('>') &&
            e != '---' &&
            !e.startsWith('http'))
        .take(6)
        .map((e) => e.replaceAll(RegExp(r'^[#*`\-\s]+'), ''))
        .where((e) => e.isNotEmpty)
        .toList();
    return lines.join('\n');
  }

  static bool isNewerVersion(
    AppReleaseInfo remote, {
    required int currentCode,
    required String currentName,
  }) {
    if (remote.versionCode > 0 && currentCode > 0) {
      if (remote.versionCode != currentCode) {
        return remote.versionCode > currentCode;
      }
    }
    return _compareSemver(remote.versionName, currentName) > 0;
  }

  static int _compareSemver(String a, String b) {
    List<int> parts(String s) {
      final clean = s.split('+').first.split('-').first.trim();
      return clean
          .split('.')
          .map((p) => int.tryParse(p.replaceAll(RegExp(r'\D'), '')) ?? 0)
          .toList();
    }

    final pa = parts(a);
    final pb = parts(b);
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }
}
