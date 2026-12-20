import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/host_window_service.dart';
import '../services/niri_ipc_service.dart';

enum BarMode {
  floating,
  flat,
  immersive,
}

class BarModeController extends ChangeNotifier {
  BarModeController(
    this._windowService,
    this._niriIpc, {
    BarMode initialMode = BarMode.floating,
    this.viewId = 0,
    String? outputName,
  })  : _mode = initialMode,
        _outputName = outputName;

  final HostWindowService _windowService;
  final NiriIpcService _niriIpc;
  final int viewId;
  String? _outputName;
  StreamSubscription<ShellWindowState>? _windowSub;
  StreamSubscription<Map<String, ShellWindowState>>? _windowMapSub;
  Timer? _trimSurfaceTimer;
  Timer? _peekTimer;

  String? get outputName => _outputName;

  void setOutputName(String? name) {
    if (_outputName == name) return;
    _outputName = name;
    _onWindowStateChanged(_niriIpc.windowStateForOutput(_outputName));
  }

  BarMode _mode;
  bool _peekingImmersive = false;

  BarMode get mode => _mode;
  bool get isPeekingImmersive => _peekingImmersive;

  /// Current visual bottom edge of the status bar in logical pixels from the
  /// top of the output. Popup panels use this to stay smoothly anchored below
  /// the bar across Floating / Flat / Immersive transitions.
  int get visualBottomOffset {
    if (_mode == BarMode.immersive) {
      return _peekingImmersive ? flatHeight : 0;
    }
    return _mode == BarMode.flat ? flatHeight : floatingVisualHeight;
  }

  static const int floatingHeight = 42;
  static const int floatingTopMargin = 6;
  static const int floatingVisualHeight = floatingHeight + floatingTopMargin;
  // Extra transparent bleed below the floating pills so drop shadows are never
  // clipped by the Wayland surface edge; excluded from exclusiveZone & input.
  static const int floatingShadowBleed = 8;
  static const int floatingSurfaceHeight =
      floatingVisualHeight + floatingShadowBleed;
  static const int flatHeight = 36;
  static const int immersiveTriggerHeight = 8;
  static const Duration transitionDuration = Duration(milliseconds: 220);

  void start() {
    _windowSub = _niriIpc.windowState.listen((state) {
      if (_outputName == null || _outputName!.isEmpty) {
        _onWindowStateChanged(state);
      }
    });
    _windowMapSub = _niriIpc.windowStatesByOutput.listen((map) {
      final out = _outputName;
      if (out == null || out.isEmpty) return;
      final state = map[out];
      if (state != null) {
        _onWindowStateChanged(state);
      }
    });
    final initial = _niriIpc.windowStateForOutput(_outputName);
    _onWindowStateChanged(initial);
    _windowService.configureLayer(
      viewId: viewId,
      height: _surfaceHeightFor(_mode),
      exclusiveZone: _exclusiveZoneFor(_mode),
    );
    _syncInputRegion(_inputHeightFor(_mode));
  }

  void _onWindowStateChanged(ShellWindowState state) {
    _peekTimer?.cancel();
    _peekingImmersive = false;
    final target = switch (state) {
      ShellWindowState.normal => BarMode.floating,
      ShellWindowState.maximized => BarMode.flat,
      ShellWindowState.fullscreen => BarMode.immersive,
    };
    setMode(target);
  }

  Future<void> setMode(BarMode next) async {
    if (_mode == next) return;
    final nextHeight = _surfaceHeightFor(next);
    final nextZone = _exclusiveZoneFor(next);

    _mode = next;
    _trimSurfaceTimer?.cancel();

    // Update exclusiveZone immediately at t=0 so Niri animates windows directly
    // to the target height in sync with our bar transition, while keeping the
    // surface height constant across all modes so view 0 never recreates its
    // Vulkan swapchain.
    unawaited(_windowService.configureLayer(
      viewId: viewId,
      height: nextHeight,
      exclusiveZone: nextZone,
    ));
    unawaited(_syncInputRegion(_inputHeightFor(next)));
    notifyListeners();
  }

  Future<void> peekFromImmersive() async {
    if (_mode != BarMode.immersive) return;
    _peekingImmersive = true;
    _trimSurfaceTimer?.cancel();
    unawaited(_syncInputRegion(flatHeight));
    notifyListeners();
    _peekTimer?.cancel();
    _peekTimer = Timer(const Duration(seconds: 3), () {
      if (_mode == BarMode.immersive && _peekingImmersive) {
        _peekingImmersive = false;
        notifyListeners();
        _trimSurfaceTimer?.cancel();
        _trimSurfaceTimer = Timer(
          transitionDuration + const Duration(milliseconds: 30),
          () {
            if (_mode == BarMode.immersive && !_peekingImmersive) {
              unawaited(_syncInputRegion(immersiveTriggerHeight));
            }
          },
        );
      }
    });
  }

  int _surfaceHeightFor(BarMode mode) {
    // Keep the surface height constant across Floating / Flat / Immersive so
    // Bar transitions never resize the Wayland layer surface or recreate the
    // Vulkan swapchain on view 0. Exclusive zone, input region, and blur
    // region keep the bottom area transparent and click-through.
    return floatingSurfaceHeight;
  }

  int _exclusiveZoneFor(BarMode mode) {
    return switch (mode) {
      BarMode.floating => floatingVisualHeight,
      BarMode.flat => flatHeight,
      BarMode.immersive => 0,
    };
  }

  int _inputHeightFor(BarMode mode) {
    return switch (mode) {
      BarMode.floating => floatingVisualHeight,
      BarMode.flat => flatHeight,
      BarMode.immersive => immersiveTriggerHeight,
    };
  }

  String? _lastBlurKey;

  Future<void> setBlurRegions(
    List<({int x, int y, int width, int height, int radius})> rects, {
    bool deferCommit = false,
  }) async {
    final key = rects
        .map((r) => '${r.x},${r.y},${r.width},${r.height},${r.radius}')
        .join(';');
    if (_lastBlurKey == key) return;
    _lastBlurKey = key;
    await _windowService.setBlurRegions(
      viewId: viewId,
      rects: rects,
      deferCommit: deferCommit,
      isBar: true,
    );
  }

  Future<void> clearBlurRegion({bool deferCommit = false}) =>
      setBlurRegions(const [], deferCommit: deferCommit);

  Future<void> _syncInputRegion(int height) {
    return _windowService.setInputRegion(
      viewId: viewId,
      x: 0,
      y: 0,
      width: 100000,
      height: height,
    );
  }

  @override
  void dispose() {
    _windowSub?.cancel();
    _windowMapSub?.cancel();
    _trimSurfaceTimer?.cancel();
    _peekTimer?.cancel();
    super.dispose();
  }
}
