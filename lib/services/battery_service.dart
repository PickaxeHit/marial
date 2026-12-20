import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dbus/dbus.dart';
import '../l10n/l10n.dart';
import 'dbus_hub.dart';

enum BatteryStateKind {
  charging,
  discharging,
  fullyCharged,
  empty,
  pendingCharge,
  pendingDischarge,
  unknown,
}

enum BatteryDeviceKind {
  systemBattery,
  stylus,
  mouse,
  keyboard,
  headset,
  phone,
  linePower,
  other,
}

class BatteryDeviceData {
  const BatteryDeviceData({
    required this.path,
    required this.name,
    required this.kind,
    required this.percentage,
    int? rawPercentage,
    required this.state,
    required this.isPowerSupply,
    this.online = false,
    this.timeToFullSeconds = 0,
    this.timeToEmptySeconds = 0,
    this.energyRateW = 0.0,
    this.voltageV = 0.0,
    this.temperatureC = 0.0,
    this.healthPercent = 0.0,
    this.chargeCycles = 0,
  }) : rawPercentage = rawPercentage ?? percentage;

  final String path;
  final String name;
  final BatteryDeviceKind kind;
  final int percentage;
  final int rawPercentage;
  final BatteryStateKind state;
  final bool isPowerSupply;
  final bool online;
  final int timeToFullSeconds;
  final int timeToEmptySeconds;
  final double energyRateW;
  final double voltageV;
  final double temperatureC;
  final double healthPercent;
  final int chargeCycles;

  BatteryDeviceData withScaledPercentage(int scaledPercentage) =>
      BatteryDeviceData(
        path: path,
        name: name,
        kind: kind,
        percentage: scaledPercentage.clamp(0, 100),
        rawPercentage: rawPercentage,
        state: state,
        isPowerSupply: isPowerSupply,
        online: online,
        timeToFullSeconds: timeToFullSeconds,
        timeToEmptySeconds: timeToEmptySeconds,
        energyRateW: energyRateW,
        voltageV: voltageV,
        temperatureC: temperatureC,
        healthPercent: healthPercent,
        chargeCycles: chargeCycles,
      );

  bool get isCharging =>
      state == BatteryStateKind.charging ||
      state == BatteryStateKind.pendingCharge;

  String get statusSummary {
    final l10n = MarialL10n.current;
    if (kind == BatteryDeviceKind.linePower) {
      return online ? l10n.qsConnected : l10n.qsDisconnected;
    }
    switch (state) {
      case BatteryStateKind.charging:
        final t = _formatDuration(timeToFullSeconds);
        return t != null ? l10n.batteryChargingEta(t) : l10n.batteryCharging;
      case BatteryStateKind.discharging:
        final t = _formatDuration(timeToEmptySeconds);
        return t != null
            ? l10n.batteryDischargingEta(t)
            : l10n.batteryDischarging;
      case BatteryStateKind.fullyCharged:
        return l10n.batteryFullyCharged;
      case BatteryStateKind.pendingCharge:
        return l10n.batteryPendingCharge;
      case BatteryStateKind.pendingDischarge:
        return l10n.batteryPendingDischarge;
      case BatteryStateKind.empty:
        return l10n.batteryEmpty;
      case BatteryStateKind.unknown:
        return '$percentage%';
    }
  }

  static String? _formatDuration(int seconds) {
    if (seconds <= 60) return null;
    final l10n = MarialL10n.current;
    final totalMin = (seconds / 60).round();
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    if (h > 0 && m > 0) return l10n.batteryDurationHoursMins(h, m);
    if (h > 0) return l10n.batteryDurationHours(h);
    return l10n.batteryDurationMins(m);
  }
}

class ChargeThresholdData {
  const ChargeThresholdData({
    required this.sysfsDir,
    required this.endThreshold,
    this.startThreshold,
  });

  final String sysfsDir;
  final int? startThreshold;
  final int endThreshold;

  bool get supportsStartThreshold => startThreshold != null;
}

class BatterySnapshot {
  const BatterySnapshot({
    required this.devices,
    required this.activeProfile,
    required this.availableProfiles,
    required this.profileBackend,
    this.primaryBattery,
    this.chargeThreshold,
    this.scaleToChargeLimit = false,
  });

  final List<BatteryDeviceData> devices;
  final BatteryDeviceData? primaryBattery;
  final String activeProfile; // 'power-saver', 'balanced', 'performance'
  final List<String> availableProfiles;
  final String profileBackend; // 'powerdevil', 'ppd', or 'none'
  final ChargeThresholdData? chargeThreshold;
  final bool scaleToChargeLimit;
}

/// Battery telemetry (UPower D-Bus) and Power Mode switching
/// (PowerDevil `org.kde.Solid.PowerManagement` with `power-profiles-daemon` fallback).
class BatteryService {
  static const _upowerService = 'org.freedesktop.UPower';
  static const _upowerPath = '/org/freedesktop/UPower';
  static const _upowerIface = 'org.freedesktop.UPower';
  static const _upowerDevIface = 'org.freedesktop.UPower.Device';

  static const _ppdService = 'org.freedesktop.UPower.PowerProfiles';
  static const _ppdPath = '/org/freedesktop/UPower/PowerProfiles';
  static const _ppdIface = 'org.freedesktop.UPower.PowerProfiles';

  static const _pdService = 'org.kde.Solid.PowerManagement';
  static const _pdPath = '/org/kde/Solid/PowerManagement/Actions/PowerProfile';
  static const _pdIface = 'org.kde.Solid.PowerManagement.Actions.PowerProfile';

  static final StreamController<bool> _configSync =
      StreamController<bool>.broadcast();

  final StreamController<BatterySnapshot> _controller =
      StreamController<BatterySnapshot>.broadcast();

  DBusClient? _sysBus;
  DBusClient? _sessBus;
  StreamSubscription<DBusSignal>? _upowerPropSub;
  StreamSubscription<DBusSignal>? _upowerDevSub;
  StreamSubscription<DBusSignal>? _ppdPropSub;
  StreamSubscription<DBusSignal>? _pdSigSub;
  StreamSubscription<bool>? _configSyncSub;
  StreamSubscription<FileSystemEvent>? _configWatchSub;
  Timer? _debounce;
  Timer? _pollTimer;
  bool _disposed = false;
  bool _refreshing = false;
  bool _refreshQueued = false;
  bool _scaleToChargeLimit = false;
  bool _nativePerformanceSupported = false;
  List<String> _boostPaths = const [];
  bool _boostEnabled = false;

  BatterySnapshot _current = const BatterySnapshot(
    devices: [],
    activeProfile: 'balanced',
    availableProfiles: [],
    profileBackend: 'none',
  );

  Stream<BatterySnapshot> get snapshots => _controller.stream;
  BatterySnapshot get current => _current;

  String? get _configPath {
    final home = Platform.environment['HOME'];
    if (home == null || home.isEmpty) return null;
    return '$home/.config/marial/battery.json';
  }

  Future<void> _loadConfig() async {
    final path = _configPath;
    if (path == null) return;
    try {
      final file = File(path);
      if (!await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map<String, dynamic>) {
        final v = decoded['scaleToChargeLimit'];
        if (v is bool) _scaleToChargeLimit = v;
      }
    } catch (_) {}
  }

  Future<void> _saveConfig() async {
    final path = _configPath;
    if (path == null) return;
    try {
      final file = File(path);
      await file.parent.create(recursive: true);
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert({
          'scaleToChargeLimit': _scaleToChargeLimit,
        }),
      );
    } catch (_) {}
  }

  Future<void> setScaleToChargeLimit(bool enabled) async {
    if (_scaleToChargeLimit == enabled) return;
    _scaleToChargeLimit = enabled;
    await _saveConfig();
    if (!_configSync.isClosed) {
      _configSync.add(enabled);
    }
    await refresh();
  }

  Future<void> start() async {
    if (_disposed) return;
    await _loadConfig();

    _configSyncSub = _configSync.stream.listen((enabled) {
      if (_disposed) return;
      _scaleToChargeLimit = enabled;
      _scheduleRefresh();
    });

    final cfgPath = _configPath;
    if (cfgPath != null) {
      try {
        final parent = File(cfgPath).parent;
        await parent.create(recursive: true);
        _configWatchSub = parent.watch().listen((event) {
          if (_disposed) return;
          if (event.path.endsWith('/battery.json') ||
              event.path == cfgPath) {
            _scheduleRefresh();
          }
        }, onError: (_) {});
      } catch (_) {}
    }
    try {
      final sysBus = MarialDbusHub.system;
      _sysBus = sysBus;

      _upowerPropSub = DBusSignalStream(
        sysBus,
        sender: _upowerService,
        interface: 'org.freedesktop.DBus.Properties',
        name: 'PropertiesChanged',
      ).listen((_) => _scheduleRefresh(), onError: (_) {});

      _upowerDevSub = DBusSignalStream(
        sysBus,
        sender: _upowerService,
        interface: _upowerIface,
      ).listen((sig) {
        if (sig.name == 'DeviceAdded' || sig.name == 'DeviceRemoved') {
          _scheduleRefresh();
        }
      }, onError: (_) {});

      _ppdPropSub = DBusSignalStream(
        sysBus,
        sender: _ppdService,
        interface: 'org.freedesktop.DBus.Properties',
        name: 'PropertiesChanged',
        path: DBusObjectPath(_ppdPath),
      ).listen((_) => _scheduleRefresh(), onError: (_) {});
    } catch (_) {}

    try {
      final sessBus = MarialDbusHub.session;
      _sessBus = sessBus;
      _pdSigSub = DBusSignalStream(
        sessBus,
        sender: _pdService,
        interface: _pdIface,
        path: DBusObjectPath(_pdPath),
      ).listen((_) => _scheduleRefresh(), onError: (_) {});
    } catch (_) {}

    await refresh();
    _pollTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      unawaited(refresh());
    });
  }

  void _scheduleRefresh() {
    if (_disposed) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      unawaited(refresh());
    });
  }

  Future<void> refresh() async {
    if (_disposed) return;
    if (_refreshing) {
      _refreshQueued = true;
      return;
    }
    _refreshing = true;
    try {
      await _loadConfig();
      final rawDevices = await _fetchUpowerDevices();
      final (activeProfile, availableProfiles, backend) =
          await _fetchPowerProfiles();
      final chargeThreshold = await _fetchChargeThreshold();

      final shouldScale = _scaleToChargeLimit &&
          chargeThreshold != null &&
          chargeThreshold.endThreshold >= 50 &&
          chargeThreshold.endThreshold < 100;
      final devices = shouldScale
          ? rawDevices.map((d) {
              if (d.kind == BatteryDeviceKind.systemBattery &&
                  d.isPowerSupply) {
                final scaled =
                    ((d.rawPercentage * 100) / chargeThreshold.endThreshold)
                        .round()
                        .clamp(0, 100);
                return d.withScaledPercentage(scaled);
              }
              return d;
            }).toList(growable: false)
          : rawDevices;

      BatteryDeviceData? primary;
      for (final d in devices) {
        if (d.kind == BatteryDeviceKind.systemBattery && d.isPowerSupply) {
          primary = d;
          break;
        }
      }
      primary ??= devices
          .where((d) => d.kind != BatteryDeviceKind.linePower)
          .firstOrNull;

      _current = BatterySnapshot(
        devices: devices,
        primaryBattery: primary,
        activeProfile: activeProfile,
        availableProfiles: availableProfiles,
        profileBackend: backend,
        chargeThreshold: chargeThreshold,
        scaleToChargeLimit: _scaleToChargeLimit,
      );
      _emit();
    } catch (_) {
      // Ignore transient D-Bus failures.
    } finally {
      _refreshing = false;
      if (_refreshQueued) {
        _refreshQueued = false;
        unawaited(refresh());
      }
    }
  }

  Future<List<BatteryDeviceData>> _fetchUpowerDevices() async {
    final bus = _sysBus;
    if (bus == null) return const [];
    final out = <BatteryDeviceData>[];
    try {
      final up = DBusRemoteObject(
        bus,
        name: _upowerService,
        path: DBusObjectPath(_upowerPath),
      );
      final resp = await up
          .callMethod(_upowerIface, 'EnumerateDevices', const [])
          .timeout(const Duration(seconds: 2));
      if (resp.returnValues.isEmpty || resp.returnValues[0] is! DBusArray) {
        return const [];
      }
      for (final pVal in (resp.returnValues[0] as DBusArray).children) {
        if (pVal is! DBusObjectPath) continue;
        final path = pVal.value;
        try {
          final dev = DBusRemoteObject(
            bus,
            name: _upowerService,
            path: DBusObjectPath(path),
          );
          final props = await dev
              .getAllProperties(_upowerDevIface)
              .timeout(const Duration(seconds: 1));

          final typeCode = props['Type'] is DBusUint32
              ? (props['Type'] as DBusUint32).value
              : 0;
          final nativePath = props['NativePath'] is DBusString
              ? (props['NativePath'] as DBusString).value
              : '';
          final model = props['Model'] is DBusString
              ? (props['Model'] as DBusString).value
              : '';
          final isPowerSupply = props['PowerSupply'] is DBusBoolean &&
              (props['PowerSupply'] as DBusBoolean).value;
          final isPresent = props['IsPresent'] is DBusBoolean
              ? (props['IsPresent'] as DBusBoolean).value
              : true;
          final online = props['Online'] is DBusBoolean &&
              (props['Online'] as DBusBoolean).value;

          // UPower Type: 1=LinePower, 2=Battery, 3=UPS, 5=Mouse, 6=Keyboard, 7=Pda, 8=Phone, 11=MediaPlayer, 12=Tablet/Pen, 17=GamingInput, 18=Pen, 20=Headset, 21=Speakers, 22=Headphones
          if (typeCode == 1) {
            // Only show online AC/USB adapters in the list, deduplicating
            // dual UCSI + PMIC USB-C power-supply nodes.
            if (!online) continue;
            final l10n = MarialL10n.current;
            final label = nativePath.contains('wls')
                ? l10n.batteryWirelessCharger
                : l10n.batteryUsbCPower;
            if (out.any((d) =>
                d.kind == BatteryDeviceKind.linePower && d.name == label)) {
              continue;
            }
            out.add(
              BatteryDeviceData(
                path: path,
                name: label,
                kind: BatteryDeviceKind.linePower,
                percentage: 100,
                state: BatteryStateKind.unknown,
                isPowerSupply: true,
                online: true,
              ),
            );
            continue;
          }

          if (!isPresent) continue;
          final pct = props['Percentage'] is DBusDouble
              ? (props['Percentage'] as DBusDouble).value.round().clamp(0, 100)
              : 0;
          final stateCode = props['State'] is DBusUint32
              ? (props['State'] as DBusUint32).value
              : 0;
          final state = _mapState(stateCode);

          final kind = _mapKind(typeCode, nativePath, isPowerSupply);
          // Skip unattached stylus battery reporting Unknown 0%.
          if (kind == BatteryDeviceKind.stylus &&
              pct == 0 &&
              state == BatteryStateKind.unknown) {
            continue;
          }

          final name = _friendlyName(kind, model, nativePath);
          final timeToFull = props['TimeToFull'] is DBusInt64
              ? (props['TimeToFull'] as DBusInt64).value
              : 0;
          final timeToEmpty = props['TimeToEmpty'] is DBusInt64
              ? (props['TimeToEmpty'] as DBusInt64).value
              : 0;
          final energyRate = props['EnergyRate'] is DBusDouble
              ? (props['EnergyRate'] as DBusDouble).value
              : 0.0;
          final voltage = props['Voltage'] is DBusDouble
              ? (props['Voltage'] as DBusDouble).value
              : 0.0;
          final temp = props['Temperature'] is DBusDouble
              ? (props['Temperature'] as DBusDouble).value
              : 0.0;
          final health = props['Capacity'] is DBusDouble
              ? (props['Capacity'] as DBusDouble).value
              : 0.0;
          final cycles = props['ChargeCycles'] is DBusInt32
              ? (props['ChargeCycles'] as DBusInt32).value
              : 0;

          out.add(
            BatteryDeviceData(
              path: path,
              name: name,
              kind: kind,
              percentage: pct,
              state: state,
              isPowerSupply: isPowerSupply,
              online: online,
              timeToFullSeconds: timeToFull,
              timeToEmptySeconds: timeToEmpty,
              energyRateW: energyRate,
              voltageV: voltage,
              temperatureC: temp,
              healthPercent: health,
              chargeCycles: cycles,
            ),
          );
        } catch (_) {}
      }
    } catch (_) {}

    // Sort: system battery first, then peripheral batteries, then line power.
    out.sort((a, b) => a.kind.index.compareTo(b.kind.index));
    return out;
  }

  static final RegExp _safeBoostPath = RegExp(
    r'^/sys/devices/system/cpu/cpufreq/(boost|policy[0-9]+/boost)$',
  );

  Future<(List<String>, bool)> _probeCpuBoost() async {
    const globalBoost = '/sys/devices/system/cpu/cpufreq/boost';
    try {
      final f = File(globalBoost);
      if (await f.exists()) {
        final raw = (await f.readAsString()).trim();
        return (const [globalBoost], raw == '1');
      }
    } catch (_) {}

    final paths = <String>[];
    var enabled = false;
    try {
      final dir = Directory('/sys/devices/system/cpu/cpufreq');
      if (await dir.exists()) {
        final entries = await dir.list(followLinks: false).toList();
        entries.sort((a, b) => a.path.compareTo(b.path));
        for (final entity in entries) {
          final p = '${entity.path}/boost';
          if (!_safeBoostPath.hasMatch(p)) continue;
          final f = File(p);
          if (!await f.exists()) continue;
          paths.add(p);
          try {
            if ((await f.readAsString()).trim() == '1') {
              enabled = true;
            }
          } catch (_) {}
        }
      }
    } catch (_) {}
    return (paths, enabled);
  }

  Future<bool> _writeCpuBoost(bool enable) async {
    if (_boostPaths.isEmpty) return false;
    final val = enable ? '1' : '0';
    final cmds = <String>[];
    for (final p in _boostPaths) {
      if (_safeBoostPath.hasMatch(p)) {
        cmds.add('printf "%s\\n" $val > "$p"');
      }
    }
    if (cmds.isEmpty) return false;
    try {
      final res = await Process.run(
        'pkexec',
        ['sh', '-c', cmds.join(' && ')],
      ).timeout(const Duration(seconds: 60));
      return res.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<(String, List<String>, String)> _fetchPowerProfiles() async {
    String active = 'balanced';
    List<String> profiles = <String>[];
    String backend = 'none';

    // 1. Prefer PowerDevil (`org.kde.Solid.PowerManagement`) if running on session bus.
    final sess = _sessBus;
    if (sess != null) {
      try {
        final pd = DBusRemoteObject(
          sess,
          name: _pdService,
          path: DBusObjectPath(_pdPath),
        );
        final curResp = await pd
            .callMethod(_pdIface, 'currentProfile', const [])
            .timeout(const Duration(milliseconds: 500));
        final choicesResp = await pd
            .callMethod(_pdIface, 'profileChoices', const [])
            .timeout(const Duration(milliseconds: 500));
        final cur = curResp.returnValues.isNotEmpty &&
                curResp.returnValues[0] is DBusString
            ? (curResp.returnValues[0] as DBusString).value
            : 'balanced';
        final choices = <String>[];
        if (choicesResp.returnValues.isNotEmpty &&
            choicesResp.returnValues[0] is DBusArray) {
          for (final c in (choicesResp.returnValues[0] as DBusArray).children) {
            if (c is DBusString) choices.add(c.value);
          }
        }
        if (choices.isNotEmpty) {
          active = cur;
          profiles = choices;
          backend = 'powerdevil';
        }
      } catch (_) {}
    }

    // 2. Fallback to `power-profiles-daemon` (`org.freedesktop.UPower.PowerProfiles`).
    if (backend == 'none') {
      final sys = _sysBus;
      if (sys != null) {
        try {
          final ppd = DBusRemoteObject(
            sys,
            name: _ppdService,
            path: DBusObjectPath(_ppdPath),
          );
          final props = await ppd
              .getAllProperties(_ppdIface)
              .timeout(const Duration(seconds: 1));
          final cur = props['ActiveProfile'] is DBusString
              ? (props['ActiveProfile'] as DBusString).value
              : 'balanced';
          final found = <String>[];
          final rawProfiles = props['Profiles'];
          if (rawProfiles is DBusArray) {
            for (final item in rawProfiles.children) {
              if (item is DBusDict) {
                final p = item.children[const DBusString('Profile')];
                final unwrapped = p is DBusVariant ? p.value : p;
                if (unwrapped is DBusString) {
                  found.add(unwrapped.value);
                }
              }
            }
          }
          if (found.isNotEmpty) {
            active = cur;
            profiles = found;
            backend = 'ppd';
          }
        } catch (_) {}
      }
    }

    // 3. Probe cpufreq boost sysfs node: if present and the daemon doesn't
    // expose `performance` yet (e.g. ppd placeholder driver), allow switching
    // to `performance` by toggling CPU boost.
    _nativePerformanceSupported = profiles.contains('performance');
    final (boostPaths, boostEnabled) = await _probeCpuBoost();
    _boostPaths = boostPaths;
    _boostEnabled = boostEnabled;
    if (boostPaths.isNotEmpty) {
      if (profiles.isEmpty) {
        profiles = ['power-saver', 'balanced', 'performance'];
      } else if (!profiles.contains('performance')) {
        profiles = [...profiles, 'performance'];
      }
      if (!_nativePerformanceSupported && boostEnabled) {
        active = 'performance';
      }
    }

    return (active, profiles, backend);
  }

  Future<void> _setDaemonPowerProfile(String profile) async {
    if (_current.profileBackend == 'powerdevil' && _sessBus != null) {
      try {
        final pd = DBusRemoteObject(
          _sessBus!,
          name: _pdService,
          path: DBusObjectPath(_pdPath),
        );
        await pd
            .callMethod(_pdIface, 'setProfile', [DBusString(profile)])
            .timeout(const Duration(seconds: 2));
        return;
      } catch (_) {}
    }

    if (_sysBus != null) {
      try {
        final ppd = DBusRemoteObject(
          _sysBus!,
          name: _ppdService,
          path: DBusObjectPath(_ppdPath),
        );
        await ppd
            .setProperty(_ppdIface, 'ActiveProfile', DBusString(profile))
            .timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
  }

  Future<void> setPowerProfile(String profile) async {
    if (!_nativePerformanceSupported && _boostPaths.isNotEmpty) {
      if (profile == 'performance') {
        final ok = await _writeCpuBoost(true);
        if (ok) {
          await _setDaemonPowerProfile('balanced');
        }
        await refresh();
        return;
      }
      if (_boostEnabled) {
        final ok = await _writeCpuBoost(false);
        if (!ok) {
          await refresh();
          return;
        }
      }
    }
    await _setDaemonPowerProfile(profile);
    await refresh();
  }

  static final RegExp _safeSysfsDir =
      RegExp(r'^/sys/class/power_supply/[A-Za-z0-9._-]+$');

  Future<ChargeThresholdData?> _fetchChargeThreshold() async {
    try {
      final root = Directory('/sys/class/power_supply');
      if (!await root.exists()) return null;
      final entries = await root.list(followLinks: false).toList();
      entries.sort((a, b) => a.path.compareTo(b.path));
      for (final entity in entries) {
        final dirPath = entity.path;
        if (!_safeSysfsDir.hasMatch(dirPath)) continue;
        final endFile = File('$dirPath/charge_control_end_threshold');
        if (!await endFile.exists()) continue;
        final typeFile = File('$dirPath/type');
        if (await typeFile.exists()) {
          final type = (await typeFile.readAsString()).trim();
          if (type != 'Battery') continue;
        }
        final endRaw = (await endFile.readAsString()).trim();
        final endVal = int.tryParse(endRaw);
        if (endVal == null) continue;
        int? startVal;
        final startFile = File('$dirPath/charge_control_start_threshold');
        if (await startFile.exists()) {
          final startRaw = (await startFile.readAsString()).trim();
          startVal = int.tryParse(startRaw);
        }
        return ChargeThresholdData(
          sysfsDir: dirPath,
          startThreshold: startVal?.clamp(0, 99),
          endThreshold: endVal.clamp(1, 100),
        );
      }
    } catch (_) {}
    return null;
  }

  /// Writes battery charge control thresholds via `pkexec` (triggers Polkit
  /// authentication). Returns `(ok, errorMessage)` where `errorMessage == null`
  /// on success or user-cancelled authentication.
  Future<(bool ok, String? error)> setChargeThresholds({
    int? start,
    required int end,
  }) async {
    final cur = _current.chargeThreshold ?? await _fetchChargeThreshold();
    if (cur == null || !_safeSysfsDir.hasMatch(cur.sysfsDir)) {
      return (false, 'Charge threshold sysfs node not found');
    }
    final nextEnd = end.clamp(50, 100);
    final int? nextStart = (start != null && cur.supportsStartThreshold)
        ? start.clamp(50, (nextEnd - 1).clamp(50, 99))
        : null;

    final startPath = '${cur.sysfsDir}/charge_control_start_threshold';
    final endPath = '${cur.sysfsDir}/charge_control_end_threshold';
    final String script;
    if (nextStart != null) {
      // Write in an order that keeps start < end at every intermediate step.
      if (nextStart < cur.endThreshold) {
        script = 'printf "%d\\n" $nextStart > "$startPath" && '
            'printf "%d\\n" $nextEnd > "$endPath"';
      } else {
        script = 'printf "%d\\n" $nextEnd > "$endPath" && '
            'printf "%d\\n" $nextStart > "$startPath"';
      }
    } else {
      script = 'printf "%d\\n" $nextEnd > "$endPath"';
    }

    try {
      final res = await Process.run(
        'pkexec',
        ['sh', '-c', script],
      ).timeout(const Duration(seconds: 60));
      await refresh();
      if (res.exitCode == 0) {
        if (!_configSync.isClosed) {
          _configSync.add(_scaleToChargeLimit);
        }
        return (true, null);
      }
      // 126 = Polkit auth dialog dismissed by user.
      if (res.exitCode == 126) {
        return (false, null);
      }
      final err = res.stderr.toString().trim();
      return (false, err.isNotEmpty ? err : 'exit ${res.exitCode}');
    } catch (e) {
      await refresh();
      return (false, e.toString());
    }
  }

  BatteryStateKind _mapState(int code) => switch (code) {
        1 => BatteryStateKind.charging,
        2 => BatteryStateKind.discharging,
        3 => BatteryStateKind.empty,
        4 => BatteryStateKind.fullyCharged,
        5 => BatteryStateKind.pendingCharge,
        6 => BatteryStateKind.pendingDischarge,
        _ => BatteryStateKind.unknown,
      };

  BatteryDeviceKind _mapKind(int typeCode, String nativePath, bool isPs) {
    final lower = nativePath.toLowerCase();
    if (lower.contains('pen') || lower.contains('stylus') || typeCode == 18) {
      return BatteryDeviceKind.stylus;
    }
    if (typeCode == 2 && isPs) return BatteryDeviceKind.systemBattery;
    if (typeCode == 5) return BatteryDeviceKind.mouse;
    if (typeCode == 6) return BatteryDeviceKind.keyboard;
    if (typeCode == 20 || typeCode == 21 || typeCode == 22) {
      return BatteryDeviceKind.headset;
    }
    if (typeCode == 8) return BatteryDeviceKind.phone;
    if (typeCode == 1) return BatteryDeviceKind.linePower;
    return BatteryDeviceKind.other;
  }

  String _friendlyName(
    BatteryDeviceKind kind,
    String model,
    String nativePath,
  ) {
    final l10n = MarialL10n.current;
    if (kind == BatteryDeviceKind.systemBattery) return l10n.batteryMainBattery;
    if (kind == BatteryDeviceKind.stylus) return l10n.batteryStylus;
    if (model.isNotEmpty) return model;
    return nativePath.isNotEmpty ? nativePath : l10n.qsTileBattery;
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(_current);
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _debounce?.cancel();
    _pollTimer?.cancel();
    await _configSyncSub?.cancel();
    await _configWatchSub?.cancel();
    await _upowerPropSub?.cancel();
    await _upowerDevSub?.cancel();
    await _ppdPropSub?.cancel();
    await _pdSigSub?.cancel();
    _sysBus = null;
    _sessBus = null;
    await _controller.close();
  }
}
