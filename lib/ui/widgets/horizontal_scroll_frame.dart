import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// Wraps a horizontally scrollable child with clean rounded clipping and a
/// minimal Material 3 bottom scroll track that appears only when content
/// overflows horizontally.
class HorizontalScrollFrame extends StatefulWidget {
  const HorizontalScrollFrame({
    super.key,
    required this.controller,
    required this.child,
    this.borderRadius = 0.0,
    this.trackHeight = 3.0,
    this.trackBottomOffset = 2.0,
    this.trackHorizontalInset = 2.0,
  });

  final ScrollController controller;
  final Widget child;
  final double borderRadius;
  final double trackHeight;
  final double trackBottomOffset;
  final double trackHorizontalInset;

  @override
  State<HorizontalScrollFrame> createState() => _HorizontalScrollFrameState();
}

class _HorizontalScrollFrameState extends State<HorizontalScrollFrame> {
  double _offset = 0.0;
  double _maxExtent = 0.0;
  double _viewport = 0.0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_update);
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void didUpdateWidget(covariant HorizontalScrollFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_update);
      widget.controller.addListener(_update);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_update);
    super.dispose();
  }

  void _update() {
    if (!mounted || !widget.controller.hasClients) return;
    final pos = widget.controller.position;
    final nextOffset = pos.pixels;
    final nextMax = pos.maxScrollExtent;
    final nextViewport = pos.viewportDimension;
    if ((nextOffset - _offset).abs() > 0.5 ||
        (nextMax - _maxExtent).abs() > 0.5 ||
        (nextViewport - _viewport).abs() > 0.5) {
      setState(() {
        _offset = nextOffset;
        _maxExtent = nextMax;
        _viewport = nextViewport;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scrollable = _maxExtent > 1.0 && _viewport > 0.0;

    final clippedChild = widget.borderRadius > 0
        ? ClipRRect(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            child: widget.child,
          )
        : widget.child;

    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _update();
        return false;
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: clippedChild),
          if (scrollable)
            Positioned(
              left: widget.trackHorizontalInset,
              right: widget.trackHorizontalInset,
              bottom: widget.trackBottomOffset,
              height: widget.trackHeight,
              child: IgnorePointer(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final trackW = constraints.maxWidth;
                    if (trackW <= 0) return const SizedBox.shrink();
                    final totalContent = _viewport + _maxExtent;
                    final thumbFraction =
                        (_viewport / totalContent).clamp(0.12, 1.0);
                    final thumbW = math
                        .max(20.0, trackW * thumbFraction)
                        .clamp(0.0, trackW);
                    final progress = (_offset / _maxExtent).clamp(0.0, 1.0);
                    final thumbLeft = (trackW - thumbW) * progress;
                    final radius = BorderRadius.circular(widget.trackHeight / 2);

                    return Stack(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest
                                .withValues(alpha: 0.42),
                            borderRadius: radius,
                          ),
                        ),
                        Positioned(
                          left: thumbLeft,
                          top: 0,
                          bottom: 0,
                          width: thumbW,
                          child: Container(
                            decoration: BoxDecoration(
                              color: scheme.onSurfaceVariant
                                  .withValues(alpha: 0.55),
                              borderRadius: radius,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
