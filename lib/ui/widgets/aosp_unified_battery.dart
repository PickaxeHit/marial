import 'package:material_ui/material_ui.dart';
import 'aosp_avd.dart';
import 'aosp_battery_glyphs.g.dart';

/// 1-to-1 Flutter Canvas port of Android 16 SystemUI's `UnifiedBattery.kt`,
/// `BatteryFrame.kt`, `BatteryGlyph.kt`, and `BatteryColors.kt`.
class AospUnifiedBattery extends StatelessWidget {
  const AospUnifiedBattery({
    super.key,
    required this.level,
    required this.charging,
    this.powerSave = false,
    this.showPercent = true,
    required this.height,
    this.isDarkTheme,
  });

  final int level;
  final bool charging;
  final bool powerSave;
  final bool showPercent;
  final double height;
  final bool? isDarkTheme;

  @override
  Widget build(BuildContext context) {
    final dark = isDarkTheme ?? (Theme.of(context).brightness == Brightness.dark);
    final clampedLevel = level.clamp(0, 100);
    final scale = height / AospBatteryGlyphs.bodyHeight;
    final bodyW = AospBatteryGlyphs.bodyWidth * scale;

    final AospBatteryGlyphSpec? attribution = charging
        ? AospBatteryGlyphs.bolt
        : (powerSave ? AospBatteryGlyphs.plus : null);

    double totalWidth = bodyW;
    if (attribution != null) {
      totalWidth += attribution.width * scale * (1.0 - AospBatteryGlyphs.attrOverlap);
    } else {
      totalWidth += (AospBatteryGlyphs.cap.width + 1.0) * scale;
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: clampedLevel.toDouble()),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, animLevel, _) {
        return SizedBox(
          width: totalWidth,
          height: height,
          child: CustomPaint(
            size: Size(totalWidth, height),
            painter: _AospUnifiedBatteryPainter(
              level: animLevel,
              displayLevel: clampedLevel,
              charging: charging,
              powerSave: powerSave,
              showPercent: showPercent,
              isDark: dark,
              attribution: attribution,
            ),
          ),
        );
      },
    );
  }
}

class _AospBatteryPalette {
  const _AospBatteryPalette({
    required this.fill,
    required this.glyph,
    required this.backgroundOnly,
    required this.backgroundWithGlyph,
    required this.attribution,
  });

  final Color fill;
  final Color glyph;
  final Color backgroundOnly;
  final Color backgroundWithGlyph;
  final Color attribution;

  static _AospBatteryPalette resolve({
    required bool isDark,
    required bool charging,
    required bool powerSave,
    required bool isLow,
  }) {
    if (isDark) {
      const attr = Color(0xFFFFFFFF);
      const bgOnly = Color(0x73FFFFFF); // White @ 0.45
      const bgGlyph = Color(0x8CFFFFFF); // White @ 0.55
      const glyph = Color(0xBF000000); // Black @ 0.75
      if (charging) {
        return const _AospBatteryPalette(
          fill: Color(0xFF18CC47),
          glyph: glyph,
          backgroundOnly: bgOnly,
          backgroundWithGlyph: bgGlyph,
          attribution: attr,
        );
      }
      if (powerSave) {
        return const _AospBatteryPalette(
          fill: Color(0xFFFFC917),
          glyph: glyph,
          backgroundOnly: bgOnly,
          backgroundWithGlyph: bgGlyph,
          attribution: attr,
        );
      }
      if (isLow) {
        return const _AospBatteryPalette(
          fill: Color(0xFFFF0E01),
          glyph: glyph,
          backgroundOnly: bgOnly,
          backgroundWithGlyph: bgGlyph,
          attribution: attr,
        );
      }
      return const _AospBatteryPalette(
        fill: Color(0xFFFFFFFF),
        glyph: glyph,
        backgroundOnly: bgOnly,
        backgroundWithGlyph: bgGlyph,
        attribution: attr,
      );
    } else {
      const attr = Color(0xFF000000);
      const lowBg = Color(0x33000000); // Black @ 0.20
      const highBg = Color(0x8C000000); // Black @ 0.55
      const darkGlyph = Color(0xBF000000); // Black @ 0.75
      if (charging) {
        return const _AospBatteryPalette(
          fill: Color(0xFF18CC47),
          glyph: darkGlyph,
          backgroundOnly: lowBg,
          backgroundWithGlyph: lowBg,
          attribution: attr,
        );
      }
      if (powerSave) {
        return const _AospBatteryPalette(
          fill: Color(0xFFFFC917),
          glyph: darkGlyph,
          backgroundOnly: lowBg,
          backgroundWithGlyph: lowBg,
          attribution: attr,
        );
      }
      if (isLow) {
        return const _AospBatteryPalette(
          fill: Color(0xFFFF0E01),
          glyph: darkGlyph,
          backgroundOnly: lowBg,
          backgroundWithGlyph: lowBg,
          attribution: attr,
        );
      }
      return const _AospBatteryPalette(
        fill: Color(0xFF000000),
        glyph: Color(0xE6FFFFFF), // White @ 0.90
        backgroundOnly: lowBg,
        backgroundWithGlyph: highBg,
        attribution: attr,
      );
    }
  }
}

class _AospUnifiedBatteryPainter extends CustomPainter {
  _AospUnifiedBatteryPainter({
    required this.level,
    required this.displayLevel,
    required this.charging,
    required this.powerSave,
    required this.showPercent,
    required this.isDark,
    required this.attribution,
  });

  final double level;
  final int displayLevel;
  final bool charging;
  final bool powerSave;
  final bool showPercent;
  final bool isDark;
  final AospBatteryGlyphSpec? attribution;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.height / AospBatteryGlyphs.bodyHeight;
    final isFull = displayLevel >= 100;
    final isLow = !charging && displayLevel <= 15;
    final palette = _AospBatteryPalette.resolve(
      isDark: isDark,
      charging: charging,
      powerSave: powerSave,
      isLow: isLow,
    );

    final glyphs = <AospBatteryGlyphSpec>[];
    if (showPercent) {
      final str = displayLevel.toString();
      for (int i = 0; i < str.length; i++) {
        final d = str.codeUnitAt(i) - 48;
        if (d >= 0 && d <= 9) {
          glyphs.add(AospBatteryGlyphs.digits[d]);
        }
      }
    }

    final frameColor = isFull
        ? palette.fill
        : (glyphs.isNotEmpty
            ? palette.backgroundWithGlyph
            : palette.backgroundOnly);

    // Offscreen layer so BlendMode.clear on the attribution stroke carves cleanly
    // out of the battery body without punching through underlying UI.
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.scale(scale, scale);

    final bodyRect = const Rect.fromLTWH(
      0,
      0,
      AospBatteryGlyphs.bodyWidth,
      AospBatteryGlyphs.bodyHeight,
    );
    final bodyRRect = RRect.fromRectAndRadius(
      bodyRect,
      const Radius.circular(AospBatteryGlyphs.bodyCornerRadius),
    );

    // 1. Body background & level fill
    if (isFull) {
      canvas.drawRRect(bodyRRect, Paint()..color = frameColor);
    } else {
      canvas.drawRRect(bodyRRect, Paint()..color = frameColor);
      if (level > 0) {
        final fillRight = ((level / 100.0) * AospBatteryGlyphs.bodyWidth).ceilToDouble();
        canvas.save();
        canvas.clipRect(
          Rect.fromLTWH(0, 0, fillRight, AospBatteryGlyphs.bodyHeight),
        );
        canvas.drawRRect(bodyRRect, Paint()..color = palette.fill);
        canvas.restore();
      }
    }

    // 2. Centered digit SVG glyphs inside 24x13 body
    if (glyphs.isNotEmpty) {
      double totalGlyphW = glyphs.first.width;
      for (int i = 1; i < glyphs.length; i++) {
        totalGlyphW += AospBatteryGlyphs.interGlyphPadding + glyphs[i].width;
      }
      double x = (AospBatteryGlyphs.bodyWidth - totalGlyphW) / 2.0;
      final glyphPaint = Paint()..color = palette.glyph;
      for (final g in glyphs) {
        final y = (AospBatteryGlyphs.bodyHeight - g.height) / 2.0;
        canvas.save();
        canvas.translate(x, y);
        canvas.drawPath(parseSvgPath(g.pathData), glyphPaint);
        canvas.restore();
        x += g.width + AospBatteryGlyphs.interGlyphPadding;
      }
    }

    // 3. Either overlapping Attribution (Bolt / Plus) with BlendMode.clear
    //    cutout stroke, OR right-side battery Cap separated by 1.0 unit.
    final attr = attribution;
    if (attr != null) {
      final attrX = AospBatteryGlyphs.bodyWidth -
          (AospBatteryGlyphs.attrOverlap * attr.width);
      final attrY = (AospBatteryGlyphs.bodyHeight - attr.height) / 2.0;
      final attrPath = parseSvgPath(attr.pathData);
      canvas.save();
      canvas.translate(attrX, attrY);
      canvas.drawPath(
        attrPath,
        Paint()
          ..color = Colors.black
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..blendMode = BlendMode.clear,
      );
      canvas.drawPath(attrPath, Paint()..color = palette.attribution);
      canvas.restore();
    } else {
      final capX = AospBatteryGlyphs.bodyWidth + 1.0;
      final capY =
          (AospBatteryGlyphs.bodyHeight - AospBatteryGlyphs.cap.height) / 2.0;
      canvas.save();
      canvas.translate(capX, capY);
      canvas.drawPath(
        parseSvgPath(AospBatteryGlyphs.cap.pathData),
        Paint()..color = frameColor,
      );
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AospUnifiedBatteryPainter oldDelegate) =>
      oldDelegate.level != level ||
      oldDelegate.displayLevel != displayLevel ||
      oldDelegate.charging != charging ||
      oldDelegate.powerSave != powerSave ||
      oldDelegate.showPercent != showPercent ||
      oldDelegate.isDark != isDark ||
      oldDelegate.attribution != attribution;
}
