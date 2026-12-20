import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'aosp_avd.dart';
import 'aosp_avd_data.g.dart';
import 'aosp_unified_battery.dart';

/// AOSP 16 QPR2 (`icon_refresh_2025` / `SettingsLib`) Wi-Fi icon using
/// `ic_wifi_0..3.xml` & `ic_signal_wifi_off.xml` with smooth outward scanning
/// pulse across the official 3-path geometry (dot -> inner arc -> outer arc).
class AnimatedWifiIcon extends StatefulWidget {
  const AnimatedWifiIcon({
    super.key,
    required this.enabled,
    this.scanning = false,
    this.connected = true,
    this.strength = 100,
    required this.size,
    required this.color,
  });

  final bool enabled;
  final bool scanning;
  final bool connected;
  final int strength;
  final double size;
  final Color color;

  @override
  State<AnimatedWifiIcon> createState() => _AnimatedWifiIconState();
}

class _AnimatedWifiIconState extends State<AnimatedWifiIcon> {
  static const _cycleMs = 1100;

  AvdSpec _signalSpec() {
    if (!widget.connected) return AospAvdData.wifi0;
    if (widget.strength >= 70) return AospAvdData.wifi3;
    if (widget.strength >= 35) return AospAvdData.wifi2;
    if (widget.strength > 0) return AospAvdData.wifi1;
    return AospAvdData.wifi0;
  }

  double _ringAlpha(double phase, double offset) {
    var d = (phase - offset) % 1.0;
    if (d < 0) d += 1.0;
    if (d > 0.62) return 0.45;
    final norm = d / 0.62;
    final pulse = 0.5 - 0.5 * math.cos(norm * 2.0 * math.pi);
    return 0.45 + 0.55 * pulse;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.enabled && widget.scanning) {
      return RepaintBoundary(
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: ListenableBuilder(
            listenable: PacedAnimationClock.instance,
            builder: (context, _) {
              final phase =
                  (PacedAnimationClock.instance.elapsedMs % _cycleMs) /
                      _cycleMs;
              // ic_wifi_3.xml path order: [0]=inner arc, [1]=outer arc, [2]=dot
              final dotA = _ringAlpha(phase, 0.0);
              final innerA = _ringAlpha(phase, 0.20);
              final outerA = _ringAlpha(phase, 0.40);
              return CustomPaint(
                size: Size.square(widget.size),
                painter: AospAvdPainter(
                  spec: AospAvdData.wifi3,
                  elapsedMs: 0,
                  color: widget.color,
                  pathOpacities: [innerA, outerA, dotA],
                ),
              );
            },
          ),
        ),
      );
    }

    return AospAvdIcon(
      active: widget.enabled,
      onSpec: _signalSpec(),
      offSpec: AospAvdData.wifiOff,
      size: widget.size,
      color: widget.color,
    );
  }
}

/// AOSP 16 `ic_speaker_on` / `ic_speaker_mute` vector icon with level-driven
/// sound waves and smooth mute transition.
class AnimatedVolumeIcon extends StatefulWidget {
  const AnimatedVolumeIcon({
    super.key,
    required this.volume,
    required this.muted,
    required this.size,
    required this.color,
  });

  final double volume;
  final bool muted;
  final double size;
  final Color color;

  @override
  State<AnimatedVolumeIcon> createState() => _AnimatedVolumeIconState();
}

class _AnimatedVolumeIconState extends State<AnimatedVolumeIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _muteCtrl;

  @override
  void initState() {
    super.initState();
    _muteCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: widget.muted ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedVolumeIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.muted != widget.muted) {
      if (widget.muted) {
        _muteCtrl.forward();
      } else {
        _muteCtrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _muteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wave1 = (widget.volume / 0.08).clamp(0.0, 1.0);
    final wave2 = ((widget.volume - 0.42) / 0.12).clamp(0.0, 1.0);

    return AnimatedBuilder(
      animation: _muteCtrl,
      builder: (context, _) {
        final muteT = Curves.easeOutCubic.transform(_muteCtrl.value);
        final onAlpha = (1.0 - muteT).clamp(0.0, 1.0);
        final muteAlpha = muteT.clamp(0.0, 1.0);
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (onAlpha > 0.005)
                Transform.scale(
                  scale: lerpDouble(0.90, 1.0, onAlpha)!,
                  child: CustomPaint(
                    size: Size.square(widget.size),
                    painter: AospAvdPainter(
                      spec: AospAvdData.speakerOn,
                      elapsedMs: 0,
                      color: widget.color
                          .withValues(alpha: widget.color.a * onAlpha),
                      pathOpacities: [1.0, wave1, wave2],
                    ),
                  ),
                ),
              if (muteAlpha > 0.005)
                Transform.scale(
                  scale: lerpDouble(0.90, 1.0, muteAlpha)!,
                  child: CustomPaint(
                    size: Size.square(widget.size),
                    painter: AospAvdPainter(
                      spec: AospAvdData.speakerMute,
                      elapsedMs: 0,
                      color: widget.color
                          .withValues(alpha: widget.color.a * muteAlpha),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// AOSP 16 `qs_bluetooth_icon_on/off/search` AVD icon.
class AnimatedBluetoothIcon extends StatelessWidget {
  const AnimatedBluetoothIcon({
    super.key,
    required this.enabled,
    this.scanning = false,
    this.connected = false,
    required this.size,
    required this.color,
  });

  final bool enabled;
  final bool scanning;
  final bool connected;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AospAvdIcon(
      active: enabled,
      onSpec: connected
          ? AospAvdData.bluetoothOn
          : AospAvdData.bluetoothDisconnected,
      offSpec: AospAvdData.bluetoothOff,
      loopSpec: AospAvdData.bluetoothSearch,
      loop: enabled && scanning,
      size: size,
      color: color,
    );
  }
}

/// AOSP 16 `qs_light_dark_theme_icon_on/off` AVD icon.
class AnimatedDarkModeIcon extends StatelessWidget {
  const AnimatedDarkModeIcon({
    super.key,
    required this.enabled,
    required this.size,
    required this.color,
  });

  final bool enabled;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AospAvdIcon(
      active: enabled,
      onSpec: AospAvdData.darkThemeOn,
      offSpec: AospAvdData.darkThemeOff,
      size: size,
      color: color,
    );
  }
}

/// AOSP 16 `qs_dnd_icon_on/off` AVD icon.
class AnimatedDndIcon extends StatelessWidget {
  const AnimatedDndIcon({
    super.key,
    required this.enabled,
    required this.size,
    required this.color,
  });

  final bool enabled;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AospAvdIcon(
      active: enabled,
      onSpec: AospAvdData.dndOn,
      offSpec: AospAvdData.dndOff,
      size: size,
      color: color,
    );
  }
}

/// AOSP 16 `qs_auto_rotate_icon_on/off` AVD icon.
class AnimatedAutoRotateIcon extends StatelessWidget {
  const AnimatedAutoRotateIcon({
    super.key,
    required this.enabled,
    required this.size,
    required this.color,
  });

  final bool enabled;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AospAvdIcon(
      active: enabled,
      onSpec: AospAvdData.autoRotateOn,
      offSpec: AospAvdData.autoRotateOff,
      size: size,
      color: color,
    );
  }
}

/// AOSP 16 `qs_nightlight_icon_on/off` AVD icon.
class AnimatedNightLightIcon extends StatelessWidget {
  const AnimatedNightLightIcon({
    super.key,
    required this.enabled,
    required this.size,
    required this.color,
  });

  final bool enabled;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AospAvdIcon(
      active: enabled,
      onSpec: AospAvdData.nightLightOn,
      offSpec: AospAvdData.nightLightOff,
      size: size,
      color: color,
    );
  }
}

/// AOSP 16 `UnifiedBattery` horizontal capsule battery icon.
class AnimatedBatteryIcon extends StatelessWidget {
  const AnimatedBatteryIcon({
    super.key,
    required this.percent,
    required this.charging,
    required this.size,
    required this.color,
    this.showPercentInside = false,
    this.backgroundColor,
    this.powerSave = false,
  });

  final int percent;
  final bool charging;
  final double size;
  final Color color;
  final bool showPercentInside;
  final Color? backgroundColor;
  final bool powerSave;

  @override
  Widget build(BuildContext context) {
    final isDark = color.computeLuminance() > 0.45;
    final h = showPercentInside
        ? (size * 0.90).clamp(13.0, 16.5)
        : (size * 0.52).clamp(9.5, 11.5);
    return AospUnifiedBattery(
      level: percent,
      charging: charging,
      powerSave: powerSave,
      showPercent: showPercentInside,
      height: h,
      isDarkTheme: isDark,
    );
  }
}

/// Monochrome vertical Material Symbols battery icon for Quick Settings tiles
/// and cards, adapting cleanly to charge level, charging, Power Saver, and
/// Performance modes.
class VerticalBatterySymbolIcon extends StatelessWidget {
  const VerticalBatterySymbolIcon({
    super.key,
    required this.percent,
    required this.charging,
    required this.size,
    required this.color,
    this.powerProfile = 'balanced',
    this.showModeOverride = true,
  });

  final int percent;
  final bool charging;
  final double size;
  final Color color;
  final String powerProfile;
  final bool showModeOverride;

  IconData _resolveGlyph() {
    if (charging) {
      if (percent >= 95) return Symbols.battery_charging_full_rounded;
      if (percent >= 85) return Symbols.battery_charging_90_rounded;
      if (percent >= 70) return Symbols.battery_charging_80_rounded;
      if (percent >= 55) return Symbols.battery_charging_60_rounded;
      if (percent >= 40) return Symbols.battery_charging_50_rounded;
      if (percent >= 25) return Symbols.battery_charging_30_rounded;
      return Symbols.battery_charging_20_rounded;
    }
    if (showModeOverride && powerProfile == 'power-saver') {
      return Symbols.battery_plus_rounded;
    }
    if (showModeOverride && powerProfile == 'performance') {
      return Symbols.speed_rounded;
    }
    if (percent >= 95) return Symbols.battery_full_rounded;
    if (percent >= 80) return Symbols.battery_6_bar_rounded;
    if (percent >= 65) return Symbols.battery_5_bar_rounded;
    if (percent >= 50) return Symbols.battery_4_bar_rounded;
    if (percent >= 35) return Symbols.battery_3_bar_rounded;
    if (percent >= 20) return Symbols.battery_2_bar_rounded;
    if (percent >= 10) return Symbols.battery_1_bar_rounded;
    return Symbols.battery_0_bar_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return Icon(
      _resolveGlyph(),
      size: size,
      color: color,
      fill: 1.0,
      weight: 500,
    );
  }
}

/// AOSP 16 `qs_battery_saver_icon_on/off` AVD icon.
class AnimatedPowerSaverIcon extends StatelessWidget {
  const AnimatedPowerSaverIcon({
    super.key,
    required this.enabled,
    required this.size,
    required this.color,
  });

  final bool enabled;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AospAvdIcon(
      active: enabled,
      onSpec: AospAvdData.batterySaverOn,
      offSpec: AospAvdData.batterySaverOff,
      size: size,
      color: color,
    );
  }
}

/// AOSP `ic_sysbar_rotate_button_ccw_start_0` AVD icon.
class AnimatedRotationSuggestionIcon extends StatelessWidget {
  const AnimatedRotationSuggestionIcon({
    super.key,
    required this.size,
    required this.color,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AospAvdIcon(
      active: true,
      onSpec: AospAvdData.rotateButtonCcw,
      offSpec: AospAvdData.rotateButtonCcw,
      loopSpec: AospAvdData.rotateButtonCcw,
      loop: true,
      size: size,
      color: color,
    );
  }
}

/// Marial Spec B brand mark (balanced 3-pillar capsule geometry) that
/// seamlessly morphs into a symmetric 3×3 apps grid when [open] is true.
class AnimatedMarialLauncherIcon extends StatefulWidget {
  const AnimatedMarialLauncherIcon({
    super.key,
    required this.open,
    required this.size,
    required this.color,
  });

  final bool open;
  final double size;
  final Color color;

  @override
  State<AnimatedMarialLauncherIcon> createState() =>
      _AnimatedMarialLauncherIconState();
}

class _AnimatedMarialLauncherIconState extends State<AnimatedMarialLauncherIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: widget.open ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedMarialLauncherIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open != widget.open) {
      if (widget.open) {
        _ctrl.forward();
      } else {
        _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: _MarialLauncherMorphPainter(
                progress: Curves.easeInOutCubic.transform(_ctrl.value),
                color: widget.color,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MarialLauncherMorphPainter extends CustomPainter {
  const _MarialLauncherMorphPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final scale = side / 24.0;
    canvas.save();
    canvas.translate((size.width - side) / 2.0, (size.height - side) / 2.0);
    canvas.scale(scale, scale);

    final e = progress.clamp(0.0, 1.0);
    final sidePaint = Paint()..color = color;
    final midAlpha = lerpDouble(0.55, 0.90, e)!;
    final midPaint = Paint()
      ..color = color.withValues(alpha: color.a * midAlpha);

    // Spec B static geometry in 24x24 viewBox
    const lx = 2.7, ly = 2.8, lw = 4.6, lh = 18.4, lrx = 2.3;
    const tx = 9.7, ty = 2.8, tw = 4.6, th = 4.6, trx = 2.3;
    const mx = 9.7, my = 9.8, mw = 4.6, mh = 11.4, mrx = 2.3;
    const rx = 16.7;

    if (e < 0.015) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(lx, ly, lw, lh),
          const Radius.circular(lrx),
        ),
        sidePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(tx, ty, tw, th),
          const Radius.circular(trx),
        ),
        sidePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(mx, my, mw, mh),
          const Radius.circular(mrx),
        ),
        midPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(rx, ly, lw, lh),
          const Radius.circular(lrx),
        ),
        sidePaint,
      );
      canvas.restore();
      return;
    }

    // Target: symmetric 3x3 grid of 4.6 x 4.6 rounded squares (gap 2.4)
    const cell = 4.6;
    const gap = 2.4;
    const gridTotal = cell * 3 + gap * 2; // 18.6
    const startX = (24.0 - gridTotal) / 2; // 2.7
    const startY = (24.0 - gridTotal) / 2; // 2.7

    final c0 = lerpDouble(lx, startX, e)!;
    final c1 = lerpDouble(tx, startX + cell + gap, e)!;
    final c2 = lerpDouble(rx, startX + (cell + gap) * 2, e)!;
    final r0 = startY;
    final r1 = startY + cell + gap;
    final r2 = startY + (cell + gap) * 2;

    const targetRx = 1.7;
    final outerRx = lerpDouble(lrx, targetRx, e)!;
    final innerRx = lerpDouble(0.0, targetRx, (e * 1.45).clamp(0.0, 1.0))!;

    void drawCell(
      double x,
      double y,
      double w,
      double h,
      double topR,
      double botR,
      Paint paint,
    ) {
      final rt = topR.clamp(0.0, w / 2);
      final rb = botR.clamp(0.0, w / 2);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, y, w, h),
          topLeft: Radius.circular(rt),
          topRight: Radius.circular(rt),
          bottomLeft: Radius.circular(rb),
          bottomRight: Radius.circular(rb),
        ),
        paint,
      );
    }

    // Left & right pillars split seamlessly into 3 rows
    const seg0H = lh / 3.0;
    final l0y = lerpDouble(ly, r0, e)!;
    final l1y = lerpDouble(ly + seg0H, r1, e)!;
    final l2y = lerpDouble(ly + seg0H * 2, r2, e)!;
    final lH = lerpDouble(seg0H + 0.08, cell, e)!;

    for (final cx in [c0, c2]) {
      drawCell(cx, l0y, cell, lH, outerRx, innerRx, sidePaint);
      drawCell(cx, l1y, cell, lH, innerRx, innerRx, sidePaint);
      drawCell(cx, l2y, cell, lH, innerRx, outerRx, sidePaint);
    }

    // Center column: top circle -> row 0, bottom pill splits -> rows 1 & 2
    final tY = lerpDouble(ty, r0, e)!;
    final tRx = lerpDouble(trx, targetRx, e)!;
    drawCell(c1, tY, cell, cell, tRx, tRx, sidePaint);

    const mSegH = mh / 2.0;
    final m1y = lerpDouble(my, r1, e)!;
    final m2y = lerpDouble(my + mSegH, r2, e)!;
    final mH = lerpDouble(mSegH + 0.08, cell, e)!;
    drawCell(c1, m1y, cell, mH, outerRx, innerRx, midPaint);
    drawCell(c1, m2y, cell, mH, innerRx, outerRx, midPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MarialLauncherMorphPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
