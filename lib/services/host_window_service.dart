import 'dart:async';
import 'package:flutter/services.dart';
import '../ui/theme/marial_theme.dart';

/// Standard `xdg_toplevel_resize_edge` bitmask values.
abstract final class XdgResizeEdge {
  static const int top = 1;
  static const int bottom = 2;
  static const int left = 4;
  static const int topLeft = 5;
  static const int bottomLeft = 6;
  static const int right = 8;
  static const int topRight = 9;
  static const int bottomRight = 10;
}

class HostWindowState {
  const HostWindowState({
    this.viewId = 0,
    this.maximized = false,
    this.fullscreen = false,
    this.activated = true,
    this.hasWmCapabilities = false,
    this.canWindowMenu = true,
    this.canMaximize = true,
    this.canFullscreen = true,
    this.canMinimize = true,
    this.serverSideDecorations = false,
  });

  factory HostWindowState.fromJson(Map<dynamic, dynamic> raw) {
    return HostWindowState(
      viewId: (raw['viewId'] as num?)?.toInt() ?? 0,
      maximized: raw['maximized'] as bool? ?? false,
      fullscreen: raw['fullscreen'] as bool? ?? false,
      activated: raw['activated'] as bool? ?? true,
      hasWmCapabilities: raw['hasWmCapabilities'] as bool? ?? false,
      canWindowMenu: raw['canWindowMenu'] as bool? ?? true,
      canMaximize: raw['canMaximize'] as bool? ?? true,
      canFullscreen: raw['canFullscreen'] as bool? ?? true,
      canMinimize: raw['canMinimize'] as bool? ?? true,
      serverSideDecorations: raw['serverSideDecorations'] as bool? ?? false,
    );
  }

  final int viewId;
  final bool maximized;
  final bool fullscreen;
  final bool activated;
  final bool hasWmCapabilities;
  final bool canWindowMenu;
  final bool canMaximize;
  final bool canFullscreen;
  final bool canMinimize;
  final bool serverSideDecorations;

  @override
  bool operator ==(Object other) =>
      other is HostWindowState &&
      other.viewId == viewId &&
      other.maximized == maximized &&
      other.fullscreen == fullscreen &&
      other.activated == activated &&
      other.hasWmCapabilities == hasWmCapabilities &&
      other.canWindowMenu == canWindowMenu &&
      other.canMaximize == canMaximize &&
      other.canFullscreen == canFullscreen &&
      other.canMinimize == canMinimize &&
      other.serverSideDecorations == serverSideDecorations;

  @override
  int get hashCode => Object.hash(
        viewId,
        maximized,
        fullscreen,
        activated,
        hasWmCapabilities,
        canWindowMenu,
        canMaximize,
        canFullscreen,
        canMinimize,
        serverSideDecorations,
      );
}

class HostWindowService {
  HostWindowService({MethodChannel? channel})
      : _channel = channel ??
            const MethodChannel('flutter_wayland/window', JSONMethodCodec()) {
    _channel.setMethodCallHandler(_handleHostCall);
  }

  final MethodChannel _channel;
  final StreamController<void> _backdropDismissController =
      StreamController<void>.broadcast();
  final StreamController<HostWindowState> _windowStateController =
      StreamController<HostWindowState>.broadcast();
  final Set<int> _backdropOwners = <int>{};

  Stream<void> get onBackdropDismissed => _backdropDismissController.stream;
  Stream<HostWindowState> get onWindowStateChanged =>
      _windowStateController.stream;

  Future<dynamic> _handleHostCall(MethodCall call) async {
    if (call.method == 'backdropDismissed') {
      _backdropOwners.clear();
      _backdropDismissController.add(null);
    } else if (call.method == 'windowStateChanged') {
      final raw = call.arguments;
      if (raw is Map) {
        _windowStateController.add(HostWindowState.fromJson(raw));
      }
    }
    return null;
  }

  Future<HostWindowState?> getWindowState({int viewId = 0}) async {
    try {
      final raw = await _channel.invokeMethod<dynamic>('getWindowState', {
        'viewId': viewId,
      });
      if (raw is Map) {
        return HostWindowState.fromJson(raw);
      }
      return null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> configureLayer({
    int viewId = 0,
    int width = 0,
    required int height,
    required int exclusiveZone,
    int marginTop = 0,
    int marginRight = 0,
    int marginBottom = 0,
    int marginLeft = 0,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>('configureLayer', {
        'viewId': viewId,
        'width': width,
        'height': height,
        'exclusiveZone': exclusiveZone,
        'marginTop': marginTop,
        'marginRight': marginRight,
        'marginBottom': marginBottom,
        'marginLeft': marginLeft,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> setLayerOutput({
    int viewId = 0,
    String? output,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>('setLayerOutput', {
        'viewId': viewId,
        'output': output,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<int?> createLayerWindow({
    required String appId,
    String layer = 'top',
    List<String> anchors = const ['top', 'right'],
    int width = 360,
    int height = 480,
    int exclusiveZone = 0,
    int marginTop = 8,
    int marginRight = 12,
    int marginBottom = 0,
    int marginLeft = 0,
    bool exclusiveKeyboard = false,
    String? keyboardInteractivity,
    String? output,
  }) async {
    try {
      return await _channel.invokeMethod<int>('createWindow', {
        'role': 'layer',
        'appId': appId,
        'layer': layer,
        'anchors': anchors,
        'width': width,
        'height': height,
        'exclusiveZone': exclusiveZone,
        'marginTop': marginTop,
        'marginRight': marginRight,
        'marginBottom': marginBottom,
        'marginLeft': marginLeft,
        'exclusiveKeyboard': exclusiveKeyboard,
        'keyboardInteractivity': ?keyboardInteractivity,
        'output': ?output,
      });
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<int?> createPopupWindow({
    required String appId,
    int parentView = 0,
    required int x,
    required int y,
    required int width,
    required int height,
    bool grab = true,
  }) async {
    try {
      return await _channel.invokeMethod<int>('createWindow', {
        'role': 'popup',
        'appId': appId,
        'parentView': parentView,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
        'grab': grab,
      });
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> configurePopup({
    required int viewId,
    required int x,
    required int y,
    required int width,
    required int height,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>('configurePopup', {
        'viewId': viewId,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> setInputRegion({
    int viewId = 0,
    required int x,
    required int y,
    required int width,
    required int height,
  }) async {
    try {
      final result = await _channel.invokeMethod<bool>('setInputRegion', {
        'viewId': viewId,
        'x': x,
        'y': y,
        'width': width,
        'height': height,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> setBlurRegion({
    int viewId = 0,
    int x = 0,
    int y = 0,
    required int width,
    required int height,
    int radius = 0,
    bool deferCommit = false,
    bool isBar = false,
  }) async {
    final enabled = isBar
        ? MarialShadeColors.barBlurEnabled
        : MarialShadeColors.panelBlurEnabled;
    final effW = enabled ? width : 0;
    final effH = enabled ? height : 0;
    final effR = enabled ? radius : 0;
    try {
      final result = await _channel.invokeMethod<bool>('setBlurRegion', {
        'viewId': viewId,
        'x': enabled ? x : 0,
        'y': enabled ? y : 0,
        'width': effW,
        'height': effH,
        'radius': effR,
        if (deferCommit) 'deferCommit': true,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> setBlurRegions({
    int viewId = 0,
    required List<({int x, int y, int width, int height, int radius})> rects,
    bool deferCommit = false,
    bool isBar = false,
  }) async {
    final enabled = isBar
        ? MarialShadeColors.barBlurEnabled
        : MarialShadeColors.panelBlurEnabled;
    final effRects = enabled ? rects : const [];
    try {
      final result = await _channel.invokeMethod<bool>('setBlurRegion', {
        'viewId': viewId,
        if (deferCommit) 'deferCommit': true,
        'rects': [
          for (final r in effRects)
            {
              'x': r.x,
              'y': r.y,
              'width': r.width,
              'height': r.height,
              'radius': r.radius,
            },
        ],
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> setKeyboardInteractivity({
    int viewId = 0,
    bool exclusive = false,
    String? mode,
  }) async {
    try {
      final result =
          await _channel.invokeMethod<bool>('setKeyboardInteractivity', {
        'viewId': viewId,
        if (mode != null) 'mode': mode else 'exclusive': exclusive,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> setDismissBackdrop({
    required int ownerViewId,
    required bool enabled,
    int marginTop = 0,
    String? output,
  }) async {
    if (enabled) {
      _backdropOwners.add(ownerViewId);
    } else {
      _backdropOwners.remove(ownerViewId);
      if (_backdropOwners.isNotEmpty) return true;
    }
    try {
      final result =
          await _channel.invokeMethod<bool>('setDismissBackdrop', {
        'enabled': enabled,
        'marginTop': marginTop,
        if (output != null && output.isNotEmpty) 'output': output,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> closeWindow(int viewId) async {
    try {
      final result = await _channel.invokeMethod<bool>('closeWindow', viewId);
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> setTitle(String title, {int viewId = 0}) async {
    try {
      final result = await _channel.invokeMethod<bool>('setTitle', {
        'viewId': viewId,
        'title': title,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> setBackgroundColor(int argb, {int viewId = 0}) async {
    try {
      final result = await _channel.invokeMethod<bool>('setBackgroundColor', {
        'viewId': viewId,
        'color': argb,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> startMove({int viewId = 0}) async {
    try {
      final result = await _channel.invokeMethod<bool>('startMove', {
        'viewId': viewId,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> startResize(int edges, {int viewId = 0}) async {
    try {
      final result = await _channel.invokeMethod<bool>('startResize', {
        'viewId': viewId,
        'edges': edges,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> setMaximized(bool maximized, {int viewId = 0}) async {
    try {
      final result = await _channel.invokeMethod<bool>('setMaximized', {
        'viewId': viewId,
        'maximized': maximized,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> toggleMaximize({int viewId = 0}) async {
    try {
      final result = await _channel.invokeMethod<bool>('toggleMaximize', {
        'viewId': viewId,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> minimize({int viewId = 0}) async {
    try {
      final result = await _channel.invokeMethod<bool>('minimize', {
        'viewId': viewId,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> requestClose({int viewId = 0}) async {
    try {
      final result = await _channel.invokeMethod<bool>('requestClose', {
        'viewId': viewId,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
