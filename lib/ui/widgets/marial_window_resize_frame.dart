import 'package:material_ui/material_ui.dart';
import '../../services/host_window_service.dart';

/// Invisible CSD edge/corner hitboxes that trigger native `xdg_toplevel_resize`
/// immediately on pointer press when the window is not maximized.
class MarialWindowResizeFrame extends StatelessWidget {
  const MarialWindowResizeFrame({
    super.key,
    required this.enabled,
    required this.onStartResize,
    required this.child,
  });

  final bool enabled;
  final ValueChanged<int> onStartResize;
  final Widget child;

  static const double _edge = 6.0;
  static const double _corner = 12.0;

  Widget _zone({
    required MouseCursor cursor,
    required int edges,
    double? left,
    double? right,
    double? top,
    double? bottom,
    double? width,
    double? height,
  }) {
    return Positioned(
      left: left,
      right: right,
      top: top,
      bottom: bottom,
      width: width,
      height: height,
      child: MouseRegion(
        cursor: cursor,
        opaque: false,
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (event) {
            if (event.buttons == 1 || event.buttons == 0) {
              onStartResize(edges);
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return Stack(
      children: [
        child,
        _zone(
          cursor: SystemMouseCursors.resizeUpDown,
          edges: XdgResizeEdge.top,
          left: _corner,
          right: _corner,
          top: 0,
          height: _edge,
        ),
        _zone(
          cursor: SystemMouseCursors.resizeUpDown,
          edges: XdgResizeEdge.bottom,
          left: _corner,
          right: _corner,
          bottom: 0,
          height: _edge,
        ),
        _zone(
          cursor: SystemMouseCursors.resizeLeftRight,
          edges: XdgResizeEdge.left,
          top: _corner,
          bottom: _corner,
          left: 0,
          width: _edge,
        ),
        _zone(
          cursor: SystemMouseCursors.resizeLeftRight,
          edges: XdgResizeEdge.right,
          top: _corner,
          bottom: _corner,
          right: 0,
          width: _edge,
        ),
        _zone(
          cursor: SystemMouseCursors.resizeUpLeftDownRight,
          edges: XdgResizeEdge.topLeft,
          left: 0,
          top: 0,
          width: _corner,
          height: _corner,
        ),
        _zone(
          cursor: SystemMouseCursors.resizeUpRightDownLeft,
          edges: XdgResizeEdge.topRight,
          right: 0,
          top: 0,
          width: _corner,
          height: _corner,
        ),
        _zone(
          cursor: SystemMouseCursors.resizeUpRightDownLeft,
          edges: XdgResizeEdge.bottomLeft,
          left: 0,
          bottom: 0,
          width: _corner,
          height: _corner,
        ),
        _zone(
          cursor: SystemMouseCursors.resizeUpLeftDownRight,
          edges: XdgResizeEdge.bottomRight,
          right: 0,
          bottom: 0,
          width: _corner,
          height: _corner,
        ),
      ],
    );
  }
}
