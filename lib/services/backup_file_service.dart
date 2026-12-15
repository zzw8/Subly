import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';

/// Bridges Android Storage Access Framework (SAF) for `.json` backup export/restore.
class BackupFileService {
  static const MethodChannel _channel =
      MethodChannel('com.cardnest.cardnest/backup');

  static bool get isFileBackupSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> saveJsonFile(String content, {String? filename}) async {
    if (!isFileBackupSupported) return false;
    try {
      final now = DateTime.now();
      final defaultName = filename ??
          'subly-backup-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.json';
      final ok = await _channel.invokeMethod<bool>('saveBackupFile', {
        'filename': defaultName,
        'content': content,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> pickJsonFile() async {
    if (!isFileBackupSupported) return null;
    try {
      return await _channel.invokeMethod<String>('pickBackupFile');
    } catch (_) {
      return null;
    }
  }
}
