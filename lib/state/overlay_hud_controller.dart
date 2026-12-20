import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/audio_service.dart';
import '../services/host_window_service.dart';
import '../services/system_control_service.dart';
import '../services/system_sound_service.dart';

/// Manages lightweight non-blocking overlay HUDs:
/// 1. Volume OSD pill (auto-shows on external/hardware volume changes).
/// 2. Android-style corner rotation suggestion button when auto-rotate is off.
class OverlayHudController extends ChangeNotifier {
  OverlayHudController({
    required HostWindowService windowService,
    required AudioService audioService,
    required SystemControlService systemControlService,
    required bool Function() isQuickSettingsOpen,
    SystemSoundService? soundService,
  })  : _windowService = windowService,
        _audio = audioService,
        _system = systemControlService,
        _isQsOpen = isQuickSettingsOpen,
        _sound = soundService;

  final HostWindowService _windowService;
  final AudioService _audio;
  final SystemControlService _system;
  final bool Function() _isQsOpen;
  final SystemSoundService? _sound;

  static const int volumeOsdWidth = 248;
  static const int volumeOsdHeight = 52;
  static const int rotateHintSize = 56;

  StreamSubscription<List<AudioDeviceData>>? _audioSub;
  StreamSubscription<SystemControlSnapshot>? _sysSub;

  // Volume OSD state
  int? _volumeViewId;
  bool _creatingVolumeWindow = false;
  bool _volumeVisible = false;
  bool _audioInitialized = false;
  String? _lastSinkId;
  double _lastVolume = 0.0;
  bool _lastMuted = true;
  String _volumeDeviceName = '';
  Timer? _volumeHideTimer;
  bool _externalVolumeDragActive = false;
  DateTime _externalVolumeDragGraceUntil =
      DateTime.fromMillisecondsSinceEpoch(0);

  void setExternalVolumeDragActive(bool active) {
    _externalVolumeDragActive = active;
    if (!active) {
      // Ignore trailing PipeWire notifications for a brief window right after
      // Settings releases its volume slider (Settings plays its own commit sound).
      _externalVolumeDragGraceUntil =
          DateTime.now().add(const Duration(milliseconds: 500));
    }
  }

  // Rotation suggestion state
  int? _rotateViewId;
  String? _suggestedTransform;

  int? get volumeViewId => _volumeViewId;
  bool get volumeVisible => _volumeVisible;
  double get volumeLevel => _lastMuted ? 0.0 : _lastVolume;
  double get rawVolumeLevel => _lastVolume;
  bool get volumeMuted => _lastMuted;
  String get volumeDeviceName => _volumeDeviceName;

  int? get rotateViewId => _rotateViewId;
  String? get suggestedTransform => _suggestedTransform;

  void start() {
    _audioSub = _audio.devices.listen(_onAudioChanged);
    _sysSub = _system.snapshots.listen(_onSystemChanged);
  }

  void _onAudioChanged(List<AudioDeviceData> devices) {
    final sink = devices.where((d) => !d.isInput && d.isDefault).firstOrNull ??
        devices.where((d) => !d.isInput).firstOrNull;
    if (sink == null) return;

    if (!_audioInitialized) {
      _audioInitialized = true;
      _lastSinkId = sink.id;
      _lastVolume = sink.volume;
      _lastMuted = sink.muted;
      _volumeDeviceName = sink.name;
      return;
    }

    final prevId = _lastSinkId;
    final prevVol = _lastVolume;
    final prevMuted = _lastMuted;
    final changed = sink.id != prevId ||
        (sink.volume - prevVol).abs() > 0.008 ||
        sink.muted != prevMuted;
    _lastSinkId = sink.id;
    _lastVolume = sink.volume;
    _lastMuted = sink.muted;
    _volumeDeviceName = sink.name;

    final externalSuppressed = _externalVolumeDragActive ||
        DateTime.now().isBefore(_externalVolumeDragGraceUntil);
    if (changed && !_isQsOpen() && !externalSuppressed) {
      final volMoved =
          sink.id == prevId && (sink.volume - prevVol).abs() > 0.008;
      final unmuted = prevMuted && !sink.muted;
      if (!sink.muted && sink.volume > 0.005 && (volMoved || unmuted)) {
        unawaited(_sound?.playVolumeChange());
      }
      unawaited(_showVolumeOsd());
    } else if (_volumeVisible) {
      notifyListeners();
    }
  }

  Future<void> _showVolumeOsd() async {
    _volumeVisible = true;
    notifyListeners();
    _volumeHideTimer?.cancel();
    _volumeHideTimer = Timer(const Duration(milliseconds: 1800), () {
      unawaited(_hideVolumeOsd());
    });
    if (_volumeViewId == null && !_creatingVolumeWindow) {
      _creatingVolumeWindow = true;
      try {
        final id = await _windowService.createLayerWindow(
          appId: 'marial-volume-osd',
          layer: 'overlay',
          anchors: const ['top'],
          width: volumeOsdWidth,
          height: volumeOsdHeight,
          exclusiveZone: -1,
          marginTop: 56,
          marginRight: 0,
          marginBottom: 0,
          marginLeft: 0,
          exclusiveKeyboard: false,
        );
        if (id != null) {
          _volumeViewId = id;
          // Click-through so Volume OSD never blocks underlying apps.
          await _windowService.setInputRegion(
            viewId: id,
            x: 0,
            y: 0,
            width: 0,
            height: 0,
          );
          if (!_volumeVisible) {
            _volumeViewId = null;
            await _windowService.closeWindow(id);
          }
        }
        notifyListeners();
      } finally {
        _creatingVolumeWindow = false;
      }
    }
  }

  Future<void> _hideVolumeOsd() async {
    _volumeVisible = false;
    notifyListeners();
    final id = _volumeViewId;
    _volumeViewId = null;
    if (id != null) {
      await _windowService.closeWindow(id);
    }
    notifyListeners();
  }

  void _onSystemChanged(SystemControlSnapshot s) {
    final next = s.suggestedRotationTransform;
    if (next == _suggestedTransform) return;
    _suggestedTransform = next;
    if (next != null) {
      unawaited(_showRotateHint());
    } else {
      unawaited(_hideRotateHint());
    }
    notifyListeners();
  }

  Future<void> _showRotateHint() async {
    if (_rotateViewId != null) {
      notifyListeners();
      return;
    }
    _rotateViewId = await _windowService.createLayerWindow(
      appId: 'marial-rotate-hint',
      layer: 'overlay',
      anchors: const ['bottom', 'right'],
      width: rotateHintSize,
      height: rotateHintSize,
      exclusiveZone: -1,
      marginTop: 0,
      marginRight: 24,
      marginBottom: 24,
      marginLeft: 0,
      exclusiveKeyboard: false,
    );
    notifyListeners();
  }

  Future<void> _hideRotateHint() async {
    final id = _rotateViewId;
    _rotateViewId = null;
    if (id != null) {
      await _windowService.closeWindow(id);
    }
    notifyListeners();
  }

  Future<void> acceptRotation() async {
    await _system.acceptSuggestedRotation();
  }

  void dismissRotation() {
    _system.dismissSuggestedRotation();
  }

  void handleViewClosed(int viewId) {
    if (_volumeViewId == viewId) {
      _volumeViewId = null;
      _volumeVisible = false;
      notifyListeners();
    } else if (_rotateViewId == viewId) {
      _rotateViewId = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _volumeHideTimer?.cancel();
    _audioSub?.cancel();
    _sysSub?.cancel();
    final vid = _volumeViewId;
    if (vid != null) _windowService.closeWindow(vid);
    final rid = _rotateViewId;
    if (rid != null) _windowService.closeWindow(rid);
    super.dispose();
  }
}
