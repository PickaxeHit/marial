import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dbus/dbus.dart';
import '../l10n/l10n.dart';
import 'dbus_hub.dart';

class NetworkItemData {
  const NetworkItemData({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.detailLines,
    required this.connected,
    required this.isWifi,
    this.devicePath,
    this.apPath,
    this.activeConnectionPath,
    this.savedConnectionPath,
    this.strength = 0,
    this.security = 'Open',
    this.ipv4 = '',
    this.ipv6 = '',
    this.gateway = '',
    this.dns = const [],
    this.macAddress = '',
    this.bssid = '',
    this.interfaceName = '',
    this.band = '',
    this.frequencyMhz = 0,
    this.linkSpeedMbps = 0,
  });

  final String id;
  final String name;
  final String subtitle;
  final List<(String, String)> detailLines;
  final bool connected;
  final bool isWifi;
  final String? devicePath;
  final String? apPath;
  final String? activeConnectionPath;
  final String? savedConnectionPath;
  final int strength;
  final String security;
  final String ipv4;
  final String ipv6;
  final String gateway;
  final List<String> dns;
  final String macAddress;
  final String bssid;
  final String interfaceName;
  final String band;
  final int frequencyMhz;
  final int linkSpeedMbps;

  bool get saved => savedConnectionPath != null;
  bool get isSecured => isWifi && security != 'Open' && security != 'OWE';
  bool get requiresPassword => isSecured && !saved;

  /// Converts 802.11 center frequency in MHz to Wi-Fi channel number.
  static int? frequencyToChannel(int freqMhz) {
    if (freqMhz == 2484) return 14;
    if (freqMhz >= 2412 && freqMhz <= 2472) {
      return (freqMhz - 2407) ~/ 5;
    }
    if (freqMhz >= 5160 && freqMhz <= 5885) {
      return (freqMhz - 5000) ~/ 5;
    }
    if (freqMhz >= 5955 && freqMhz <= 7115) {
      return (freqMhz - 5950) ~/ 5;
    }
    return null;
  }
}

class WifiProfileConfig {
  const WifiProfileConfig({
    required this.connectionId,
    required this.autoConnect,
    required this.priority,
    required this.manualIpv4,
    required this.ipv4AddressCidr,
    required this.ipv4Gateway,
    required this.ipv4Dns,
  });

  final String connectionId;
  final bool autoConnect;
  final int priority;
  final bool manualIpv4;
  final String ipv4AddressCidr;
  final String ipv4Gateway;
  final String ipv4Dns;
}

class NetworkSnapshot {
  const NetworkSnapshot({
    required this.wifiEnabled,
    required this.scanning,
    required this.items,
    this.connectingId,
    this.errorMessage,
  });

  final bool wifiEnabled;
  final bool scanning;
  final List<NetworkItemData> items;
  final String? connectingId;
  final String? errorMessage;
}

class NetworkService {
  static const _nmService = 'org.freedesktop.NetworkManager';
  static const _nmPath = '/org/freedesktop/NetworkManager';
  static const _nmIface = 'org.freedesktop.NetworkManager';
  static const _devIface = 'org.freedesktop.NetworkManager.Device';
  static const _wifiIface = 'org.freedesktop.NetworkManager.Device.Wireless';
  static const _apIface = 'org.freedesktop.NetworkManager.AccessPoint';
  static const _activeIface = 'org.freedesktop.NetworkManager.Connection.Active';
  static const _ip4Iface = 'org.freedesktop.NetworkManager.IP4Config';
  static const _ip6Iface = 'org.freedesktop.NetworkManager.IP6Config';
  static const _settingsPath = '/org/freedesktop/NetworkManager/Settings';
  static const _settingsIface = 'org.freedesktop.NetworkManager.Settings';
  static const _connIface = 'org.freedesktop.NetworkManager.Settings.Connection';

  // NMDeviceType constants
  static const _devTypeEthernet = 1;
  static const _devTypeWifi = 2;

  final StreamController<NetworkSnapshot> _controller =
      StreamController<NetworkSnapshot>.broadcast();

  DBusClient? _bus;
  StreamSubscription<DBusSignal>? _nmPropSub;
  StreamSubscription<DBusSignal>? _stateSub;
  StreamSubscription<DBusSignal>? _devStateSub;
  StreamSubscription<DBusSignal>? _apAddedSub;
  StreamSubscription<DBusSignal>? _apRemovedSub;
  Timer? _debounce;
  Timer? _scanClearTimer;
  final List<Timer> _scanPollTimers = [];
  Timer? _periodicScanTimer;
  Timer? _connectTimeoutTimer;
  bool _disposed = false;
  bool _scanning = false;
  bool _periodicActive = false;
  bool _refreshing = false;
  bool _refreshQueued = false;
  bool _retriedEmptyScan = false;
  String? _connectingId;
  int? _lastDisconnectReason;
  _PendingConnectAttempt? _pendingAttempt;
  String? _errorMessage;

  NetworkSnapshot _current = const NetworkSnapshot(
    wifiEnabled: false,
    scanning: false,
    items: [],
  );

  Stream<NetworkSnapshot> get snapshots => _controller.stream;
  NetworkSnapshot get current => _current;

  Future<void> start() async {
    if (_disposed) return;
    try {
      final bus = MarialDbusHub.system;
      _bus = bus;

      _nmPropSub = DBusSignalStream(
        bus,
        sender: _nmService,
        interface: 'org.freedesktop.DBus.Properties',
        name: 'PropertiesChanged',
      ).listen((sig) {
        // When Wireless.LastScan updates, the hardware scan has completed.
        if (_scanning &&
            sig.values.length >= 2 &&
            sig.values[0] is DBusString &&
            (sig.values[0] as DBusString).value == _wifiIface &&
            sig.values[1] is DBusDict &&
            (sig.values[1] as DBusDict)
                .children
                .containsKey(const DBusString('LastScan'))) {
          _scanning = false;
          _scanClearTimer?.cancel();
          _cancelScanPollTimers();
        }
        _scheduleRefresh();
      });

      _stateSub = DBusSignalStream(
        bus,
        sender: _nmService,
        interface: _nmIface,
        name: 'StateChanged',
        path: DBusObjectPath(_nmPath),
      ).listen((_) => _scheduleRefresh());

      _devStateSub = DBusSignalStream(
        bus,
        sender: _nmService,
        interface: _devIface,
        name: 'StateChanged',
      ).listen(_onDeviceStateChanged);

      _apAddedSub = DBusSignalStream(
        bus,
        sender: _nmService,
        interface: _wifiIface,
        name: 'AccessPointAdded',
      ).listen((_) => _scheduleRefresh());

      _apRemovedSub = DBusSignalStream(
        bus,
        sender: _nmService,
        interface: _wifiIface,
        name: 'AccessPointRemoved',
      ).listen((_) => _scheduleRefresh());

      await refresh();
    } catch (_) {
      // System D-Bus or NetworkManager unavailable.
    }
  }

  void _onDeviceStateChanged(DBusSignal sig) {
    if (sig.values.length < 3 ||
        sig.values[0] is! DBusUint32 ||
        sig.values[1] is! DBusUint32 ||
        sig.values[2] is! DBusUint32) {
      return;
    }
    final newState = (sig.values[0] as DBusUint32).value;
    final oldState = (sig.values[1] as DBusUint32).value;
    final reason = (sig.values[2] as DBusUint32).value;
    stderr.writeln(
      '[wifi] ${sig.path.value} state $oldState -> $newState reason=$reason connecting=$_connectingId',
    );
    final activeConnect = _connectingId;
    if (oldState == 50 && newState == 60 && reason != 0) {
      _lastDisconnectReason = reason;
    } else if (newState == 100) {
      _lastDisconnectReason = null;
      _pendingAttempt = null;
    }
    final failedWhileConnecting = activeConnect != null &&
        (newState == 120 ||
            (newState == 30 &&
                oldState >= 40 &&
                reason != 0 &&
                reason != 39 &&
                reason != 60));
    if (failedWhileConnecting) {
      final attempt = _pendingAttempt;
      final canFallback = attempt != null &&
          attempt.item.id == activeConnect &&
          attempt.index + 1 < attempt.strategies.length &&
          const {7, 8, 9, 10, 11}.contains(reason);
      if (canFallback) {
        final failedPath = attempt.createdConnPath;
        attempt.createdConnPath = null;
        attempt.index++;
        _lastDisconnectReason = null;
        _armConnectTimeout(attempt.item.id);
        unawaited(_advanceFallbackAttempt(attempt, failedPath));
        _scheduleRefresh();
        return;
      }
      if (attempt != null && attempt.item.id == activeConnect) {
        final failedPath = attempt.createdConnPath;
        _pendingAttempt = null;
        if (failedPath != null && _bus != null) {
          unawaited(_deleteConnectionPath(_bus!, failedPath));
        }
      }
      final ssid = activeConnect.startsWith('wifi:')
          ? activeConnect.substring(5)
          : activeConnect;
      final priorDisconnect = _lastDisconnectReason;
      _lastDisconnectReason = null;
      _connectTimeoutTimer?.cancel();
      _connectTimeoutTimer = null;
      _connectingId = null;
      _errorMessage = _formatDeviceStateReason(
        ssid,
        reason,
        priorDisconnect: priorDisconnect,
      );
      _emitState();
    }
    _scheduleRefresh();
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
      final nm = DBusRemoteObject(
        bus,
        name: _nmService,
        path: DBusObjectPath(_nmPath),
      );
      final nmProps = await nm
          .getAllProperties(_nmIface)
          .timeout(const Duration(seconds: 2));
      final wifiEnabled = nmProps['WirelessEnabled'] is DBusBoolean &&
          (nmProps['WirelessEnabled'] as DBusBoolean).value;

      // Map saved Wi-Fi SSID -> settings connection path.
      final savedBySsid = await _loadSavedWifiConnections(bus);

      // Map active device path -> (activeConnPath, ip4, gateway, id).
      final activeByDevice = <String, _ActiveConnInfo>{};
      final activePaths = _extractObjectPaths(nmProps['ActiveConnections']);
      for (final acPath in activePaths) {
        final info = await _readActiveConn(bus, acPath);
        if (info != null) {
          for (final dPath in info.devices) {
            activeByDevice[dPath] = info;
          }
        }
      }

      final items = <NetworkItemData>[];
      final devPaths = _extractObjectPaths(nmProps['Devices']);
      for (final devPath in devPaths) {
        final dev = DBusRemoteObject(
          bus,
          name: _nmService,
          path: DBusObjectPath(devPath),
        );
        Map<String, DBusValue> devProps;
        try {
          devProps = await dev
              .getAllProperties(_devIface)
              .timeout(const Duration(seconds: 1));
        } catch (_) {
          continue;
        }
        final devType = devProps['DeviceType'] is DBusUint32
            ? (devProps['DeviceType'] as DBusUint32).value
            : 0;
        final ifaceName = devProps['Interface'] is DBusString
            ? (devProps['Interface'] as DBusString).value
            : '';
        final devState = devProps['State'] is DBusUint32
            ? (devProps['State'] as DBusUint32).value
            : 0;
        // Skip unmanaged devices (state == 10).
        if (devState == 10) continue;

        final activeInfo = activeByDevice[devPath];
        final devMac = devProps['HwAddress'] is DBusString
            ? (devProps['HwAddress'] as DBusString).value
            : '';

        if (devType == _devTypeEthernet) {
          final connected = devState == 100 && activeInfo != null;
          // Show Ethernet only when cable is plugged or connected.
          if (devState >= 30) {
            int linkSpeedMbps = 0;
            try {
              final speedVal = await dev
                  .getProperty(
                    'org.freedesktop.NetworkManager.Device.Wired',
                    'Speed',
                  )
                  .timeout(const Duration(milliseconds: 500));
              if (speedVal is DBusUint32) {
                linkSpeedMbps = speedVal.value;
              }
            } catch (_) {}
            if (linkSpeedMbps <= 0 && ifaceName.isNotEmpty) {
              try {
                final raw = await File('/sys/class/net/$ifaceName/speed')
                    .readAsString();
                final parsed = int.tryParse(raw.trim()) ?? 0;
                if (parsed > 0) linkSpeedMbps = parsed;
              } catch (_) {}
            }
            final linkSpeedLabel = linkSpeedMbps >= 1000
                ? (linkSpeedMbps % 1000 == 0
                    ? '${linkSpeedMbps ~/ 1000} Gbps'
                    : '${(linkSpeedMbps / 1000).toStringAsFixed(1)} Gbps')
                : '$linkSpeedMbps Mbps';
            final l10n = MarialL10n.current;
            final ipv4 = activeInfo?.ip4 ?? '';
            final ipv6 = activeInfo?.ip6 ?? '';
            final gw = activeInfo?.gateway ?? '';
            final dnsList = activeInfo?.dns ?? const <String>[];
            items.add(
              NetworkItemData(
                id: 'eth:$devPath',
                name: activeInfo?.id.isNotEmpty == true
                    ? activeInfo!.id
                    : l10n.netEthernetName(ifaceName),
                subtitle: connected
                    ? l10n.netWiredConnected
                    : l10n.netWiredIface(ifaceName),
                detailLines: [
                  if (ipv4.isNotEmpty) (l10n.netDetailIpv4, ipv4),
                  if (ipv6.isNotEmpty) (l10n.netDetailIpv6, ipv6),
                  if (linkSpeedMbps > 0)
                    (l10n.netDetailLinkSpeed, linkSpeedLabel),
                  if (gw.isNotEmpty) (l10n.netDetailGateway, gw),
                  if (dnsList.isNotEmpty)
                    (l10n.netDetailDns, dnsList.take(2).join(', ')),
                  if (devMac.isNotEmpty) (l10n.netDetailMac, devMac),
                  (l10n.netDetailInterface, ifaceName),
                ],
                connected: connected,
                isWifi: false,
                devicePath: devPath,
                activeConnectionPath: activeInfo?.path,
                ipv4: ipv4,
                ipv6: ipv6,
                gateway: gw,
                dns: dnsList,
                macAddress: devMac,
                interfaceName: ifaceName,
                linkSpeedMbps: linkSpeedMbps,
              ),
            );
          }
        } else if (devType == _devTypeWifi) {
          Map<String, DBusValue> wifiProps;
          try {
            wifiProps = await dev
                .getAllProperties(_wifiIface)
                .timeout(const Duration(seconds: 1));
          } catch (_) {
            continue;
          }
          final wifiMac = devMac.isNotEmpty
              ? devMac
              : (wifiProps['HwAddress'] is DBusString
                  ? (wifiProps['HwAddress'] as DBusString).value
                  : '');
          final activeApPath = wifiProps['ActiveAccessPoint'] is DBusObjectPath
              ? (wifiProps['ActiveAccessPoint'] as DBusObjectPath).value
              : '/';
          final bitrateKbps = wifiProps['Bitrate'] is DBusUint32
              ? (wifiProps['Bitrate'] as DBusUint32).value
              : 0;
          final devLinkMbps =
              bitrateKbps > 0 ? (bitrateKbps / 1000).round() : 0;
          List<String> apPaths;
          try {
            final apResp = await dev
                .callMethod(_wifiIface, 'GetAllAccessPoints', const [])
                .timeout(const Duration(seconds: 1));
            apPaths = apResp.returnValues.isNotEmpty
                ? _extractObjectPaths(apResp.returnValues[0])
                : _extractObjectPaths(wifiProps['AccessPoints']);
          } catch (_) {
            apPaths = _extractObjectPaths(wifiProps['AccessPoints']);
          }

          // Deduplicate APs by SSID, preferring active AP or strongest signal.
          final bestBySsid = <String, NetworkItemData>{};
          for (final apPath in apPaths) {
            final apObj = DBusRemoteObject(
              bus,
              name: _nmService,
              path: DBusObjectPath(apPath),
            );
            Map<String, DBusValue> apProps;
            try {
              apProps = await apObj
                  .getAllProperties(_apIface)
                  .timeout(const Duration(milliseconds: 800));
            } catch (_) {
              continue;
            }
            final ssid = _decodeSsid(apProps['Ssid']);
            if (ssid.isEmpty) continue;
            final strength = apProps['Strength'] is DBusByte
                ? (apProps['Strength'] as DBusByte).value
                : 0;
            final freq = apProps['Frequency'] is DBusUint32
                ? (apProps['Frequency'] as DBusUint32).value
                : 0;
            final apBssid = apProps['HwAddress'] is DBusString
                ? (apProps['HwAddress'] as DBusString).value
                : '';
            final flags = apProps['Flags'] is DBusUint32
                ? (apProps['Flags'] as DBusUint32).value
                : 0;
            final wpaFlags = apProps['WpaFlags'] is DBusUint32
                ? (apProps['WpaFlags'] as DBusUint32).value
                : 0;
            final rsnFlags = apProps['RsnFlags'] is DBusUint32
                ? (apProps['RsnFlags'] as DBusUint32).value
                : 0;
            final l10n = MarialL10n.current;
            final isActiveAp = apPath == activeApPath && devState == 100;
            final band = freq >= 5900
                ? '6 GHz'
                : (freq >= 4900 ? '5 GHz' : '2.4 GHz');
            final channel = NetworkItemData.frequencyToChannel(freq);
            final bandDesc = freq > 0
                ? (channel != null
                    ? '$band · $freq MHz (${l10n.netChannel(channel)})'
                    : '$band · $freq MHz')
                : band;
            final security = _securityLabel(flags, wpaFlags, rsnFlags);
            final displaySecurity = localizedSecurityLabel(security);
            final savedPath = savedBySsid[ssid];
            final strengthLabel = strength >= 75
                ? l10n.netSignalExcellent
                : (strength >= 50 ? l10n.netSignalGood : l10n.netSignalWeak);
            final subtitle = isActiveAp
                ? '$band · $strengthLabel'
                : '$band · ${savedPath != null ? l10n.netSaved : displaySecurity}';

            final ipv4 = isActiveAp ? (activeInfo?.ip4 ?? '') : '';
            final ipv6 = isActiveAp ? (activeInfo?.ip6 ?? '') : '';
            final gw = isActiveAp ? (activeInfo?.gateway ?? '') : '';
            final dnsList =
                isActiveAp ? (activeInfo?.dns ?? const <String>[]) : const <String>[];
            final linkSpeed = isActiveAp ? devLinkMbps : 0;

            final details = <(String, String)>[
              if (ipv4.isNotEmpty) (l10n.netDetailIpv4, ipv4),
              if (ipv6.isNotEmpty) (l10n.netDetailIpv6, ipv6),
              if (linkSpeed > 0) (l10n.netDetailLinkSpeed, '$linkSpeed Mbps'),
              (l10n.netDetailSignal, '$strength% · $strengthLabel'),
              (l10n.netDetailBand, bandDesc),
              (l10n.netDetailSecurity, displaySecurity),
              if (gw.isNotEmpty) (l10n.netDetailGateway, gw),
              if (dnsList.isNotEmpty)
                (l10n.netDetailDns, dnsList.take(2).join(', ')),
              if (wifiMac.isNotEmpty) (l10n.netDetailMac, wifiMac),
              if (apBssid.isNotEmpty) (l10n.netDetailBssid, apBssid),
              if (isActiveAp && ifaceName.isNotEmpty)
                (l10n.netDetailInterface, ifaceName),
            ];

            final candidate = NetworkItemData(
              id: 'wifi:$ssid',
              name: ssid,
              subtitle: subtitle,
              detailLines: details,
              connected: isActiveAp,
              isWifi: true,
              devicePath: devPath,
              apPath: apPath,
              activeConnectionPath: isActiveAp ? activeInfo?.path : null,
              savedConnectionPath: savedPath,
              strength: strength,
              security: security,
              ipv4: ipv4,
              ipv6: ipv6,
              gateway: gw,
              dns: dnsList,
              macAddress: wifiMac,
              bssid: apBssid,
              interfaceName: ifaceName,
              band: band,
              frequencyMhz: freq,
              linkSpeedMbps: linkSpeed,
            );

            final prev = bestBySsid[ssid];
            if (prev == null ||
                (candidate.connected && !prev.connected) ||
                (!prev.connected && candidate.strength > prev.strength)) {
              bestBySsid[ssid] = candidate;
            }
          }

          final wifiItems = bestBySsid.values.toList()
            ..sort((a, b) {
              if (a.connected != b.connected) return a.connected ? -1 : 1;
              final aSaved = a.savedConnectionPath != null;
              final bSaved = b.savedConnectionPath != null;
              if (aSaved != bSaved) return aSaved ? -1 : 1;
              return b.strength.compareTo(a.strength);
            });
          items.addAll(wifiItems);
        }
      }

      if (_connectingId != null &&
          items.any((e) => e.id == _connectingId && e.connected)) {
        _connectingId = null;
        _pendingAttempt = null;
        _lastDisconnectReason = null;
        _connectTimeoutTimer?.cancel();
        _connectTimeoutTimer = null;
      }

      _current = NetworkSnapshot(
        wifiEnabled: wifiEnabled,
        scanning: _scanning,
        items: items,
        connectingId: _connectingId,
        errorMessage: _errorMessage,
      );
      _emit();
    } catch (_) {
      // Ignore transient NM errors.
    } finally {
      _refreshing = false;
      if (_refreshQueued) {
        _refreshQueued = false;
        unawaited(refresh());
      }
    }
  }

  Future<Map<String, String>> _loadSavedWifiConnections(DBusClient bus) async {
    final result = <String, String>{};
    try {
      final settings = DBusRemoteObject(
        bus,
        name: _nmService,
        path: DBusObjectPath(_settingsPath),
      );
      final resp = await settings
          .callMethod(_settingsIface, 'ListConnections', const [])
          .timeout(const Duration(seconds: 1));
      if (resp.returnValues.isEmpty) return result;
      for (final connPath in _extractObjectPaths(resp.returnValues[0])) {
        try {
          final connObj = DBusRemoteObject(
            bus,
            name: _nmService,
            path: DBusObjectPath(connPath),
          );
          final cResp = await connObj
              .callMethod(_connIface, 'GetSettings', const [])
              .timeout(const Duration(milliseconds: 500));
          if (cResp.returnValues.isEmpty ||
              cResp.returnValues[0] is! DBusDict) {
            continue;
          }
          final top = cResp.returnValues[0] as DBusDict;
          final wifiSec = top.children[const DBusString('802-11-wireless')];
          if (wifiSec is DBusDict) {
            final ssidVal = wifiSec.children[const DBusString('ssid')];
            final unwrapped = ssidVal is DBusVariant ? ssidVal.value : ssidVal;
            final ssid = _decodeSsid(unwrapped);
            if (ssid.isNotEmpty) {
              result[ssid] = connPath;
            }
          }
        } catch (_) {}
      }
    } catch (_) {}
    return result;
  }

  Future<_ActiveConnInfo?> _readActiveConn(
    DBusClient bus,
    String acPath,
  ) async {
    try {
      final obj = DBusRemoteObject(
        bus,
        name: _nmService,
        path: DBusObjectPath(acPath),
      );
      final props = await obj
          .getAllProperties(_activeIface)
          .timeout(const Duration(milliseconds: 800));
      final id = props['Id'] is DBusString ? (props['Id'] as DBusString).value : '';
      final devices = _extractObjectPaths(props['Devices']);
      var ip4 = '';
      var ip6 = '';
      var gateway = '';
      final dnsList = <String>[];

      void addDns(String addr) {
        final trimmed = addr.trim();
        if (trimmed.isNotEmpty && !dnsList.contains(trimmed)) {
          dnsList.add(trimmed);
        }
      }

      void collectNameservers(DBusValue? nsData) {
        if (nsData is! DBusArray) return;
        for (final entry in nsData.children) {
          if (entry is! DBusDict) continue;
          final raw = entry.children[const DBusString('address')];
          final unwrapped = raw is DBusVariant ? raw.value : raw;
          if (unwrapped is DBusString) addDns(unwrapped.value);
        }
      }

      final ip4Path = props['Ip4Config'] is DBusObjectPath
          ? (props['Ip4Config'] as DBusObjectPath).value
          : '/';
      if (ip4Path.length > 1) {
        try {
          final ipObj = DBusRemoteObject(
            bus,
            name: _nmService,
            path: DBusObjectPath(ip4Path),
          );
          final ipProps = await ipObj
              .getAllProperties(_ip4Iface)
              .timeout(const Duration(milliseconds: 500));
          if (ipProps['Gateway'] is DBusString) {
            gateway = (ipProps['Gateway'] as DBusString).value;
          }
          final addrData = ipProps['AddressData'];
          if (addrData is DBusArray && addrData.children.isNotEmpty) {
            final first = addrData.children.first;
            if (first is DBusDict) {
              final addrVal = first.children[const DBusString('address')];
              final unwrapped =
                  addrVal is DBusVariant ? addrVal.value : addrVal;
              if (unwrapped is DBusString) {
                ip4 = unwrapped.value;
              }
            }
          }
          collectNameservers(ipProps['NameserverData']);
        } catch (_) {}
      }

      final ip6Path = props['Ip6Config'] is DBusObjectPath
          ? (props['Ip6Config'] as DBusObjectPath).value
          : '/';
      if (ip6Path.length > 1) {
        try {
          final ip6Obj = DBusRemoteObject(
            bus,
            name: _nmService,
            path: DBusObjectPath(ip6Path),
          );
          final ip6Props = await ip6Obj
              .getAllProperties(_ip6Iface)
              .timeout(const Duration(milliseconds: 500));
          if (gateway.isEmpty && ip6Props['Gateway'] is DBusString) {
            gateway = (ip6Props['Gateway'] as DBusString).value;
          }
          final addrData = ip6Props['AddressData'];
          if (addrData is DBusArray) {
            var linkLocal = '';
            for (final entry in addrData.children) {
              if (entry is! DBusDict) continue;
              final addrVal = entry.children[const DBusString('address')];
              final unwrapped =
                  addrVal is DBusVariant ? addrVal.value : addrVal;
              if (unwrapped is DBusString && unwrapped.value.isNotEmpty) {
                final addr = unwrapped.value;
                if (!addr.toLowerCase().startsWith('fe80:')) {
                  ip6 = addr;
                  break;
                }
                if (linkLocal.isEmpty) linkLocal = addr;
              }
            }
            if (ip6.isEmpty) ip6 = linkLocal;
          }
          collectNameservers(ip6Props['NameserverData']);
        } catch (_) {}
      }

      return _ActiveConnInfo(
        path: acPath,
        id: id,
        devices: devices,
        ip4: ip4,
        ip6: ip6,
        gateway: gateway,
        dns: dnsList,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> setWifiEnabled(bool enabled) async {
    final bus = _bus;
    if (bus == null) return;
    try {
      final nm = DBusRemoteObject(
        bus,
        name: _nmService,
        path: DBusObjectPath(_nmPath),
      );
      await nm.setProperty(_nmIface, 'WirelessEnabled', DBusBoolean(enabled));
      await refresh();
    } catch (_) {}
  }

  void _cancelScanPollTimers() {
    for (final t in _scanPollTimers) {
      t.cancel();
    }
    _scanPollTimers.clear();
  }

  Future<void> startPeriodicScan({
    Duration interval = const Duration(seconds: 10),
  }) async {
    if (_disposed) return;
    _periodicActive = true;
    _retriedEmptyScan = false;
    _periodicScanTimer?.cancel();
    if (_current.wifiEnabled) {
      unawaited(requestScan(enableIfOff: false));
    }
    _periodicScanTimer = Timer.periodic(interval, (_) {
      if (!_periodicActive || _disposed) return;
      if (_current.wifiEnabled) {
        unawaited(requestScan(enableIfOff: false));
      }
    });
  }

  void stopPeriodicScan() {
    _periodicActive = false;
    _periodicScanTimer?.cancel();
    _periodicScanTimer = null;
    _scanClearTimer?.cancel();
    _scanClearTimer = null;
    _cancelScanPollTimers();
    if (_scanning) {
      _scanning = false;
      _emitState();
    }
  }

  void _emitState() {
    _current = NetworkSnapshot(
      wifiEnabled: _current.wifiEnabled,
      scanning: _scanning,
      items: _current.items,
      connectingId: _connectingId,
      errorMessage: _errorMessage,
    );
    _emit();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _emitState();
  }

  Future<void> requestScan({bool enableIfOff = true}) async {
    final bus = _bus;
    if (bus == null) return;
    if (!_current.wifiEnabled) {
      if (!enableIfOff) return;
      await setWifiEnabled(true);
    }
    _scanning = true;
    _emitState();

    try {
      final nm = DBusRemoteObject(
        bus,
        name: _nmService,
        path: DBusObjectPath(_nmPath),
      );
      final devProp = await nm.getProperty(_nmIface, 'Devices');
      for (final devPath in _extractObjectPaths(devProp)) {
        final dev = DBusRemoteObject(
          bus,
          name: _nmService,
          path: DBusObjectPath(devPath),
        );
        try {
          final t = await dev.getProperty(_devIface, 'DeviceType');
          if (t is DBusUint32 && t.value == _devTypeWifi) {
            await dev.callMethod(
              _wifiIface,
              'RequestScan',
              [DBusDict.stringVariant(const {})],
            ).timeout(const Duration(seconds: 4));
          }
        } catch (_) {}
      }
    } catch (_) {}

    // Tri-band (2.4/5/6 GHz) hardware scans can take 5-7s on first wakeup.
    // Poll progressively so APs appear as soon as the driver publishes them.
    _cancelScanPollTimers();
    for (final delayMs in const [1500, 3200, 5200, 7200]) {
      _scanPollTimers.add(
        Timer(Duration(milliseconds: delayMs), () {
          if (!_disposed) unawaited(refresh());
        }),
      );
    }
    _scanClearTimer?.cancel();
    _scanClearTimer = Timer(const Duration(milliseconds: 8500), () async {
      if (_disposed) return;
      await refresh();
      final wifiCount = _current.items.where((e) => e.isWifi).length;
      if (_periodicActive &&
          _current.wifiEnabled &&
          wifiCount <= 1 &&
          !_retriedEmptyScan) {
        // Some drivers (e.g. ath12k after power-save) only probe the current
        // channel on the first RequestScan; automatically retry once.
        _retriedEmptyScan = true;
        unawaited(requestScan(enableIfOff: false));
        return;
      }
      _scanning = false;
      _emitState();
    });
  }

  void _armConnectTimeout(String itemId) {
    _connectTimeoutTimer?.cancel();
    _connectTimeoutTimer = Timer(const Duration(seconds: 15), () {
      if (_connectingId == itemId && !_disposed) {
        final attempt = _pendingAttempt;
        if (attempt != null && attempt.item.id == itemId) {
          final path = attempt.createdConnPath;
          _pendingAttempt = null;
          if (path != null && _bus != null) {
            unawaited(_deleteConnectionPath(_bus!, path));
          }
        }
        _connectingId = null;
        _emitState();
      }
    });
  }

  List<_WifiAuthStrategy> _strategiesFor(NetworkItemData item) {
    return switch (item.security) {
      'WPA3-SAE' => const [
          _WifiAuthStrategy(keyMgmt: 'sae', pmf: 3, label: 'sae+pmf3'),
        ],
      'WPA2/WPA3' => const [
          _WifiAuthStrategy(keyMgmt: 'wpa-psk', pmf: 1, label: 'psk+pmf1'),
          _WifiAuthStrategy(keyMgmt: 'sae', pmf: 3, label: 'sae+pmf3'),
          _WifiAuthStrategy(keyMgmt: 'wpa-psk', pmf: 2, label: 'psk+pmf2'),
        ],
      'WPA2-PSK' || 'WPA-PSK' => const [
          _WifiAuthStrategy(keyMgmt: 'wpa-psk', label: 'psk+default'),
          _WifiAuthStrategy(keyMgmt: 'wpa-psk', pmf: 1, label: 'psk+pmf1'),
        ],
      'OWE' => const [
          _WifiAuthStrategy(keyMgmt: 'owe', label: 'owe'),
        ],
      'WEP' => const [
          _WifiAuthStrategy(keyMgmt: 'none', wepKeyType: 1, label: 'wep'),
        ],
      'WPA2-Enterprise' => const [],
      _ => const [_WifiAuthStrategy(label: 'open')],
    };
  }

  Future<void> _deleteConnectionPath(DBusClient bus, String connPath) async {
    try {
      final obj = DBusRemoteObject(
        bus,
        name: _nmService,
        path: DBusObjectPath(connPath),
      );
      await obj
          .callMethod(_connIface, 'Delete', const [])
          .timeout(const Duration(seconds: 3));
    } catch (_) {}
  }

  Future<void> _activateAttempt(_PendingConnectAttempt attempt) async {
    final bus = _bus;
    if (bus == null || _disposed || _pendingAttempt != attempt) return;
    final item = attempt.item;
    final strategy = attempt.strategies[attempt.index];
    stderr.writeln(
      '[wifi] attempt ${attempt.index + 1}/${attempt.strategies.length} ${item.name} (${strategy.label})',
    );
    final nm = DBusRemoteObject(
      bus,
      name: _nmService,
      path: DBusObjectPath(_nmPath),
    );
    Future<DBusMethodSuccessResponse> callAdd({required bool userScoped}) {
      final currentUser =
          Platform.environment['USER'] ?? Platform.environment['LOGNAME'] ?? '';
      final connSettings = <String, DBusValue>{
        'type': const DBusString('802-11-wireless'),
        'id': DBusString(item.name),
        'autoconnect': const DBusBoolean(true),
        if (userScoped && currentUser.isNotEmpty)
          'permissions': DBusArray.string(['user:$currentUser:']),
      };
      final settingsMap = <DBusValue, DBusValue>{
        const DBusString('connection'): DBusDict.stringVariant(connSettings),
        const DBusString('802-11-wireless'): DBusDict.stringVariant({
          'ssid': DBusArray.byte(utf8.encode(item.name)),
          'mode': const DBusString('infrastructure'),
        }),
      };
      if (strategy.keyMgmt != null) {
        final sec = <String, DBusValue>{
          'key-mgmt': DBusString(strategy.keyMgmt!),
          if (strategy.pmf != null) 'pmf': DBusUint32(strategy.pmf!),
        };
        if (strategy.keyMgmt == 'none') {
          if (attempt.password != null && attempt.password!.isNotEmpty) {
            sec['wep-key0'] = DBusString(attempt.password!);
            sec['wep-key-type'] = DBusUint32(strategy.wepKeyType ?? 1);
          }
        } else if (strategy.keyMgmt != 'owe' &&
            attempt.password != null &&
            attempt.password!.isNotEmpty) {
          sec['psk'] = DBusString(attempt.password!);
        }
        settingsMap[const DBusString('802-11-wireless-security')] =
            DBusDict.stringVariant(sec);
      }
      return nm.callMethod(_nmIface, 'AddAndActivateConnection', [
        DBusDict(
          DBusSignature('s'),
          DBusSignature('a{sv}'),
          settingsMap,
        ),
        DBusObjectPath(item.devicePath!),
        DBusObjectPath(item.apPath!),
      ]).timeout(const Duration(seconds: 10));
    }

    DBusMethodSuccessResponse resp;
    try {
      resp = await callAdd(userScoped: false);
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('NotAuthorized') || msg.contains('PermissionDenied')) {
        resp = await callAdd(userScoped: true);
      } else {
        rethrow;
      }
    }
    if (resp.returnValues.isNotEmpty &&
        resp.returnValues[0] is DBusObjectPath) {
      attempt.createdConnPath = (resp.returnValues[0] as DBusObjectPath).value;
    }
  }

  Future<void> _advanceFallbackAttempt(
    _PendingConnectAttempt attempt,
    String? failedConnPath,
  ) async {
    final bus = _bus;
    if (bus == null || _disposed || _pendingAttempt != attempt) return;
    try {
      if (failedConnPath != null) {
        await _deleteConnectionPath(bus, failedConnPath);
      }
      if (_disposed || _pendingAttempt != attempt) return;
      await _activateAttempt(attempt);
    } catch (e) {
      if (_pendingAttempt == attempt) {
        _pendingAttempt = null;
        _connectingId = null;
        _connectTimeoutTimer?.cancel();
        _errorMessage = _formatNmError(attempt.item.name, e);
        _emitState();
      }
    }
  }

  Future<void> connect(String itemId, {String? password}) async {
    final bus = _bus;
    if (bus == null) return;
    final item = _current.items.where((e) => e.id == itemId).firstOrNull;
    if (item == null || item.devicePath == null) return;

    if (item.security == 'WPA2-Enterprise' &&
        (item.savedConnectionPath == null ||
            (password != null && password.isNotEmpty))) {
      _errorMessage = MarialL10n.current.netErrEnterprise;
      _emitState();
      return;
    }

    _pendingAttempt = null;
    _connectingId = itemId;
    _lastDisconnectReason = null;
    _errorMessage = null;
    _armConnectTimeout(itemId);
    _emitState();

    try {
      stderr.writeln(
        '[wifi] connect ${item.name} security=${item.security} saved=${item.savedConnectionPath != null} hasPw=${password != null && password.isNotEmpty}',
      );
      final nm = DBusRemoteObject(
        bus,
        name: _nmService,
        path: DBusObjectPath(_nmPath),
      );
      if (item.savedConnectionPath != null &&
          (password == null || password.isEmpty)) {
        await nm.callMethod(_nmIface, 'ActivateConnection', [
          DBusObjectPath(item.savedConnectionPath!),
          DBusObjectPath(item.devicePath!),
          DBusObjectPath(item.apPath ?? '/'),
        ]).timeout(const Duration(seconds: 8));
      } else if (item.apPath != null) {
        if (item.savedConnectionPath != null &&
            password != null &&
            password.isNotEmpty) {
          await _deleteConnectionPath(bus, item.savedConnectionPath!);
        }
        final strategies = _strategiesFor(item);
        if (strategies.isEmpty) {
          throw StateError('Unsupported security mode: ${item.security}');
        }
        final attempt = _PendingConnectAttempt(
          item: item,
          password: password,
          strategies: strategies,
        );
        _pendingAttempt = attempt;
        await _activateAttempt(attempt);
      }
      await refresh();
    } catch (e) {
      _pendingAttempt = null;
      _connectingId = null;
      _connectTimeoutTimer?.cancel();
      _errorMessage = _formatNmError(item.name, e);
      _emitState();
    }
  }

  Future<void> forget(String itemId) async {
    final bus = _bus;
    if (bus == null) return;
    final item = _current.items.where((e) => e.id == itemId).firstOrNull;
    if (item == null || item.savedConnectionPath == null) return;
    try {
      if (item.activeConnectionPath != null) {
        await disconnect(itemId);
      }
      final connObj = DBusRemoteObject(
        bus,
        name: _nmService,
        path: DBusObjectPath(item.savedConnectionPath!),
      );
      await connObj
          .callMethod(_connIface, 'Delete', const [])
          .timeout(const Duration(seconds: 3));
      await refresh();
    } catch (e) {
      _errorMessage = _formatNmError(item.name, e);
      _emitState();
    }
  }

  String _formatNmError(String ssid, Object error) {
    final l10n = MarialL10n.current;
    final msg = error.toString();
    if (msg.contains('SecretsWereRequired') ||
        msg.contains('invalid') ||
        msg.contains('802-11-wireless-security')) {
      return l10n.netErrPassword(ssid);
    }
    if (msg.contains('NotAuthorized') || msg.contains('PermissionDenied')) {
      return l10n.netErrPermission(ssid);
    }
    return l10n.netErrConnectFailed(ssid);
  }

  String _formatDeviceStateReason(
    String ssid,
    int reason, {
    int? priorDisconnect,
  }) {
    final l10n = MarialL10n.current;
    if (reason == 7 && priorDisconnect == 8) {
      return l10n.netErrHandshakePmf(ssid);
    }
    return switch (reason) {
      5 || 6 => l10n.netErrIpConfig(ssid, reason),
      7 => l10n.netErrAuthFailed(ssid),
      8 => l10n.netErrDisconnectedByAp(ssid),
      9 || 10 => l10n.netErrSupplicant(ssid, reason),
      11 => l10n.netErrAuthTimeout(ssid),
      53 => l10n.netErrApNotFound(ssid),
      _ => l10n.netErrFailedReason(ssid, reason),
    };
  }

  Future<void> disconnect(String itemId) async {
    final bus = _bus;
    if (bus == null) return;
    final item = _current.items.where((e) => e.id == itemId).firstOrNull;
    if (item == null || item.activeConnectionPath == null) return;
    try {
      final nm = DBusRemoteObject(
        bus,
        name: _nmService,
        path: DBusObjectPath(_nmPath),
      );
      await nm.callMethod(_nmIface, 'DeactivateConnection', [
        DBusObjectPath(item.activeConnectionPath!),
      ]).timeout(const Duration(seconds: 3));
      await refresh();
    } catch (_) {}
  }

  Future<void> disconnectAll() async {
    for (final item in _current.items.where((e) => e.connected)) {
      await disconnect(item.id);
    }
  }

  List<String> _extractObjectPaths(DBusValue? v) {
    if (v is! DBusArray) return const [];
    return v.children.whereType<DBusObjectPath>().map((p) => p.value).toList();
  }

  String _decodeSsid(DBusValue? v) {
    if (v is! DBusArray) return '';
    final bytes = v.children.whereType<DBusByte>().map((b) => b.value).toList();
    if (bytes.isEmpty) return '';
    return utf8.decode(bytes, allowMalformed: true).trim();
  }

  static String localizedSecurityLabel(String security) {
    final l10n = MarialL10n.current;
    return switch (security) {
      'Open' => l10n.netSecurityOpen,
      'WPA2-Enterprise' => l10n.netSecurityEnterprise,
      _ => security,
    };
  }

  String _securityLabel(int flags, int wpa, int rsn) {
    final hasSae = (rsn & 0x400) != 0;
    final hasPsk = (rsn & 0x100) != 0 || (wpa & 0x100) != 0;
    final hasEap = (rsn & 0x200) != 0 || (wpa & 0x200) != 0;
    final hasOwe = (rsn & 0x1000) != 0;
    if (hasSae && hasPsk) return 'WPA2/WPA3';
    if (hasSae) return 'WPA3-SAE';
    if (hasEap) return 'WPA2-Enterprise';
    if (hasOwe && !hasPsk) return 'OWE';
    if (rsn != 0) return 'WPA2-PSK';
    if (wpa != 0) return 'WPA-PSK';
    if ((flags & 0x1) != 0) return 'WEP';
    return 'Open';
  }

  Future<WifiProfileConfig?> readSavedProfile(String name) async {
    try {
      final res = await Process.run('nmcli', [
        '-t',
        '-f',
        'connection.id,connection.autoconnect,connection.autoconnect-priority,ipv4.method,ipv4.addresses,ipv4.gateway,ipv4.dns',
        'connection',
        'show',
        name,
      ]).timeout(const Duration(seconds: 3));
      if (res.exitCode != 0) return null;
      final kv = <String, String>{};
      for (final raw in (res.stdout as String).split('\n')) {
        final idx = raw.indexOf(':');
        if (idx <= 0) continue;
        kv[raw.substring(0, idx).trim()] = raw.substring(idx + 1).trim();
      }
      final id = kv['connection.id'] ?? name;
      final autoConnect = (kv['connection.autoconnect'] ?? 'yes') != 'no';
      final priority =
          int.tryParse(kv['connection.autoconnect-priority'] ?? '0') ?? 0;
      final method = kv['ipv4.method'] ?? 'auto';
      final addrs = kv['ipv4.addresses'] ?? '';
      final gw = kv['ipv4.gateway'] ?? '';
      final dns = kv['ipv4.dns'] ?? '';
      return WifiProfileConfig(
        connectionId: id,
        autoConnect: autoConnect,
        priority: priority,
        manualIpv4: method == 'manual',
        ipv4AddressCidr: addrs == '--' ? '' : addrs,
        ipv4Gateway: gw == '--' ? '' : gw,
        ipv4Dns: dns == '--' ? '' : dns,
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> updateSavedProfile(
    WifiProfileConfig cfg, {
    String? newPassword,
  }) async {
    try {
      final args = <String>[
        'connection',
        'modify',
        cfg.connectionId,
        'connection.autoconnect',
        cfg.autoConnect ? 'yes' : 'no',
        'connection.autoconnect-priority',
        '${cfg.priority}',
      ];
      if (cfg.manualIpv4 && cfg.ipv4AddressCidr.trim().isNotEmpty) {
        args.addAll([
          'ipv4.method',
          'manual',
          'ipv4.addresses',
          cfg.ipv4AddressCidr.trim(),
          'ipv4.gateway',
          cfg.ipv4Gateway.trim(),
          'ipv4.dns',
          cfg.ipv4Dns.trim(),
        ]);
      } else {
        args.addAll([
          'ipv4.method',
          'auto',
          'ipv4.addresses',
          '',
          'ipv4.gateway',
          '',
          'ipv4.dns',
          '',
        ]);
      }
      if (newPassword != null && newPassword.isNotEmpty) {
        args.addAll(['wifi-sec.psk', newPassword]);
      }
      final res =
          await Process.run('nmcli', args).timeout(const Duration(seconds: 4));
      await refresh();
      return res.exitCode == 0;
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
    _scanClearTimer?.cancel();
    _cancelScanPollTimers();
    _periodicScanTimer?.cancel();
    _connectTimeoutTimer?.cancel();
    await _nmPropSub?.cancel();
    await _stateSub?.cancel();
    await _devStateSub?.cancel();
    await _apAddedSub?.cancel();
    await _apRemovedSub?.cancel();
    _bus = null;
    await _controller.close();
  }
}

class _ActiveConnInfo {
  const _ActiveConnInfo({
    required this.path,
    required this.id,
    required this.devices,
    required this.ip4,
    required this.ip6,
    required this.gateway,
    required this.dns,
  });

  final String path;
  final String id;
  final List<String> devices;
  final String ip4;
  final String ip6;
  final String gateway;
  final List<String> dns;
}

class _WifiAuthStrategy {
  const _WifiAuthStrategy({
    this.keyMgmt,
    this.pmf,
    this.wepKeyType,
    required this.label,
  });

  final String? keyMgmt;
  final int? pmf;
  final int? wepKeyType;
  final String label;
}

class _PendingConnectAttempt {
  _PendingConnectAttempt({
    required this.item,
    required this.password,
    required this.strategies,
  });

  final NetworkItemData item;
  final String? password;
  final List<_WifiAuthStrategy> strategies;
  int index = 0;
  String? createdConnPath;
}
