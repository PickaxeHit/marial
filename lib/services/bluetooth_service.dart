import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dbus/dbus.dart';
import '../l10n/l10n.dart';
import 'dbus_hub.dart';

enum BluetoothDeviceKind {
  audio,
  mouse,
  keyboard,
  stylus,
  phone,
  controller,
  input,
  other,
}

enum BluetoothPairingKind {
  confirmPasskey,
  displayPasskey,
  requestPin,
  requestPasskey,
}

class BluetoothPairingRequest {
  const BluetoothPairingRequest({
    required this.kind,
    required this.devicePath,
    required this.deviceName,
    this.passkey,
  });

  final BluetoothPairingKind kind;
  final String devicePath;
  final String deviceName;
  final String? passkey;

  bool get needsInput =>
      kind == BluetoothPairingKind.requestPin ||
      kind == BluetoothPairingKind.requestPasskey;
  bool get needsConfirmation => kind == BluetoothPairingKind.confirmPasskey;
  bool get isDisplayOnly => kind == BluetoothPairingKind.displayPasskey;
}

class BluetoothDeviceData {
  const BluetoothDeviceData({
    required this.path,
    required this.name,
    required this.address,
    required this.subtitle,
    required this.detailLines,
    required this.connected,
    required this.paired,
    this.kind = BluetoothDeviceKind.other,
    this.batteryPercent,
  });

  final String path;
  final String name;
  final String address;
  final String subtitle;
  final List<(String, String)> detailLines;
  final bool connected;
  final bool paired;
  final BluetoothDeviceKind kind;
  final int? batteryPercent;
}

class BluetoothDeviceConfig {
  const BluetoothDeviceConfig({
    required this.devicePath,
    required this.alias,
    required this.trusted,
    required this.blocked,
    this.audioCardName,
    this.activeAudioProfile,
    this.audioProfiles = const [],
  });

  final String devicePath;
  final String alias;
  final bool trusted;
  final bool blocked;
  final String? audioCardName;
  final String? activeAudioProfile;
  final List<(String name, String description)> audioProfiles;
}

class BluetoothSnapshot {
  const BluetoothSnapshot({
    required this.powered,
    required this.discovering,
    required this.hasAdapter,
    required this.devices,
    this.connectingPath,
    this.errorMessage,
    this.pairingRequest,
  });

  final bool powered;
  final bool discovering;
  final bool hasAdapter;
  final List<BluetoothDeviceData> devices;
  final String? connectingPath;
  final String? errorMessage;
  final BluetoothPairingRequest? pairingRequest;
}

class BluetoothService {
  BluetoothService({this.agentPath = '/org/marial/BluetoothAgent'});

  static const _bluezService = 'org.bluez';
  static const _objMgrIface = 'org.freedesktop.DBus.ObjectManager';
  static const _adapterIface = 'org.bluez.Adapter1';
  static const _deviceIface = 'org.bluez.Device1';
  static const _batteryIface = 'org.bluez.Battery1';
  static const _agentMgrIface = 'org.bluez.AgentManager1';

  final String agentPath;

  final StreamController<BluetoothSnapshot> _controller =
      StreamController<BluetoothSnapshot>.broadcast();

  DBusClient? _bus;
  _MarialBluezAgent? _agent;
  bool _agentRegistered = false;
  String? _adapterPath;
  StreamSubscription<DBusSignal>? _propSub;
  StreamSubscription<DBusSignal>? _ifaceAddedSub;
  StreamSubscription<DBusSignal>? _ifaceRemovedSub;
  Timer? _debounce;
  Timer? _stopDiscoveryTimer;
  bool _disposed = false;
  bool _refreshing = false;
  bool _refreshQueued = false;
  String? _connectingPath;
  String? _errorMessage;
  BluetoothPairingRequest? _pairingRequest;
  Completer<bool>? _confirmCompleter;
  Completer<String?>? _inputCompleter;

  BluetoothSnapshot _current = const BluetoothSnapshot(
    powered: false,
    discovering: false,
    hasAdapter: false,
    devices: [],
  );

  Stream<BluetoothSnapshot> get snapshots => _controller.stream;
  BluetoothSnapshot get current => _current;

  Future<void> start() async {
    if (_disposed) return;
    try {
      final bus = MarialDbusHub.system;
      _bus = bus;

      _propSub = DBusSignalStream(
        bus,
        sender: _bluezService,
        interface: 'org.freedesktop.DBus.Properties',
        name: 'PropertiesChanged',
      ).listen((_) => _scheduleRefresh());

      _ifaceAddedSub = DBusSignalStream(
        bus,
        sender: _bluezService,
        interface: _objMgrIface,
        name: 'InterfacesAdded',
      ).listen((_) => _scheduleRefresh());

      _ifaceRemovedSub = DBusSignalStream(
        bus,
        sender: _bluezService,
        interface: _objMgrIface,
        name: 'InterfacesRemoved',
      ).listen((_) => _scheduleRefresh());

      await _registerAgent(bus);
      await refresh();
    } catch (_) {
      // BlueZ unavailable.
    }
  }

  Future<void> _registerAgent(DBusClient bus) async {
    if (_agentRegistered) return;
    try {
      final agent = _MarialBluezAgent(this, agentPath);
      await bus.registerObject(agent);
      _agent = agent;
      final mgr = DBusRemoteObject(
        bus,
        name: _bluezService,
        path: DBusObjectPath('/org/bluez'),
      );
      await mgr.callMethod(_agentMgrIface, 'RegisterAgent', [
        DBusObjectPath(agentPath),
        const DBusString('DisplayYesNo'),
      ]).timeout(const Duration(seconds: 2));
      try {
        await mgr.callMethod(_agentMgrIface, 'RequestDefaultAgent', [
          DBusObjectPath(agentPath),
        ]).timeout(const Duration(seconds: 2));
      } catch (_) {
        // Non-fatal if another agent holds default; our agent is still registered.
      }
      _agentRegistered = true;
    } catch (_) {
      // Ignore if AgentManager1 rejects registration.
    }
  }

  String _deviceNameForPath(String path) {
    final hit = _current.devices.where((d) => d.path == path).firstOrNull;
    if (hit != null && hit.name.isNotEmpty) return hit.name;
    return path.split('/').last.replaceAll('dev_', '').replaceAll('_', ':');
  }

  void _emitState() {
    _current = BluetoothSnapshot(
      powered: _current.powered,
      discovering: _current.discovering,
      hasAdapter: _current.hasAdapter,
      devices: _current.devices,
      connectingPath: _connectingPath,
      errorMessage: _errorMessage,
      pairingRequest: _pairingRequest,
    );
    _emit();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _emitState();
  }

  Future<bool> _handleRequestConfirmation(String devicePath, int passkey) {
    _cancelPendingPairing();
    final completer = Completer<bool>();
    _confirmCompleter = completer;
    _pairingRequest = BluetoothPairingRequest(
      kind: BluetoothPairingKind.confirmPasskey,
      devicePath: devicePath,
      deviceName: _deviceNameForPath(devicePath),
      passkey: passkey.toString().padLeft(6, '0'),
    );
    _emitState();
    return completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        if (_pairingRequest?.devicePath == devicePath) {
          _pairingRequest = null;
          _confirmCompleter = null;
          _emitState();
        }
        return false;
      },
    );
  }

  Future<String?> _handleRequestInput(
    BluetoothPairingKind kind,
    String devicePath,
  ) {
    _cancelPendingPairing();
    final completer = Completer<String?>();
    _inputCompleter = completer;
    _pairingRequest = BluetoothPairingRequest(
      kind: kind,
      devicePath: devicePath,
      deviceName: _deviceNameForPath(devicePath),
    );
    _emitState();
    return completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        if (_pairingRequest?.devicePath == devicePath) {
          _pairingRequest = null;
          _inputCompleter = null;
          _emitState();
        }
        return null;
      },
    );
  }

  void _handleDisplayPasskey(String devicePath, String code) {
    _cancelPendingPairing();
    _pairingRequest = BluetoothPairingRequest(
      kind: BluetoothPairingKind.displayPasskey,
      devicePath: devicePath,
      deviceName: _deviceNameForPath(devicePath),
      passkey: code,
    );
    _emitState();
  }

  void _cancelPendingPairing() {
    if (_confirmCompleter != null && !_confirmCompleter!.isCompleted) {
      _confirmCompleter!.complete(false);
    }
    _confirmCompleter = null;
    if (_inputCompleter != null && !_inputCompleter!.isCompleted) {
      _inputCompleter!.complete(null);
    }
    _inputCompleter = null;
    if (_pairingRequest != null) {
      _pairingRequest = null;
      _emitState();
    }
  }

  void respondToPairing({required bool accept, String? input}) {
    final confirm = _confirmCompleter;
    final inputC = _inputCompleter;
    _confirmCompleter = null;
    _inputCompleter = null;
    _pairingRequest = null;
    _emitState();
    if (confirm != null && !confirm.isCompleted) {
      confirm.complete(accept);
    }
    if (inputC != null && !inputC.isCompleted) {
      inputC.complete(accept ? input : null);
    }
  }

  void _scheduleRefresh() {
    if (_disposed) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      unawaited(refresh());
    });
  }

  Future<void> refresh() async {
    final bus = _bus;
    if (bus == null || _disposed) return;
    if (_refreshing) {
      _refreshQueued = true;
      return;
    }
    _refreshing = true;
    try {
      final root = DBusRemoteObject(
        bus,
        name: _bluezService,
        path: DBusObjectPath('/'),
      );
      final resp = await root
          .callMethod(_objMgrIface, 'GetManagedObjects', const [])
          .timeout(const Duration(seconds: 2));
      if (resp.returnValues.isEmpty || resp.returnValues[0] is! DBusDict) {
        return;
      }

      String? adapterPath;
      bool powered = false;
      bool discovering = false;
      final devices = <BluetoothDeviceData>[];

      final objects = resp.returnValues[0] as DBusDict;
      objects.children.forEach((pathVal, ifacesVal) {
        if (pathVal is! DBusObjectPath || ifacesVal is! DBusDict) return;
        final path = pathVal.value;

        final adapterProps = _dictProps(ifacesVal, _adapterIface);
        if (adapterProps != null && adapterPath == null) {
          adapterPath = path;
          powered = adapterProps['Powered'] is DBusBoolean &&
              (adapterProps['Powered'] as DBusBoolean).value;
          discovering = adapterProps['Discovering'] is DBusBoolean &&
              (adapterProps['Discovering'] as DBusBoolean).value;
        }

        final devProps = _dictProps(ifacesVal, _deviceIface);
        if (devProps != null) {
          final paired = devProps['Paired'] is DBusBoolean &&
              (devProps['Paired'] as DBusBoolean).value;
          final connected = devProps['Connected'] is DBusBoolean &&
              (devProps['Connected'] as DBusBoolean).value;
          final alias = devProps['Alias'] is DBusString
              ? (devProps['Alias'] as DBusString).value
              : '';
          final name = devProps['Name'] is DBusString
              ? (devProps['Name'] as DBusString).value
              : '';
          final address = devProps['Address'] is DBusString
              ? (devProps['Address'] as DBusString).value
              : '';
          final icon = devProps['Icon'] is DBusString
              ? (devProps['Icon'] as DBusString).value
              : '';
          final displayName =
              alias.isNotEmpty ? alias : (name.isNotEmpty ? name : address);
          // Skip unnamed anonymous BLE beacons unless paired or connected.
          if (!paired && !connected && name.isEmpty) return;

          int? battery;
          final batProps = _dictProps(ifacesVal, _batteryIface);
          if (batProps != null && batProps['Percentage'] is DBusByte) {
            battery = (batProps['Percentage'] as DBusByte).value;
          }

          final l10n = MarialL10n.current;
          final devKind = _classifyDeviceKind(icon, displayName);
          final kindLabel = _deviceKindLabel(devKind);
          final subtitle = battery != null
              ? '$kindLabel · $battery%'
              : (connected
                  ? '$kindLabel · ${l10n.btStatusConnected}'
                  : (paired ? '$kindLabel · ${l10n.btStatusPaired}' : kindLabel));

          devices.add(
            BluetoothDeviceData(
              path: path,
              name: displayName,
              address: address,
              subtitle: subtitle,
              detailLines: [
                (l10n.btDetailAddress, address),
                (l10n.btDetailType, kindLabel),
                if (battery != null) (l10n.btDetailBattery, '$battery%'),
                (
                  l10n.btDetailStatus,
                  connected
                      ? l10n.btStatusConnected
                      : (paired
                          ? l10n.btStatusPaired
                          : l10n.btStatusAvailable),
                ),
              ],
              connected: connected,
              paired: paired,
              kind: devKind,
              batteryPercent: battery,
            ),
          );
        }
      });

      devices.sort((a, b) {
        if (a.connected != b.connected) return a.connected ? -1 : 1;
        if (a.paired != b.paired) return a.paired ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

      _adapterPath = adapterPath;
      _current = BluetoothSnapshot(
        powered: powered,
        discovering: discovering,
        hasAdapter: adapterPath != null,
        devices: devices,
        connectingPath: _connectingPath,
        errorMessage: _errorMessage,
        pairingRequest: _pairingRequest,
      );
      _emit();
    } catch (_) {
      // Ignore transient BlueZ errors.
    } finally {
      _refreshing = false;
      if (_refreshQueued) {
        _refreshQueued = false;
        unawaited(refresh());
      }
    }
  }

  Map<String, DBusValue>? _dictProps(DBusDict ifaces, String ifaceName) {
    final val = ifaces.children[DBusString(ifaceName)];
    if (val is! DBusDict) return null;
    final out = <String, DBusValue>{};
    val.children.forEach((k, v) {
      if (k is DBusString) {
        out[k.value] = v is DBusVariant ? v.value : v;
      }
    });
    return out;
  }

  BluetoothDeviceKind _classifyDeviceKind(String icon, String name) {
    final lowerIcon = icon.toLowerCase();
    final lowerName = name.toLowerCase();
    if (lowerIcon.contains('audio') ||
        lowerIcon.contains('headset') ||
        lowerIcon.contains('headphone')) {
      return BluetoothDeviceKind.audio;
    }
    if (lowerIcon.contains('mouse')) return BluetoothDeviceKind.mouse;
    if (lowerIcon.contains('keyboard')) return BluetoothDeviceKind.keyboard;
    if (lowerIcon.contains('stylus') ||
        lowerIcon.contains('pen') ||
        lowerName.contains('stylus') ||
        lowerName.contains('pencil')) {
      return BluetoothDeviceKind.stylus;
    }
    if (lowerIcon.contains('phone')) return BluetoothDeviceKind.phone;
    if (lowerIcon.contains('gaming') || lowerIcon.contains('joystick')) {
      return BluetoothDeviceKind.controller;
    }
    if (lowerIcon.contains('input')) return BluetoothDeviceKind.input;
    return BluetoothDeviceKind.other;
  }

  String _deviceKindLabel(BluetoothDeviceKind kind) {
    final l10n = MarialL10n.current;
    return switch (kind) {
      BluetoothDeviceKind.audio => l10n.btKindAudio,
      BluetoothDeviceKind.mouse => l10n.btKindMouse,
      BluetoothDeviceKind.keyboard => l10n.btKindKeyboard,
      BluetoothDeviceKind.stylus => l10n.btKindStylus,
      BluetoothDeviceKind.phone => l10n.btKindPhone,
      BluetoothDeviceKind.controller => l10n.btKindController,
      BluetoothDeviceKind.input => l10n.btKindInput,
      BluetoothDeviceKind.other => l10n.btKindOther,
    };
  }

  Future<void> setPowered(bool powered) async {
    final bus = _bus;
    final path = _adapterPath;
    if (bus == null || path == null) return;
    try {
      final adapter = DBusRemoteObject(
        bus,
        name: _bluezService,
        path: DBusObjectPath(path),
      );
      await adapter.setProperty(_adapterIface, 'Powered', DBusBoolean(powered));
      await refresh();
    } catch (_) {}
  }

  Future<void> startScan({
    Duration duration = const Duration(seconds: 8),
    bool enableIfOff = true,
  }) async {
    final bus = _bus;
    final path = _adapterPath;
    if (bus == null || path == null) return;
    if (!_current.powered) {
      if (!enableIfOff) return;
      await setPowered(true);
    }
    try {
      final adapter = DBusRemoteObject(
        bus,
        name: _bluezService,
        path: DBusObjectPath(path),
      );
      if (!_current.discovering) {
        await adapter.callMethod(_adapterIface, 'StartDiscovery', const []);
      }
      await refresh();
      _stopDiscoveryTimer?.cancel();
      _stopDiscoveryTimer = Timer(duration, () {
        unawaited(stopScan());
      });
    } catch (_) {}
  }

  Future<void> startContinuousScan() => startScan(
        duration: const Duration(minutes: 2),
        enableIfOff: false,
      );

  Future<void> stopScan() async {
    _stopDiscoveryTimer?.cancel();
    _stopDiscoveryTimer = null;
    final bus = _bus;
    final path = _adapterPath;
    if (bus == null || path == null) return;
    try {
      final adapter = DBusRemoteObject(
        bus,
        name: _bluezService,
        path: DBusObjectPath(path),
      );
      await adapter.callMethod(_adapterIface, 'StopDiscovery', const []);
      await refresh();
    } catch (_) {}
  }

  Future<void> connectDevice(String devicePath) async {
    final bus = _bus;
    if (bus == null) return;
    if (!_current.powered) {
      await setPowered(true);
    }
    final existing =
        _current.devices.where((d) => d.path == devicePath).firstOrNull;
    final devName = existing?.name ?? _deviceNameForPath(devicePath);

    _connectingPath = devicePath;
    _errorMessage = null;
    _emitState();

    try {
      final dev = DBusRemoteObject(
        bus,
        name: _bluezService,
        path: DBusObjectPath(devicePath),
      );
      final isPaired = existing?.paired ?? false;
      if (!isPaired) {
        if (!_agentRegistered) {
          await _registerAgent(bus);
        }
        try {
          await dev
              .callMethod(_deviceIface, 'Pair', const [])
              .timeout(const Duration(seconds: 35));
        } on DBusMethodResponseException catch (e) {
          if (!e.errorName.contains('AlreadyExists')) rethrow;
        }
        try {
          await dev.setProperty(_deviceIface, 'Trusted', const DBusBoolean(true));
        } catch (_) {}
      }
      await dev
          .callMethod(_deviceIface, 'Connect', const [])
          .timeout(const Duration(seconds: 15));
      _connectingPath = null;
      if (_pairingRequest?.devicePath == devicePath) {
        _pairingRequest = null;
      }
      await refresh();
    } catch (e) {
      _connectingPath = null;
      _cancelPendingPairing();
      _errorMessage = _formatBluezError(devName, e);
      _emitState();
      await refresh();
    }
  }

  Future<void> forgetDevice(String devicePath) async {
    final bus = _bus;
    final adapterPath = _adapterPath;
    if (bus == null || adapterPath == null) return;
    final devName = _deviceNameForPath(devicePath);
    try {
      final adapter = DBusRemoteObject(
        bus,
        name: _bluezService,
        path: DBusObjectPath(adapterPath),
      );
      await adapter.callMethod(_adapterIface, 'RemoveDevice', [
        DBusObjectPath(devicePath),
      ]).timeout(const Duration(seconds: 5));
      await refresh();
    } catch (e) {
      _errorMessage = _formatBluezError(devName, e);
      _emitState();
    }
  }

  String _formatBluezError(String name, Object error) {
    final l10n = MarialL10n.current;
    final msg = error.toString();
    if (msg.contains('AuthenticationCanceled') || msg.contains('Rejected')) {
      return l10n.btErrPairingCancelled(name);
    }
    if (msg.contains('AuthenticationFailed') || msg.contains('AuthenticationTimeout')) {
      return l10n.btErrPairingFailed(name);
    }
    if (msg.contains('TimeoutException')) {
      return l10n.btErrTimeout(name);
    }
    return l10n.btErrConnectFailed(name);
  }

  Future<void> disconnectDevice(String devicePath) async {
    final bus = _bus;
    if (bus == null) return;
    try {
      final dev = DBusRemoteObject(
        bus,
        name: _bluezService,
        path: DBusObjectPath(devicePath),
      );
      await dev
          .callMethod(_deviceIface, 'Disconnect', const [])
          .timeout(const Duration(seconds: 5));
      await refresh();
    } catch (_) {}
  }

  Future<void> disconnectAll() async {
    for (final dev in _current.devices.where((d) => d.connected)) {
      await disconnectDevice(dev.path);
    }
  }

  Future<BluetoothDeviceConfig?> readDeviceConfig(
    BluetoothDeviceData device,
  ) async {
    final bus = _bus;
    if (bus == null) return null;
    try {
      final obj = DBusRemoteObject(
        bus,
        name: _bluezService,
        path: DBusObjectPath(device.path),
      );
      final props = await obj
          .getAllProperties(_deviceIface)
          .timeout(const Duration(seconds: 3));
      final alias = (props['Alias'] as DBusString?)?.value ?? device.name;
      final trusted = (props['Trusted'] as DBusBoolean?)?.value ?? false;
      final blocked = (props['Blocked'] as DBusBoolean?)?.value ?? false;

      String? cardName;
      String? activeProfile;
      final profiles = <(String, String)>[];

      final macSlug = device.address.toUpperCase().replaceAll(':', '_');
      if (macSlug.isNotEmpty) {
        try {
          final res = await Process.run('pactl', ['-f', 'json', 'list', 'cards'])
              .timeout(const Duration(seconds: 2));
          if (res.exitCode == 0) {
            final cards = jsonDecode(res.stdout as String);
            if (cards is List) {
              for (final raw in cards) {
                if (raw is! Map) continue;
                final name = (raw['name'] as String?) ?? '';
                if (name.contains(macSlug)) {
                  cardName = name;
                  activeProfile = raw['active_profile'] as String?;
                  final profMap = raw['profiles'];
                  if (profMap is Map) {
                    for (final entry in profMap.entries) {
                      final pName = entry.key.toString();
                      final pVal = entry.value;
                      final desc = (pVal is Map
                              ? pVal['description'] as String?
                              : null) ??
                          pName;
                      final available = pVal is Map
                          ? (pVal['available'] != false)
                          : true;
                      if (available || pName == activeProfile) {
                        profiles.add((pName, desc));
                      }
                    }
                  }
                  break;
                }
              }
            }
          }
        } catch (_) {}
      }

      return BluetoothDeviceConfig(
        devicePath: device.path,
        alias: alias,
        trusted: trusted,
        blocked: blocked,
        audioCardName: cardName,
        activeAudioProfile: activeProfile,
        audioProfiles: profiles,
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> updateDeviceConfig(
    BluetoothDeviceConfig cfg, {
    required String alias,
    required bool trusted,
    required bool blocked,
    String? audioProfile,
  }) async {
    final bus = _bus;
    if (bus == null) return false;
    try {
      final obj = DBusRemoteObject(
        bus,
        name: _bluezService,
        path: DBusObjectPath(cfg.devicePath),
      );
      if (alias.trim().isNotEmpty && alias.trim() != cfg.alias) {
        await obj
            .setProperty(_deviceIface, 'Alias', DBusString(alias.trim()))
            .timeout(const Duration(seconds: 3));
      }
      if (trusted != cfg.trusted) {
        await obj
            .setProperty(_deviceIface, 'Trusted', DBusBoolean(trusted))
            .timeout(const Duration(seconds: 3));
      }
      if (blocked != cfg.blocked) {
        await obj
            .setProperty(_deviceIface, 'Blocked', DBusBoolean(blocked))
            .timeout(const Duration(seconds: 3));
      }
      if (cfg.audioCardName != null &&
          audioProfile != null &&
          audioProfile != cfg.activeAudioProfile) {
        await Process.run('pactl', [
          'set-card-profile',
          cfg.audioCardName!,
          audioProfile,
        ]).timeout(const Duration(seconds: 3));
      }
      await refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(_current);
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _debounce?.cancel();
    _stopDiscoveryTimer?.cancel();
    _cancelPendingPairing();
    await _propSub?.cancel();
    await _ifaceAddedSub?.cancel();
    await _ifaceRemovedSub?.cancel();
    final bus = _bus;
    if (bus != null && _agentRegistered) {
      try {
        final mgr = DBusRemoteObject(
          bus,
          name: _bluezService,
          path: DBusObjectPath('/org/bluez'),
        );
        await mgr.callMethod(_agentMgrIface, 'UnregisterAgent', [
          DBusObjectPath(agentPath),
        ]).timeout(const Duration(milliseconds: 500));
      } catch (_) {}
      if (_agent != null) {
        try {
          await bus.unregisterObject(_agent!);
        } catch (_) {}
      }
    }
    _bus = null;
    await _controller.close();
  }
}

class _MarialBluezAgent extends DBusObject {
  _MarialBluezAgent(this._service, String path) : super(DBusObjectPath(path));

  final BluetoothService _service;

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall methodCall) async {
    if (methodCall.interface != 'org.bluez.Agent1') {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch (methodCall.name) {
      case 'Release':
      case 'Cancel':
        _service._cancelPendingPairing();
        return DBusMethodSuccessResponse();

      case 'RequestConfirmation':
        if (methodCall.values.length >= 2 &&
            methodCall.values[0] is DBusObjectPath &&
            methodCall.values[1] is DBusUint32) {
          final devPath = (methodCall.values[0] as DBusObjectPath).value;
          final passkey = (methodCall.values[1] as DBusUint32).value;
          final ok = await _service._handleRequestConfirmation(devPath, passkey);
          return ok
              ? DBusMethodSuccessResponse()
              : DBusMethodErrorResponse(
                  'org.bluez.Error.Rejected',
                  [const DBusString('Pairing rejected by user')],
                );
        }
        return DBusMethodErrorResponse.invalidArgs();

      case 'RequestPinCode':
        if (methodCall.values.isNotEmpty &&
            methodCall.values[0] is DBusObjectPath) {
          final devPath = (methodCall.values[0] as DBusObjectPath).value;
          final pin = await _service._handleRequestInput(
            BluetoothPairingKind.requestPin,
            devPath,
          );
          if (pin != null && pin.isNotEmpty) {
            return DBusMethodSuccessResponse([DBusString(pin)]);
          }
          return DBusMethodErrorResponse(
            'org.bluez.Error.Rejected',
            [const DBusString('Pairing cancelled by user')],
          );
        }
        return DBusMethodErrorResponse.invalidArgs();

      case 'RequestPasskey':
        if (methodCall.values.isNotEmpty &&
            methodCall.values[0] is DBusObjectPath) {
          final devPath = (methodCall.values[0] as DBusObjectPath).value;
          final raw = await _service._handleRequestInput(
            BluetoothPairingKind.requestPasskey,
            devPath,
          );
          final parsed = raw != null ? int.tryParse(raw.trim()) : null;
          if (parsed != null && parsed >= 0) {
            return DBusMethodSuccessResponse([DBusUint32(parsed)]);
          }
          return DBusMethodErrorResponse(
            'org.bluez.Error.Rejected',
            [const DBusString('Pairing cancelled by user')],
          );
        }
        return DBusMethodErrorResponse.invalidArgs();

      case 'DisplayPasskey':
        if (methodCall.values.length >= 2 &&
            methodCall.values[0] is DBusObjectPath &&
            methodCall.values[1] is DBusUint32) {
          final devPath = (methodCall.values[0] as DBusObjectPath).value;
          final passkey = (methodCall.values[1] as DBusUint32)
              .value
              .toString()
              .padLeft(6, '0');
          _service._handleDisplayPasskey(devPath, passkey);
          return DBusMethodSuccessResponse();
        }
        return DBusMethodErrorResponse.invalidArgs();

      case 'DisplayPinCode':
        if (methodCall.values.length >= 2 &&
            methodCall.values[0] is DBusObjectPath &&
            methodCall.values[1] is DBusString) {
          final devPath = (methodCall.values[0] as DBusObjectPath).value;
          final pin = (methodCall.values[1] as DBusString).value;
          _service._handleDisplayPasskey(devPath, pin);
          return DBusMethodSuccessResponse();
        }
        return DBusMethodErrorResponse.invalidArgs();

      case 'RequestAuthorization':
      case 'AuthorizeService':
        return DBusMethodSuccessResponse();

      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}
