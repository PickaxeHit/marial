import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import '../services/host_window_service.dart';
import 'bar_mode_controller.dart';

/// Reusable controller for top-anchored Wayland popup panels (workspace pager,
/// quick settings, calendar, notifications, etc.).
///
/// By default (`fullScreen: false`), opens a tightly-sized `overlay` layer
/// surface anchored to the target corner so GPU blit/compositing work stays
/// proportional to the panel rather than the entire display. Set
/// `fullScreen: true` only for panels that need free-floating overlays across
/// the screen (e.g. tray drag-and-drop / context menus).
class PopoverController extends ChangeNotifier {
  PopoverController({
    required this.appId,
    required HostWindowService windowService,
    required BarModeController barModeController,
    this.usePopup = false,
    this.keepWarm = true,
    this.layer = 'overlay',
    this.fullScreen = false,
    this.extendToBottom = false,
    this.anchors = const ['top', 'left'],
    this.marginLeft = 12,
    this.marginRight = 12,
    this.marginBottom = 12,
    this.gap = 8,
    this.animDuration = const Duration(milliseconds: 180),
    int initialWidth = 320,
    int initialHeight = 200,
  })  : _windowService = windowService,
        _barModeController = barModeController,
        _contentWidth = initialWidth,
        _contentHeight = initialHeight {
    _topOffset = _barModeController.visualBottomOffset + gap;
    _barModeController.addListener(_onBarModeChanged);
    _backdropSub = _windowService.onBackdropDismissed.listen((_) {
      if (_visible && !fullScreen && !_isPopup) {
        unawaited(close());
      }
    });
  }

  final String appId;
  final HostWindowService _windowService;
  final BarModeController _barModeController;
  final bool usePopup;
  final bool keepWarm;
  final String layer;
  final bool fullScreen;
  final bool extendToBottom;
  final List<String> anchors;
  int marginLeft;
  int marginRight;
  final int marginBottom;
  int gap;
  final Duration animDuration;

  int? _viewId;
  int _parentViewId = 0;
  int? _popupXOverride;
  int? _popupYOverride;
  String? _output;
  bool _visible = false;
  bool _mounted = false;
  bool _toggling = false;
  bool _closing = false;
  bool _keyboardExclusive = false;
  int _contentWidth;
  int _contentHeight;
  (int, int, int, int)? _lastInputRegion;
  (int, int, int, int, int)? _lastBlurRegion;
  int _blurGeneration = 0;
  (int, int, int, int, int, int)? _lastLayerGeom;
  (int, int, int, int)? _lastPopupGeom;
  int _topOffset = 68;
  Timer? _closeTimer;
  Timer? _focusFallbackTimer;
  Timer? _parentUnfocusTimer;
  bool _viewHasFocus = false;
  DateTime? _lastUnfocusCloseAt;
  StreamSubscription<void>? _backdropSub;

  int? get viewId => _viewId;
  int get parentViewId => _parentViewId;
  String? get targetOutput => _output;
  bool get isVisible => _visible;
  bool get isClosing => _closing;
  bool get isMounted => _viewId != null && _mounted;
  bool get isOpen => _viewId != null && _visible;

  bool isOpenOn(String? output) {
    if (!isOpen) return false;
    if (output == null || output.isEmpty) return true;
    return _output == output;
  }
  bool get _keepsViewWarm => keepWarm && !_isPopup;
  bool get _usesWarmReuse => keepWarm && !fullScreen && !_isPopup;

  void updateMargins({int? marginLeft, int? marginRight}) {
    var changed = false;
    if (marginLeft != null && marginLeft != this.marginLeft) {
      this.marginLeft = marginLeft;
      changed = true;
    }
    if (marginRight != null && marginRight != this.marginRight) {
      this.marginRight = marginRight;
      changed = true;
    }
    if (!changed) return;
    if (_viewId != null && !fullScreen && (_visible || _mounted)) {
      unawaited(_syncLayerGeometry());
    }
    notifyListeners();
  }

  void updateGap(int nextGap) {
    if (nextGap == gap) return;
    gap = nextGap;
    _topOffset = _barModeController.visualBottomOffset + gap;
    if (_viewId != null && !fullScreen && (_visible || _mounted)) {
      unawaited(_syncLayerGeometry());
    }
    notifyListeners();
  }

  int get contentWidth => _contentWidth;
  int get contentHeight => _contentHeight;
  int get topOffset => _topOffset;

  int get _effectiveMarginLeft => anchors.contains('left') ? marginLeft : 0;
  int get _effectiveMarginRight => anchors.contains('right') ? marginRight : 0;
  int get _effectiveMarginBottom => extendToBottom ? marginBottom : 0;
  List<String> get _effectiveAnchors =>
      extendToBottom && !anchors.contains('bottom')
          ? [...anchors, 'bottom']
          : anchors;
  int get _effectiveSurfaceHeight => extendToBottom ? 0 : _contentHeight;
  bool get _isPopup => usePopup && !fullScreen;
  bool get _usesFixedTopMargin => extendToBottom && !fullScreen && !_isPopup;
  int get _effectiveMarginTop => _usesFixedTopMargin ? gap : _topOffset;
  int get surfaceTopInset =>
      _usesFixedTopMargin ? (_topOffset - gap).clamp(0, 200) : 0;

  int _popupAnchorX() {
    if (_popupXOverride != null) return _popupXOverride!;
    final views = ui.PlatformDispatcher.instance.views;
    ui.FlutterView? parent;
    for (final v in views) {
      if (v.viewId == _parentViewId) {
        parent = v;
        break;
      }
    }
    parent ??= views.isNotEmpty ? views.first : null;
    if (parent != null) {
      final screenW =
          (parent.physicalSize.width / parent.devicePixelRatio).round();
      if (anchors.contains('right')) {
        return (screenW - marginRight - _contentWidth).clamp(0, screenW);
      }
      if (!anchors.contains('left')) {
        return ((screenW - _contentWidth) / 2).round().clamp(0, screenW);
      }
    }
    return marginLeft;
  }

  /// Maximum logical height available for an `xdg_popup` from its top anchor
  /// down to the bottom margin of the active output.
  int? get maxPopupHeight {
    if (!_isPopup) return null;
    final views = ui.PlatformDispatcher.instance.views;
    ui.FlutterView? parent;
    for (final v in views) {
      if (v.viewId == _parentViewId) {
        parent = v;
        break;
      }
    }
    parent ??= views.isNotEmpty ? views.first : null;

    var screenH = 0;
    if (parent != null && parent.devicePixelRatio > 0) {
      // Find the tallest view matching this output's width & DPR (the
      // full-screen wallpaper layer spans the entire output height).
      for (final v in views) {
        if (v.devicePixelRatio <= 0) continue;
        if ((v.physicalSize.width - parent.physicalSize.width).abs() <= 2 &&
            (v.devicePixelRatio - parent.devicePixelRatio).abs() < 0.05) {
          final h = (v.physicalSize.height / v.devicePixelRatio).floor();
          if (h > screenH) screenH = h;
        }
      }
    }
    if (screenH < 300) {
      for (final d in ui.PlatformDispatcher.instance.displays) {
        if (d.size.height > 0 && d.devicePixelRatio > 0) {
          final h = (d.size.height / d.devicePixelRatio).floor();
          if (h > screenH) screenH = h;
        }
      }
    }
    if (screenH < 300) return null;
    final topY = _popupYOverride ?? _topOffset;
    final avail = screenH - topY - marginBottom;
    return avail > 240 ? avail : 240;
  }

  Future<void> _syncLayerGeometry() async {
    final id = _viewId;
    if (id == null || fullScreen) return;
    if (_isPopup) {
      final px = _popupAnchorX();
      final py = _popupYOverride ?? _topOffset;
      final popupGeom = (px, py, _contentWidth, _contentHeight);
      if (_lastPopupGeom == popupGeom) return;
      _lastPopupGeom = popupGeom;
      await _windowService.configurePopup(
        viewId: id,
        x: px,
        y: py,
        width: _contentWidth,
        height: _contentHeight,
      );
      return;
    }
    final geom = (
      _contentWidth,
      _effectiveSurfaceHeight,
      _effectiveMarginTop,
      _effectiveMarginLeft,
      _effectiveMarginRight,
      _effectiveMarginBottom,
    );
    if (_lastLayerGeom == geom) return;
    _lastLayerGeom = geom;
    await _windowService.configureLayer(
      viewId: id,
      width: _contentWidth,
      height: _effectiveSurfaceHeight,
      exclusiveZone: -1,
      marginTop: _effectiveMarginTop,
      marginRight: _effectiveMarginRight,
      marginBottom: _effectiveMarginBottom,
      marginLeft: _effectiveMarginLeft,
    );
  }

  /// Pre-creates the underlying Wayland layer surface and GPU swapchain while
  /// keeping it hidden and click-through so even the very first open is instant.
  ///
  /// Tight non-fullscreen panels skip prewarm so each open maps a fresh
  /// `on_demand` layer surface, which Niri automatically focuses on initial map
  /// and unfocuses cleanly when clicking/tapping any outside window.
  Future<void> prewarm() async {
    if (!fullScreen || _isPopup || _viewId != null || _toggling) return;
    _toggling = true;
    try {
      final id = await _windowService.createLayerWindow(
        appId: appId,
        layer: layer,
        anchors: fullScreen
            ? const ['top', 'bottom', 'left', 'right']
            : anchors,
        width: fullScreen ? 0 : _contentWidth,
        height: fullScreen ? 0 : _contentHeight,
        exclusiveZone: -1,
        marginTop: fullScreen ? 0 : _topOffset,
        marginRight: fullScreen ? 0 : _effectiveMarginRight,
        marginBottom: 0,
        marginLeft: fullScreen ? 0 : _effectiveMarginLeft,
        exclusiveKeyboard: false,
      );
      if (id != null) {
        _viewId = id;
        await _windowService.setInputRegion(
          viewId: id,
          x: 0,
          y: 0,
          width: 0,
          height: 0,
        );
        notifyListeners();
      }
    } finally {
      _toggling = false;
    }
  }

  Future<void> toggle({
    required int width,
    required int height,
    bool passThrough = false,
    String? output,
    int parentView = 0,
    int? popupX,
    int? popupY,
  }) async {
    if (_toggling) return;
    _toggling = true;
    try {
      if (_isPopup) {
        if (_viewId != null &&
            _visible &&
            _output == output &&
            _parentViewId == parentView) {
          await close();
        } else {
          _closeTimer?.cancel();
          _focusFallbackTimer?.cancel();
          _parentUnfocusTimer?.cancel();
          _viewHasFocus = false;
          final staleId = _viewId;
          if (staleId != null) {
            _viewId = null;
            _mounted = false;
            _visible = false;
            unawaited(_windowService.closeWindow(staleId));
          }
          _output = output;
          _parentViewId = parentView;
          _popupXOverride = popupX;
          _popupYOverride = popupY;
          _contentWidth = width;
          _contentHeight = height;
          _topOffset = _barModeController.visualBottomOffset + gap;
          _keyboardExclusive = false;
          final px = _popupAnchorX();
          final py = _popupYOverride ?? _topOffset;
          _lastPopupGeom = (px, py, _contentWidth, _contentHeight);
          final id = await _windowService.createPopupWindow(
            appId: appId,
            parentView: _parentViewId,
            x: px,
            y: py,
            width: _contentWidth,
            height: _contentHeight,
            grab: true,
          );
          if (id != null) {
            _viewId = id;
            _mounted = true;
            _visible = true;
            notifyListeners();
          }
        }
        return;
      }
      if (!fullScreen) {
        if (_viewId != null && _visible && !_closing) {
          await close();
        } else {
          // Pressing the same top-bar button while open first triggers
          // wl_keyboard::leave (closing the panel) on pointer/touch down,
          // followed by onTap on release. Ignore that immediate re-open.
          if (!_usesWarmReuse) {
            final lastClose = _lastUnfocusCloseAt;
            if (lastClose != null &&
                DateTime.now().difference(lastClose).inMilliseconds < 280) {
              return;
            }
          }
          _closing = false;
          _closeTimer?.cancel();
          _focusFallbackTimer?.cancel();
          _lastBlurRegion = null;
          _lastInputRegion = null;
          _keyboardExclusive = false;
          _contentWidth = width;
          _contentHeight = height;
          _topOffset = _barModeController.visualBottomOffset + gap;

          if (_usesWarmReuse && _viewId != null && _output == output) {
            final id = _viewId!;
            await _syncLayerGeometry();
            unawaited(_windowService.setInputRegion(
              viewId: id,
              x: 0,
              y: extendToBottom ? surfaceTopInset : 0,
              width: extendToBottom ? _contentWidth : -1,
              height: extendToBottom ? _contentHeight : -1,
            ));
            if (extendToBottom) {
              _lastInputRegion = (0, surfaceTopInset, _contentWidth, _contentHeight);
            }
            unawaited(_windowService.setKeyboardInteractivity(
              viewId: id,
              mode: 'exclusive',
            ));
            unawaited(_windowService.setDismissBackdrop(
              ownerViewId: id,
              enabled: true,
              marginTop: _barModeController.visualBottomOffset,
              output: _output,
            ));
            _mounted = true;
            _visible = true;
            notifyListeners();
            return;
          }

          final staleId = _viewId;
          if (staleId != null) {
            _viewId = null;
            _mounted = false;
            _lastLayerGeom = null;
            unawaited(_windowService.closeWindow(staleId));
          }
          _output = output;
          final id = await _windowService.createLayerWindow(
            appId: appId,
            layer: layer,
            output: output,
            anchors: _effectiveAnchors,
            width: _contentWidth,
            height: _effectiveSurfaceHeight,
            exclusiveZone: -1,
            marginTop: _effectiveMarginTop,
            marginRight: _effectiveMarginRight,
            marginBottom: _effectiveMarginBottom,
            marginLeft: _effectiveMarginLeft,
            keyboardInteractivity: _usesWarmReuse ? 'exclusive' : 'on_demand',
          );
          if (id != null) {
            _viewId = id;
            _lastLayerGeom = (
              _contentWidth,
              _effectiveSurfaceHeight,
              _effectiveMarginTop,
              _effectiveMarginLeft,
              _effectiveMarginRight,
              _effectiveMarginBottom,
            );
            _mounted = true;
            _visible = true;
            if (_usesWarmReuse) {
              unawaited(_windowService.setDismissBackdrop(
                ownerViewId: id,
                enabled: true,
                marginTop: _barModeController.visualBottomOffset,
                output: _output,
              ));
            }
            if (extendToBottom) {
              _lastInputRegion = (0, surfaceTopInset, _contentWidth, _contentHeight);
              unawaited(_windowService.setInputRegion(
                viewId: id,
                x: 0,
                y: surfaceTopInset,
                width: _contentWidth,
                height: _contentHeight,
              ));
            }
            notifyListeners();
          }
        }
        return;
      }
      if (_viewId != null && _visible && !_closing) {
        await close();
      } else if (_viewId != null) {
        final id = _viewId!;
        _closeTimer?.cancel();
        _focusFallbackTimer?.cancel();
        _closing = false;
        _lastBlurRegion = null;
        _keyboardExclusive = false;
        _contentWidth = width;
        _contentHeight = height;
        _topOffset = _barModeController.visualBottomOffset + gap;
        await Future.wait([
          _windowService.setInputRegion(
            viewId: id,
            x: 0,
            y: 0,
            width: passThrough ? 0 : -1,
            height: passThrough ? 0 : -1,
          ),
          _windowService.setKeyboardInteractivity(
            viewId: id,
            mode: passThrough ? 'none' : 'exclusive',
          ),
        ]);
        _mounted = true;
        _visible = true;
        notifyListeners();
      } else {
        _contentWidth = width;
        _contentHeight = height;
        _topOffset = _barModeController.visualBottomOffset + gap;
        _keyboardExclusive = false;
        final id = await _windowService.createLayerWindow(
          appId: appId,
          layer: layer,
          anchors: const ['top', 'bottom', 'left', 'right'],
          width: 0,
          height: 0,
          exclusiveZone: -1,
          marginTop: 0,
          marginRight: 0,
          marginBottom: 0,
          marginLeft: 0,
          exclusiveKeyboard: !passThrough,
          keyboardInteractivity: passThrough ? 'none' : 'exclusive',
        );
        if (id != null) {
          _viewId = id;
          if (passThrough) {
            unawaited(_windowService.setInputRegion(
              viewId: id,
              x: 0,
              y: 0,
              width: 0,
              height: 0,
            ));
          }
          _mounted = true;
          _visible = true;
          notifyListeners();
        }
      }
    } finally {
      _toggling = false;
    }
  }

  Future<void> updateContentSize({
    required int width,
    required int height,
    bool syncBlur = true,
  }) async {
    if (width == _contentWidth && height == _contentHeight) return;
    _contentWidth = width;
    _contentHeight = height;
    unawaited(_syncLayerGeometry());
    if (syncBlur) {
      final prevBlur = _lastBlurRegion;
      if (prevBlur != null &&
          _visible &&
          !_closing &&
          !fullScreen &&
          prevBlur.$3 > 0 &&
          prevBlur.$4 > 0) {
        setBlurRegion(
          x: prevBlur.$1,
          y: prevBlur.$2,
          width: width,
          height: height,
          radius: prevBlur.$5,
        );
      }
    }
    notifyListeners();
  }

  void handleViewFocused() {
    _focusFallbackTimer?.cancel();
    _parentUnfocusTimer?.cancel();
    _viewHasFocus = true;
  }

  void handleViewUnfocused() {
    _viewHasFocus = false;
    _parentUnfocusTimer?.cancel();
    if (!_visible || _keyboardExclusive || _usesWarmReuse) return;
    _lastUnfocusCloseAt = DateTime.now();
    unawaited(close());
  }

  void handleParentViewUnfocused() {
    if (!_isPopup || !_visible || _closing || _viewHasFocus) return;
    _parentUnfocusTimer?.cancel();
    _parentUnfocusTimer = Timer(const Duration(milliseconds: 30), () {
      if (_visible && !_closing && !_viewHasFocus) {
        _lastUnfocusCloseAt = DateTime.now();
        unawaited(close());
      }
    });
  }

  Future<void> setKeyboardExclusive(bool exclusive) async {
    if (_keyboardExclusive == exclusive) return;
    _keyboardExclusive = exclusive;
    final id = _viewId;
    if (id != null &&
        _visible &&
        !fullScreen &&
        !_isPopup &&
        !_usesWarmReuse) {
      await _windowService.setKeyboardInteractivity(
        viewId: id,
        mode: exclusive ? 'exclusive' : 'on_demand',
      );
    }
  }

  Future<void> setInteractive(bool interactive) async {
    final id = _viewId;
    if (id == null || !fullScreen || _isPopup) return;
    await Future.wait([
      _windowService.setInputRegion(
        viewId: id,
        x: 0,
        y: 0,
        width: interactive ? -1 : 0,
        height: interactive ? -1 : 0,
      ),
      _windowService.setKeyboardInteractivity(
        viewId: id,
        mode: interactive ? 'exclusive' : 'none',
      ),
    ]);
  }

  void setInputHeight(int height) {
    if (!extendToBottom || fullScreen) return;
    final id = _viewId;
    if (id == null || !_visible) return;
    if (_isPopup) {
      final maxH = maxPopupHeight;
      final clamped = maxH != null
          ? height.clamp(120, maxH)
          : (height < 120 ? 120 : height);
      if (_contentHeight == clamped) return;
      _contentHeight = clamped;
      unawaited(_syncLayerGeometry());
      return;
    }
    final clamped = height < 120 ? 120 : height;
    final top = surfaceTopInset;
    final next = (0, top, _contentWidth, clamped);
    if (_lastInputRegion == next) return;
    _lastInputRegion = next;
    unawaited(_windowService.setInputRegion(
      viewId: id,
      x: 0,
      y: top,
      width: _contentWidth,
      height: clamped,
    ));
  }

  void setInputRect({
    required int x,
    required int y,
    required int width,
    required int height,
  }) {
    if (fullScreen || _isPopup) return;
    final id = _viewId;
    if (id == null || !_visible || _closing) return;
    final next = (x, y, width, height);
    if (_lastInputRegion == next) return;
    _lastInputRegion = next;
    unawaited(_windowService.setInputRegion(
      viewId: id,
      x: x,
      y: y,
      width: width,
      height: height,
    ));
  }

  void setBlurRegion({
    int x = 0,
    int y = 0,
    required int width,
    required int height,
    int radius = 0,
    bool deferCommit = false,
  }) {
    unawaited(setBlurRegionAsync(
      x: x,
      y: y,
      width: width,
      height: height,
      radius: radius,
      deferCommit: deferCommit,
    ));
  }

  Future<void> setBlurRegionAsync({
    int x = 0,
    int y = 0,
    required int width,
    required int height,
    int radius = 0,
    bool force = false,
    bool deferCommit = false,
  }) async {
    final id = _viewId;
    if (id == null || !_visible || _closing) {
      return;
    }
    final gen = _blurGeneration;
    final key = (x, y, width, height, radius);
    if (!force && _lastBlurRegion == key) return;
    _lastBlurRegion = key;
    final ok = await _windowService.setBlurRegion(
      viewId: id,
      x: x,
      y: y,
      width: width,
      height: height,
      radius: radius,
      deferCommit: deferCommit,
    );
    if (!ok) {
      if (_lastBlurRegion == key) _lastBlurRegion = null;
      debugPrint(
        '[blur] $appId view=$id setBlurRegion(${width}x$height r=$radius) ok=$ok visible=$_visible closing=$_closing',
      );
      return;
    }
    // Guard against async race: if the panel started closing while this
    // setBlurRegion call was in flight, immediately clear it synchronously.
    if (_blurGeneration != gen || !_visible || _closing || _viewId != id) {
      _lastBlurRegion = null;
      await _windowService.setBlurRegion(
        viewId: id,
        width: 0,
        height: 0,
        deferCommit: false,
      );
    }
  }

  void clearBlurRegion({bool deferCommit = false, bool force = false}) {
    unawaited(clearBlurRegionAsync(deferCommit: deferCommit, force: force));
  }

  Future<void> clearBlurRegionAsync({
    bool deferCommit = false,
    bool force = false,
  }) async {
    final id = _viewId;
    if (id == null) return;
    if (!force && _lastBlurRegion == null) return;
    _lastBlurRegion = null;
    await _windowService.setBlurRegion(
      viewId: id,
      width: 0,
      height: 0,
      deferCommit: deferCommit,
    );
  }

  void completeClose() {
    final id = _viewId;
    if (id == null || _visible) return;
    _blurGeneration++;
    _closeTimer?.cancel();
    _closeTimer = null;
    if (_keepsViewWarm) {
      final hadMountOrBlur = _mounted || _lastBlurRegion != null;
      unawaited(clearBlurRegionAsync(deferCommit: false, force: true));
      if (!hadMountOrBlur) return;
      _mounted = false;
      notifyListeners();
    } else {
      _lastBlurRegion = null;
      _lastLayerGeom = null;
      _viewId = null;
      _mounted = false;
      notifyListeners();
      unawaited(_windowService.closeWindow(id));
    }
  }

  Future<void> close({bool immediate = false}) async {
    final id = _viewId;
    if (id == null) return;
    if (immediate) {
      _blurGeneration++;
      _closeTimer?.cancel();
      _focusFallbackTimer?.cancel();
      _closing = false;
      _visible = false;
      _keyboardExclusive = false;
      _lastInputRegion = null;
      _mounted = false;
      if (_keepsViewWarm) {
        unawaited(clearBlurRegionAsync(deferCommit: false, force: true));
        if (_usesWarmReuse) {
          unawaited(_windowService.setDismissBackdrop(
            ownerViewId: id,
            enabled: false,
          ));
        }
        unawaited(_windowService.setInputRegion(
          viewId: id,
          x: 0,
          y: 0,
          width: 0,
          height: 0,
        ));
        unawaited(_windowService.setKeyboardInteractivity(
          viewId: id,
          mode: 'none',
        ));
        notifyListeners();
        return;
      }
      _lastBlurRegion = null;
      _lastLayerGeom = null;
      _viewId = null;
      notifyListeners();
      await _windowService.closeWindow(id);
      return;
    }
    if (!_visible || _closing) return;
    _blurGeneration++;
    _keyboardExclusive = false;
    _viewHasFocus = false;
    _parentUnfocusTimer?.cancel();
    _lastInputRegion = null;
    _focusFallbackTimer?.cancel();
    _visible = false;
    unawaited(clearBlurRegionAsync(deferCommit: false, force: true));
    notifyListeners();
    if (_isPopup) {
      _closeTimer?.cancel();
      _closeTimer = Timer(
        animDuration + const Duration(milliseconds: 120),
        completeClose,
      );
      return;
    }
    // Immediately pass pointer and keyboard input through to underlying windows
    // while keeping the Wayland surface & GPU swapchain warm for instant reopen.
    if (_usesWarmReuse) {
      unawaited(_windowService.setDismissBackdrop(
        ownerViewId: id,
        enabled: false,
      ));
    }
    unawaited(_windowService.setInputRegion(
      viewId: id,
      x: 0,
      y: 0,
      width: 0,
      height: 0,
    ));
    unawaited(_windowService.setKeyboardInteractivity(
      viewId: id,
      mode: 'none',
    ));
    _closeTimer?.cancel();
    _closeTimer = Timer(
      animDuration + const Duration(milliseconds: 120),
      completeClose,
    );
  }

  void handleViewClosed(int closedViewId) {
    if (_viewId == closedViewId) {
      _closeTimer?.cancel();
      if (_usesWarmReuse) {
        unawaited(_windowService.setDismissBackdrop(
          ownerViewId: closedViewId,
          enabled: false,
        ));
      }
      _viewId = null;
      _mounted = false;
      _visible = false;
      _closing = false;
      _viewHasFocus = false;
      _parentUnfocusTimer?.cancel();
      _lastInputRegion = null;
      _lastBlurRegion = null;
      _lastLayerGeom = null;
      notifyListeners();
    }
  }

  void _onBarModeChanged() {
    final nextTop = _barModeController.visualBottomOffset + gap;
    if (nextTop == _topOffset) return;
    _topOffset = nextTop;
    if (_viewId == null || (!_visible && !_mounted)) return;
    unawaited(_syncLayerGeometry());
    if (_usesFixedTopMargin && _visible && _viewId != null) {
      final h = _lastInputRegion?.$4 ?? _contentHeight;
      _lastInputRegion = null;
      setInputHeight(h);
      final prevBlur = _lastBlurRegion;
      if (prevBlur != null && prevBlur.$3 > 0 && prevBlur.$4 > 0) {
        setBlurRegion(
          x: prevBlur.$1,
          y: surfaceTopInset,
          width: prevBlur.$3,
          height: prevBlur.$4,
          radius: prevBlur.$5,
        );
      }
    }
    if (_usesWarmReuse && _visible && _viewId != null) {
      unawaited(_windowService.setDismissBackdrop(
        ownerViewId: _viewId!,
        enabled: true,
        marginTop: _barModeController.visualBottomOffset,
      ));
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _backdropSub?.cancel();
    _barModeController.removeListener(_onBarModeChanged);
    _focusFallbackTimer?.cancel();
    _parentUnfocusTimer?.cancel();
    _closeTimer?.cancel();
    super.dispose();
  }
}
