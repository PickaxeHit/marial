import 'dart:io';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/appearance_service.dart';

/// Renders the active desktop wallpaper (dual Light/Dark Material 3 SVG preset
/// or custom local image) with smooth crossfade when switching presets or
/// toggling dark/light mode.
class MarialWallpaperCanvas extends StatelessWidget {
  const MarialWallpaperCanvas({
    super.key,
    required this.config,
    required this.brightness,
    this.animate = true,
  });

  final AppearanceConfig config;
  final Brightness brightness;
  final bool animate;

  static String? _lastCheckedPath;
  static bool _lastCheckedExists = false;

  static bool _customFileExists(String path) {
    if (path.isEmpty) return false;
    if (_lastCheckedPath == path) return _lastCheckedExists;
    _lastCheckedPath = path;
    _lastCheckedExists = File(path).existsSync();
    return _lastCheckedExists;
  }

  @override
  Widget build(BuildContext context) {
    final customPath = config.customWallpaperPath.trim();
    final hasCustom = _customFileExists(customPath);
    final key = hasCustom
        ? ValueKey<String>('file:$customPath')
        : ValueKey<String>('svg:${config.wallpaperId}:${brightness.name}');
    final mq = MediaQuery.maybeOf(context);
    final cacheW = mq != null && mq.size.width > 0
        ? (mq.size.width * mq.devicePixelRatio).round().clamp(640, 4096)
        : null;

    final Widget child = hasCustom
        ? Image.file(
            File(customPath),
            key: key,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            cacheWidth: cacheW,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
          )
        : SvgPicture.string(
            config.preset.svgForBrightness(brightness),
            key: key,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          );

    if (!animate) {
      return RepaintBoundary(child: child);
    }

    return RepaintBoundary(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 420),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (currentChild, previousChildren) => Stack(
          fit: StackFit.expand,
          children: [
            ...previousChildren,
            ?currentChild,
          ],
        ),
        child: child,
      ),
    );
  }
}
