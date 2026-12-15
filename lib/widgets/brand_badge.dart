import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class _SolidColorMapper extends ColorMapper {
  final Color targetColor;

  const _SolidColorMapper(this.targetColor);

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) {
    return targetColor;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _SolidColorMapper && other.targetColor == targetColor;

  @override
  int get hashCode => targetColor.hashCode;
}

class BrandBadge extends StatelessWidget {
  final String brandKey;
  final String name;
  final double size;
  final Color? color;
  final bool isWatermark;

  const BrandBadge({
    super.key,
    required this.brandKey,
    required this.name,
    this.size = 36,
    this.color,
    this.isWatermark = false,
  });

  static const Map<String, Color> _brandColors = {
    'chatgpt': Color(0xFF10A37F),
    'chatgpt_go': Color(0xFF10A37F),
    'chatgpt_business': Color(0xFF0E8A6D),
    'claude': Color(0xFFD97757),
    'google_ai': Color(0xFF4285F4),
    'google_one': Color(0xFF4285F4),
    'perplexity': Color(0xFF20808D),
    'deepseek': Color(0xFF4D6BFE),
    'kimi': Color(0xFF18181B),
    'doubao': Color(0xFF2F6BFF),
    'obsidian': Color(0xFF7C3AED),
    'onepassword': Color(0xFF0094F5),
    'bitwarden': Color(0xFF175DDC),
    'notion': Color(0xFF111315),
    'ticktick': Color(0xFF4772FA),
    'todoist': Color(0xFFE44332),
    'wps': Color(0xFFE53935),
    'adobe': Color(0xFFFF0000),
    'figma': Color(0xFFA259FF),
    'canva': Color(0xFF00C4CC),
    'jetbrains': Color(0xFF000000),
    'icloud': Color(0xFF007AFF),
    'baidu_pan': Color(0xFF2932E1),
    'aliyun_drive': Color(0xFFFF6A00),
    'quark_drive': Color(0xFF2563EB),
    'dropbox': Color(0xFF0061FF),
    'onedrive': Color(0xFF0078D4),
    'apple_music': Color(0xFFFA243C),
    'youtube_music': Color(0xFFFF0000),
    'qq_music': Color(0xFF1ECA6F),
    'netease_music': Color(0xFFE60026),
    'kuwo_music': Color(0xFFFFB800),
    'spotify': Color(0xFF1DB954),
    'tidal': Color(0xFF111315),
    'soundcloud': Color(0xFFFF5500),
    'bilibili': Color(0xFFFB7299),
    'tencent_video': Color(0xFFFF6A00),
    'iqiyi': Color(0xFF00BE06),
    'youku': Color(0xFF1E88E5),
    'netflix': Color(0xFFE50914),
    'youtube': Color(0xFFFF0000),
    'disney_plus': Color(0xFF0063E5),
    'apple_tv': Color(0xFF111315),
    'hbo': Color(0xFF002BE7),
    'prime_video': Color(0xFF00A8E1),
    'twitch': Color(0xFF9146FF),
    'crunchyroll': Color(0xFFF47521),
    'copilot': Color(0xFF24292F),
    'cursor': Color(0xFF111315),
    'raycast': Color(0xFFFF6363),
    '88vip': Color(0xFFFF5000),
    'meituan': Color(0xFFF5A623),
    'jd_plus': Color(0xFFE1251B),
    'x_premium': Color(0xFF111315),
    'telegram': Color(0xFF26A5E4),
    'discord': Color(0xFF5865F2),
    'ps_plus': Color(0xFF003791),
    'xbox': Color(0xFF107C10),
    'nintendo': Color(0xFFE60012),
    'steam': Color(0xFF1B2838),
    'duolingo': Color(0xFF58CC02),
    'weread': Color(0xFF1E88E5),
    'zhihu': Color(0xFF0066FF),
    'xiaohongshu': Color(0xFFFF2442),
    'apple': Color(0xFF111315),
  };

  static const Map<String, String> _keyToAsset = {
    'chatgpt': 'chatgpt',
    'chatgpt_plus': 'chatgpt',
    'chatgpt_go': 'chatgpt',
    'chatgpt_business': 'chatgpt',
    'openai': 'chatgpt',
    'claude': 'claude',
    'google_ai': 'google_ai',
    'gemini': 'google_ai',
    'google_one': 'google_one',
    'perplexity': 'perplexity',
    'deepseek': 'deepseek',
    'kimi': 'kimi',
    'doubao': 'doubao',
    'obsidian': 'obsidian',
    'onepassword': 'onepassword',
    '1password': 'onepassword',
    'bitwarden': 'bitwarden',
    'notion': 'notion',
    'ticktick': 'ticktick',
    'todoist': 'todoist',
    'wps': 'wps',
    'adobe': 'adobe',
    'figma': 'figma',
    'canva': 'canva',
    'jetbrains': 'jetbrains',
    'icloud': 'icloud',
    'quark_drive': 'quark_drive',
    'dropbox': 'dropbox',
    'onedrive': 'onedrive',
    'apple_music': 'apple_music',
    'youtube_music': 'youtube_music',
    'kuwo_music': 'kuwo_music',
    'tidal': 'tidal',
    'soundcloud': 'soundcloud',
    'bilibili': 'bilibili',
    'tencent_video': 'tencent_video',
    'iqiyi': 'iqiyi',
    'youku': 'youku',
    'disney_plus': 'disney_plus',
    'apple_tv': 'apple_tv',
    'hbo': 'hbo',
    'prime_video': 'prime_video',
    'twitch': 'twitch',
    'crunchyroll': 'crunchyroll',
    'spotify': 'spotify',
    'netflix': 'netflix',
    'youtube': 'youtube',
    'copilot': 'copilot',
    'cursor': 'cursor',
    'raycast': 'raycast',
    'baidu_pan': 'baidu_pan',
    'aliyun_drive': 'aliyun_drive',
    'netease_music': 'netease_music',
    'qq_music': 'qq_music',
    '88vip': '88vip',
    'meituan': 'meituan',
    'jd_plus': 'jd_plus',
    'x_premium': 'x_premium',
    'telegram': 'telegram',
    'discord': 'discord',
    'ps_plus': 'ps_plus',
    'xbox': 'xbox',
    'nintendo': 'nintendo',
    'steam': 'steam',
    'duolingo': 'duolingo',
    'weread': 'weread',
    'zhihu': 'zhihu',
    'xiaohongshu': 'xiaohongshu',
    'apple': 'apple',
  };

  static String? _resolveAsset(String brandKey, String name) {
    final k = brandKey.toLowerCase().trim();
    if (_keyToAsset.containsKey(k)) {
      return _keyToAsset[k];
    }
    for (final entry in _keyToAsset.entries) {
      if (k.contains(entry.key)) {
        return entry.value;
      }
    }
    final n = name.toLowerCase();
    if (n.contains('chatgpt') || n.contains('openai')) return 'chatgpt';
    if (n.contains('claude')) return 'claude';
    if (n.contains('gemini') || n.contains('google ai')) return 'google_ai';
    if (n.contains('google one')) return 'google_one';
    if (n.contains('perplexity')) return 'perplexity';
    if (n.contains('deepseek')) return 'deepseek';
    if (n.contains('kimi')) return 'kimi';
    if (n.contains('豆包') || n.contains('doubao')) return 'doubao';
    if (n.contains('obsidian')) return 'obsidian';
    if (n.contains('1password')) return 'onepassword';
    if (n.contains('bitwarden')) return 'bitwarden';
    if (n.contains('notion')) return 'notion';
    if (n.contains('滴答') || n.contains('ticktick')) return 'ticktick';
    if (n.contains('todoist')) return 'todoist';
    if (n.contains('wps')) return 'wps';
    if (n.contains('adobe')) return 'adobe';
    if (n.contains('figma')) return 'figma';
    if (n.contains('canva') || n.contains('可画')) return 'canva';
    if (n.contains('jetbrains')) return 'jetbrains';
    if (n.contains('icloud')) return 'icloud';
    if (n.contains('夸克')) return 'quark_drive';
    if (n.contains('dropbox')) return 'dropbox';
    if (n.contains('onedrive') || n.contains('microsoft 365')) return 'onedrive';
    if (n.contains('apple music')) return 'apple_music';
    if (n.contains('youtube music')) return 'youtube_music';
    if (n.contains('酷我')) return 'kuwo_music';
    if (n.contains('tidal')) return 'tidal';
    if (n.contains('soundcloud')) return 'soundcloud';
    if (n.contains('bilibili') || n.contains('b站')) return 'bilibili';
    if (n.contains('腾讯视频')) return 'tencent_video';
    if (n.contains('爱奇艺')) return 'iqiyi';
    if (n.contains('优酷')) return 'youku';
    if (n.contains('disney')) return 'disney_plus';
    if (n.contains('apple tv')) return 'apple_tv';
    if (n.contains('hbo') || n.contains('max')) return 'hbo';
    if (n.contains('prime video')) return 'prime_video';
    if (n.contains('twitch')) return 'twitch';
    if (n.contains('crunchyroll')) return 'crunchyroll';
    if (n.contains('spotify')) return 'spotify';
    if (n.contains('netflix')) return 'netflix';
    if (n.contains('youtube')) return 'youtube';
    if (n.contains('copilot')) return 'copilot';
    if (n.contains('cursor')) return 'cursor';
    if (n.contains('raycast')) return 'raycast';
    if (n.contains('百度网盘')) return 'baidu_pan';
    if (n.contains('阿里云盘')) return 'aliyun_drive';
    if (n.contains('网易云')) return 'netease_music';
    if (n.contains('qq 音乐') || n.contains('qq音乐')) return 'qq_music';
    if (n.contains('88vip') || n.contains('淘宝')) return '88vip';
    if (n.contains('美团')) return 'meituan';
    if (n.contains('京东')) return 'jd_plus';
    if (n.contains('x premium') || n.contains('twitter')) return 'x_premium';
    if (n.contains('telegram')) return 'telegram';
    if (n.contains('discord')) return 'discord';
    if (n.contains('playstation') || n.contains('ps plus')) return 'ps_plus';
    if (n.contains('xbox')) return 'xbox';
    if (n.contains('nintendo') || n.contains('switch')) return 'nintendo';
    if (n.contains('steam')) return 'steam';
    if (n.contains('duolingo') || n.contains('多邻国')) return 'duolingo';
    if (n.contains('微信读书')) return 'weread';
    if (n.contains('知乎')) return 'zhihu';
    if (n.contains('小红书')) return 'xiaohongshu';
    return null;
  }

  static String? resolveAssetKey(String brandKey, String name) =>
      _resolveAsset(brandKey, name);

  static Color brandColorFor(String brandKey, String name) {
    final k = brandKey.toLowerCase().trim();
    if (_brandColors.containsKey(k)) return _brandColors[k]!;
    final asset = _resolveAsset(brandKey, name);
    if (asset != null && _brandColors.containsKey(asset)) {
      return _brandColors[asset]!;
    }
    return const Color(0xFF007AFF);
  }

  /// Renders the brand SVG (or monogram fallback) into a rounded-square PNG for Android native Dynamic Island notifications.
  static Future<Uint8List?> renderIconPngBytes({
    required String brandKey,
    required String name,
    int sizePx = 96,
  }) async {
    try {
      final s = sizePx.toDouble();
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder, ui.Rect.fromLTWH(0, 0, s, s));
      final bgColor = brandColorFor(brandKey, name);
      final rrect = ui.RRect.fromRectAndRadius(
        ui.Rect.fromLTWH(0, 0, s, s),
        ui.Radius.circular(s * 0.28),
      );
      final bgPaint = ui.Paint()..color = bgColor;
      canvas.drawRRect(rrect, bgPaint);

      final assetName = _resolveAsset(brandKey, name);
      var drewSvg = false;
      if (assetName != null) {
        try {
          final loader = SvgAssetLoader(
            'assets/icons/$assetName.svg',
            colorMapper: const _SolidColorMapper(Colors.white),
          );
          final pictureInfo = await vg.loadPicture(loader, null);
          try {
            final srcSize = pictureInfo.size;
            final targetBox = s * 0.62;
            final maxSide = srcSize.width > srcSize.height
                ? srcSize.width
                : srcSize.height;
            final scale = maxSide > 0 ? targetBox / maxSide : 1.0;
            final drawnW = srcSize.width * scale;
            final drawnH = srcSize.height * scale;
            canvas.save();
            canvas.translate((s - drawnW) / 2, (s - drawnH) / 2);
            canvas.scale(scale);
            canvas.drawPicture(pictureInfo.picture);
            canvas.restore();
            drewSvg = true;
          } finally {
            pictureInfo.picture.dispose();
          }
        } catch (_) {
          drewSvg = false;
        }
      }

      if (!drewSvg) {
        final trimmed = name.trim();
        final initial =
            trimmed.isNotEmpty ? trimmed.characters.first.toUpperCase() : 'S';
        final pb = ui.ParagraphBuilder(
          ui.ParagraphStyle(
            textAlign: TextAlign.center,
            fontSize: s * 0.46,
            fontWeight: FontWeight.w700,
          ),
        )
          ..pushStyle(ui.TextStyle(color: Colors.white))
          ..addText(initial);
        final paragraph = pb.build()
          ..layout(ui.ParagraphConstraints(width: s));
        canvas.drawParagraph(
          paragraph,
          ui.Offset(0, (s - paragraph.height) / 2),
        );
      }

      final picture = recorder.endRecording();
      final image = await picture.toImage(sizePx, sizePx);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      picture.dispose();
      image.dispose();
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final assetName = _resolveAsset(brandKey, name);
    final brandColor = assetName != null ? _brandColors[assetName] : null;
    final defaultForeground = Theme.of(context).colorScheme.onSurface;
    final iconColor = color ??
        (!isWatermark && brandColor != null
            ? (isDark && brandColor.computeLuminance() < 0.08
                ? Colors.white
                : brandColor)
            : defaultForeground);

    if (assetName != null) {
      final iconSize = isWatermark ? size * 0.90 : size * 0.68;
      // Direct vector recoloring via ColorMapper -> 0 saveLayers, 0 WebGL cache eviction!
      final svgWidget = SvgPicture(
        SvgAssetLoader(
          'assets/icons/$assetName.svg',
          colorMapper: _SolidColorMapper(iconColor),
        ),
        width: iconSize,
        height: iconSize,
        fit: BoxFit.contain,
        clipBehavior: Clip.none,
      );

      if (isWatermark) {
        return SizedBox(
          width: size,
          height: size,
          child: Padding(
            padding: EdgeInsets.all(size * 0.05),
            child: Center(child: svgWidget),
          ),
        );
      }

      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: isDark ? 0.18 : 0.12),
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: svgWidget,
      );
    }

    final initial =
        name.trim().isNotEmpty ? name.trim().characters.first.toUpperCase() : '?';
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(
          color: iconColor.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      child: Text(
        initial,
        style: TextStyle(
          fontSize: size * 0.46,
          fontWeight: FontWeight.w700,
          color: iconColor,
        ),
      ),
    );
  }
}
