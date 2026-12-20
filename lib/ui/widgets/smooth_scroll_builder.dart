import 'package:flutter/widgets.dart';
import 'package:scroll_animator/scroll_animator.dart';

/// Provides a self-managed [AnimatedScrollController] using [ChromiumImpulse]
/// so any scrollable subtree gets the same smooth mouse-wheel scrolling as QS.
class SmoothScrollBuilder extends StatefulWidget {
  const SmoothScrollBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, ScrollController controller)
      builder;

  @override
  State<SmoothScrollBuilder> createState() => _SmoothScrollBuilderState();
}

class _SmoothScrollBuilderState extends State<SmoothScrollBuilder> {
  final AnimatedScrollController _controller = AnimatedScrollController(
    animationFactory: const ChromiumImpulse(),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _controller);
  }
}
