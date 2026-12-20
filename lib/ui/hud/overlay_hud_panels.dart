import 'package:material_ui/material_ui.dart';
import '../../l10n/l10n.dart';
import '../../state/overlay_hud_controller.dart';
import '../theme/marial_theme.dart';
import '../widgets/marial_animated_icons.dart';

class VolumeOsdPanel extends StatelessWidget {
  const VolumeOsdPanel({super.key, required this.controller});

  final OverlayHudController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final rawVol = controller.rawVolumeLevel.clamp(0.0, 1.0);
        final muted = controller.volumeMuted || rawVol <= 0.005;
        final pct = (rawVol * 100).round();

        return Center(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Material(
              color: scheme.surfaceContainerHigh,
              elevation: 0,
              shape: StadiumBorder(
                side: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                  width: 1,
                ),
              ),
              child: SizedBox(
                height: 44,
                width: 240,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      AnimatedVolumeIcon(
                        volume: rawVol,
                        muted: muted,
                        size: 20,
                        color: muted
                            ? scheme.onSurfaceVariant
                            : scheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: SizedBox(
                            height: 6,
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: ColoredBox(
                                    color: scheme.surfaceContainerHighest,
                                  ),
                                ),
                                AnimatedFractionallySizedBox(
                                  duration: const Duration(milliseconds: 70),
                                  curve: MarialTheme.motionCurve,
                                  alignment: Alignment.centerLeft,
                                  widthFactor: rawVol,
                                  heightFactor: 1.0,
                                  child: ColoredBox(
                                    color: muted
                                        ? scheme.onSurfaceVariant
                                            .withValues(alpha: 0.45)
                                        : scheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 40,
                        child: Text(
                          muted && pct == 0
                              ? AppLocalizations.of(context).hudMute
                              : '$pct%',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: muted
                                ? scheme.onSurfaceVariant
                                : scheme.onSurface,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class RotationHintFab extends StatelessWidget {
  const RotationHintFab({super.key, required this.controller});

  final OverlayHudController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark
        ? const Color(0xEB0A0A0C)
        : scheme.inverseSurface.withValues(alpha: 0.92);
    final fgColor = isDark ? Colors.white : scheme.onInverseSurface;

    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.65, end: 1.0),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutBack,
        builder: (context, scale, child) {
          return Transform.scale(scale: scale, child: child);
        },
        child: Tooltip(
          message: AppLocalizations.of(context).hudRotateScreen,
          child: Material(
            color: bgColor,
            elevation: 0,
            shape: CircleBorder(
              side: BorderSide(
                color: Colors.white.withValues(alpha: isDark ? 0.08 : 0.14),
                width: 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: controller.acceptRotation,
              onSecondaryTap: controller.dismissRotation,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: AnimatedRotationSuggestionIcon(
                    size: 24,
                    color: fgColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
