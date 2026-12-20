import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dbus/dbus.dart';
import 'dbus_hub.dart';
import 'niri_ipc_service.dart';

enum SystemPowerAction {
  lock,
  logout,
  suspend,
  reboot,
  powerOff,
}

enum PowerKeyShortAction {
  toggleScreen,
  suspend,
  lock,
  powerMenu,
}

class SystemControlSnapshot {
  const SystemControlSnapshot({
    required this.dndEnabled,
    required this.darkThemeEnabled,
    required this.autoRotateEnabled,
    required this.nightLightEnabled,
    required this.hasAccelerometer,
    this.hasNightLight = true,
    required this.powerKeyShortAction,
    this.suggestedRotationTransform,
    this.monitorsOff = false,
  });

  final bool dndEnabled;
  final bool darkThemeEnabled;
  final bool autoRotateEnabled;
  final bool nightLightEnabled;
  final bool hasAccelerometer;
  final bool hasNightLight;
  final PowerKeyShortAction powerKeyShortAction;
  final String? suggestedRotationTransform;
  final bool monitorsOff;
}

class _MarialShellDbusObject extends DBusObject {
  _MarialShellDbusObject(this._owner)
      : super(DBusObjectPath('/org/marial/Shell'));

  final SystemControlService _owner;
  static const _iface = 'org.marial.Shell1';

  @override
  List<DBusIntrospectInterface> introspect() => [
        DBusIntrospectInterface(
          _iface,
          methods: [
            DBusIntrospectMethod('PowerKeyPressed'),
            DBusIntrospectMethod('OpenPowerMenu'),
            DBusIntrospectMethod('OpenProxySettings'),
            DBusIntrospectMethod(
              'OpenSettings',
              args: [
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.in_,
                  name: 'page',
                ),
              ],
            ),
            DBusIntrospectMethod(
              'GetShellSettings',
              args: [
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.out,
                  name: 'json',
                ),
              ],
            ),
            DBusIntrospectMethod(
              'SetShellSetting',
              args: [
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.in_,
                  name: 'key',
                ),
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.in_,
                  name: 'value',
                ),
                DBusIntrospectArgument(
                  DBusSignature('b'),
                  DBusArgumentDirection.out,
                  name: 'ok',
                ),
              ],
            ),
            DBusIntrospectMethod(
              'SetPowerKeyAction',
              args: [
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.in_,
                  name: 'action',
                ),
              ],
            ),
            DBusIntrospectMethod(
              'DebugCommand',
              args: [
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.in_,
                  name: 'cmd',
                ),
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.out,
                  name: 'result',
                ),
              ],
            ),
          ],
          signals: [
            DBusIntrospectSignal(
              'ShellSettingsChanged',
              args: [
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.out,
                  name: 'json',
                ),
              ],
            ),
          ],
        ),
      ];

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall methodCall) async {
    if (methodCall.interface != null && methodCall.interface != _iface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch (methodCall.name) {
      case 'PowerKeyPressed':
        unawaited(_owner.handlePowerKeyPressed());
        return DBusMethodSuccessResponse();
      case 'OpenPowerMenu':
        _owner.requestOpenPowerMenu();
        return DBusMethodSuccessResponse();
      case 'OpenProxySettings':
        if (_owner.onOpenSettings != null) {
          unawaited(_owner.onOpenSettings!('proxy'));
        } else {
          _owner.requestOpenProxySettings();
        }
        return DBusMethodSuccessResponse();
      case 'OpenSettings':
        if (methodCall.values.length > 1 ||
            (methodCall.values.isNotEmpty &&
                methodCall.values[0] is! DBusString)) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final page = methodCall.values.isNotEmpty
            ? (methodCall.values[0] as DBusString).value
            : '';
        if (_owner.onOpenSettings != null) {
          unawaited(_owner.onOpenSettings!(page));
        } else if (page == 'proxy') {
          _owner.requestOpenProxySettings();
        }
        return DBusMethodSuccessResponse();
      case 'GetShellSettings':
        final json = await (_owner.onGetShellSettings?.call() ??
            Future.value('{}'));
        return DBusMethodSuccessResponse([DBusString(json)]);
      case 'SetShellSetting':
        if (methodCall.values.length != 2 ||
            methodCall.values[0] is! DBusString ||
            methodCall.values[1] is! DBusString) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final key = (methodCall.values[0] as DBusString).value;
        final val = (methodCall.values[1] as DBusString).value;
        final ok = await (_owner.onSetShellSetting?.call(key, val) ??
            Future.value(false));
        return DBusMethodSuccessResponse([DBusBoolean(ok)]);
      case 'SetPowerKeyAction':
        if (methodCall.values.length != 1 ||
            methodCall.values[0] is! DBusString) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final raw = (methodCall.values[0] as DBusString).value;
        final parsed = PowerKeyShortAction.values
            .where((a) => a.name == raw)
            .firstOrNull;
        if (parsed == null) return DBusMethodErrorResponse.invalidArgs();
        await _owner.setPowerKeyShortAction(parsed);
        return DBusMethodSuccessResponse();
      case 'DebugCommand':
        if (methodCall.values.length != 1 ||
            methodCall.values[0] is! DBusString) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final cmd = (methodCall.values[0] as DBusString).value;
        final res = await (_owner.onDebugCommand?.call(cmd) ??
            Future.value('unsupported'));
        return DBusMethodSuccessResponse([DBusString(res)]);
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}

/// System-level toggles, sensor rotation hints, and hardware power key controls:
/// - Power actions & power-key inhibitor: elogind (`org.freedesktop.login1`)
/// - Auto-rotate + Android-style rotation suggestion: SensorProxy + Niri IPC
/// - Dark theme: `gsettings org.gnome.desktop.interface color-scheme`
/// - Night light: `wlsunset`
/// - Hardware Power Key IPC: `org.marial.Shell` (`org.marial.Shell1`)
class SystemControlService {
  static const _loginService = 'org.freedesktop.login1';
  static const _loginMgrPath = '/org/freedesktop/login1';
  static const _loginMgrIface = 'org.freedesktop.login1.Manager';
  static const _loginSessionIface = 'org.freedesktop.login1.Session';

  static const _sensorService = 'net.hadess.SensorProxy';
  static const _sensorPath = '/net/hadess/SensorProxy';
  static const _sensorIface = 'net.hadess.SensorProxy';

  SystemControlService({NiriIpcService? niriIpc}) : _niriIpc = niriIpc;

  final NiriIpcService? _niriIpc;
  final StreamController<SystemControlSnapshot> _controller =
      StreamController<SystemControlSnapshot>.broadcast();
  final StreamController<void> _powerMenuRequests =
      StreamController<void>.broadcast();
  final StreamController<void> _proxySettingsRequests =
      StreamController<void>.broadcast();

  DBusClient? _sysBus;
  DBusClient? _sessBus;
  _MarialShellDbusObject? _shellObj;
  ResourceHandle? _powerKeyInhibitor;
  StreamSubscription<DBusSignal>? _accelSub;
  Process? _wlsunsetProc;
  Timer? _suggestClearTimer;
  Timer? _powerKeyPendingTimer;
  DateTime _lastPowerKeyAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _disposed = false;
  bool _accelClaimed = false;

  bool _dndEnabled = false;
  bool _darkThemeEnabled = true;
  bool _autoRotateEnabled = false;
  bool _nightLightEnabled = false;
  bool _hasAccelerometer = false;
  bool _hasNightLight = false;
  bool _monitorsOff = false;
  String? _suggestedRotationTransform;
  PowerKeyShortAction _powerKeyShortAction = PowerKeyShortAction.toggleScreen;

  Stream<SystemControlSnapshot> get snapshots => _controller.stream;
  Stream<void> get powerMenuRequests => _powerMenuRequests.stream;
  Stream<void> get proxySettingsRequests => _proxySettingsRequests.stream;
  bool get hasPowerKeyInhibitor => _powerKeyInhibitor != null;
  Future<void> Function()? onLockScreen;
  Future<String> Function(String cmd)? onDebugCommand;
  Future<void> Function(String page)? onOpenSettings;
  Future<String> Function()? onGetShellSettings;
  Future<bool> Function(String key, String value)? onSetShellSetting;
  String? _lastEmittedSettingsJson;

  void emitShellSettingsChanged(String json) {
    if (_disposed || _shellObj == null || _lastEmittedSettingsJson == json) {
      return;
    }
    _lastEmittedSettingsJson = json;
    try {
      _shellObj!.emitSignal(
        _MarialShellDbusObject._iface,
        'ShellSettingsChanged',
        [DBusString(json)],
      );
    } catch (_) {}
  }

  SystemControlSnapshot get current => SystemControlSnapshot(
        dndEnabled: _dndEnabled,
        darkThemeEnabled: _darkThemeEnabled,
        autoRotateEnabled: _autoRotateEnabled,
        nightLightEnabled: _nightLightEnabled,
        hasAccelerometer: _hasAccelerometer,
        hasNightLight: _hasNightLight,
        powerKeyShortAction: _powerKeyShortAction,
        suggestedRotationTransform: _suggestedRotationTransform,
        monitorsOff: _monitorsOff,
      );

  File get _configFile {
    final home = Platform.environment['HOME'] ?? '/tmp';
    return File('$home/.config/marial/config.json');
  }

  static bool _hasBinaryInPath(String name) {
    final pathEnv = Platform.environment['PATH'] ?? '';
    for (final dir in pathEnv.split(':')) {
      if (dir.isEmpty) continue;
      final candidate = File('$dir/$name');
      if (candidate.existsSync()) return true;
    }
    return false;
  }

  Future<void> start() async {
    if (_disposed) return;
    _loadConfig();
    _hasNightLight = _hasBinaryInPath('wlsunset');
    await _readDarkTheme();
    try {
      final sysBus = MarialDbusHub.system;
      _sysBus = sysBus;
      await _acquirePowerKeyInhibitor(sysBus);
      await _startAccelerometerMonitoring(sysBus);
    } catch (_) {}

    try {
      final sessBus = MarialDbusHub.session;
      _sessBus = sessBus;
      final obj = _MarialShellDbusObject(this);
      _shellObj = obj;
      await sessBus.registerObject(obj);
      await sessBus.requestName(
        'org.marial.Shell',
        flags: {DBusRequestNameFlag.replaceExisting},
      );
    } catch (_) {}

    _emit();
  }

  void _loadConfig() {
    try {
      final f = _configFile;
      if (!f.existsSync()) return;
      final map = jsonDecode(f.readAsStringSync());
      if (map is Map<String, dynamic>) {
        final raw = map['powerKeyShortAction'] as String?;
        final parsed = PowerKeyShortAction.values
            .where((a) => a.name == raw)
            .firstOrNull;
        if (parsed != null) {
          _powerKeyShortAction = parsed;
        }
      }
    } catch (_) {}
  }

  void _saveConfig() {
    try {
      final f = _configFile;
      f.parent.createSync(recursive: true);
      Map<String, dynamic> map = {};
      if (f.existsSync()) {
        final existing = jsonDecode(f.readAsStringSync());
        if (existing is Map<String, dynamic>) map = existing;
      }
      map['powerKeyShortAction'] = _powerKeyShortAction.name;
      f.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(map));
    } catch (_) {}
  }

  Future<void> setPowerKeyShortAction(PowerKeyShortAction action) async {
    if (_powerKeyShortAction == action) return;
    _powerKeyShortAction = action;
    _saveConfig();
    _emit();
  }

  Future<void> _acquirePowerKeyInhibitor(DBusClient bus) async {
    try {
      final mgr = DBusRemoteObject(
        bus,
        name: _loginService,
        path: DBusObjectPath(_loginMgrPath),
      );
      final resp = await mgr.callMethod(
        _loginMgrIface,
        'Inhibit',
        const [
          DBusString('handle-power-key'),
          DBusString('Marial'),
          DBusString('Handle hardware power button'),
          DBusString('block'),
        ],
      ).timeout(const Duration(seconds: 2));
      if (resp.returnValues.isNotEmpty &&
          resp.returnValues[0] is DBusUnixFd) {
        _powerKeyInhibitor = (resp.returnValues[0] as DBusUnixFd).handle;
      }
    } catch (_) {}
  }

  Future<void> _startAccelerometerMonitoring(DBusClient bus) async {
    try {
      final sensor = DBusRemoteObject(
        bus,
        name: _sensorService,
        path: DBusObjectPath(_sensorPath),
      );
      final v = await sensor
          .getProperty(_sensorIface, 'HasAccelerometer')
          .timeout(const Duration(seconds: 1));
      _hasAccelerometer = v is DBusBoolean && v.value;
      if (!_hasAccelerometer) return;

      await sensor.callMethod(_sensorIface, 'ClaimAccelerometer', const []);
      _accelClaimed = true;

      _accelSub?.cancel();
      _accelSub = DBusSignalStream(
        bus,
        sender: _sensorService,
        interface: 'org.freedesktop.DBus.Properties',
        name: 'PropertiesChanged',
        path: DBusObjectPath(_sensorPath),
      ).listen((sig) {
        if (sig.values.length < 2) return;
        final changed = sig.values[1];
        if (changed is DBusDict) {
          final orientVal =
              changed.children[const DBusString('AccelerometerOrientation')];
          final unwrapped =
              orientVal is DBusVariant ? orientVal.value : orientVal;
          if (unwrapped is DBusString) {
            unawaited(_onOrientationChanged(unwrapped.value));
          }
        }
      });
    } catch (_) {
      _hasAccelerometer = false;
    }
  }

  String? _orientationToTransform(String orientation) => switch (orientation) {
        'normal' => 'Normal',
        'bottom-up' => '180',
        'left-up' => '90',
        'right-up' => '270',
        _ => null,
      };

  Future<void> _onOrientationChanged(String orientation) async {
    final target = _orientationToTransform(orientation);
    if (target == null) return;
    final currentTransform = _niriIpc?.primaryOutputTransform ?? 'Normal';

    if (_autoRotateEnabled) {
      _clearRotationSuggestion();
      if (target != currentTransform) {
        await _applyTransform(target);
      }
      return;
    }

    // Auto-rotate is OFF: show Android-style corner rotation suggestion if orientation differs.
    if (target == currentTransform) {
      _clearRotationSuggestion();
      return;
    }
    _suggestedRotationTransform = target;
    _suggestClearTimer?.cancel();
    _suggestClearTimer = Timer(const Duration(seconds: 6), () {
      _clearRotationSuggestion();
    });
    _emit();
  }

  void _clearRotationSuggestion() {
    _suggestClearTimer?.cancel();
    _suggestClearTimer = null;
    if (_suggestedRotationTransform != null) {
      _suggestedRotationTransform = null;
      _emit();
    }
  }

  Future<void> acceptSuggestedRotation() async {
    final target = _suggestedRotationTransform;
    _clearRotationSuggestion();
    if (target != null) {
      await _applyTransform(target);
    }
  }

  void dismissSuggestedRotation() {
    _clearRotationSuggestion();
  }

  Future<void> _applyTransform(String transform) async {
    final output = _niriIpc?.primaryOutputName;
    if (output == null || output.isEmpty) return;
    await _niriIpc!.setOutputTransform(output, transform);
  }

  Future<void> _readDarkTheme() async {
    try {
      final res = await Process.run(
        'gsettings',
        const ['get', 'org.gnome.desktop.interface', 'color-scheme'],
      ).timeout(const Duration(seconds: 1));
      if (res.exitCode == 0) {
        final out = (res.stdout as String).trim();
        if (out.contains('prefer-dark')) {
          _darkThemeEnabled = true;
        } else if (out.contains('prefer-light')) {
          _darkThemeEnabled = false;
        }
      }
    } catch (_) {}
  }

  Future<void> setDarkTheme(bool enabled) async {
    _darkThemeEnabled = enabled;
    _emit();
    try {
      await Process.run(
        'gsettings',
        [
          'set',
          'org.gnome.desktop.interface',
          'color-scheme',
          enabled ? 'prefer-dark' : 'prefer-light',
        ],
      ).timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  Future<void> setDnd(bool enabled) async {
    _dndEnabled = enabled;
    _emit();
    try {
      await Process.run(
        'makoctl',
        ['mode', enabled ? '-a' : '-r', 'do-not-disturb'],
      ).timeout(const Duration(seconds: 1));
    } catch (_) {}
  }

  Future<void> setNightLight(bool enabled) async {
    if (!_hasNightLight && enabled) return;
    _nightLightEnabled = enabled;
    _emit();
    if (enabled) {
      if (_wlsunsetProc != null) return;
      try {
        final proc = await Process.start(
          'wlsunset',
          const ['-t', '4200', '-T', '4201'],
        );
        _wlsunsetProc = proc;
        proc.stdout.drain<void>();
        proc.stderr.drain<void>();
        proc.exitCode.then((_) {
          if (_wlsunsetProc == proc) _wlsunsetProc = null;
        });
      } catch (_) {
        _nightLightEnabled = false;
        _emit();
      }
    } else {
      _wlsunsetProc?.kill();
      _wlsunsetProc = null;
    }
  }

  Future<void> setAutoRotate(bool enabled) async {
    if (!_hasAccelerometer && enabled) return;
    if (_autoRotateEnabled == enabled) return;
    _autoRotateEnabled = enabled;
    _clearRotationSuggestion();
    _emit();

    if (enabled && _sysBus != null) {
      try {
        final sensor = DBusRemoteObject(
          _sysBus!,
          name: _sensorService,
          path: DBusObjectPath(_sensorPath),
        );
        final orient = await sensor.getProperty(
          _sensorIface,
          'AccelerometerOrientation',
        );
        if (orient is DBusString) {
          await _onOrientationChanged(orient.value);
        }
      } catch (_) {}
    }
  }

  Future<void> handlePowerKeyPressed() async {
    final now = DateTime.now();
    final elapsedMs = now.difference(_lastPowerKeyAt).inMilliseconds;
    _lastPowerKeyAt = now;

    // Rapid repeat (hold) or double-press within 650ms -> open Power Menu.
    if (elapsedMs < 650) {
      _powerKeyPendingTimer?.cancel();
      _powerKeyPendingTimer = null;
      if (_monitorsOff) {
        _monitorsOff = false;
        await _niriIpc?.powerOnMonitors();
        _emit();
      }
      requestOpenPowerMenu();
      return;
    }

    // Wait briefly (320ms) to distinguish single tap from hold/double-press.
    _powerKeyPendingTimer?.cancel();
    _powerKeyPendingTimer = Timer(const Duration(milliseconds: 320), () {
      _powerKeyPendingTimer = null;
      unawaited(_executePowerKeyShortAction());
    });
  }

  bool _isScreenCurrentlyOff() {
    try {
      final dir = Directory('/sys/class/backlight');
      if (dir.existsSync()) {
        for (final entry in dir.listSync()) {
          if (entry is Directory) {
            final f = File('${entry.path}/bl_power');
            if (f.existsSync()) {
              final v = int.tryParse(f.readAsStringSync().trim());
              if (v != null) return v != 0;
            }
          }
        }
      }
    } catch (_) {}
    return _monitorsOff;
  }

  Future<void> _executePowerKeyShortAction() async {
    switch (_powerKeyShortAction) {
      case PowerKeyShortAction.toggleScreen:
        final currentlyOff = _isScreenCurrentlyOff();
        _monitorsOff = !currentlyOff;
        _emit();
        if (_monitorsOff) {
          await _niriIpc?.powerOffMonitors();
        } else {
          await _niriIpc?.powerOnMonitors();
        }
      case PowerKeyShortAction.suspend:
        await triggerPowerAction(SystemPowerAction.suspend);
      case PowerKeyShortAction.lock:
        await triggerPowerAction(SystemPowerAction.lock);
      case PowerKeyShortAction.powerMenu:
        requestOpenPowerMenu();
    }
  }

  void requestOpenPowerMenu() {
    if (!_powerMenuRequests.isClosed) {
      _powerMenuRequests.add(null);
    }
  }

  void requestOpenProxySettings() {
    if (!_proxySettingsRequests.isClosed) {
      _proxySettingsRequests.add(null);
    }
  }

  Future<void> triggerPowerAction(SystemPowerAction action) async {
    if (action == SystemPowerAction.logout && _niriIpc != null) {
      await _niriIpc.quit(skipConfirmation: true);
      return;
    }
    final bus = _sysBus;
    if (bus == null) return;
    try {
      final mgr = DBusRemoteObject(
        bus,
        name: _loginService,
        path: DBusObjectPath(_loginMgrPath),
      );
      switch (action) {
        case SystemPowerAction.logout:
          final resp = await mgr
              .callMethod(_loginMgrIface, 'ListSessions', const [])
              .timeout(const Duration(seconds: 2));
          if (resp.returnValues.isNotEmpty &&
              resp.returnValues[0] is DBusArray) {
            for (final item in (resp.returnValues[0] as DBusArray).children) {
              if (item is DBusStruct && item.children.length >= 5) {
                final seat = item.children[3] is DBusString
                    ? (item.children[3] as DBusString).value
                    : '';
                final path = item.children[4] is DBusObjectPath
                    ? (item.children[4] as DBusObjectPath).value
                    : '';
                if (seat.isNotEmpty && path.isNotEmpty) {
                  final session = DBusRemoteObject(
                    bus,
                    name: _loginService,
                    path: DBusObjectPath(path),
                  );
                  await session.callMethod(
                    _loginSessionIface,
                    'Terminate',
                    const [],
                  );
                  return;
                }
              }
            }
          }
        case SystemPowerAction.lock:
          final lockHandler = onLockScreen;
          if (lockHandler != null) {
            await lockHandler();
            return;
          }
          final resp = await mgr
              .callMethod(_loginMgrIface, 'ListSessions', const [])
              .timeout(const Duration(seconds: 2));
          if (resp.returnValues.isNotEmpty &&
              resp.returnValues[0] is DBusArray) {
            for (final item in (resp.returnValues[0] as DBusArray).children) {
              if (item is DBusStruct && item.children.length >= 5) {
                final seat = item.children[3] is DBusString
                    ? (item.children[3] as DBusString).value
                    : '';
                final path = item.children[4] is DBusObjectPath
                    ? (item.children[4] as DBusObjectPath).value
                    : '';
                if (seat.isNotEmpty && path.isNotEmpty) {
                  final session = DBusRemoteObject(
                    bus,
                    name: _loginService,
                    path: DBusObjectPath(path),
                  );
                  await session.callMethod(_loginSessionIface, 'Lock', const []);
                  return;
                }
              }
            }
          }
          await mgr.callMethod(_loginMgrIface, 'LockSessions', const []);
        case SystemPowerAction.suspend:
          await mgr.callMethod(
            _loginMgrIface,
            'Suspend',
            [const DBusBoolean(true)],
          );
        case SystemPowerAction.reboot:
          await mgr.callMethod(
            _loginMgrIface,
            'Reboot',
            [const DBusBoolean(true)],
          );
        case SystemPowerAction.powerOff:
          await mgr.callMethod(
            _loginMgrIface,
            'PowerOff',
            [const DBusBoolean(true)],
          );
      }
    } catch (_) {}
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(current);
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _suggestClearTimer?.cancel();
    _powerKeyPendingTimer?.cancel();
    await _accelSub?.cancel();
    if (_accelClaimed && _sysBus != null) {
      _accelClaimed = false;
      try {
        final sensor = DBusRemoteObject(
          _sysBus!,
          name: _sensorService,
          path: DBusObjectPath(_sensorPath),
        );
        await sensor.callMethod(_sensorIface, 'ReleaseAccelerometer', const []);
      } catch (_) {}
    }
    _wlsunsetProc?.kill();
    _wlsunsetProc = null;
    if (_shellObj != null && _sessBus != null) {
      try {
        await _sessBus!.unregisterObject(_shellObj!);
      } catch (_) {}
      try {
        await _sessBus!.releaseName('org.marial.Shell');
      } catch (_) {}
    }
    _powerKeyInhibitor = null;
    _sessBus = null;
    _sysBus = null;
    await _powerMenuRequests.close();
    await _proxySettingsRequests.close();
    await _controller.close();
  }
}
