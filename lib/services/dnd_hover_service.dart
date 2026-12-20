import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class DndHoverEvent {
  const DndHoverEvent({
    required this.viewId,
    required this.x,
    required this.y,
  });

  final int viewId;
  final double x;
  final double y;
}

class DndHoverService {
  DndHoverService({MethodChannel? channel})
      : _channel = channel ??
            const MethodChannel('flutter_wayland/dnd', JSONMethodCodec());

  final MethodChannel _channel;
  final ValueNotifier<DndHoverEvent?> hover = ValueNotifier(null);

  void start() {
    _channel.setMethodCallHandler(_handleCall);
  }

  Future<dynamic> _handleCall(MethodCall call) async {
    if (call.method == 'hover' && call.arguments is Map) {
      final args = call.arguments as Map;
      final viewId = (args['viewId'] as num?)?.toInt() ?? 0;
      final x = (args['x'] as num?)?.toDouble() ?? 0;
      final y = (args['y'] as num?)?.toDouble() ?? 0;
      hover.value = DndHoverEvent(viewId: viewId, x: x, y: y);
    } else if (call.method == 'leave') {
      hover.value = null;
    }
    return null;
  }

  void dispose() {
    _channel.setMethodCallHandler(null);
    hover.dispose();
  }
}
