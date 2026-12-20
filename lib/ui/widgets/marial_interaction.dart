import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import '../../services/interaction_preferences.dart';

bool isMarialTouchOrStylus(PointerDeviceKind kind) =>
    kind == PointerDeviceKind.touch ||
    kind == PointerDeviceKind.stylus ||
    kind == PointerDeviceKind.invertedStylus;

/// Unifies primary (left-click / tap) and secondary (right-click / touch long-press)
/// interactions across mouse, stylus, and touch input while obeying live
/// [MarialInteractionPreferences].
class MarialPointerAction extends StatelessWidget {
  const MarialPointerAction({
    super.key,
    this.onPrimary,
    this.onSecondary,
    this.onSecondaryMouse,
    this.onSecondaryTouch,
    this.enabled = true,
    this.useInkWell = true,
    this.borderRadius,
    this.customBorder,
    this.hoverColor,
    this.splashColor,
    required this.child,
  });

  final VoidCallback? onPrimary;
  final VoidCallback? onSecondary;
  final VoidCallback? onSecondaryMouse;
  final VoidCallback? onSecondaryTouch;
  final bool enabled;
  final bool useInkWell;
  final BorderRadius? borderRadius;
  final ShapeBorder? customBorder;
  final Color? hoverColor;
  final Color? splashColor;
  final Widget child;

  static const Set<PointerDeviceKind> _touchDevices = {
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: MarialInteractionPreferences.instance,
      builder: (context, _) {
        final cfg = MarialInteractionPreferences.instance.config;
        final mouseSecondary =
            (enabled && cfg.rightClickSecondary)
                ? (onSecondaryMouse ?? onSecondary)
                : null;
        final touchSecondary =
            (enabled && cfg.touchLongPressSecondary)
                ? (onSecondaryTouch ?? onSecondary)
                : null;

        final Widget interactive = useInkWell
            ? InkWell(
                onTap: enabled ? onPrimary : null,
                onSecondaryTap: mouseSecondary,
                borderRadius: borderRadius,
                customBorder: customBorder,
                hoverColor: hoverColor,
                splashColor: splashColor,
                child: child,
              )
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: enabled ? onPrimary : null,
                onSecondaryTap: mouseSecondary,
                child: child,
              );

        if (touchSecondary == null) {
          return interactive;
        }

        return RawGestureDetector(
          key: ValueKey('longpress_${cfg.longPressDelayMs}'),
          behavior: HitTestBehavior.translucent,
          gestures: {
            LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<
                LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                duration: cfg.longPressDuration,
                supportedDevices: _touchDevices,
              ),
              (instance) {
                instance.onLongPress = touchSecondary;
              },
            ),
          },
          child: interactive,
        );
      },
    );
  }
}

/// Maps mouse wheel / touchpad scroll events to discrete steps or continuous
/// control deltas using [MarialInteractionPreferences].
class MarialWheelStepRegion extends StatelessWidget {
  const MarialWheelStepRegion.step({
    super.key,
    required ValueChanged<int> this.onStep,
    this.claimEvent = true,
    this.onConsumed,
    required this.child,
  })  : onDelta = null,
        baseStep = 0.05;

  const MarialWheelStepRegion.continuous({
    super.key,
    required ValueChanged<double> this.onDelta,
    this.baseStep = 0.05,
    this.claimEvent = true,
    this.onConsumed,
    required this.child,
  }) : onStep = null;

  final ValueChanged<int>? onStep;
  final ValueChanged<double>? onDelta;
  final double baseStep;
  final bool claimEvent;
  final ValueChanged<PointerScrollEvent>? onConsumed;
  final Widget child;

  void _handleSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final dy = event.scrollDelta.dy;
    final dx = event.scrollDelta.dx;
    final primary = dy.abs() >= dx.abs() ? dy : dx;
    final cfg = MarialInteractionPreferences.instance.config;

    if (onStep != null) {
      final step = cfg.wheelStepSign(primary);
      if (step == 0) return;
      if (claimEvent) {
        GestureBinding.instance.pointerSignalResolver.register(event, (_) {
          onStep!(step);
          onConsumed?.call(event);
        });
      } else {
        onStep!(step);
        onConsumed?.call(event);
      }
      return;
    }

    if (onDelta != null) {
      final delta = cfg.sliderWheelDelta(primary, baseStep: baseStep);
      if (delta == 0.0) return;
      if (claimEvent) {
        GestureBinding.instance.pointerSignalResolver.register(event, (_) {
          onDelta!(delta);
          onConsumed?.call(event);
        });
      } else {
        onDelta!(delta);
        onConsumed?.call(event);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerSignal: _handleSignal,
      child: child,
    );
  }
}
