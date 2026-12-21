import 'dart:async';
import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:math' as math;
import 'package:dbus/dbus.dart';
import 'dbus_hub.dart';

typedef _AbStartC = ffi.Int32 Function(
  ffi.Pointer<ffi.Uint8>,
  ffi.Int32,
  ffi.Pointer<ffi.Uint8>,
  ffi.Pointer<ffi.Uint8>,
);
typedef _AbStartDart = int Function(
  ffi.Pointer<ffi.Uint8>,
  int,
  ffi.Pointer<ffi.Uint8>,
  ffi.Pointer<ffi.Uint8>,
);
typedef _AbVoidC = ffi.Void Function();
typedef _AbVoidDart = void Function();
typedef _AbSetEnabledC = ffi.Void Function(ffi.Int32);
typedef _AbSetEnabledDart = void Function(int);
typedef _AbSetManualC = ffi.Void Function(ffi.Double, ffi.Int32);
typedef _AbSetManualDart = void Function(double, int);
typedef _AbGetStateC = ffi.Void Function(
  ffi.Pointer<ffi.Double>,
  ffi.Pointer<ffi.Int32>,
  ffi.Pointer<ffi.Int32>,
  ffi.Pointer<ffi.Double>,
);
typedef _AbGetStateDart = void Function(
  ffi.Pointer<ffi.Double>,
  ffi.Pointer<ffi.Int32>,
  ffi.Pointer<ffi.Int32>,
  ffi.Pointer<ffi.Double>,
);
typedef _MallocC = ffi.Pointer<ffi.Void> Function(ffi.IntPtr);
typedef _MallocDart = ffi.Pointer<ffi.Void> Function(int);
typedef _FreeC = ffi.Void Function(ffi.Pointer<ffi.Void>);
typedef _FreeDart = void Function(ffi.Pointer<ffi.Void>);

class _NativeAutoBrightness {
  _NativeAutoBrightness._(ffi.DynamicLibrary lib)
      : _start = lib.lookupFunction<_AbStartC, _AbStartDart>('marial_ab_start'),
        _stop = lib.lookupFunction<_AbVoidC, _AbVoidDart>('marial_ab_stop'),
        _setEnabled = lib
            .lookupFunction<_AbSetEnabledC, _AbSetEnabledDart>('marial_ab_set_enabled'),
        _setManual = lib
            .lookupFunction<_AbSetManualC, _AbSetManualDart>('marial_ab_set_manual'),
        _resetCurve = lib
            .lookupFunction<_AbVoidC, _AbVoidDart>('marial_ab_reset_curve'),
        _getState = lib
            .lookupFunction<_AbGetStateC, _AbGetStateDart>('marial_ab_get_state'),
        _malloc = lib.lookupFunction<_MallocC, _MallocDart>('malloc'),
        _free = lib.lookupFunction<_FreeC, _FreeDart>('free') {
    _levelBuf = _malloc(8).cast<ffi.Double>();
    _enabledBuf = _malloc(4).cast<ffi.Int32>();
    _sensorBuf = _malloc(4).cast<ffi.Int32>();
    _luxBuf = _malloc(8).cast<ffi.Double>();
  }

  static _NativeAutoBrightness? tryOpen() {
    try {
      final lib = ffi.DynamicLibrary.process();
      if (!lib.providesSymbol('marial_ab_start')) return null;
      return _NativeAutoBrightness._(lib);
    } catch (_) {
      return null;
    }
  }

  final _AbStartDart _start;
  final _AbVoidDart _stop;
  final _AbSetEnabledDart _setEnabled;
  final _AbSetManualDart _setManual;
  final _AbVoidDart _resetCurve;
  final _AbGetStateDart _getState;
  final _MallocDart _malloc;
  final _FreeDart _free;

  late final ffi.Pointer<ffi.Double> _levelBuf;
  late final ffi.Pointer<ffi.Int32> _enabledBuf;
  late final ffi.Pointer<ffi.Int32> _sensorBuf;
  late final ffi.Pointer<ffi.Double> _luxBuf;
  bool _freed = false;

  ffi.Pointer<ffi.Uint8> _allocUtf8(String s) {
    final bytes = utf8.encode(s);
    final ptr = _malloc(bytes.length + 1).cast<ffi.Uint8>();
    final view = ptr.asTypedList(bytes.length + 1);
    view.setAll(0, bytes);
    view[bytes.length] = 0;
    return ptr;
  }

  bool start({
    required String backlightName,
    required int maxBrightness,
    required String configPath,
    required String sessionPath,
  }) {
    final pName = _allocUtf8(backlightName);
    final pCfg = _allocUtf8(configPath);
    final pSess = _allocUtf8(sessionPath);
    try {
      return _start(pName, maxBrightness, pCfg, pSess) == 0;
    } finally {
      _free(pName.cast());
      _free(pCfg.cast());
      _free(pSess.cast());
    }
  }

  void setEnabled(bool enabled) => _setEnabled(enabled ? 1 : 0);

  void setManual(double perceptual, {bool allowLearn = true}) =>
      _setManual(perceptual, allowLearn ? 1 : 0);

  void resetCurve() => _resetCurve();

  ({double level, bool enabled, bool hasSensor, double lux}) getState() {
    _getState(_levelBuf, _enabledBuf, _sensorBuf, _luxBuf);
    return (
      level: _levelBuf.value,
      enabled: _enabledBuf.value != 0,
      hasSensor: _sensorBuf.value != 0,
      lux: _luxBuf.value,
    );
  }

  void dispose() {
    if (_freed) return;
    _freed = true;
    _stop();
    _free(_levelBuf.cast());
    _free(_enabledBuf.cast());
    _free(_sensorBuf.cast());
    _free(_luxBuf.cast());
  }
}

enum LightChannelId {
  display,
  externalDisplay,
  flashlight,
  keyboard,
}

class LightSnapshot {
  const LightSnapshot({
    required this.levels,
    required this.availableChannels,
    required this.autoBrightness,
    required this.hasAmbientLightSensor,
    this.displayDeviceName,
    this.externalDisplayName,
    this.flashlightDeviceName,
    this.keyboardDeviceName,
  });

  final Map<LightChannelId, double> levels;
  final Set<LightChannelId> availableChannels;
  final bool autoBrightness;
  final bool hasAmbientLightSensor;
  final String? displayDeviceName;
  final String? externalDisplayName;
  final String? flashlightDeviceName;
  final String? keyboardDeviceName;
}

class _DdcDisplayDevice {
  const _DdcDisplayDevice({
    required this.bus,
    required this.model,
    required this.maxBrightness,
  });

  final int bus;
  final String model;
  final int maxBrightness;
}

class _SysfsLightDevice {
  const _SysfsLightDevice({
    required this.subsystem,
    required this.name,
    required this.dirPath,
    required this.maxBrightness,
  });

  final String subsystem; // 'backlight' or 'leds'
  final String name;
  final String dirPath;
  final int maxBrightness;
}

/// Monotone PCHIP curve + local Gaussian kernel online learner in log-lux space.
class _AdaptiveBrightnessCurve {
  _AdaptiveBrightnessCurve({List<double>? initialAnchors})
      : _ys = initialAnchors != null && initialAnchors.length == anchorLux.length
            ? List<double>.from(initialAnchors)
            : List<double>.from(defaultPerceptual) {
    _enforceMonotonicity(0);
    _recomputeTangents();
  }

  static const List<double> anchorLux = [
    0,
    2,
    5,
    15,
    40,
    100,
    250,
    600,
    1500,
    4000,
    10000,
  ];

  static const List<double> defaultPerceptual = [
    0.06,
    0.14,
    0.22,
    0.33,
    0.44,
    0.56,
    0.67,
    0.78,
    0.88,
    0.95,
    1.00,
  ];

  static final List<double> _xs =
      anchorLux.map((lux) => math.log(1.0 + lux)).toList(growable: false);

  static const double _sigma = 1.25; // Covers ~2–3 adjacent log anchors
  static const double _eta = 0.60; // Responsive yet smooth blend
  static const double _minFloor = 0.02;

  final List<double> _ys;
  late List<double> _tangents;

  List<double> get anchors => List<double>.unmodifiable(_ys);

  void reset() {
    for (var i = 0; i < _ys.length; i++) {
      _ys[i] = defaultPerceptual[i];
    }
    _recomputeTangents();
  }

  /// Evaluates target perceptual brightness p in [0.02, 1.0] via Fritsch-Carlson
  /// shape-preserving monotone cubic Hermite interpolation (PCHIP).
  double evaluateLog(double x) {
    final n = _xs.length;
    if (x <= _xs.first) return _ys.first;
    if (x >= _xs.last) return _ys.last;

    var lo = 0;
    var hi = n - 1;
    while (lo + 1 < hi) {
      final mid = (lo + hi) >> 1;
      if (_xs[mid] <= x) {
        lo = mid;
      } else {
        hi = mid;
      }
    }

    final h = _xs[hi] - _xs[lo];
    if (h <= 0) return _ys[lo];
    final t = (x - _xs[lo]) / h;
    final t2 = t * t;
    final t3 = t2 * t;
    final h00 = 2 * t3 - 3 * t2 + 1;
    final h10 = t3 - 2 * t2 + t;
    final h01 = -2 * t3 + 3 * t2;
    final h11 = t3 - t2;

    final val = h00 * _ys[lo] +
        h10 * h * _tangents[lo] +
        h01 * _ys[hi] +
        h11 * h * _tangents[hi];
    return val.clamp(_minFloor, 1.0);
  }

  /// Updates nearby anchors with a local Gaussian kernel around (xUser, pUser)
  /// and sweeps outward from the nearest anchor to preserve strict monotonicity.
  void learnLog(double xUser, double pUser) {
    final target = pUser.clamp(_minFloor, 1.0);
    var nearest = 0;
    var bestDist = double.infinity;
    final inv2Sig2 = 1.0 / (2.0 * _sigma * _sigma);

    for (var i = 0; i < _xs.length; i++) {
      final d = _xs[i] - xUser;
      if (d.abs() < bestDist) {
        bestDist = d.abs();
        nearest = i;
      }
      final w = math.exp(-(d * d) * inv2Sig2);
      if (w >= 0.01) {
        _ys[i] = (_ys[i] + _eta * w * (target - _ys[i])).clamp(_minFloor, 1.0);
      }
    }

    _enforceMonotonicity(nearest);
    _recomputeTangents();
  }

  void _enforceMonotonicity(int pivot) {
    final p = pivot.clamp(0, _ys.length - 1);
    _ys[p] = _ys[p].clamp(_minFloor, 1.0);
    for (var i = p - 1; i >= 0; i--) {
      _ys[i] = math.min(_ys[i], _ys[i + 1]).clamp(_minFloor, 1.0);
    }
    for (var i = p + 1; i < _ys.length; i++) {
      _ys[i] = math.max(_ys[i], _ys[i - 1]).clamp(_minFloor, 1.0);
    }
  }

  void _recomputeTangents() {
    final n = _xs.length;
    final h = List<double>.generate(n - 1, (i) => _xs[i + 1] - _xs[i]);
    final d = List<double>.generate(
      n - 1,
      (i) => h[i] > 0 ? (_ys[i + 1] - _ys[i]) / h[i] : 0.0,
    );
    final m = List<double>.filled(n, 0.0);

    for (var i = 1; i < n - 1; i++) {
      if (d[i - 1] == 0.0 || d[i] == 0.0 || (d[i - 1] * d[i]) <= 0.0) {
        m[i] = 0.0;
      } else {
        final w1 = 2.0 * h[i] + h[i - 1];
        final w2 = h[i] + 2.0 * h[i - 1];
        m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i]);
      }
    }

    // One-sided shape-preserving endpoint tangents
    m[0] = ((2.0 * h[0] + h[1]) * d[0] - h[0] * d[1]) / (h[0] + h[1]);
    if (m[0] * d[0] <= 0.0) {
      m[0] = 0.0;
    } else if (d[0] * d[1] <= 0.0 && m[0].abs() > 3.0 * d[0].abs()) {
      m[0] = 3.0 * d[0];
    }

    final last = n - 1;
    m[last] = ((2.0 * h[last - 1] + h[last - 2]) * d[last - 1] -
            h[last - 1] * d[last - 2]) /
        (h[last - 1] + h[last - 2]);
    if (m[last] * d[last - 1] <= 0.0) {
      m[last] = 0.0;
    } else if (d[last - 1] * d[last - 2] <= 0.0 &&
        m[last].abs() > 3.0 * d[last - 1].abs()) {
      m[last] = 3.0 * d[last - 1];
    }

    _tangents = m;
  }
}

/// Hardware light & brightness controller (sysfs + elogind SetBrightness + SensorProxy).
///
/// Auto-brightness uses a four-layer decoupled design:
/// 1. Log-lux dual-window EMA (tau_fast=0.5s, tau_slow=3.0s) + asymmetric hysteresis.
/// 2. 11-anchor monotone PCHIP curve in perceptual space + quadratic hardware mapping.
/// 3. Online local Gaussian kernel learning on manual adjustment (never turns off auto).
/// 4. Smooth hardware ramp animation + PrepareForSleep wake reset + JSON persistence.
class LightService {
  static const _loginService = 'org.freedesktop.login1';
  static const _loginMgrPath = '/org/freedesktop/login1';
  static const _loginMgrIface = 'org.freedesktop.login1.Manager';
  static const _loginSessionIface = 'org.freedesktop.login1.Session';

  static const _sensorService = 'net.hadess.SensorProxy';
  static const _sensorPath = '/net/hadess/SensorProxy';
  static const _sensorIface = 'net.hadess.SensorProxy';

  static const double _tauFastSec = 0.5;
  static const double _tauSlowSec = 3.0;
  static const double _brightenDxThreshold = 0.1133; // ln(1.12)
  static const double _darkenDxThreshold = -0.2485; // ln(0.78)
  static const Duration _brightenDebounce = Duration(milliseconds: 2000);
  static const Duration _darkenDebounce = Duration(milliseconds: 6500);
  static const Duration _learnConfirmDelay = Duration(milliseconds: 2500);

  final StreamController<LightSnapshot> _controller =
      StreamController<LightSnapshot>.broadcast();

  DBusClient? _bus;
  String? _loginSessionPath;
  StreamSubscription<DBusSignal>? _sensorSub;
  StreamSubscription<DBusSignal>? _sleepSub;
  Timer? _pollTimer;
  Timer? _sensorTickTimer;
  Timer? _learnTimer;
  Timer? _rampTimer;
  bool _disposed = false;

  _SysfsLightDevice? _displayDev;
  _SysfsLightDevice? _flashDev;
  _SysfsLightDevice? _kbdDev;
  _DdcDisplayDevice? _extDev;
  _NativeAutoBrightness? _nativeAb;
  Timer? _ddcProbeTimer;
  bool _probingDdc = false;
  bool _writingExternal = false;
  int? _queuedExternalRaw;

  final Map<LightChannelId, double> _levels = {
    LightChannelId.display: 0.5,
    LightChannelId.externalDisplay: 0.5,
    LightChannelId.flashlight: 0.0,
    LightChannelId.keyboard: 0.0,
  };
  bool _autoBrightness = false;
  bool _hasAmbientSensor = false;
  bool _lightClaimed = false;

  // Adaptive auto-brightness state
  _AdaptiveBrightnessCurve _curve = _AdaptiveBrightnessCurve();
  double? _latestRawLux;
  double? _emaFastX;
  double? _emaSlowX;
  double? _anchorX;
  DateTime? _lastSampleAt;
  DateTime? _brightenSince;
  DateTime? _darkenSince;
  bool _pendingUserLearn = false;
  double _pendingUserPerceptual = 0.5;

  // Ramp animator state
  double _rampStart = 0.5;
  double _rampTarget = 0.5;
  int _rampDurationMs = 400;
  DateTime? _rampStartedAt;
  bool _writingDisplay = false;
  int? _queuedDisplayRaw;

  Stream<LightSnapshot> get snapshots => _controller.stream;
  LightSnapshot get current => _buildSnapshot();

  String get _stateFilePath {
    final home = Platform.environment['HOME'] ?? '/tmp';
    return '$home/.config/marial/auto_brightness.json';
  }

  Future<void> start() async {
    if (_disposed) return;
    _discoverSysfsDevices();
    unawaited(_probeExternalDisplay());
    _ddcProbeTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!_disposed && !_writingExternal) {
        unawaited(_probeExternalDisplay());
      }
    });
    try {
      final bus = MarialDbusHub.system;
      _bus = bus;
      _loginSessionPath = await _findActiveSessionPath(bus);
    } catch (_) {
      // System D-Bus unavailable; sysfs direct read/write still works.
    }

    // Prefer native C auto-brightness worker thread (libdbus-1 + AOSP-style
    // fast-brighten / slow-darken RampAnimator) so Dart/Flutter stays idle.
    final native = _displayDev != null ? _NativeAutoBrightness.tryOpen() : null;
    if (native != null &&
        native.start(
          backlightName: _displayDev!.name,
          maxBrightness: _displayDev!.maxBrightness,
          configPath: _stateFilePath,
          sessionPath: _loginSessionPath ?? '',
        )) {
      _nativeAb = native;
      _readAllSysfsLevels();
      _syncFromNative();
      _emit();
      // Give the C worker a brief moment to complete initial SensorProxy probe.
      Timer(const Duration(milliseconds: 250), () {
        if (!_disposed && _syncFromNative()) _emit();
      });
      _pollTimer = Timer.periodic(const Duration(milliseconds: 800), (_) {
        if (_disposed) return;
        final nativeChanged = _syncFromNative();
        final ledsChanged = _readNonDisplaySysfsLevels();
        if (nativeChanged || ledsChanged) {
          _emit();
        }
      });
      return;
    }

    // Fallback: pure Dart adaptive controller when native runner symbol absent.
    final savedAuto = _loadPersistedState();
    final bus = _bus;
    if (bus != null) {
      try {
        await _probeAmbientSensor(bus);
        _subscribeSleepSignals(bus);
      } catch (_) {}
    }
    _readAllSysfsLevels();
    _emit();

    if (savedAuto && _hasAmbientSensor) {
      await setAutoBrightness(true);
    }

    if (_displayDev != null || _flashDev != null || _kbdDev != null) {
      _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
        if (_rampTimer != null || _pendingUserLearn) return;
        if (_readAllSysfsLevels()) {
          _emit();
        }
      });
    }
  }

  bool _syncFromNative() {
    final native = _nativeAb;
    if (native == null) return false;
    final st = native.getState();
    var changed = false;
    if ((st.level - (_levels[LightChannelId.display] ?? 0.5)).abs() > 0.004) {
      _levels[LightChannelId.display] = st.level.clamp(0.0, 1.0);
      changed = true;
    }
    if (_autoBrightness != st.enabled) {
      _autoBrightness = st.enabled;
      changed = true;
    }
    if (_hasAmbientSensor != st.hasSensor) {
      _hasAmbientSensor = st.hasSensor;
      changed = true;
    }
    return changed;
  }

  bool _readNonDisplaySysfsLevels() {
    var changed = false;
    if (_flashDev != null) {
      final cur = _readInt('${_flashDev!.dirPath}/brightness');
      if (cur != null) {
        final norm = (cur / _flashDev!.maxBrightness).clamp(0.0, 1.0);
        if ((norm - (_levels[LightChannelId.flashlight] ?? 0)).abs() > 0.005) {
          _levels[LightChannelId.flashlight] = norm;
          changed = true;
        }
      }
    }
    if (_kbdDev != null) {
      final cur = _readInt('${_kbdDev!.dirPath}/brightness');
      if (cur != null) {
        final norm = (cur / _kbdDev!.maxBrightness).clamp(0.0, 1.0);
        if ((norm - (_levels[LightChannelId.keyboard] ?? 0)).abs() > 0.005) {
          _levels[LightChannelId.keyboard] = norm;
          changed = true;
        }
      }
    }
    return changed;
  }

  bool _loadPersistedState() {
    try {
      final file = File(_stateFilePath);
      if (!file.existsSync()) return false;
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map<String, dynamic>) return false;
      final rawAnchors = decoded['anchors'];
      if (rawAnchors is List &&
          rawAnchors.length == _AdaptiveBrightnessCurve.anchorLux.length) {
        final parsed = rawAnchors
            .map((e) => (e as num).toDouble())
            .toList(growable: false);
        _curve = _AdaptiveBrightnessCurve(initialAnchors: parsed);
      }
      return decoded['autoBrightness'] == true;
    } catch (_) {
      return false;
    }
  }

  void _savePersistedState() {
    try {
      final file = File(_stateFilePath);
      file.parent.createSync(recursive: true);
      final payload = jsonEncode({
        'autoBrightness': _autoBrightness,
        'anchors': _curve.anchors,
      });
      final tmp = File('${file.path}.tmp');
      tmp.writeAsStringSync('$payload\n');
      tmp.renameSync(file.path);
    } catch (_) {}
  }

  void _subscribeSleepSignals(DBusClient bus) {
    _sleepSub?.cancel();
    _sleepSub = DBusSignalStream(
      bus,
      sender: _loginService,
      interface: _loginMgrIface,
      name: 'PrepareForSleep',
      path: DBusObjectPath(_loginMgrPath),
    ).listen((sig) {
      if (sig.values.isEmpty) return;
      final goingToSleep =
          sig.values[0] is DBusBoolean && (sig.values[0] as DBusBoolean).value;
      if (!goingToSleep && _autoBrightness) {
        // Resumed from suspend: flush stale EMA history and snap to fresh lux.
        _resetFilterState();
        unawaited(_fetchFreshLuxAndSnap());
      }
    });
  }

  void _resetFilterState() {
    _emaFastX = null;
    _emaSlowX = null;
    _anchorX = null;
    _lastSampleAt = null;
    _brightenSince = null;
    _darkenSince = null;
  }

  int _minVisibleRaw(_SysfsLightDevice dev) =>
      math.max(1, (dev.maxBrightness * 0.005).round());

  int _perceptualToRaw(_SysfsLightDevice dev, double p) {
    final clamped = p.clamp(0.0, 1.0);
    final minRaw = _minVisibleRaw(dev);
    if (dev.maxBrightness <= minRaw) return dev.maxBrightness;
    return (minRaw + (clamped * clamped * (dev.maxBrightness - minRaw)).round())
        .clamp(minRaw, dev.maxBrightness);
  }

  double _rawToPerceptual(_SysfsLightDevice dev, int raw) {
    final minRaw = _minVisibleRaw(dev);
    if (dev.maxBrightness <= minRaw) return 1.0;
    final frac = ((raw - minRaw) / (dev.maxBrightness - minRaw)).clamp(0.0, 1.0);
    return math.sqrt(frac);
  }

  void _discoverSysfsDevices() {
    // 1. Internal display backlight
    final blDir = Directory('/sys/class/backlight');
    if (blDir.existsSync()) {
      for (final ent in blDir.listSync()) {
        final name = ent.path.split('/').last;
        final maxVal = _readInt('${ent.path}/max_brightness');
        if (maxVal != null && maxVal > 0) {
          _displayDev = _SysfsLightDevice(
            subsystem: 'backlight',
            name: name,
            dirPath: ent.path,
            maxBrightness: maxVal,
          );
          break;
        }
      }
    }

    // 2. Flashlight / torch LED & keyboard backlight LED
    final ledsDir = Directory('/sys/class/leds');
    if (ledsDir.existsSync()) {
      for (final ent in ledsDir.listSync()) {
        final name = ent.path.split('/').last;
        final lower = name.toLowerCase();
        final maxVal = _readInt('${ent.path}/max_brightness');
        if (maxVal == null || maxVal <= 0) continue;

        if (_flashDev == null &&
            (lower.contains('flash') || lower.contains('torch'))) {
          _flashDev = _SysfsLightDevice(
            subsystem: 'leds',
            name: name,
            dirPath: ent.path,
            maxBrightness: maxVal,
          );
        } else if (_kbdDev == null && lower.contains('kbd_backlight')) {
          _kbdDev = _SysfsLightDevice(
            subsystem: 'leds',
            name: name,
            dirPath: ent.path,
            maxBrightness: maxVal,
          );
        }
      }
    }
  }

  Future<String?> _findActiveSessionPath(DBusClient bus) async {
    try {
      final mgr = DBusRemoteObject(
        bus,
        name: _loginService,
        path: DBusObjectPath(_loginMgrPath),
      );
      final resp = await mgr
          .callMethod(_loginMgrIface, 'ListSessions', const [])
          .timeout(const Duration(seconds: 2));
      if (resp.returnValues.isEmpty || resp.returnValues[0] is! DBusArray) {
        return null;
      }
      String? fallbackPath;
      for (final item in (resp.returnValues[0] as DBusArray).children) {
        if (item is! DBusStruct || item.children.length < 5) continue;
        final seat = item.children[3] is DBusString
            ? (item.children[3] as DBusString).value
            : '';
        final path = item.children[4] is DBusObjectPath
            ? (item.children[4] as DBusObjectPath).value
            : '';
        if (path.isEmpty) continue;
        fallbackPath ??= path;
        if (seat.isNotEmpty) {
          // Prefer graphical seat session (e.g. seat0).
          return path;
        }
      }
      return fallbackPath;
    } catch (_) {
      return null;
    }
  }

  Future<void> _probeAmbientSensor(DBusClient bus) async {
    try {
      final sensor = DBusRemoteObject(
        bus,
        name: _sensorService,
        path: DBusObjectPath(_sensorPath),
      );
      final v = await sensor
          .getProperty(_sensorIface, 'HasAmbientLight')
          .timeout(const Duration(seconds: 1));
      _hasAmbientSensor = v is DBusBoolean && v.value;
    } catch (_) {
      _hasAmbientSensor = false;
    }
  }

  int? _readInt(String path) {
    try {
      return int.tryParse(File(path).readAsStringSync().trim());
    } catch (_) {
      return null;
    }
  }

  bool _readAllSysfsLevels() {
    var changed = false;
    if (_displayDev != null) {
      final cur = _readInt('${_displayDev!.dirPath}/brightness');
      if (cur != null) {
        final norm = _rawToPerceptual(_displayDev!, cur);
        if ((norm - (_levels[LightChannelId.display] ?? 0)).abs() > 0.008) {
          _levels[LightChannelId.display] = norm;
          changed = true;
        }
      }
    }
    if (_flashDev != null) {
      final cur = _readInt('${_flashDev!.dirPath}/brightness');
      if (cur != null) {
        final norm = (cur / _flashDev!.maxBrightness).clamp(0.0, 1.0);
        if ((norm - (_levels[LightChannelId.flashlight] ?? 0)).abs() > 0.005) {
          _levels[LightChannelId.flashlight] = norm;
          changed = true;
        }
      }
    }
    if (_kbdDev != null) {
      final cur = _readInt('${_kbdDev!.dirPath}/brightness');
      if (cur != null) {
        final norm = (cur / _kbdDev!.maxBrightness).clamp(0.0, 1.0);
        if ((norm - (_levels[LightChannelId.keyboard] ?? 0)).abs() > 0.005) {
          _levels[LightChannelId.keyboard] = norm;
          changed = true;
        }
      }
    }
    return changed;
  }

  Future<void> setLevel(LightChannelId channel, double value) async {
    final norm = value.clamp(0.0, 1.0);
    _levels[channel] = norm;
    _emit();

    switch (channel) {
      case LightChannelId.display:
        final native = _nativeAb;
        if (native != null) {
          native.setManual(norm, allowLearn: true);
          return;
        }
        _cancelRamp();
        if (_autoBrightness) {
          // Manual adjustment does NOT disable auto-brightness; it previews
          // immediately and schedules an online Gaussian-kernel curve update
          // once the user settles for 2.5s without further adjustments.
          _scheduleUserLearn(norm);
        }
        if (_displayDev != null) {
          final raw = _perceptualToRaw(_displayDev!, norm);
          _writeDisplayCoalesced(raw);
        }
      case LightChannelId.flashlight:
        if (_flashDev != null) {
          final raw = (norm * _flashDev!.maxBrightness)
              .round()
              .clamp(0, _flashDev!.maxBrightness);
          await _writeDevice(_flashDev!, raw);
        }
      case LightChannelId.keyboard:
        if (_kbdDev != null) {
          final raw = (norm * _kbdDev!.maxBrightness)
              .round()
              .clamp(0, _kbdDev!.maxBrightness);
          await _writeDevice(_kbdDev!, raw);
        }
      case LightChannelId.externalDisplay:
        final ext = _extDev;
        if (ext != null) {
          final raw = (norm * ext.maxBrightness)
              .round()
              .clamp(0, ext.maxBrightness);
          _writeExternalCoalesced(raw);
        }
    }
  }

  void _writeExternalCoalesced(int rawValue) {
    final dev = _extDev;
    if (dev == null) return;
    if (_writingExternal) {
      _queuedExternalRaw = rawValue;
      return;
    }
    _writingExternal = true;
    unawaited(_drainExternalWrites(dev, rawValue));
  }

  Future<void> _drainExternalWrites(
    _DdcDisplayDevice dev,
    int initialRaw,
  ) async {
    var next = initialRaw;
    try {
      while (!_disposed) {
        _queuedExternalRaw = null;
        try {
          await Process.run(
            'ddcutil',
            ['--bus', '${dev.bus}', 'setvcp', '10', '$next', '--noverify'],
          ).timeout(const Duration(seconds: 3));
        } catch (_) {}
        final pending = _queuedExternalRaw;
        if (pending == null || pending == next) break;
        next = pending;
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
    } finally {
      _writingExternal = false;
    }
  }

  /// Probes connected DDC/CI external displays via `ddcutil detect --brief`
  /// and reads initial VCP 0x10 (luminance) value.
  Future<void> _probeExternalDisplay() async {
    if (_probingDdc || _disposed) return;
    _probingDdc = true;
    try {
      final res = await Process.run('ddcutil', ['detect', '--brief'])
          .timeout(const Duration(seconds: 4));
      if (res.exitCode != 0) return;
      final out = res.stdout as String? ?? '';
      int? validBus;
      String model = '';
      var inValidBlock = false;
      for (final rawLine in out.split('\n')) {
        final line = rawLine.trim();
        if (line.startsWith('Display ')) {
          inValidBlock = true;
          validBus = null;
          model = '';
        } else if (line.startsWith('Invalid display')) {
          inValidBlock = false;
        } else if (inValidBlock) {
          final busMatch = RegExp(r'/dev/i2c-(\d+)').firstMatch(line);
          if (busMatch != null) {
            validBus = int.tryParse(busMatch.group(1)!);
          } else if (line.startsWith('Monitor:')) {
            final parts = line.substring(8).trim().split(':');
            final label = parts
                .where((p) => p.isNotEmpty && !RegExp(r'^0+$').hasMatch(p))
                .take(2)
                .join(' ');
            if (label.isNotEmpty) model = label;
          }
          if (validBus != null && model.isNotEmpty) break;
        }
      }

      if (validBus == null) {
        if (_extDev != null) {
          _extDev = null;
          _emit();
        }
        return;
      }

      var maxVal = _extDev?.bus == validBus ? _extDev!.maxBrightness : 100;
      double? currentNorm;
      try {
        final vcp = await Process.run(
          'ddcutil',
          ['--bus', '$validBus', '--terse', 'getvcp', '10'],
        ).timeout(const Duration(seconds: 4));
        if (vcp.exitCode == 0) {
          final vcpOut = (vcp.stdout as String? ?? '').trim();
          final m = RegExp(r'VCP\s+10\s+\S+\s+(\d+)\s+(\d+)').firstMatch(vcpOut);
          if (m != null) {
            final cur = int.tryParse(m.group(1)!);
            final mx = int.tryParse(m.group(2)!);
            if (cur != null && mx != null && mx > 0) {
              maxVal = mx;
              currentNorm = (cur / mx).clamp(0.0, 1.0);
            }
          }
        }
      } catch (_) {}

      final nextDev = _DdcDisplayDevice(
        bus: validBus,
        model: model,
        maxBrightness: maxVal,
      );
      final changed = _extDev?.bus != nextDev.bus ||
          _extDev?.model != nextDev.model ||
          (currentNorm != null &&
              (currentNorm - (_levels[LightChannelId.externalDisplay] ?? 0.5))
                      .abs() >
                  0.01);
      _extDev = nextDev;
      if (currentNorm != null && !_writingExternal) {
        _levels[LightChannelId.externalDisplay] = currentNorm;
      }
      if (changed && !_disposed) {
        _emit();
      }
    } catch (_) {
      // ddcutil unavailable or timed out; keep external channel hidden.
    } finally {
      _probingDdc = false;
    }
  }

  void _writeDisplayCoalesced(int rawValue) {
    final dev = _displayDev;
    if (dev == null) return;
    if (_writingDisplay) {
      _queuedDisplayRaw = rawValue;
      return;
    }
    _writingDisplay = true;
    unawaited(_drainDisplayWrites(dev, rawValue));
  }

  Future<void> _drainDisplayWrites(_SysfsLightDevice dev, int initialRaw) async {
    var next = initialRaw;
    try {
      while (!_disposed) {
        await _writeDevice(dev, next);
        final queued = _queuedDisplayRaw;
        if (queued == null) break;
        _queuedDisplayRaw = null;
        next = queued;
      }
    } finally {
      _writingDisplay = false;
    }
  }

  void _scheduleUserLearn(double targetPerceptual) {
    _pendingUserLearn = true;
    _pendingUserPerceptual = targetPerceptual.clamp(0.02, 1.0);
    _brightenSince = null;
    _darkenSince = null;
    _learnTimer?.cancel();
    _learnTimer = Timer(_learnConfirmDelay, () {
      _learnTimer = null;
      _pendingUserLearn = false;
      if (!_autoBrightness || _disposed) return;
      final xUser = _emaFastX ??
          (_latestRawLux != null
              ? math.log(1.0 + math.max(0.0, _latestRawLux!))
              : null);
      if (xUser == null) return;
      _curve.learnLog(xUser, _pendingUserPerceptual);
      _anchorX = _emaSlowX ?? xUser;
      _savePersistedState();
    });
  }

  Future<void> resetAutoBrightnessCurve() async {
    final native = _nativeAb;
    if (native != null) {
      native.resetCurve();
      return;
    }
    _curve.reset();
    _savePersistedState();
    if (_autoBrightness) {
      _resetFilterState();
      await _fetchFreshLuxAndSnap();
    }
  }

  Future<void> _writeDevice(_SysfsLightDevice dev, int rawValue) async {
    // Try direct sysfs write first (instant for world-writable LEDs like torch).
    try {
      File('${dev.dirPath}/brightness').writeAsStringSync('$rawValue\n');
      return;
    } catch (_) {}

    // Fallback to elogind org.freedesktop.login1.Session.SetBrightness.
    final bus = _bus;
    if (bus == null) return;
    _loginSessionPath ??= await _findActiveSessionPath(bus);
    final sessionPath = _loginSessionPath;
    if (sessionPath == null) return;
    try {
      final session = DBusRemoteObject(
        bus,
        name: _loginService,
        path: DBusObjectPath(sessionPath),
      );
      await session.callMethod(
        _loginSessionIface,
        'SetBrightness',
        [
          DBusString(dev.subsystem),
          DBusString(dev.name),
          DBusUint32(rawValue),
        ],
      ).timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  Future<void> setAutoBrightness(bool enabled) async {
    if (!_hasAmbientSensor && enabled) return;
    if (_autoBrightness == enabled) return;
    _autoBrightness = enabled;
    final native = _nativeAb;
    if (native != null) {
      native.setEnabled(enabled);
      _emit();
      return;
    }
    _savePersistedState();
    _emit();

    final bus = _bus;
    if (bus == null) return;
    final sensor = DBusRemoteObject(
      bus,
      name: _sensorService,
      path: DBusObjectPath(_sensorPath),
    );
    if (enabled) {
      _resetFilterState();
      try {
        await sensor.callMethod(_sensorIface, 'ClaimLight', const []);
        _lightClaimed = true;
        await _fetchFreshLuxAndSnap();
        _sensorSub?.cancel();
        _sensorSub = DBusSignalStream(
          bus,
          sender: _sensorService,
          interface: 'org.freedesktop.DBus.Properties',
          name: 'PropertiesChanged',
          path: DBusObjectPath(_sensorPath),
        ).listen((sig) {
          if (!_autoBrightness || sig.values.length < 2) return;
          final changed = sig.values[1];
          if (changed is DBusDict) {
            final lv = changed.children[const DBusString('LightLevel')];
            final unwrapped = lv is DBusVariant ? lv.value : lv;
            if (unwrapped is DBusDouble) {
              _ingestLux(unwrapped.value);
            }
          }
        });
        // Periodic 500ms tick advances EMA & debounce timers smoothly even
        // when SensorProxy stays quiet at a constant ambient light level.
        _sensorTickTimer?.cancel();
        _sensorTickTimer = Timer.periodic(
          const Duration(milliseconds: 500),
          (_) {
            if (!_autoBrightness || _disposed) return;
            final lux = _latestRawLux;
            if (lux != null) {
              _ingestLux(lux);
            }
          },
        );
      } catch (_) {}
    } else {
      _learnTimer?.cancel();
      _learnTimer = null;
      _pendingUserLearn = false;
      _cancelRamp();
      _sensorTickTimer?.cancel();
      _sensorTickTimer = null;
      await _sensorSub?.cancel();
      _sensorSub = null;
      if (_lightClaimed) {
        _lightClaimed = false;
        try {
          await sensor.callMethod(_sensorIface, 'ReleaseLight', const []);
        } catch (_) {}
      }
    }
  }

  Future<void> _fetchFreshLuxAndSnap() async {
    final bus = _bus;
    if (bus == null || !_autoBrightness) return;
    try {
      final sensor = DBusRemoteObject(
        bus,
        name: _sensorService,
        path: DBusObjectPath(_sensorPath),
      );
      final luxVal = await sensor
          .getProperty(_sensorIface, 'LightLevel')
          .timeout(const Duration(seconds: 1));
      if (luxVal is DBusDouble) {
        _ingestLux(luxVal.value, immediateSnap: true);
      }
    } catch (_) {}
  }

  void _ingestLux(double rawLux, {bool immediateSnap = false}) {
    if (!_autoBrightness || _displayDev == null) return;
    final lux = math.max(0.0, rawLux);
    _latestRawLux = lux;
    final x = math.log(1.0 + lux);
    final now = DateTime.now();

    if (_emaFastX == null || _emaSlowX == null || _lastSampleAt == null) {
      _emaFastX = x;
      _emaSlowX = x;
      _anchorX = x;
      _lastSampleAt = now;
      if (immediateSnap && !_pendingUserLearn) {
        _startRampTo(_curve.evaluateLog(x), wakeSnap: true);
      }
      return;
    }

    final dtSec =
        (now.difference(_lastSampleAt!).inMicroseconds / 1e6).clamp(0.01, 5.0);
    _lastSampleAt = now;

    final alphaFast = 1.0 - math.exp(-dtSec / _tauFastSec);
    final alphaSlow = 1.0 - math.exp(-dtSec / _tauSlowSec);
    _emaFastX = _emaFastX! + alphaFast * (x - _emaFastX!);
    _emaSlowX = _emaSlowX! + alphaSlow * (x - _emaSlowX!);

    if (_pendingUserLearn) return;

    final anchor = _anchorX ?? _emaSlowX!;
    final anchorLux = math.exp(anchor) - 1.0;
    final fastLux = math.exp(_emaFastX!) - 1.0;
    final slowLux = math.exp(_emaSlowX!) - 1.0;

    final dxFast = _emaFastX! - anchor;
    final dxSlow = _emaSlowX! - anchor;

    // Widened absolute deadband in ultra-dark zone (< 10 lux) to block sensor floor noise.
    final inDarkZone = anchorLux < 10.0 && slowLux < 10.0;
    final darkBlocked = inDarkZone &&
        (slowLux - anchorLux).abs() < 3.0 &&
        dxSlow.abs() < 0.35;

    final wantBrighten = !darkBlocked &&
        dxFast >= _brightenDxThreshold &&
        dxSlow >= _brightenDxThreshold &&
        fastLux > anchorLux;
    final wantDarken = !darkBlocked &&
        dxFast <= _darkenDxThreshold &&
        dxSlow <= _darkenDxThreshold &&
        fastLux < anchorLux;

    if (wantBrighten) {
      _darkenSince = null;
      _brightenSince ??= now;
      if (now.difference(_brightenSince!) >= _brightenDebounce) {
        _brightenSince = null;
        _anchorX = _emaSlowX!;
        _startRampTo(_curve.evaluateLog(_anchorX!));
      }
    } else if (wantDarken) {
      _brightenSince = null;
      _darkenSince ??= now;
      if (now.difference(_darkenSince!) >= _darkenDebounce) {
        _darkenSince = null;
        _anchorX = _emaSlowX!;
        _startRampTo(_curve.evaluateLog(_anchorX!));
      }
    } else {
      _brightenSince = null;
      _darkenSince = null;
    }
  }

  void _startRampTo(double targetPerceptual, {bool wakeSnap = false}) {
    final dev = _displayDev;
    if (dev == null) return;
    final target = targetPerceptual.clamp(0.02, 1.0);
    final current = _levels[LightChannelId.display] ?? target;
    final delta = (target - current).abs();
    if (delta < 0.008) return;

    final brightening = target > current;
    _rampDurationMs = brightening
        ? (280 + delta * 350).round().clamp(280, 550)
        : (wakeSnap
            ? (800 + delta * 800).round().clamp(800, 1400)
            : (1800 + delta * 2400).round().clamp(1800, 3500));

    _rampStart = current;
    _rampTarget = target;
    _rampStartedAt = DateTime.now();
    _rampTimer?.cancel();
    _rampTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      if (_disposed || !_autoBrightness || _pendingUserLearn) {
        _cancelRamp();
        return;
      }
      final elapsedMs =
          DateTime.now().difference(_rampStartedAt!).inMilliseconds;
      final t = (elapsedMs / _rampDurationMs).clamp(0.0, 1.0);
      // Cubic ease-out for perceptually natural brightness transition.
      final eased = 1.0 - math.pow(1.0 - t, 3).toDouble();
      final next = _rampStart + (_rampTarget - _rampStart) * eased;
      _levels[LightChannelId.display] = next;
      _emit();
      _writeDisplayCoalesced(_perceptualToRaw(dev, next));
      if (t >= 1.0) {
        _cancelRamp();
      }
    });
  }

  void _cancelRamp() {
    _rampTimer?.cancel();
    _rampTimer = null;
  }

  LightSnapshot _buildSnapshot() {
    final available = <LightChannelId>{
      if (_displayDev != null) LightChannelId.display,
      if (_extDev != null) LightChannelId.externalDisplay,
      if (_flashDev != null) LightChannelId.flashlight,
      if (_kbdDev != null) LightChannelId.keyboard,
    };
    return LightSnapshot(
      levels: Map<LightChannelId, double>.unmodifiable(_levels),
      availableChannels: available,
      autoBrightness: _autoBrightness,
      hasAmbientLightSensor: _hasAmbientSensor,
      displayDeviceName: _displayDev?.name,
      externalDisplayName: _extDev?.model,
      flashlightDeviceName: _flashDev?.name,
      keyboardDeviceName: _kbdDev?.name,
    );
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(_buildSnapshot());
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _pollTimer?.cancel();
    _ddcProbeTimer?.cancel();
    _sensorTickTimer?.cancel();
    _learnTimer?.cancel();
    _cancelRamp();
    _nativeAb?.dispose();
    _nativeAb = null;
    await _sleepSub?.cancel();
    await _sensorSub?.cancel();
    if (_lightClaimed && _bus != null) {
      _lightClaimed = false;
      try {
        final sensor = DBusRemoteObject(
          _bus!,
          name: _sensorService,
          path: DBusObjectPath(_sensorPath),
        );
        await sensor.callMethod(_sensorIface, 'ReleaseLight', const []);
      } catch (_) {}
    }
    _bus = null;
    await _controller.close();
  }
}
