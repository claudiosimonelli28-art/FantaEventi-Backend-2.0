import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Centra otticamente un'emoji singola all'interno di contenitori circolari o quadrati.
/// Su iOS, CoreText (Apple Color Emoji) include un margine destro di avanzamento (~12% del fontSize)
/// che farebbe apparire l'emoji leggermente spostata a sinistra rispetto al centro geometrico del cerchio.
class CenteredEmoji extends StatelessWidget {
  final String emoji;
  final double fontSize;

  const CenteredEmoji(
    this.emoji, {
    super.key,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    final bool isIOS = defaultTargetPlatform == TargetPlatform.iOS;
    final double dxOffset = isIOS ? (fontSize * 0.12) : 0.0;

    return Center(
      widthFactor: 1.0,
      heightFactor: 1.0,
      child: Transform.translate(
        offset: Offset(dxOffset, 0.0),
        child: Text(
          emoji,
          textAlign: TextAlign.center,
          strutStyle: StrutStyle(
            fontSize: fontSize,
            height: 1.0,
            forceStrutHeight: true,
          ),
          style: TextStyle(
            fontSize: fontSize,
            fontFamily: isIOS ? 'Apple Color Emoji' : null,
            height: 1.0,
            letterSpacing: 0,
          ),
        ),
      ),
    );
  }
}

final Map<String, ImageProvider> _avatarProviderCache = {};

String? resolvePresetAvatarAssetPath(String? avatarUrl) {
  if (avatarUrl == null) return null;
  final clean = avatarUrl.trim();
  if (clean.startsWith('preset:')) {
    final idx = int.tryParse(clean.substring(7).trim());
    if (idx != null && idx >= 1 && idx <= 10) {
      return 'assets/avatars/personaggio_$idx.png';
    }
  }
  if (clean.startsWith('assets/avatars/personaggio_')) {
    return clean;
  }
  return null;
}

ImageProvider getAvatarImageProvider(String? avatarUrl) {
  const fallbackAsset = AssetImage('assets/icon/app_icon.png');
  
  if (avatarUrl == null || avatarUrl.trim().isEmpty) {
    return fallbackAsset;
  }
  
  final url = avatarUrl.trim();
  
  if (url.contains('pravatar.cc') ||
      url.contains('unsplash.com/photo-1535713875002') ||
      url.contains('unsplash.com/photo-1534528741775') ||
      url.contains('unsplash.com/photo-1570295999919') ||
      url.contains('unsplash.com/photo-1580489944761') ||
      url.contains('unsplash.com/photo-1539571696357') ||
      url.contains('unsplash.com/photo-1507003211169') ||
      url.contains('1628157582853')) {
    return fallbackAsset;
  }

  final presetAsset = resolvePresetAvatarAssetPath(url);
  if (presetAsset != null) {
    return _avatarProviderCache.putIfAbsent(url, () => AssetImage(presetAsset));
  }

  if (url.startsWith('assets/')) {
    return _avatarProviderCache.putIfAbsent(url, () => AssetImage(url));
  }
  
  if (_avatarProviderCache.containsKey(url)) {
    return _avatarProviderCache[url]!;
  }

  if (_avatarProviderCache.length > 80) {
    _avatarProviderCache.clear();
  }
  
  if (url.contains('base64,')) {
    try {
      final cleanB64 = url.substring(url.indexOf('base64,') + 7).trim();
      final bytes = base64Decode(cleanB64);
      final provider = MemoryImage(bytes);
      _avatarProviderCache[url] = provider;
      return provider;
    } catch (_) {
      return fallbackAsset;
    }
  }
  
  if (url.startsWith('http://') || url.startsWith('https://')) {
    final provider = NetworkImage(url);
    _avatarProviderCache[url] = provider;
    return provider;
  }
  
  if ((url.startsWith('/') || url.startsWith('C:') || url.contains('data/user')) && File(url).existsSync()) {
    final provider = FileImage(File(url));
    _avatarProviderCache[url] = provider;
    return provider;
  }
  
  return fallbackAsset;
}

final Map<String, ImageProvider> _coverProviderCache = {};

ImageProvider getEventCoverImageProvider(String? coverUrl) {
  const defaultCover = 'https://images.unsplash.com/photo-1511671782779-c97d3d27a1d4?auto=format&fit=crop&w=800&q=80';

  if (coverUrl == null || coverUrl.trim().isEmpty) {
    return _coverProviderCache.putIfAbsent(defaultCover, () => const NetworkImage(defaultCover));
  }

  final url = coverUrl.trim();

  if (_coverProviderCache.containsKey(url)) {
    return _coverProviderCache[url]!;
  }

  if (url.contains('base64,')) {
    try {
      final cleanB64 = url.substring(url.indexOf('base64,') + 7).trim();
      final bytes = base64Decode(cleanB64);
      final provider = MemoryImage(bytes);
      _coverProviderCache[url] = provider;
      return provider;
    } catch (_) {
      return _coverProviderCache.putIfAbsent(defaultCover, () => const NetworkImage(defaultCover));
    }
  }

  if (url.startsWith('http://') || url.startsWith('https://')) {
    final provider = NetworkImage(url);
    _coverProviderCache[url] = provider;
    return provider;
  }

  if ((url.startsWith('/') || url.startsWith('C:') || url.contains('data/user')) && File(url).existsSync()) {
    final provider = FileImage(File(url));
    _coverProviderCache[url] = provider;
    return provider;
  }

  return _coverProviderCache.putIfAbsent(defaultCover, () => const NetworkImage(defaultCover));
}
