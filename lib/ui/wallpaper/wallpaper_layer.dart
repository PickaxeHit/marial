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

  @override
  Widget build(BuildContext context) {
    final customPath = config.customWallpaperPath.trim();
    final hasCustom = customPath.isNotEmpty && File(customPath).existsSync();
    final key = hasCustom
        ? ValueKey<String>('file:$customPath')
        : ValueKey<String>('svg:${config.wallpaperId}:${brightness.name}');

    final Widget child = hasCustom
        ? Image.file(
            File(customPath),
            key: key,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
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
