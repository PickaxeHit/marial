import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/host_window_service.dart';

/// Manages the fullscreen slide-down / slide-up Lock Screen overlay layer.
class LockScreenController extends ChangeNotifier {
  LockScreenController(this._windowService);

  final HostWindowService _windowService;

  int? _viewId;
  bool _locked = false;
  bool _opening = false;
  bool _disposed = false;

  int? get viewId => _viewId;
  bool get isLocked => _locked;

  Future<void> lock() async {
    if (_disposed || _locked || _opening) return;
    _opening = true;
    try {
      final id = await _windowService.createLayerWindow(
        appId: 'marial-lockscreen',
        layer: 'overlay',
        anchors: const ['top', 'bottom', 'left', 'right'],
        width: 0,
        height: 0,
        exclusiveZone: -1,
        marginTop: 0,
        marginRight: 0,
        marginBottom: 0,
        marginLeft: 0,
        keyboardInteractivity: 'exclusive',
      );
      if (_disposed) {
        if (id != null) await _windowService.closeWindow(id);
        return;
      }
      if (id == null) return;
      _viewId = id;
      _locked = true;
      notifyListeners();
    } finally {
      _opening = false;
    }
  }

  /// Called once the unlock slide-up animation finishes.
  Future<void> completeUnlock() async {
    if (!_locked && _viewId == null) return;
    final id = _viewId;
    _locked = false;
    _viewId = null;
    if (!_disposed) notifyListeners();
    if (id != null) {
      await _windowService.closeWindow(id);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    final id = _viewId;
    if (id != null) {
      unawaited(_windowService.closeWindow(id));
    }
    super.dispose();
  }
}
