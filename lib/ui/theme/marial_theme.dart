import 'package:material_ui/material_ui.dart';

/// AOSP SystemUI (ShadeColors.kt + core/res surface_effect_0..3 + TileDefaults)
/// translucent color & compositing formulas for blurred desktop surfaces.
class MarialShadeColors {
  MarialShadeColors._();

  static const Color _panelScrim = Color(0x66404040); // #404040 @ 0.40

  /// Independent blur toggles mirroring Android 16's `blurSupported` / Reduce Blur Effects.
  /// Persisted in `~/.config/marial/appearance.json` (`barBlurEnabled`, `panelBlurEnabled`).
  static final ValueNotifier<bool> barBlurEnabledNotifier =
      ValueNotifier<bool>(true);
  static final ValueNotifier<bool> panelBlurEnabledNotifier =
      ValueNotifier<bool>(true);

  static bool get barBlurEnabled => barBlurEnabledNotifier.value;

  static set barBlurEnabled(bool value) {
    if (barBlurEnabledNotifier.value != value) {
      barBlurEnabledNotifier.value = value;
    }
  }

  static bool get panelBlurEnabled => panelBlurEnabledNotifier.value;

  static set panelBlurEnabled(bool value) {
    if (panelBlurEnabledNotifier.value != value) {
      panelBlurEnabledNotifier.value = value;
    }
  }

  /// AOSP `ShadeColors.shadePanelFallback` (`blurSupported = false`):
  /// - Light (`values/colors.xml`): `@android:color/system_accent2_200` (tone 80 -> `secondaryFixedDim`)
  /// - Dark (`values-night/colors.xml`): `@android:color/system_accent2_800` (tone 20 -> `onSecondary`)
  static Color shadePanelFallback(ColorScheme scheme) {
    return scheme.brightness == Brightness.dark
        ? scheme.onSecondary
        : scheme.secondaryFixedDim;
  }

  /// AOSP `ShadeColors.notificationScrimFallback`: `system_surface_dim`.
  static Color notificationScrimFallback(ColorScheme scheme) {
    return scheme.surfaceDim;
  }

  /// AOSP `ShadeColors.notificationScrim(blurSupported)`:
  /// - Blur ON: `notification_scrim_base` (`system_accent1_100` light / `system_accent1_800` dark) @ 0.50
  ///   (= [surfaceEffect0])
  /// - Blur OFF: `notification_scrim_fallback` (`system_surface_dim` = `scheme.surfaceDim`)
  static Color notificationScrim(
    ColorScheme scheme, {
    bool? blurSupported,
  }) {
    final blurred = blurSupported ?? panelBlurEnabled;
    return blurred ? surfaceEffect0(scheme) : notificationScrimFallback(scheme);
  }

  /// AOSP `ActivatableNotificationView.updateColors()` (3rd-tier notification card surface):
  /// - Blur ON (`usesTransparentBackground`): `SurfaceEffectColors.surfaceEffect1` (`surface @ 0.54`)
  /// - Blur OFF (`mOpaqueColor`): `materialColorSurfaceContainer` (`scheme.surfaceContainer`)
  static Color notificationCardSurface(
    ColorScheme scheme, {
    bool? blurSupported,
  }) {
    final blurred = blurSupported ?? panelBlurEnabled;
    return blurred ? surfaceEffect1(scheme) : scheme.surfaceContainer;
  }

  /// AOSP `ShadeColors.shadePanelStandard`:
  /// `compositeColors(shade_panel_fg @ 0.32, shade_panel_bg @ 0.32)` (~53.8% alpha).
  static Color shadePanelStandard(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    final fg = (isDark ? scheme.onPrimary : scheme.primaryFixed)
        .withValues(alpha: 0.32);
    final bg = (isDark ? scheme.surfaceContainerLowest : scheme.surface)
        .withValues(alpha: 0.32);
    return Color.alphaBlend(fg, bg);
  }

  /// AOSP `ShadeColors.shadePanel(blurSupported, withScrim)`.
  /// Returns translucent frosted glass when panel blur is enabled, or opaque
  /// [shadePanelFallback] (`system_accent2_800` dark / `system_accent2_200` light)
  /// when disabled.
  static Color shadePanel(
    ColorScheme scheme, {
    bool withScrim = true,
    bool? blurSupported,
  }) {
    if (!(blurSupported ?? panelBlurEnabled)) {
      return shadePanelFallback(scheme);
    }
    final standard = shadePanelStandard(scheme);
    final base = withScrim ? Color.alphaBlend(standard, _panelScrim) : standard;
    final alpha = scheme.brightness == Brightness.dark ? 0.82 : 0.86;
    return base.withValues(alpha: alpha);
  }

  /// Top bar surface using the independent [barBlurEnabled] preference.
  static Color barPanel(
    ColorScheme scheme, {
    bool withScrim = true,
  }) {
    return shadePanel(
      scheme,
      withScrim: withScrim,
      blurSupported: barBlurEnabled,
    );
  }

  /// Subtle specular hairline border separating blurred panels from content.
  static Color panelBorder(ColorScheme scheme) {
    return scheme.brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.11)
        : Colors.black.withValues(alpha: 0.09);
  }

  /// AOSP `surface_effect_0`: accent1_100 (light) / accent1_800 (dark) @ 0.50.
  static Color surfaceEffect0(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    return (isDark ? scheme.onPrimary : scheme.primaryFixed)
        .withValues(alpha: 0.50);
  }

  /// AOSP `surface_effect_1`: neutral1 L*=98 (light) / L*=6 (dark) @ 0.54.
  /// Used for inactive QS tiles, dual-target tile bodies, and inactive tracks.
  static Color surfaceEffect1(ColorScheme scheme) {
    return scheme.surface.withValues(alpha: 0.54);
  }

  /// AOSP `surface_effect_2`: #FFFFFF @ 0.32 (light) / accent1_100 @ 0.15 (dark).
  /// Used for dual-target inactive tile inner icon circles.
  static Color surfaceEffect2(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    return isDark
        ? scheme.primaryFixed.withValues(alpha: 0.15)
        : Colors.white.withValues(alpha: 0.32);
  }

  /// AOSP `surface_effect_3`: accent1_600 @ 0.15 (light) / accent1_100 @ 0.10 (dark).
  static Color surfaceEffect3(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    return isDark
        ? scheme.primaryFixed.withValues(alpha: 0.10)
        : scheme.primary.withValues(alpha: 0.15);
  }

  /// AOSP `TileDefaults.unavailableTileColors()` background: surface @ 0.18.
  static Color unavailableTileBg(ColorScheme scheme) {
    return scheme.surface.withValues(alpha: 0.18);
  }

  /// AOSP `TileDefaults.unavailableTileColors()` foreground: onSurfaceVariant @ 0.38.
  static Color unavailableTileFg(ColorScheme scheme) {
    return scheme.onSurfaceVariant.withValues(alpha: 0.38);
  }
}

class MarialTheme {
  MarialTheme._();

  static const Duration shortMotion = Duration(milliseconds: 160);
  static const Duration mediumMotion = Duration(milliseconds: 220);
  static const Duration standardMotion = Duration(milliseconds: 280);
  static const Curve motionCurve = Curves.easeOutCubic;

  /// Flipped curve so reverse animations also move fast-then-slow instead of
  /// playing the forward curve backwards (slow-then-fast).
  static Curve get reverseMotionCurve => motionCurve.flipped;

  /// Builds a bidirectional [CurvedAnimation] that decelerates (fast-then-slow)
  /// in BOTH forward and reverse directions, matching Quick Settings.
  static CurvedAnimation curved(
    Animation<double> parent, {
    Curve curve = motionCurve,
  }) =>
      CurvedAnimation(
        parent: parent,
        curve: curve,
        reverseCurve: curve.flipped,
      );

  static ThemeData build({
    Brightness brightness = Brightness.dark,
    Color seedColor = const Color(0xFF6750A4),
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'NotoSans',
      fontFamilyFallback: const ['NotoSansCJK'],
      splashFactory: InkSparkle.splashFactory,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: Colors.transparent,
    );
  }
}
