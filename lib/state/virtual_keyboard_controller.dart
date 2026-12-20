import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../services/fcitx5_service.dart';
import '../services/host_window_service.dart';
import '../services/interaction_preferences.dart';
import '../services/virtual_keyboard_service.dart';

enum KeyboardLayout {
  pinyin,
  english,
  numpad,
  symbols1,
  symbols2,
  textEdit,
  tkl87,
}

enum ShiftState {
  off,
  once,
  locked,
  lockedShiftOnce,
}

/// Direct in-process target used when reusing the Marial VKB inside overlays
/// such as the lock screen password field or polkit authentication dialog.
class DirectTextInputTarget {
  const DirectTextInputTarget({
    required this.onInsertText,
    required this.onBackspace,
    this.onDeleteForward,
    this.onMoveCursor,
    required this.onSubmit,
    this.onEscape,
    this.onClose,
  });

  final ValueChanged<String> onInsertText;
  final VoidCallback onBackspace;
  final VoidCallback? onDeleteForward;
  final ValueChanged<int>? onMoveCursor;
  final VoidCallback onSubmit;
  final VoidCallback? onEscape;
  final VoidCallback? onClose;
}

class VirtualKeyboardController extends ChangeNotifier {
  VirtualKeyboardController(
    this._windowService,
    this._vkbService, {
    Fcitx5Service? fcitx5Service,
    DirectTextInputTarget? directTarget,
  })  : _fcitx5 = fcitx5Service,
        _directTarget = directTarget {
    if (_directTarget != null) {
      _layout = KeyboardLayout.english;
      _lastAlphaLayout = KeyboardLayout.english;
      _isOpen = true;
      _isMounted = true;
    } else {
      _vkbService?.setFcitxStateListener(_handleFcitxState);
      _lastVirtualKeyboardEnabled =
          MarialInteractionPreferences.instance.config.virtualKeyboardEnabled;
      MarialInteractionPreferences.instance
          .addListener(_onInteractionPreferencesChanged);
    }
  }

  /// Creates a standalone embedded controller that reuses the real VKB UI
  /// without creating a Wayland layer surface or touching fcitx5.
  factory VirtualKeyboardController.embedded(DirectTextInputTarget target) {
    return VirtualKeyboardController(
      null,
      null,
      directTarget: target,
    );
  }

  static const Size defaultSize = Size(540, 326);
  static const Size defaultTklSize = Size(840, 344);
  static const double minWidth = 360;
  static const double maxWidth = 1120;
  static const double minHeight = 236;
  static const double maxHeight = 520;
  static const Duration animationDuration = Duration(milliseconds: 200);

  final HostWindowService? _windowService;
  final VirtualKeyboardService? _vkbService;
  final Fcitx5Service? _fcitx5;
  final DirectTextInputTarget? _directTarget;
  StreamSubscription<Fcitx5Snapshot>? _fcitx5Sub;

  bool get isEmbedded => _directTarget != null;

  int? _viewId;
  String? _boundOutput;
  bool _opening = false;
  bool _isOpen = false;
  bool _isMounted = false;
  bool _vkbAvailable = false;

  KeyboardLayout _layout = KeyboardLayout.pinyin;
  KeyboardLayout _lastAlphaLayout = KeyboardLayout.pinyin;
  ShiftState _shiftState = ShiftState.off;
  DateTime? _lastShiftTap;
  bool _ctrlActive = false;
  bool _altActive = false;
  bool _superActive = false;
  bool _selectMode = false;
  bool _resizeMode = false;
  bool _candidatesExpanded = false;

  Offset? _position;
  final ValueNotifier<int> positionTick = ValueNotifier<int>(0);
  Size _size = defaultSize;
  Size? _savedCompactSize;
  Size _screenSize = const Size(1280, 800);
  Rect? _lastInputRect;

  FcitxState _fcitx = const FcitxState();
  Timer? _closeTimer;
  Timer? _autoCloseTimer;
  Timer? _deferredAutoOpenTimer;
  Timer? _resizeModeTimer;
  bool _hasPhysicalKeyboard = false;
  bool _userDisabled = false;
  bool _lastVirtualKeyboardEnabled = true;
  bool _openedAutomatically = false;
  bool _internalTextInputActive = false;

  bool Function()? shouldSuppressAutoOpen;
  bool Function()? shouldDeferAutoOpen;
  bool Function()? shouldSuppressAutoClose;
  String? Function()? resolveTargetOutput;

  int? get viewId => _viewId;
  bool get isOpen => _isOpen;
  bool get isMounted => _isMounted;
  bool get vkbAvailable => _vkbAvailable;
  bool get hasPhysicalKeyboard => _hasPhysicalKeyboard;
  bool get userDisabled => _userDisabled;
  bool get virtualKeyboardEnabled =>
      isEmbedded ||
      MarialInteractionPreferences.instance.config.virtualKeyboardEnabled;

  void _onInteractionPreferencesChanged() {
    final enabled = virtualKeyboardEnabled;
    if (enabled == _lastVirtualKeyboardEnabled) return;
    _lastVirtualKeyboardEnabled = enabled;
    if (!enabled) {
      _closeTimer?.cancel();
      _closeTimer = null;
      _autoCloseTimer?.cancel();
      _autoCloseTimer = null;
      _deferredAutoOpenTimer?.cancel();
      _deferredAutoOpenTimer = null;
      _openedAutomatically = false;
      _isOpen = false;
      _isMounted = false;
      _resizeMode = false;
      _candidatesExpanded = false;
      _selectMode = false;
      _ctrlActive = false;
      _altActive = false;
      _superActive = false;
      _lastInputRect = null;
      unawaited(_fcitx5?.setPanelVkbOpen(false));
      final vid = _viewId;
      if (vid != null && _windowService != null) {
        _viewId = null;
        unawaited(_windowService.closeWindow(vid));
      }
    }
    notifyListeners();
  }

  void toggleUserDisabled() {
    _userDisabled = !_userDisabled;
    if (_userDisabled && _isOpen) {
      unawaited(close());
    }
    notifyListeners();
  }

  KeyboardLayout get layout => _layout;
  KeyboardLayout get lastAlphaLayout => _lastAlphaLayout;
  ShiftState get shiftState => _shiftState;
  bool get ctrlActive => _ctrlActive;
  bool get altActive => _altActive;
  bool get superActive => _superActive;
  bool get selectMode => _selectMode;
  bool get resizeMode => _resizeMode;
  bool get candidatesExpanded => _candidatesExpanded;

  Size get size => _size;
  Offset get position => _position ?? _defaultPosition(_screenSize, _size);
  FcitxState get fcitx => _fcitx;

  bool get isPinyinActive => _lastAlphaLayout == KeyboardLayout.pinyin;
  bool get isComposing => _fcitx.isComposing;
  // Physical-keyboard candidate popup is rendered natively by fcitx5-marialui
  // via zwp_input_popup_surface_v2 so it follows the exact Wayland cursor.
  bool get showFloatingCandidateBar => false;
  bool get fcitxAvailable =>
      _fcitx.connected || (_fcitx5?.current.available ?? false);
  bool get isImeActive {
    if (_fcitx.connected && _fcitx.imName.isNotEmpty) {
      return _fcitx.enabled || !_fcitx.imName.startsWith('keyboard-');
    }
    final snap = _fcitx5?.current;
    if (snap != null && snap.available) {
      return snap.isImeActive ||
          (snap.currentIm.isNotEmpty && !snap.currentIm.startsWith('keyboard-'));
    }
    return false;
  }

  String get imBadgeLabel {
    final snap = _fcitx5?.current;
    if (_fcitx.imLabel.trim().isNotEmpty && _fcitx.imLabel.trim().length <= 3) {
      return _fcitx.imLabel.trim();
    }
    if (snap != null && snap.available && snap.currentIm.isNotEmpty) {
      return snap.currentShortBadge;
    }
    if (_fcitx.imName.startsWith('keyboard-')) {
      final layout =
          _fcitx.imName.substring('keyboard-'.length).split('-').first;
      return layout.isNotEmpty ? layout.toUpperCase() : 'KB';
    }
    if (_fcitx.imName.isNotEmpty) {
      return _fcitx.imName.length <= 2
          ? _fcitx.imName.toUpperCase()
          : _fcitx.imName.substring(0, 2).toUpperCase();
    }
    return 'EN';
  }

  String get imDisplayName {
    final snap = _fcitx5?.current;
    if (snap != null && snap.available) {
      final info = snap.currentImInfo ?? snap.infoFor(snap.currentIm);
      if (info != null && info.displayName.isNotEmpty) {
        return info.displayName;
      }
    }
    if (_fcitx.imLabel.trim().isNotEmpty) return _fcitx.imLabel.trim();
    if (_fcitx.imName.isNotEmpty) return _fcitx.imName;
    return imBadgeLabel;
  }
  bool get isLettersUpper =>
      _shiftState == ShiftState.once || _shiftState == ShiftState.locked;
  bool get isSymbolsShifted =>
      _shiftState == ShiftState.once ||
      _shiftState == ShiftState.lockedShiftOnce;
  bool get isCapsLocked =>
      _shiftState == ShiftState.locked ||
      _shiftState == ShiftState.lockedShiftOnce;
  bool get isShiftActive =>
      _shiftState == ShiftState.once ||
      _shiftState == ShiftState.lockedShiftOnce;

  Offset _defaultPosition(Size screen, Size box) {
    final left = ((screen.width - box.width) / 2).clamp(12.0, double.infinity);
    final top = (screen.height - box.height - 28).clamp(48.0, double.infinity);
    return Offset(left, top);
  }

  Future<void> start() async {
    if (_vkbService == null) return;
    _vkbAvailable = await _vkbService.isVkbAvailable();
    _hasPhysicalKeyboard = await _vkbService.hasPhysicalKeyboard();
    _vkbService.startPhysicalKeyboardMonitor(_handlePhysicalKeyboardChanged);
    if (_fcitx5 != null) {
      _fcitx5Sub = _fcitx5.snapshots.listen((_) => notifyListeners());
      unawaited(_fcitx5.start(loadAvailable: false));
    }
    final state = await _vkbService.getFcitxState();
    _handleFcitxState(state);
  }

  void _handlePhysicalKeyboardChanged(bool hasKeyboard) {
    if (_hasPhysicalKeyboard == hasKeyboard) return;
    _hasPhysicalKeyboard = hasKeyboard;
    if (hasKeyboard) {
      if (_isOpen && _openedAutomatically) {
        _autoCloseTimer?.cancel();
        _openedAutomatically = false;
        unawaited(close());
      }
    } else if (!_isOpen && (_fcitx.focused || _internalTextInputActive)) {
      unawaited(_openAutomatically());
    }
    notifyListeners();
  }

  void setInternalTextInputActive(bool active) {
    if (_internalTextInputActive == active) return;
    _internalTextInputActive = active;
    if (active) {
      _autoCloseTimer?.cancel();
      _autoCloseTimer = null;
      if (!_hasPhysicalKeyboard && !_isOpen) {
        unawaited(_openAutomatically());
      }
    } else {
      _scheduleAutoClose();
    }
  }

  Future<void> _openAutomatically() async {
    if (!virtualKeyboardEnabled ||
        _isOpen ||
        _hasPhysicalKeyboard ||
        _userDisabled) {
      return;
    }
    if (shouldSuppressAutoOpen?.call() == true) return;
    if (shouldDeferAutoOpen?.call() == true) {
      _deferredAutoOpenTimer?.cancel();
      _deferredAutoOpenTimer = Timer(const Duration(milliseconds: 210), () {
        _deferredAutoOpenTimer = null;
        if (!_isOpen &&
            !_hasPhysicalKeyboard &&
            (_fcitx.focused || _internalTextInputActive) &&
            shouldSuppressAutoOpen?.call() != true &&
            shouldDeferAutoOpen?.call() != true) {
          unawaited(_openAutomatically());
        }
      });
      return;
    }
    _deferredAutoOpenTimer?.cancel();
    _deferredAutoOpenTimer = null;
    _openedAutomatically = true;
    await open(automatic: true);
  }

  Future<void> openForUserInputTap() async {
    _autoCloseTimer?.cancel();
    _autoCloseTimer = null;
    _deferredAutoOpenTimer?.cancel();
    _deferredAutoOpenTimer = null;
    if (!virtualKeyboardEnabled ||
        _isOpen ||
        _hasPhysicalKeyboard ||
        _userDisabled) {
      return;
    }
    _openedAutomatically = true;
    await open(automatic: true);
  }

  void dismissIfAutoOpened() {
    _deferredAutoOpenTimer?.cancel();
    _deferredAutoOpenTimer = null;
    if (_isOpen && _openedAutomatically) {
      unawaited(close());
    }
  }

  void scheduleAutoCloseIfIdle() {
    if (!_fcitx.focused && !_internalTextInputActive) {
      _scheduleAutoClose();
    }
  }

  void _scheduleAutoClose() {
    _autoCloseTimer?.cancel();
    if (!_openedAutomatically || !_isOpen) return;
    if (shouldSuppressAutoClose?.call() == true) return;
    _autoCloseTimer = Timer(const Duration(milliseconds: 220), () {
      if (_openedAutomatically &&
          _isOpen &&
          !_fcitx.focused &&
          !_internalTextInputActive &&
          shouldSuppressAutoClose?.call() != true) {
        _openedAutomatically = false;
        unawaited(close());
      }
    });
  }

  void _handleFcitxState(FcitxState state) {
    final wasComposing = _fcitx.isComposing;
    final wasFocused = _fcitx.focused;
    final prevIm = _fcitx.imName;
    final prevEnabled = _fcitx.enabled;
    _fcitx = state;
    if (state.connected && state.imName.isNotEmpty) {
      final targetAlpha =
          state.isChineseIm ? KeyboardLayout.pinyin : KeyboardLayout.english;
      if (_lastAlphaLayout != targetAlpha) {
        _lastAlphaLayout = targetAlpha;
        if (_layout == KeyboardLayout.pinyin ||
            _layout == KeyboardLayout.english) {
          _layout = targetAlpha;
        }
      }
      if (state.imName != prevIm || state.enabled != prevEnabled) {
        unawaited(_fcitx5?.refresh());
      }
    }
    if (!state.isComposing && wasComposing) {
      _candidatesExpanded = false;
      if (!_isOpen && _viewId != null && _windowService != null) {
        _lastInputRect = Rect.zero;
        unawaited(_windowService.setInputRegion(
          viewId: _viewId!,
          x: 0,
          y: 0,
          width: 0,
          height: 0,
        ));
      }
    } else if (state.isComposing &&
        !_isOpen &&
        _viewId == null &&
        virtualKeyboardEnabled) {
      // Ensure the overlay layer exists so the floating candidate bar can
      // render while typing with a physical keyboard.
      unawaited(_ensureWindow());
    }
    if (state.focused && !wasFocused) {
      _autoCloseTimer?.cancel();
      _autoCloseTimer = null;
      if (!_hasPhysicalKeyboard && !_isOpen) {
        unawaited(_openAutomatically());
      } else if (_isOpen) {
        unawaited(_ensureWindow());
      }
    } else if (!state.focused && wasFocused) {
      _scheduleAutoClose();
    }
    notifyListeners();
  }

  Future<void> prewarm() async {
    if (!virtualKeyboardEnabled || _viewId != null || _opening) return;
    await _ensureWindow();
    if (_viewId != null && !_isOpen && _windowService != null) {
      await _windowService.setInputRegion(
        viewId: _viewId!,
        x: 0,
        y: 0,
        width: 0,
        height: 0,
      );
    }
  }

  Future<bool> _ensureWindow({String? output}) async {
    if (_windowService == null) return false;
    final targetOutput = (output != null && output.isNotEmpty)
        ? output
        : resolveTargetOutput?.call();
    if (_viewId != null) {
      if (targetOutput != null &&
          targetOutput.isNotEmpty &&
          targetOutput != _boundOutput) {
        final moved = await _windowService.setLayerOutput(
          viewId: _viewId!,
          output: targetOutput,
        );
        if (moved) {
          _boundOutput = targetOutput;
          _position = null;
        }
      }
      return true;
    }
    if (_opening) return false;
    _opening = true;
    try {
      final id = await _windowService.createLayerWindow(
        appId: 'marial-keyboard',
        layer: 'overlay',
        anchors: const ['top', 'bottom', 'left', 'right'],
        width: 0,
        height: 0,
        exclusiveZone: -1,
        marginTop: 0,
        marginRight: 0,
        marginBottom: 0,
        marginLeft: 0,
        exclusiveKeyboard: false,
        output: targetOutput,
      );
      if (id == null) return false;
      _viewId = id;
      _boundOutput = targetOutput;
      await _windowService.setKeyboardInteractivity(
        viewId: id,
        exclusive: false,
      );
      return true;
    } finally {
      _opening = false;
    }
  }

  Future<void> toggle({String? output}) async {
    if (!virtualKeyboardEnabled || _userDisabled) return;
    final targetOutput = (output != null && output.isNotEmpty)
        ? output
        : resolveTargetOutput?.call();
    if (_isOpen) {
      if (targetOutput != null &&
          targetOutput.isNotEmpty &&
          _boundOutput != null &&
          targetOutput != _boundOutput) {
        await open(output: targetOutput);
      } else {
        await close();
      }
    } else {
      await open(output: targetOutput);
    }
  }

  Future<void> open({bool automatic = false, String? output}) async {
    if (!virtualKeyboardEnabled) return;
    _closeTimer?.cancel();
    _closeTimer = null;
    _autoCloseTimer?.cancel();
    _autoCloseTimer = null;
    _deferredAutoOpenTimer?.cancel();
    _deferredAutoOpenTimer = null;
    if (!automatic) {
      _openedAutomatically = false;
    }
    final ok = await _ensureWindow(output: output);
    if (!ok) {
      _openedAutomatically = false;
      return;
    }
    _isMounted = true;
    _isOpen = true;
    _lastInputRect = null;
    unawaited(_fcitx5?.setPanelVkbOpen(true));
    notifyListeners();
  }

  Future<void> close() async {
    if (_directTarget != null) {
      _resizeMode = false;
      _candidatesExpanded = false;
      _selectMode = false;
      _ctrlActive = false;
      _altActive = false;
      _superActive = false;
      _directTarget.onClose?.call();
      return;
    }
    _autoCloseTimer?.cancel();
    _autoCloseTimer = null;
    _deferredAutoOpenTimer?.cancel();
    _deferredAutoOpenTimer = null;
    _resizeModeTimer?.cancel();
    _resizeModeTimer = null;
    _openedAutomatically = false;
    if (!_isOpen && !_isMounted) return;
    _isOpen = false;
    unawaited(_fcitx5?.setPanelVkbOpen(false));
    _resizeMode = false;
    _candidatesExpanded = false;
    _selectMode = false;
    _ctrlActive = false;
    _altActive = false;
    _superActive = false;
    if (_viewId != null && _windowService != null) {
      _lastInputRect = Rect.zero;
      await _windowService.setInputRegion(
        viewId: _viewId!,
        x: 0,
        y: 0,
        width: 0,
        height: 0,
      );
    }
    notifyListeners();
    _closeTimer?.cancel();
    _closeTimer = Timer(animationDuration + const Duration(milliseconds: 40), () {
      if (!_isOpen) {
        _isMounted = false;
        notifyListeners();
      }
    });
  }

  void handleViewClosed(int closedId) {
    if (_viewId != closedId) return;
    _closeTimer?.cancel();
    _deferredAutoOpenTimer?.cancel();
    _deferredAutoOpenTimer = null;
    _viewId = null;
    _boundOutput = null;
    _isOpen = false;
    _isMounted = false;
    _lastInputRect = null;
    notifyListeners();
  }

  void updateScreenSize(Size screenSize) {
    if (screenSize.width <= 0 || screenSize.height <= 0) return;
    final changed = _screenSize != screenSize;
    _screenSize = screenSize;
    if (_position != null) {
      _position = _clampPosition(_position!, _size, screenSize);
    }
    if (changed) notifyListeners();
  }

  Offset _clampPosition(Offset pos, Size box, Size screen) {
    final maxX = (screen.width - box.width - 8).clamp(8.0, double.infinity);
    final maxY = (screen.height - box.height - 8).clamp(8.0, double.infinity);
    return Offset(
      pos.dx.clamp(8.0, maxX),
      pos.dy.clamp(8.0, maxY),
    );
  }

  void moveBy(Offset delta) {
    final current = position;
    final next = _clampPosition(current + delta, _size, _screenSize);
    if (next == current) return;
    _position = next;
    positionTick.value++;
  }

  void resizeBy({
    double dLeft = 0,
    double dTop = 0,
    double dRight = 0,
    double dBottom = 0,
  }) {
    final curPos = position;
    var left = curPos.dx + dLeft;
    var top = curPos.dy + dTop;
    final right = curPos.dx + _size.width + dRight;
    final bottom = curPos.dy + _size.height + dBottom;

    final maxW = maxWidth.clamp(minWidth, _screenSize.width - 16);
    final maxH = maxHeight.clamp(minHeight, _screenSize.height - 32);

    final w = (right - left).clamp(minWidth, maxW);
    final h = (bottom - top).clamp(minHeight, maxH);

    if (dLeft != 0) left = right - w;
    if (dTop != 0) top = bottom - h;

    final clampedPos = _clampPosition(Offset(left, top), Size(w, h), _screenSize);
    _position = clampedPos;
    _size = Size(w, h);
    if (_resizeMode) _scheduleResizeModeTimeout();
    notifyListeners();
  }

  void _scheduleResizeModeTimeout() {
    _resizeModeTimer?.cancel();
    _resizeModeTimer = Timer(const Duration(seconds: 5), () {
      if (_resizeMode) {
        _resizeMode = false;
        notifyListeners();
      }
    });
  }

  void resetGeometry() {
    _resizeModeTimer?.cancel();
    _resizeModeTimer = null;
    _size = _layout == KeyboardLayout.tkl87 ? defaultTklSize : defaultSize;
    _position = _defaultPosition(_screenSize, _size);
    _resizeMode = false;
    notifyListeners();
  }

  void toggleResizeMode() {
    setResizeMode(!_resizeMode);
  }

  void setResizeMode(bool enabled) {
    if (enabled) {
      _scheduleResizeModeTimeout();
      if (_resizeMode) return;
      _resizeMode = true;
      notifyListeners();
      return;
    }
    _resizeModeTimer?.cancel();
    _resizeModeTimer = null;
    if (!_resizeMode) return;
    _resizeMode = false;
    notifyListeners();
  }

  void toggleCandidatesExpanded() {
    _candidatesExpanded = !_candidatesExpanded;
    notifyListeners();
  }

  void syncInputRegion(Rect rect) {
    if (_viewId == null || !_isOpen || _windowService == null) return;
    final snapped = Rect.fromLTWH(
      rect.left.floorToDouble().clamp(0.0, _screenSize.width),
      rect.top.floorToDouble().clamp(0.0, _screenSize.height),
      rect.width.ceilToDouble(),
      rect.height.ceilToDouble(),
    );
    if (_lastInputRect != null &&
        (_lastInputRect!.left - snapped.left).abs() < 1 &&
        (_lastInputRect!.top - snapped.top).abs() < 1 &&
        (_lastInputRect!.width - snapped.width).abs() < 1 &&
        (_lastInputRect!.height - snapped.height).abs() < 1) {
      return;
    }
    _lastInputRect = snapped;
    unawaited(_windowService.setInputRegion(
      viewId: _viewId!,
      x: snapped.left.round(),
      y: snapped.top.round(),
      width: snapped.width.round(),
      height: snapped.height.round(),
    ));
  }

  // ---- Layout, Shift & Modifiers ----

  void setLayout(KeyboardLayout next) {
    final wasTkl = _layout == KeyboardLayout.tkl87;
    final willBeTkl = next == KeyboardLayout.tkl87;

    if (next == KeyboardLayout.pinyin || next == KeyboardLayout.english) {
      _lastAlphaLayout = next;
    }
    if (!wasTkl && willBeTkl) {
      _savedCompactSize = _size;
      final maxW = maxWidth.clamp(minWidth, _screenSize.width - 16);
      final targetW = defaultTklSize.width.clamp(minWidth, maxW);
      final targetH = defaultTklSize.height
          .clamp(minHeight, _screenSize.height - 32);
      final centerX = position.dx + _size.width / 2;
      final bottomY = position.dy + _size.height;
      _size = Size(targetW, targetH);
      _position = _clampPosition(
        Offset(centerX - targetW / 2, bottomY - targetH),
        _size,
        _screenSize,
      );
    } else if (wasTkl && !willBeTkl) {
      final restore = _savedCompactSize ?? defaultSize;
      final centerX = position.dx + _size.width / 2;
      final bottomY = position.dy + _size.height;
      _size = restore;
      _position = _clampPosition(
        Offset(centerX - restore.width / 2, bottomY - restore.height),
        _size,
        _screenSize,
      );
    }

    if (next != KeyboardLayout.textEdit) {
      _selectMode = false;
    }
    if (wasTkl && !willBeTkl) {
      _shiftState = ShiftState.off;
    }
    _layout = next;
    _candidatesExpanded = false;
    notifyListeners();
  }

  void returnToAlpha() {
    setLayout(_lastAlphaLayout);
  }

  void toggleTkl87() {
    if (_layout == KeyboardLayout.tkl87) {
      returnToAlpha();
    } else {
      setLayout(KeyboardLayout.tkl87);
    }
  }

  void cycleShift() {
    final now = DateTime.now();
    switch (_shiftState) {
      case ShiftState.off:
        _shiftState = ShiftState.once;
        _lastShiftTap = now;
      case ShiftState.once:
        final isDoubleTap = _lastShiftTap != null &&
            now.difference(_lastShiftTap!) < const Duration(milliseconds: 350);
        _shiftState = isDoubleTap ? ShiftState.locked : ShiftState.off;
        _lastShiftTap = null;
      case ShiftState.locked:
      case ShiftState.lockedShiftOnce:
        _shiftState = ShiftState.off;
        _lastShiftTap = null;
    }
    notifyListeners();
  }

  /// TKL 87-key Shift behavior: toggles one-shot Shift, and when Caps Lock is
  /// active enters a one-shot lowercase + shifted-symbol state without turning
  /// Caps Lock off.
  void toggleTklShift() {
    switch (_shiftState) {
      case ShiftState.off:
        _shiftState = ShiftState.once;
      case ShiftState.once:
        _shiftState = ShiftState.off;
      case ShiftState.locked:
        _shiftState = ShiftState.lockedShiftOnce;
      case ShiftState.lockedShiftOnce:
        _shiftState = ShiftState.locked;
    }
    _lastShiftTap = null;
    notifyListeners();
  }

  void toggleCapsLock() {
    _shiftState = isCapsLocked ? ShiftState.off : ShiftState.locked;
    _lastShiftTap = null;
    notifyListeners();
  }

  void toggleCtrl() {
    _ctrlActive = !_ctrlActive;
    notifyListeners();
  }

  void toggleAlt() {
    _altActive = !_altActive;
    notifyListeners();
  }

  void toggleSuper() {
    _superActive = !_superActive;
    notifyListeners();
  }

  void toggleSelectMode() {
    _selectMode = !_selectMode;
    notifyListeners();
  }

  void _consumeOneShotModifiers() {
    var changed = false;
    if (_shiftState == ShiftState.once) {
      _shiftState = ShiftState.off;
      changed = true;
    } else if (_shiftState == ShiftState.lockedShiftOnce) {
      _shiftState = ShiftState.locked;
      changed = true;
    }
    if (_ctrlActive) {
      _ctrlActive = false;
      changed = true;
    }
    if (_altActive) {
      _altActive = false;
      changed = true;
    }
    if (_superActive) {
      _superActive = false;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<void> toggleLanguage() async {
    if (_directTarget != null) {
      // Embedded password/auth keyboards stay on English layout.
      _shiftState = ShiftState.off;
      _layout = KeyboardLayout.english;
      _lastAlphaLayout = KeyboardLayout.english;
      notifyListeners();
      return;
    }
    _shiftState = ShiftState.off;
    if (_fcitx5 != null && _fcitx5.current.available) {
      final ok = await _fcitx5.cycleNextIm();
      if (ok) {
        notifyListeners();
        return;
      }
    }
    if (_fcitx.connected && _vkbService != null) {
      await _vkbService.toggleIm();
      unawaited(_fcitx5?.refresh());
      notifyListeners();
      return;
    }
    final nextAlpha = _lastAlphaLayout == KeyboardLayout.pinyin
        ? KeyboardLayout.english
        : KeyboardLayout.pinyin;
    _lastAlphaLayout = nextAlpha;
    if (_layout == KeyboardLayout.pinyin || _layout == KeyboardLayout.english) {
      _layout = nextAlpha;
    }
    notifyListeners();
  }

  // ---- Input Actions ----

  bool _dispatchDirectEvdev(int keycode, {required bool shift}) {
    final target = _directTarget;
    if (target == null) return false;
    switch (keycode) {
      case EvdevKey.backspace:
        target.onBackspace();
        return true;
      case EvdevKey.delete:
        target.onDeleteForward?.call();
        return true;
      case EvdevKey.enter:
        target.onSubmit();
        return true;
      case EvdevKey.esc:
        target.onEscape?.call();
        return true;
      case EvdevKey.left:
        target.onMoveCursor?.call(-1);
        return true;
      case EvdevKey.right:
        target.onMoveCursor?.call(1);
        return true;
      case EvdevKey.space:
        target.onInsertText(' ');
        return true;
      default:
        final text = evdevToText(keycode, shift: shift);
        if (text != null) {
          target.onInsertText(text);
        }
        return true;
    }
  }

  /// Maps a Linux evdev keycode + Shift modifier to printable US-ASCII text.
  static String? evdevToText(int keycode, {required bool shift}) {
    const map = <int, (String, String)>{
      EvdevKey.digit1: ('1', '!'),
      EvdevKey.digit2: ('2', '@'),
      EvdevKey.digit3: ('3', '#'),
      EvdevKey.digit4: ('4', '\$'),
      EvdevKey.digit5: ('5', '%'),
      EvdevKey.digit6: ('6', '^'),
      EvdevKey.digit7: ('7', '&'),
      EvdevKey.digit8: ('8', '*'),
      EvdevKey.digit9: ('9', '('),
      EvdevKey.digit0: ('0', ')'),
      EvdevKey.minus: ('-', '_'),
      EvdevKey.equal: ('=', '+'),
      EvdevKey.q: ('q', 'Q'),
      EvdevKey.w: ('w', 'W'),
      EvdevKey.e: ('e', 'E'),
      EvdevKey.r: ('r', 'R'),
      EvdevKey.t: ('t', 'T'),
      EvdevKey.y: ('y', 'Y'),
      EvdevKey.u: ('u', 'U'),
      EvdevKey.i: ('i', 'I'),
      EvdevKey.o: ('o', 'O'),
      EvdevKey.p: ('p', 'P'),
      EvdevKey.leftBrace: ('[', '{'),
      EvdevKey.rightBrace: (']', '}'),
      EvdevKey.a: ('a', 'A'),
      EvdevKey.s: ('s', 'S'),
      EvdevKey.d: ('d', 'D'),
      EvdevKey.f: ('f', 'F'),
      EvdevKey.g: ('g', 'G'),
      EvdevKey.h: ('h', 'H'),
      EvdevKey.j: ('j', 'J'),
      EvdevKey.k: ('k', 'K'),
      EvdevKey.l: ('l', 'L'),
      EvdevKey.semicolon: (';', ':'),
      EvdevKey.apostrophe: ("'", '"'),
      EvdevKey.grave: ('`', '~'),
      EvdevKey.backslash: ('\\', '|'),
      EvdevKey.z: ('z', 'Z'),
      EvdevKey.x: ('x', 'X'),
      EvdevKey.c: ('c', 'C'),
      EvdevKey.v: ('v', 'V'),
      EvdevKey.b: ('b', 'B'),
      EvdevKey.n: ('n', 'N'),
      EvdevKey.m: ('m', 'M'),
      EvdevKey.comma: (',', '<'),
      EvdevKey.dot: ('.', '>'),
      EvdevKey.slash: ('/', '?'),
      EvdevKey.space: (' ', ' '),
    };
    final pair = map[keycode];
    if (pair == null) return null;
    return shift ? pair.$2 : pair.$1;
  }

  Future<void> pressAlphaKey(int keycode) async {
    final useShift = isLettersUpper;
    final useCtrl = _ctrlActive;
    final useAlt = _altActive;
    final useSuper = _superActive;
    _consumeOneShotModifiers();
    if (_directTarget != null) {
      if (!useCtrl && !useAlt && !useSuper) {
        _dispatchDirectEvdev(keycode, shift: useShift);
      }
      return;
    }
    await _vkbService?.sendKey(
      keycode,
      shift: useShift,
      ctrl: useCtrl,
      alt: useAlt,
      superKey: useSuper,
    );
  }

  Future<void> pressEvdevKey(
    int keycode, {
    bool shift = false,
    bool ctrl = false,
    bool alt = false,
    bool superKey = false,
    bool consumeModifiers = true,
  }) async {
    final useShift = shift || isSymbolsShifted;
    final useCtrl = ctrl || _ctrlActive;
    final useAlt = alt || _altActive;
    final useSuper = superKey || _superActive;
    if (consumeModifiers) {
      _consumeOneShotModifiers();
    }
    if (_directTarget != null) {
      if (!useCtrl && !useAlt && !useSuper) {
        _dispatchDirectEvdev(keycode, shift: useShift);
      }
      return;
    }
    await _vkbService?.sendKey(
      keycode,
      shift: useShift,
      ctrl: useCtrl,
      alt: useAlt,
      superKey: useSuper,
    );
  }

  Future<void> pressNavKey(int keycode) async {
    if (_directTarget != null) {
      _dispatchDirectEvdev(keycode, shift: _selectMode || isSymbolsShifted);
      return;
    }
    await _vkbService?.sendKey(
      keycode,
      shift: _selectMode || isSymbolsShifted,
      ctrl: _ctrlActive,
      alt: _altActive,
      superKey: _superActive,
    );
  }

  Future<void> pressSymbol(String text) async {
    final useCtrl = _ctrlActive;
    final useAlt = _altActive;
    final useSuper = _superActive;
    final useShift = isSymbolsShifted;
    _consumeOneShotModifiers();

    if (_directTarget != null) {
      if (!useCtrl && !useAlt && !useSuper) {
        _directTarget.onInsertText(text);
      }
      return;
    }

    final mapping = _asciiEvdevMap[text];
    if (mapping != null) {
      await _vkbService?.sendKey(
        mapping.$1,
        shift: mapping.$2 || useShift,
        ctrl: useCtrl,
        alt: useAlt,
        superKey: useSuper,
      );
    } else {
      await _vkbService?.sendUnicode(text);
    }
  }

  Future<void> sendShortcutPaste() async {
    await _vkbService?.sendKey(EvdevKey.v, ctrl: true);
  }

  Future<void> selectCandidate(int index) async {
    await _vkbService?.selectCandidate(index);
  }

  Future<void> candidatesPageDown() async {
    await _vkbService?.pageDown();
  }

  Future<void> candidatesPageUp() async {
    await _vkbService?.pageUp();
  }

  static const Map<String, (int, bool)> _asciiEvdevMap = {
    '1': (EvdevKey.digit1, false),
    '2': (EvdevKey.digit2, false),
    '3': (EvdevKey.digit3, false),
    '4': (EvdevKey.digit4, false),
    '5': (EvdevKey.digit5, false),
    '6': (EvdevKey.digit6, false),
    '7': (EvdevKey.digit7, false),
    '8': (EvdevKey.digit8, false),
    '9': (EvdevKey.digit9, false),
    '0': (EvdevKey.digit0, false),
    '!': (EvdevKey.digit1, true),
    '@': (EvdevKey.digit2, true),
    '#': (EvdevKey.digit3, true),
    '\$': (EvdevKey.digit4, true),
    '%': (EvdevKey.digit5, true),
    '^': (EvdevKey.digit6, true),
    '&': (EvdevKey.digit7, true),
    '*': (EvdevKey.digit8, true),
    '(': (EvdevKey.digit9, true),
    ')': (EvdevKey.digit0, true),
    '-': (EvdevKey.minus, false),
    '_': (EvdevKey.minus, true),
    '=': (EvdevKey.equal, false),
    '+': (EvdevKey.equal, true),
    '[': (EvdevKey.leftBrace, false),
    '{': (EvdevKey.leftBrace, true),
    ']': (EvdevKey.rightBrace, false),
    '}': (EvdevKey.rightBrace, true),
    '\\': (EvdevKey.backslash, false),
    '|': (EvdevKey.backslash, true),
    ';': (EvdevKey.semicolon, false),
    ':': (EvdevKey.semicolon, true),
    "'": (EvdevKey.apostrophe, false),
    '"': (EvdevKey.apostrophe, true),
    '`': (EvdevKey.grave, false),
    '~': (EvdevKey.grave, true),
    ',': (EvdevKey.comma, false),
    '<': (EvdevKey.comma, true),
    '.': (EvdevKey.dot, false),
    '>': (EvdevKey.dot, true),
    '/': (EvdevKey.slash, false),
    '?': (EvdevKey.slash, true),
    ' ': (EvdevKey.space, false),
  };

  @override
  void dispose() {
    if (_directTarget == null) {
      MarialInteractionPreferences.instance
          .removeListener(_onInteractionPreferencesChanged);
    }
    unawaited(_fcitx5Sub?.cancel());
    positionTick.dispose();
    _closeTimer?.cancel();
    _autoCloseTimer?.cancel();
    _deferredAutoOpenTimer?.cancel();
    _resizeModeTimer?.cancel();
    unawaited(_vkbService?.dispose());
    super.dispose();
  }
}
