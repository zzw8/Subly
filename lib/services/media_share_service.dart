import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';

class MediaShareService {
  static const MethodChannel _channel =
      MethodChannel('com.cardnest.cardnest/media');

  static bool get isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> saveImageToGallery(
    Uint8List bytes, {
    String fileName = 'Subly-bill.png',
  }) async {
    if (!isAndroidNative || bytes.isEmpty) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('saveImageToGallery', {
        'bytes': bytes,
        'fileName': fileName,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> shareImage(
    Uint8List bytes, {
    String fileName = 'Subly-bill.png',
    String? text,
  }) async {
    if (!isAndroidNative || bytes.isEmpty) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('shareImage', {
        'bytes': bytes,
        'fileName': fileName,
        'text': text,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}
