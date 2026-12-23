import 'package:material_ui/material_ui.dart';

import '../../services/host_window_service.dart';
import '../../settings/widgets/expressive_widgets.dart';

/// Flat AOSP 2025 Material 3 Settings gear glyph (`themed_icon_settings.xml`),
/// rendered directly with no background container so it adapts cleanly to the
/// active theme color.
class AospSettingsGearIcon extends StatelessWidget {
  const AospSettingsGearIcon({
    super.key,
    this.size = 22,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolvedColor = color ?? Theme.of(context).colorScheme.primary;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _AospSettingsGearPainter(resolvedColor),
      ),
    );
  }
}

class _AospSettingsGearPainter extends CustomPainter {
  const _AospSettingsGearPainter(this.color);

  final Color color;

  // Source geometry: AOSP packages/apps/Settings/res/drawable/themed_icon_settings.xml
  // Original path occupies [29.94..60.06] x [30.0..60.0] inside a 90x90 viewport.
  static Path _buildPath() {
    final path = Path();

    // Inner solid core circle (centered at 45.0604, 45.0, radius 5.25).
    path.addOval(
      Rect.fromCircle(center: const Offset(45.0604, 45.0), radius: 5.25),
    );

    // Outer 6-tooth flat gear outline.
    path
      ..moveTo(56.2504, 45.0)
      ..cubicTo(56.2504, 44.655, 56.2354, 44.325, 56.2054, 43.98)
      ..lineTo(60.0604, 41.07)
      ..lineTo(55.9354, 33.93)
      ..lineTo(51.4954, 35.805)
      ..cubicTo(50.9404, 35.415, 50.3554, 35.07, 49.7404, 34.785)
      ..lineTo(49.1254, 30.0)
      ..lineTo(40.8754, 30.0)
      ..lineTo(40.2754, 34.785)
      ..cubicTo(39.6604, 35.07, 39.0754, 35.415, 38.5204, 35.805)
      ..lineTo(34.0654, 33.93)
      ..lineTo(29.9404, 41.07)
      ..lineTo(33.7954, 43.98)
      ..cubicTo(33.7654, 44.325, 33.7504, 44.655, 33.7504, 45.0)
      ..cubicTo(33.7504, 45.345, 33.7654, 45.675, 33.7954, 46.02)
      ..lineTo(29.9404, 48.93)
      ..lineTo(34.0654, 56.07)
      ..lineTo(38.5054, 54.195)
      ..cubicTo(39.0604, 54.585, 39.6454, 54.93, 40.2604, 55.215)
      ..lineTo(40.8754, 60.0)
      ..lineTo(49.1254, 60.0)
      ..lineTo(49.7254, 55.215)
      ..cubicTo(50.3404, 54.93, 50.9254, 54.585, 51.4804, 54.195)
      ..lineTo(55.9204, 56.07)
      ..lineTo(60.0454, 48.93)
      ..lineTo(56.1904, 46.02)
      ..cubicTo(56.2354, 45.675, 56.2504, 45.345, 56.2504, 45.0)
      ..close();

    // Inner hollow ring cutout (even-odd fill creates the crisp flat gear ring).
    path
      ..moveTo(53.2504, 45.0)
      ..cubicTo(53.2504, 45.795, 53.1304, 46.56, 52.9204, 47.295)
      ..lineTo(56.1304, 49.725)
      ..lineTo(54.6604, 52.29)
      ..lineTo(50.9554, 50.73)
      ..cubicTo(49.8904, 51.84, 48.5254, 52.65, 46.9804, 53.025)
      ..lineTo(46.4704, 57.0)
      ..lineTo(43.5154, 57.0)
      ..lineTo(43.0204, 53.01)
      ..cubicTo(41.4904, 52.635, 40.1104, 51.825, 39.0454, 50.715)
      ..lineTo(35.3404, 52.275)
      ..lineTo(33.8704, 49.71)
      ..lineTo(37.0804, 47.28)
      ..cubicTo(36.8704, 46.545, 36.7504, 45.78, 36.7504, 44.985)
      ..cubicTo(36.7504, 44.19, 36.8704, 43.425, 37.0804, 42.69)
      ..lineTo(33.8704, 40.275)
      ..lineTo(35.3404, 37.71)
      ..lineTo(39.0454, 39.27)
      ..cubicTo(40.1104, 38.16, 41.4754, 37.35, 43.0204, 36.975)
      ..lineTo(43.5304, 33.0)
      ..lineTo(46.4854, 33.0)
      ..lineTo(46.9804, 36.99)
      ..cubicTo(48.5104, 37.365, 49.8904, 38.175, 50.9554, 39.285)
      ..lineTo(54.6604, 37.725)
      ..lineTo(56.1304, 40.29)
      ..lineTo(52.9204, 42.72)
      ..cubicTo(53.1304, 43.425, 53.2504, 44.205, 53.2504, 45.0)
      ..close();

    path.fillType = PathFillType.evenOdd;
    return path;
  }

  static final Path _cachedPath = _buildPath();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.save();
    // Map [29.0..61.0] (32x32 content box) cleanly to [0..size].
    const boxOrigin = 29.0;
    const boxExtent = 32.0;
    final scale = size.shortestSide / boxExtent;
    canvas.translate(
      (size.width - boxExtent * scale) / 2,
      (size.height - boxExtent * scale) / 2,
    );
    canvas.scale(scale, scale);
    canvas.translate(-boxOrigin, -boxOrigin);
    canvas.drawPath(_cachedPath, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AospSettingsGearPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Reusable Material 3 client-side window title bar for Marial desktop apps.
///
/// Adapts minimize/maximize controls automatically to Wayland `wm_capabilities`
/// via [windowState], supports drag-to-move, double-tap maximize, optional
/// compact back/breadcrumb navigation, leading icon, and trailing custom actions.
class MarialWindowTitleBar extends StatelessWidget {
  const MarialWindowTitleBar({
    super.key,
    required this.title,
    this.icon,
    this.breadcrumb = '',
    this.showBackButton = false,
    this.windowState = const HostWindowState(canMinimize: false),
    this.height = 48,
    this.backgroundColor,
    this.actions = const [],
    this.onBack,
    this.onStartMove,
    this.onMinimize,
    this.onToggleMaximize,
    this.onClose,
  });

  final String title;
  final Widget? icon;
  final String breadcrumb;
  final bool showBackButton;
  final HostWindowState windowState;
  final double height;
  final Color? backgroundColor;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final VoidCallback? onStartMove;
  final VoidCallback? onMinimize;
  final VoidCallback? onToggleMaximize;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fgAlpha = windowState.activated ? 1.0 : 0.68;
    final canMinimize =
        windowState.hasWmCapabilities && windowState.canMinimize;
    final canMaximize = windowState.canMaximize;

    return Container(
      height: height,
      padding: const EdgeInsets.only(left: 8, right: 10),
      color: backgroundColor ?? ExpressivePalette.pageBackground(scheme),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: onStartMove != null ? (_) => onStartMove!() : null,
              onDoubleTap:
                  canMaximize && onToggleMaximize != null
                      ? onToggleMaximize
                      : null,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedOpacity(
                    opacity: fgAlpha,
                    duration: const Duration(milliseconds: 150),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 150),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previous, ?current],
                      ),
                      transitionBuilder: (child, anim) =>
                          FadeTransition(opacity: anim, child: child),
                      child: showBackButton && onBack != null
                          ? InkWell(
                              key: ValueKey('back_$breadcrumb'),
                              onTap: onBack,
                              borderRadius: BorderRadius.circular(18),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: ExpressivePalette.cardSurface(
                                          scheme,
                                        ),
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: Icon(
                                        Icons.arrow_back_rounded,
                                        size: 18,
                                        color: scheme.onSurface,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        breadcrumb,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: scheme.onSurfaceVariant,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : Row(
                              key: ValueKey('brand_$title'),
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(width: 8),
                                if (icon != null) ...[
                                  icon!,
                                  const SizedBox(width: 9),
                                ],
                                Flexible(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.1,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(width: 8),
                ...actions,
              ],
              const SizedBox(width: 8),
              AnimatedOpacity(
                opacity: fgAlpha,
                duration: const Duration(milliseconds: 150),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (canMinimize && onMinimize != null) ...[
                      MarialWindowControlButton(
                        icon: Icons.remove_rounded,
                        iconSize: 18,
                        onTap: onMinimize!,
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (canMaximize && onToggleMaximize != null) ...[
                      MarialWindowControlButton(
                        icon: windowState.maximized
                            ? Icons.close_fullscreen_rounded
                            : Icons.open_in_full_rounded,
                        iconSize: 16,
                        onTap: onToggleMaximize!,
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (onClose != null)
                      MarialWindowControlButton(
                        icon: Icons.close_rounded,
                        iconSize: 18,
                        isClose: true,
                        onTap: onClose!,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Circular Material 3 window control button for [MarialWindowTitleBar].
class MarialWindowControlButton extends StatelessWidget {
  const MarialWindowControlButton({
    super.key,
    required this.icon,
    required this.iconSize,
    required this.onTap,
    this.isClose = false,
  });

  final IconData icon;
  final double iconSize;
  final VoidCallback onTap;
  final bool isClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = ExpressivePalette.cardSurface(scheme);
    return Material(
      color: bg,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: isClose
            ? scheme.errorContainer.withValues(alpha: 0.7)
            : scheme.onSurface.withValues(alpha: 0.08),
        splashColor: isClose
            ? scheme.error.withValues(alpha: 0.25)
            : scheme.primary.withValues(alpha: 0.18),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            icon,
            size: iconSize,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
