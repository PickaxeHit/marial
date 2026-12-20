import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:dbus/dbus.dart';
import '../l10n/l10n.dart';
import 'dbus_hub.dart';

class TrayPixmapData {
  const TrayPixmapData({
    required this.width,
    required this.height,
    required this.rgba,
  });

  final int width;
  final int height;
  final Uint8List rgba;
}

class SniMenuEntry {
  const SniMenuEntry({
    required this.id,
    required this.label,
    this.iconName = '',
    this.enabled = true,
    this.isSeparator = false,
    this.checked = false,
    this.hasSubmenu = false,
    this.children = const [],
  });

  final int id;
  final String label;
  final String iconName;
  final bool enabled;
  final bool isSeparator;
  final bool checked;
  final bool hasSubmenu;
  final List<SniMenuEntry> children;

  SniMenuEntry copyWith({
    List<SniMenuEntry>? children,
    bool? hasSubmenu,
  }) {
    return SniMenuEntry(
      id: id,
      label: label,
      iconName: iconName,
      enabled: enabled,
      isSeparator: isSeparator,
      checked: checked,
      hasSubmenu: hasSubmenu ?? this.hasSubmenu,
      children: children ?? this.children,
    );
  }
}

bool _isGenericSniName(String s) {
  final lower = s.trim().toLowerCase();
  if (lower.isEmpty) return true;
  return lower.startsWith('chrome_status_icon') ||
      lower.startsWith('electron_') ||
      lower.startsWith('status_notifier') ||
      lower.startsWith('appindicator') ||
      lower.startsWith(':');
}

class SniTrayEntry {
  const SniTrayEntry({
    required this.key,
    required this.service,
    required this.objectPath,
    required this.itemId,
    required this.title,
    required this.status,
    required this.iconName,
    required this.tooltip,
    this.tooltipTitle = '',
    this.appName = '',
    required this.menuPath,
    required this.itemIsMenu,
    this.iconFilePath,
    this.pixmap,
    this.menuEntries = const [],
  });

  final String key; // unique key: "$service$objectPath"
  final String service;
  final String objectPath;
  final String itemId;
  final String title;
  final String status; // Passive, Active, NeedsAttention
  final String iconName;
  final String tooltip;
  final String tooltipTitle;
  final String appName;
  final String menuPath;
  final bool itemIsMenu;
  final String? iconFilePath;
  final TrayPixmapData? pixmap;
  final List<SniMenuEntry> menuEntries;

  bool get attention => status == 'NeedsAttention';

  String get displayName {
    if (!_isGenericSniName(title)) return title;
    if (!_isGenericSniName(tooltipTitle)) return tooltipTitle;
    if (!_isGenericSniName(appName)) return appName;
    if (itemId.isNotEmpty) return itemId;
    return service;
  }

  String get displayStatus {
    if (tooltip.isNotEmpty && tooltip != displayName) return tooltip;
    final l10n = MarialL10n.current;
    switch (status) {
      case 'NeedsAttention':
        return l10n.trayStatusAttention;
      case 'Passive':
        return l10n.trayStatusPassive;
      case 'Active':
        return l10n.trayStatusActive;
      default:
        return status;
    }
  }

  SniTrayEntry copyWith({
    String? itemId,
    String? title,
    String? status,
    String? iconName,
    String? tooltip,
    String? tooltipTitle,
    String? appName,
    String? menuPath,
    bool? itemIsMenu,
    String? iconFilePath,
    TrayPixmapData? pixmap,
    List<SniMenuEntry>? menuEntries,
  }) {
    return SniTrayEntry(
      key: key,
      service: service,
      objectPath: objectPath,
      itemId: itemId ?? this.itemId,
      title: title ?? this.title,
      status: status ?? this.status,
      iconName: iconName ?? this.iconName,
      tooltip: tooltip ?? this.tooltip,
      tooltipTitle: tooltipTitle ?? this.tooltipTitle,
      appName: appName ?? this.appName,
      menuPath: menuPath ?? this.menuPath,
      itemIsMenu: itemIsMenu ?? this.itemIsMenu,
      iconFilePath: iconFilePath ?? this.iconFilePath,
      pixmap: pixmap ?? this.pixmap,
      menuEntries: menuEntries ?? this.menuEntries,
    );
  }
}

class _StatusNotifierWatcherObject extends DBusObject {
  _StatusNotifierWatcherObject(this._owner)
      : super(DBusObjectPath('/StatusNotifierWatcher'));

  final TraySniService _owner;
  static const _iface = 'org.kde.StatusNotifierWatcher';

  @override
  List<DBusIntrospectInterface> introspect() => [
        DBusIntrospectInterface(
          _iface,
          methods: [
            DBusIntrospectMethod(
              'RegisterStatusNotifierItem',
              args: [
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.in_,
                  name: 'service',
                ),
              ],
            ),
            DBusIntrospectMethod(
              'RegisterStatusNotifierHost',
              args: [
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.in_,
                  name: 'service',
                ),
              ],
            ),
          ],
          properties: [
            DBusIntrospectProperty(
              'RegisteredStatusNotifierItems',
              DBusSignature('as'),
              access: DBusPropertyAccess.read,
            ),
            DBusIntrospectProperty(
              'IsStatusNotifierHostRegistered',
              DBusSignature('b'),
              access: DBusPropertyAccess.read,
            ),
            DBusIntrospectProperty(
              'ProtocolVersion',
              DBusSignature('i'),
              access: DBusPropertyAccess.read,
            ),
          ],
          signals: [
            DBusIntrospectSignal(
              'StatusNotifierItemRegistered',
              args: [
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.out,
                  name: 'service',
                ),
              ],
            ),
            DBusIntrospectSignal(
              'StatusNotifierItemUnregistered',
              args: [
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.out,
                  name: 'service',
                ),
              ],
            ),
            DBusIntrospectSignal(
              'StatusNotifierHostRegistered',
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
      case 'RegisterStatusNotifierItem':
        if (methodCall.values.length != 1 ||
            methodCall.values[0] is! DBusString) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final arg = (methodCall.values[0] as DBusString).value;
        final sender = methodCall.sender ?? '';
        unawaited(_owner._onWatcherRegisterItem(arg, sender));
        return DBusMethodSuccessResponse();
      case 'RegisterStatusNotifierHost':
        if (methodCall.values.length != 1 ||
            methodCall.values[0] is! DBusString) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final host = (methodCall.values[0] as DBusString).value;
        _owner._onWatcherRegisterHost(host);
        return DBusMethodSuccessResponse();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async {
    if (interface != _iface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch (name) {
      case 'RegisteredStatusNotifierItems':
        return DBusGetPropertyResponse(
          DBusArray.string(_owner._registeredKeys),
        );
      case 'IsStatusNotifierHostRegistered':
        return DBusGetPropertyResponse(const DBusBoolean(true));
      case 'ProtocolVersion':
        return DBusGetPropertyResponse(const DBusInt32(0));
      default:
        return DBusMethodErrorResponse.unknownProperty();
    }
  }

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async {
    if (interface != _iface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    return DBusGetAllPropertiesResponse({
      'RegisteredStatusNotifierItems':
          DBusArray.string(_owner._registeredKeys),
      'IsStatusNotifierHostRegistered': const DBusBoolean(true),
      'ProtocolVersion': const DBusInt32(0),
    });
  }

  void emitRegistered(String key) {
    emitSignal(_iface, 'StatusNotifierItemRegistered', [DBusString(key)]);
  }

  void emitUnregistered(String key) {
    emitSignal(_iface, 'StatusNotifierItemUnregistered', [DBusString(key)]);
  }

  void emitHostRegistered() {
    emitSignal(_iface, 'StatusNotifierHostRegistered', const []);
  }
}

class TraySniService {
  final StreamController<List<SniTrayEntry>> _controller =
      StreamController<List<SniTrayEntry>>.broadcast();

  DBusClient? _bus;
  _StatusNotifierWatcherObject? _watcherObj;
  bool _isPrimaryWatcher = false;
  bool _disposed = false;

  final List<String> _registeredKeys = [];
  final Set<String> _registeredHosts = {};
  final Map<String, SniTrayEntry> _entries = {};
  final Map<String, String> _serviceAppNameCache = {};
  final Map<String, String> _serviceUniqueOwner = {};
  StreamSubscription<DBusSignal>? _sniSignalSub;
  StreamSubscription<DBusSignal>? _sniPropsSub;
  StreamSubscription<DBusSignal>? _nameOwnerSub;
  StreamSubscription<DBusSignal>? _remoteWatcherSub;

  Stream<List<SniTrayEntry>> get items => _controller.stream;
  List<SniTrayEntry> get currentItems =>
      _registeredKeys.map((k) => _entries[k]).whereType<SniTrayEntry>().toList();
  bool get isPrimaryWatcher => _isPrimaryWatcher;

  Future<void> start() async {
    if (_disposed) return;
    try {
      final bus = MarialDbusHub.session;
      _bus = bus;

      final hostName = 'org.kde.StatusNotifierHost-$pid';
      try {
        await bus.requestName(hostName);
      } catch (_) {}

      final watcher = _StatusNotifierWatcherObject(this);
      _watcherObj = watcher;
      await bus.registerObject(watcher);

      final reply = await bus.requestName(
        'org.kde.StatusNotifierWatcher',
        flags: {DBusRequestNameFlag.doNotQueue},
      );

      if (reply == DBusRequestNameReply.primaryOwner ||
          reply == DBusRequestNameReply.alreadyOwner) {
        _isPrimaryWatcher = true;
        _registeredHosts.add(hostName);
        watcher.emitHostRegistered();
        _watchNameOwnerChanges(bus);
      } else {
        // Another StatusNotifierWatcher is already running: act as Host client.
        _isPrimaryWatcher = false;
        await _attachToExistingWatcher(bus, hostName);
      }
      _ensureItemSignalWatchers(bus);
    } catch (_) {
      // Session D-Bus unavailable.
    }
  }

  void _ensureItemSignalWatchers(DBusClient bus) {
    if (_sniSignalSub != null) return;
    _sniSignalSub = DBusSignalStream(
      bus,
      interface: 'org.kde.StatusNotifierItem',
    ).listen((sig) {
      if (sig.name != 'NewTitle' &&
          sig.name != 'NewIcon' &&
          sig.name != 'NewAttentionIcon' &&
          sig.name != 'NewStatus' &&
          sig.name != 'NewToolTip') {
        return;
      }
      final sender = sig.sender;
      if (sender == null || sender.isEmpty) return;
      _handleItemSignal(sender, sig.path.value);
    }, onError: (_) {});

    _sniPropsSub = DBusSignalStream(
      bus,
      interface: 'org.freedesktop.DBus.Properties',
      name: 'PropertiesChanged',
    ).listen((sig) {
      if (sig.values.isEmpty ||
          sig.values[0] is! DBusString ||
          (sig.values[0] as DBusString).value != 'org.kde.StatusNotifierItem') {
        return;
      }
      final sender = sig.sender;
      if (sender == null || sender.isEmpty) return;
      _handleItemSignal(sender, sig.path.value);
    }, onError: (_) {});
  }

  void _handleItemSignal(String sender, String objectPath) {
    final directKey = '$sender$objectPath';
    if (_registeredKeys.contains(directKey)) {
      unawaited(_refreshItem(directKey, sender, objectPath));
      return;
    }
    for (final k in _registeredKeys) {
      final (svc, objPath) = _parseKey(k);
      if (objPath == objectPath && _serviceUniqueOwner[svc] == sender) {
        unawaited(_refreshItem(k, svc, objPath));
      }
    }
  }

  void _watchNameOwnerChanges(DBusClient bus) {
    final stream = DBusSignalStream(
      bus,
      sender: 'org.freedesktop.DBus',
      interface: 'org.freedesktop.DBus',
      name: 'NameOwnerChanged',
      path: DBusObjectPath('/org/freedesktop/DBus'),
    );
    _nameOwnerSub = stream.listen((signal) {
      if (signal.values.length < 3) return;
      final name = (signal.values[0] as DBusString).value;
      final newOwner = (signal.values[2] as DBusString).value;
      if (newOwner.isEmpty) {
        _removeByService(name);
      }
    }, onError: (_) {});
  }

  Future<void> _attachToExistingWatcher(DBusClient bus, String hostName) async {
    final remote = DBusRemoteObject(
      bus,
      name: 'org.kde.StatusNotifierWatcher',
      path: DBusObjectPath('/StatusNotifierWatcher'),
    );
    try {
      await remote.callMethod(
        'org.kde.StatusNotifierWatcher',
        'RegisterStatusNotifierHost',
        [DBusString(hostName)],
      );
    } catch (_) {}

    try {
      final prop = await remote.getProperty(
        'org.kde.StatusNotifierWatcher',
        'RegisteredStatusNotifierItems',
      );
      if (prop is DBusArray) {
        for (final v in prop.children) {
          if (v is DBusString) {
            await _addItemKey(v.value);
          }
        }
      }
    } catch (_) {}

    final sigStream = DBusSignalStream(
      bus,
      sender: 'org.kde.StatusNotifierWatcher',
      interface: 'org.kde.StatusNotifierWatcher',
      path: DBusObjectPath('/StatusNotifierWatcher'),
    );
    _remoteWatcherSub = sigStream.listen((sig) {
      if (sig.values.isEmpty || sig.values[0] is! DBusString) return;
      final key = (sig.values[0] as DBusString).value;
      if (sig.name == 'StatusNotifierItemRegistered') {
        unawaited(_addItemKey(key));
      } else if (sig.name == 'StatusNotifierItemUnregistered') {
        _removeKey(key);
      }
    }, onError: (_) {});
  }

  Future<void> _onWatcherRegisterItem(String serviceOrPath, String sender) async {
    final String service;
    final String objectPath;
    if (serviceOrPath.startsWith('/')) {
      service = sender;
      objectPath = serviceOrPath;
    } else if (serviceOrPath.contains('/')) {
      final slash = serviceOrPath.indexOf('/');
      service = serviceOrPath.substring(0, slash);
      objectPath = serviceOrPath.substring(slash);
    } else {
      service = serviceOrPath;
      objectPath = '/StatusNotifierItem';
    }
    if (service.isEmpty) return;
    final key = '$service$objectPath';
    final isNew = !_registeredKeys.contains(key);
    await _addItemKey(key);
    if (isNew && _isPrimaryWatcher) {
      _watcherObj?.emitRegistered(key);
    }
  }

  void _onWatcherRegisterHost(String host) {
    if (_registeredHosts.add(host) && _isPrimaryWatcher) {
      _watcherObj?.emitHostRegistered();
    }
  }

  (String, String) _parseKey(String key) {
    final slash = key.indexOf('/');
    if (slash < 0) return (key, '/StatusNotifierItem');
    return (key.substring(0, slash), key.substring(slash));
  }

  Future<void> _addItemKey(String key) async {
    if (_disposed) return;
    final (service, objectPath) = _parseKey(key);
    if (!_registeredKeys.contains(key)) {
      _registeredKeys.add(key);
    }
    if (!service.startsWith(':') && !_serviceUniqueOwner.containsKey(service)) {
      final bus = _bus;
      if (bus != null) {
        try {
          final resp = await bus
              .callMethod(
                destination: 'org.freedesktop.DBus',
                path: DBusObjectPath('/org/freedesktop/DBus'),
                interface: 'org.freedesktop.DBus',
                name: 'GetNameOwner',
                values: [DBusString(service)],
              )
              .timeout(const Duration(milliseconds: 500));
          if (resp.returnValues.isNotEmpty &&
              resp.returnValues[0] is DBusString) {
            _serviceUniqueOwner[service] =
                (resp.returnValues[0] as DBusString).value;
          }
        } catch (_) {}
      }
    }
    await _refreshItem(key, service, objectPath);
  }

  Future<void> _refreshItem(
    String key,
    String service,
    String objectPath,
  ) async {
    final bus = _bus;
    if (bus == null || _disposed) return;
    try {
      final obj = DBusRemoteObject(
        bus,
        name: service,
        path: DBusObjectPath(objectPath),
      );
      Map<String, DBusValue> props;
      try {
        props = await obj
            .getAllProperties('org.kde.StatusNotifierItem')
            .timeout(const Duration(seconds: 2));
      } catch (_) {
        props = <String, DBusValue>{};
        for (final propName in const [
          'Id',
          'Title',
          'Status',
          'IconName',
          'IconThemePath',
          'IconPixmap',
          'AttentionIconPixmap',
          'Menu',
          'ItemIsMenu',
          'ToolTip',
        ]) {
          try {
            props[propName] = await obj
                .getProperty('org.kde.StatusNotifierItem', propName)
                .timeout(const Duration(milliseconds: 800));
          } catch (_) {}
        }
        if (props.isEmpty) rethrow;
      }

      String strProp(String k) {
        final v = props[k];
        if (v is DBusString) return v.value;
        if (v is DBusObjectPath) return v.value;
        return '';
      }

      final itemId = strProp('Id');
      final title = strProp('Title');
      final status = strProp('Status').isEmpty ? 'Active' : strProp('Status');
      final iconName = strProp('IconName');
      final iconThemePath = strProp('IconThemePath');
      final menuPath = strProp('Menu');
      final itemIsMenu =
          props['ItemIsMenu'] is DBusBoolean && (props['ItemIsMenu'] as DBusBoolean).value;

      var tooltipTitle = '';
      var tooltip = '';
      final tt = props['ToolTip'];
      if (tt is DBusStruct && tt.children.length >= 4) {
        tooltipTitle = tt.children[2] is DBusString
            ? (tt.children[2] as DBusString).value
            : '';
        final ttSub = tt.children[3] is DBusString
            ? (tt.children[3] as DBusString).value
            : '';
        tooltip = ttSub.isNotEmpty
            ? (tooltipTitle.isNotEmpty ? '$tooltipTitle · $ttSub' : ttSub)
            : tooltipTitle;
      }

      var appName = '';
      if (_isGenericSniName(title) && _isGenericSniName(tooltipTitle)) {
        appName = await _resolveServiceAppName(service);
      }

      TrayPixmapData? pixmap;
      final pixProp = status == 'NeedsAttention'
          ? (props['AttentionIconPixmap'] ?? props['IconPixmap'])
          : props['IconPixmap'];
      if (pixProp is DBusArray) {
        pixmap = _decodeBestPixmap(pixProp);
      }

      String? iconFilePath;
      if (pixmap == null && iconName.isNotEmpty) {
        iconFilePath = _resolveIconFile(iconName, iconThemePath);
      }

      final prevEntry = _entries[key];
      final prevMenu = prevEntry?.menuEntries ?? const [];
      _entries[key] = SniTrayEntry(
        key: key,
        service: service,
        objectPath: objectPath,
        itemId: itemId,
        title: title,
        status: status,
        iconName: iconName,
        tooltip: tooltip,
        tooltipTitle: tooltipTitle,
        appName: appName,
        menuPath: menuPath,
        itemIsMenu: itemIsMenu,
        iconFilePath: iconFilePath,
        pixmap: pixmap,
        menuEntries: prevMenu,
      );
      _emit();
      if (prevEntry == null &&
          menuPath.isNotEmpty &&
          menuPath != '/NO_DBUSMENU') {
        unawaited(fetchMenu(key));
      }
    } catch (_) {
      // Item may have vanished mid-query.
    }
  }

  Future<String> _resolveServiceAppName(String service) async {
    final cached = _serviceAppNameCache[service];
    if (cached != null) return cached;
    final bus = _bus;
    if (bus == null) return '';

    var resolved = '';
    try {
      final dbusObj = DBusRemoteObject(
        bus,
        name: 'org.freedesktop.DBus',
        path: DBusObjectPath('/org/freedesktop/DBus'),
      );
      final resp = await dbusObj
          .callMethod(
            'org.freedesktop.DBus',
            'GetConnectionUnixProcessID',
            [DBusString(service)],
          )
          .timeout(const Duration(seconds: 1));
      if (resp.returnValues.isNotEmpty && resp.returnValues[0] is DBusUint32) {
        final pid = (resp.returnValues[0] as DBusUint32).value;
        var comm = '';
        try {
          comm = (await File('/proc/$pid/comm').readAsString()).trim();
        } catch (_) {}
        var exe = '';
        try {
          final bytes = await File('/proc/$pid/cmdline').readAsBytes();
          final nul = bytes.indexOf(0);
          final rawArg = String.fromCharCodes(
            nul > 0 ? bytes.sublist(0, nul) : bytes,
          ).trim();
          if (rawArg.isNotEmpty) {
            final slash = rawArg.lastIndexOf('/');
            exe = slash >= 0 ? rawArg.substring(slash + 1) : rawArg;
          }
        } catch (_) {}

        final candidates = <String>[
          if (exe.isNotEmpty) exe.toLowerCase(),
          if (comm.isNotEmpty) comm.toLowerCase(),
          if (exe.isNotEmpty) 'linux${exe.toLowerCase()}',
        ];
        final home = Platform.environment['HOME'] ?? '';
        final appDirs = <String>[
          if (home.isNotEmpty) '$home/.local/share/applications',
          '/usr/share/applications',
        ];
        for (final cand in candidates) {
          if (resolved.isNotEmpty) break;
          for (final dir in appDirs) {
            final f = File('$dir/$cand.desktop');
            if (!await f.exists()) continue;
            final name = await _readDesktopName(f);
            if (name.isNotEmpty) {
              resolved = name;
              break;
            }
          }
        }
        if (resolved.isEmpty) {
          final fallback = exe.isNotEmpty ? exe : comm;
          if (fallback.isNotEmpty) {
            resolved = RegExp(r'^[a-zA-Z]{1,3}$').hasMatch(fallback)
                ? fallback.toUpperCase()
                : '${fallback[0].toUpperCase()}${fallback.substring(1)}';
          }
        }
      }
    } catch (_) {}

    _serviceAppNameCache[service] = resolved;
    return resolved;
  }

  static Future<String> _readDesktopName(File file) async {
    try {
      final lines = await file.readAsLines();
      var inEntry = false;
      final kv = <String, String>{};
      for (final raw in lines) {
        final line = raw.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        if (line.startsWith('[') && line.endsWith(']')) {
          if (inEntry) break;
          inEntry = line == '[Desktop Entry]';
          continue;
        }
        if (!inEntry) continue;
        final eq = line.indexOf('=');
        if (eq <= 0) continue;
        final k = line.substring(0, eq).trim();
        final v = line.substring(eq + 1).trim();
        if (k == 'Name' || k.startsWith('Name[')) {
          kv.putIfAbsent(k, () => v);
        }
      }
      return MarialL10n.pickDesktopLocalized(
        kv,
        'Name',
        MarialL10n.currentLocale,
      );
    } catch (_) {
      return '';
    }
  }

  Future<void> reloadLocale() async {
    _serviceAppNameCache.clear();
    final keys = List<String>.from(_entries.keys);
    for (final key in keys) {
      final entry = _entries[key];
      if (entry == null) continue;
      if (_isGenericSniName(entry.title) &&
          _isGenericSniName(entry.tooltipTitle)) {
        final nextName = await _resolveServiceAppName(entry.service);
        final latest = _entries[key];
        if (latest != null && nextName != latest.appName) {
          _entries[key] = latest.copyWith(appName: nextName);
        }
      }
    }
    _emit();
  }

  TrayPixmapData? _decodeBestPixmap(DBusArray array) {
    int bestW = 0;
    int bestH = 0;
    List<int>? bestBytes;
    int bestScore = 1 << 30;
    for (final child in array.children) {
      if (child is! DBusStruct || child.children.length < 3) continue;
      final w = child.children[0] is DBusInt32
          ? (child.children[0] as DBusInt32).value
          : 0;
      final h = child.children[1] is DBusInt32
          ? (child.children[1] as DBusInt32).value
          : 0;
      final dataVal = child.children[2];
      if (w <= 0 || h <= 0 || dataVal is! DBusArray) continue;
      final bytes = dataVal.children
          .whereType<DBusByte>()
          .map((b) => b.value)
          .toList(growable: false);
      if (bytes.length < w * h * 4) continue;
      // Prefer sizes close to 48px for sharp HiDPI icons.
      final score = (w - 48).abs();
      if (bestBytes == null || score < bestScore) {
        bestScore = score;
        bestW = w;
        bestH = h;
        bestBytes = bytes;
      }
    }
    if (bestBytes == null) return null;
    // Convert network byte order ARGB32 -> RGBA32 for Flutter ui.decodeImageFromPixels.
    final rgba = Uint8List(bestW * bestH * 4);
    for (var i = 0; i < rgba.length; i += 4) {
      rgba[i] = bestBytes[i + 1]; // R
      rgba[i + 1] = bestBytes[i + 2]; // G
      rgba[i + 2] = bestBytes[i + 3]; // B
      rgba[i + 3] = bestBytes[i]; // A
    }
    return TrayPixmapData(width: bestW, height: bestH, rgba: rgba);
  }

  String? _resolveIconFile(String iconName, String themePath) {
    if (iconName.startsWith('/')) {
      return File(iconName).existsSync() ? iconName : null;
    }
    var base = iconName;
    for (final ext in const ['.png', '.webp', '.svg', '.jpg', '.jpeg', '.xpm']) {
      if (base.toLowerCase().endsWith(ext)) {
        base = base.substring(0, base.length - ext.length);
        break;
      }
    }
    final home = Platform.environment['HOME'] ?? '';
    const sizes = [
      '48x48',
      '64x64',
      '128x128',
      '256x256',
      '512x512',
      '32x32',
      '24x24',
    ];
    final searchRoots = <String>[
      if (themePath.isNotEmpty) ...[
        themePath,
        for (final sz in sizes) ...[
          '$themePath/hicolor/$sz/apps',
          '$themePath/hicolor/$sz/status',
        ],
      ],
      if (home.isNotEmpty)
        for (final sz in sizes) ...[
          '$home/.local/share/icons/hicolor/$sz/apps',
          '$home/.local/share/icons/hicolor/$sz/status',
        ],
      for (final sz in sizes) ...[
        '/usr/share/icons/hicolor/$sz/apps',
        '/usr/share/icons/hicolor/$sz/status',
      ],
      '/usr/share/pixmaps',
    ];
    for (final dir in searchRoots) {
      if (base != iconName) {
        final direct = File('$dir/$iconName');
        if (direct.existsSync()) return direct.path;
      }
      for (final ext in const ['.png', '.webp']) {
        final f = File('$dir/$base$ext');
        if (f.existsSync()) return f.path;
      }
    }
    return null;
  }

  void _removeByService(String service) {
    _serviceAppNameCache.remove(service);
    _serviceUniqueOwner.remove(service);
    final matching = _registeredKeys
        .where((k) => _parseKey(k).$1 == service)
        .toList(growable: false);
    for (final k in matching) {
      _removeKey(k);
    }
  }

  void _removeKey(String key) {
    final removed = _registeredKeys.remove(key);
    final service = _parseKey(key).$1;
    if (!_registeredKeys.any((k) => _parseKey(k).$1 == service)) {
      _serviceAppNameCache.remove(service);
      _serviceUniqueOwner.remove(service);
    }
    _entries.remove(key);
    if (removed) {
      if (_isPrimaryWatcher) {
        _watcherObj?.emitUnregistered(key);
      }
      _emit();
    }
  }

  Future<void> activate(String key, {int x = 0, int y = 0}) async {
    final entry = _entries[key];
    final bus = _bus;
    if (entry == null || bus == null) return;
    try {
      final obj = DBusRemoteObject(
        bus,
        name: entry.service,
        path: DBusObjectPath(entry.objectPath),
      );
      await obj.callMethod(
        'org.kde.StatusNotifierItem',
        'Activate',
        [DBusInt32(x), DBusInt32(y)],
      ).timeout(const Duration(seconds: 2));
    } catch (_) {
      // Some items don't implement Activate.
    }
  }

  static const _menuProps = [
    'label',
    'enabled',
    'visible',
    'type',
    'toggle-type',
    'toggle-state',
    'icon-name',
    'children-display',
  ];

  List<SniMenuEntry> _parseMenuChildren(DBusArray childrenArr) {
    final parsed = <SniMenuEntry>[];
    for (final itemVariant in childrenArr.children) {
      final item = itemVariant is DBusVariant ? itemVariant.value : itemVariant;
      if (item is! DBusStruct || item.children.length < 2) continue;
      final id = item.children[0] is DBusInt32
          ? (item.children[0] as DBusInt32).value
          : -1;
      final propsDict = item.children[1];
      if (id < 0 || propsDict is! DBusDict) continue;

      final map = <String, DBusValue>{};
      propsDict.children.forEach((k, v) {
        if (k is DBusString) {
          map[k.value] = v is DBusVariant ? v.value : v;
        }
      });

      final visible = map['visible'] is DBusBoolean
          ? (map['visible'] as DBusBoolean).value
          : true;
      if (!visible) continue;

      final type = map['type'] is DBusString
          ? (map['type'] as DBusString).value
          : 'standard';
      if (type == 'separator') {
        continue;
      }
      final rawLabel = map['label'] is DBusString
          ? (map['label'] as DBusString).value
          : '';
      // Strip GTK/Qt mnemonic underscores (e.g. "_Quit" -> "Quit").
      final label = rawLabel.replaceAll('_', '').trim();
      if (label.isEmpty) continue;

      final enabled = map['enabled'] is DBusBoolean
          ? (map['enabled'] as DBusBoolean).value
          : true;
      final iconName = map['icon-name'] is DBusString
          ? (map['icon-name'] as DBusString).value
          : '';
      final toggleState = map['toggle-state'] is DBusInt32
          ? (map['toggle-state'] as DBusInt32).value
          : -1;
      final childrenDisplay = map['children-display'] is DBusString
          ? (map['children-display'] as DBusString).value
          : '';
      final parsedChildren =
          (item.children.length >= 3 && item.children[2] is DBusArray)
              ? _parseMenuChildren(item.children[2] as DBusArray)
              : const <SniMenuEntry>[];
      final hasSubmenu =
          childrenDisplay == 'submenu' || parsedChildren.isNotEmpty;

      parsed.add(
        SniMenuEntry(
          id: id,
          label: label,
          iconName: iconName,
          enabled: enabled,
          checked: toggleState == 1,
          hasSubmenu: hasSubmenu,
          children: parsedChildren,
        ),
      );
    }
    return parsed;
  }

  static List<SniMenuEntry> _replaceSubmenuChildren(
    List<SniMenuEntry> entries,
    int targetId,
    List<SniMenuEntry> newChildren,
  ) {
    return [
      for (final e in entries)
        if (e.id == targetId)
          e.copyWith(children: newChildren, hasSubmenu: true)
        else if (e.children.isNotEmpty)
          e.copyWith(
            children: _replaceSubmenuChildren(
              e.children,
              targetId,
              newChildren,
            ),
          )
        else
          e,
    ];
  }

  Future<List<SniMenuEntry>> fetchMenu(String key) async {
    final entry = _entries[key];
    final bus = _bus;
    if (entry == null ||
        bus == null ||
        entry.menuPath.isEmpty ||
        entry.menuPath == '/NO_DBUSMENU') {
      return const [];
    }
    try {
      final obj = DBusRemoteObject(
        bus,
        name: entry.service,
        path: DBusObjectPath(entry.menuPath),
      );
      // Notify menu before opening (required by Qt/Fcitx5/GTK dbusmenu).
      try {
        await obj.callMethod(
          'com.canonical.dbusmenu',
          'AboutToShow',
          [const DBusInt32(0)],
        ).timeout(const Duration(milliseconds: 500));
      } catch (_) {}

      final resp = await obj.callMethod(
        'com.canonical.dbusmenu',
        'GetLayout',
        [
          const DBusInt32(0),
          const DBusInt32(3),
          DBusArray.string(_menuProps),
        ],
      ).timeout(const Duration(seconds: 2));

      if (resp.returnValues.length < 2) return const [];
      final root = resp.returnValues[1];
      if (root is! DBusStruct || root.children.length < 3) return const [];
      final childrenArr = root.children[2];
      if (childrenArr is! DBusArray) return const [];

      final parsed = _parseMenuChildren(childrenArr);
      _entries[key] = (_entries[key] ?? entry).copyWith(menuEntries: parsed);
      _emit();
      return parsed;
    } catch (_) {
      return const [];
    }
  }

  Future<List<SniMenuEntry>> fetchSubmenu(String key, int submenuId) async {
    final entry = _entries[key];
    final bus = _bus;
    if (entry == null ||
        bus == null ||
        entry.menuPath.isEmpty ||
        entry.menuPath == '/NO_DBUSMENU') {
      return const [];
    }
    try {
      final obj = DBusRemoteObject(
        bus,
        name: entry.service,
        path: DBusObjectPath(entry.menuPath),
      );
      try {
        await obj.callMethod(
          'com.canonical.dbusmenu',
          'AboutToShow',
          [DBusInt32(submenuId)],
        ).timeout(const Duration(milliseconds: 500));
      } catch (_) {}

      final resp = await obj.callMethod(
        'com.canonical.dbusmenu',
        'GetLayout',
        [
          DBusInt32(submenuId),
          const DBusInt32(2),
          DBusArray.string(_menuProps),
        ],
      ).timeout(const Duration(seconds: 2));

      if (resp.returnValues.length < 2) return const [];
      final root = resp.returnValues[1];
      if (root is! DBusStruct || root.children.length < 3) return const [];
      final childrenArr = root.children[2];
      if (childrenArr is! DBusArray) return const [];

      final parsed = _parseMenuChildren(childrenArr);
      final latest = _entries[key];
      if (latest != null) {
        _entries[key] = latest.copyWith(
          menuEntries: _replaceSubmenuChildren(
            latest.menuEntries,
            submenuId,
            parsed,
          ),
        );
        _emit();
      }
      return parsed;
    } catch (_) {
      return const [];
    }
  }

  Future<void> triggerMenuAction(String key, int menuId) async {
    final entry = _entries[key];
    final bus = _bus;
    if (entry == null || bus == null || entry.menuPath.isEmpty) return;
    try {
      final obj = DBusRemoteObject(
        bus,
        name: entry.service,
        path: DBusObjectPath(entry.menuPath),
      );
      final ts = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      await obj.callMethod(
        'com.canonical.dbusmenu',
        'Event',
        [
          DBusInt32(menuId),
          const DBusString('clicked'),
          const DBusVariant(DBusInt32(0)),
          DBusUint32(ts),
        ],
        noReplyExpected: true,
      ).timeout(const Duration(milliseconds: 600));
    } catch (_) {}
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(currentItems);
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await _sniSignalSub?.cancel().catchError((_) {});
    await _sniPropsSub?.cancel().catchError((_) {});
    await _nameOwnerSub?.cancel().catchError((_) {});
    await _remoteWatcherSub?.cancel().catchError((_) {});
    _serviceAppNameCache.clear();
    _serviceUniqueOwner.clear();
    if (_watcherObj != null && _bus != null) {
      try {
        await _bus!.unregisterObject(_watcherObj!);
      } catch (_) {}
    }
    _bus = null;
    await _controller.close();
  }
}
