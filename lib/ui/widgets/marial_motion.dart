import 'package:material_ui/material_ui.dart';

import '../theme/marial_theme.dart';

/// Unified fast-then-slow expandable container for Marial panels and dialogs.
///
/// Uses [MarialTheme.curved] so both expanding and collapsing decelerate
/// smoothly (fast-then-slow) instead of playing the forward curve backwards.
class MarialExpandable extends StatefulWidget {
  const MarialExpandable({
    super.key,
    required this.expanded,
    required this.child,
    this.duration = MarialTheme.mediumMotion,
    this.reverseDuration = MarialTheme.shortMotion,
    this.alignment = Alignment.topCenter,
    this.fade = true,
  });

  final bool expanded;
  final Widget child;
  final Duration duration;
  final Duration reverseDuration;
  final AlignmentGeometry alignment;
  final bool fade;

  @override
  State<MarialExpandable> createState() => _MarialExpandableState();
}

class _MarialExpandableState extends State<MarialExpandable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final CurvedAnimation _curve;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: widget.duration,
      reverseDuration: widget.reverseDuration,
      value: widget.expanded ? 1.0 : 0.0,
    );
    _curve = MarialTheme.curved(_ctrl);
  }

  @override
  void didUpdateWidget(covariant MarialExpandable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expanded != widget.expanded) {
      if (widget.expanded) {
        _ctrl.forward();
      } else {
        _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) {
        final v = _curve.value;
        if (v <= 0.001) return const SizedBox.shrink();
        Widget content = ClipRect(
          child: Align(
            alignment: widget.alignment,
            heightFactor: v,
            child: child,
          ),
        );
        if (widget.fade) {
          content = Opacity(opacity: v.clamp(0.0, 1.0), child: content);
        }
        return content;
      },
      child: widget.child,
    );
  }
}
