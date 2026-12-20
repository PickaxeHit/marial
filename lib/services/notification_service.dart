import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';

import 'dbus_hub.dart';

class NotificationAction {
  const NotificationAction({required this.key, required this.label});

  final String key;
  final String label;

  Map<String, dynamic> toJson() => {'key': key, 'label': label};

  static NotificationAction fromJson(Map<String, dynamic> m) =>
      NotificationAction(
        key: m['key'] as String? ?? '',
        label: m['label'] as String? ?? '',
      );
}

class MarialNotification {
  const MarialNotification({
    required this.id,
    required this.appName,
    required this.appIcon,
    required this.summary,
    required this.body,
    required this.createdAtMs,
    this.desktopEntry = '',
    this.imagePath = '',
    this.urgency = 1,
    this.expireTimeoutMs = 5000,
    this.actions = const [],
    this.read = false,
  });

  final int id;
  final String appName;
  final String appIcon;
  final String summary;
  final String body;
  final int createdAtMs;
  final String desktopEntry;
  final String imagePath;
  final int urgency; // 0 = low, 1 = normal, 2 = critical
  final int expireTimeoutMs;
  final List<NotificationAction> actions;
  final bool read;

  DateTime get createdAt => DateTime.fromMillisecondsSinceEpoch(createdAtMs);
  bool get hasDefaultAction => actions.any((a) => a.key == 'default');
  List<NotificationAction> get visibleActions =>
      actions.where((a) => a.key != 'default' && a.label.isNotEmpty).toList();

  MarialNotification copyWith({bool? read}) => MarialNotification(
        id: id,
        appName: appName,
        appIcon: appIcon,
        summary: summary,
        body: body,
        createdAtMs: createdAtMs,
        desktopEntry: desktopEntry,
        imagePath: imagePath,
        urgency: urgency,
        expireTimeoutMs: expireTimeoutMs,
        actions: actions,
        read: read ?? this.read,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'appName': appName,
        'appIcon': appIcon,
        'summary': summary,
        'body': body,
        'createdAtMs': createdAtMs,
        'desktopEntry': desktopEntry,
        if (imagePath.isNotEmpty) 'imagePath': imagePath,
        'urgency': urgency,
        'expireTimeoutMs': expireTimeoutMs,
        'actions': [for (final a in actions) a.toJson()],
        'read': read,
      };

  static MarialNotification fromJson(Map<String, dynamic> m) =>
      MarialNotification(
        id: (m['id'] as num?)?.toInt() ?? 0,
        appName: m['appName'] as String? ?? '',
        appIcon: m['appIcon'] as String? ?? '',
        summary: m['summary'] as String? ?? '',
        body: m['body'] as String? ?? '',
        createdAtMs: (m['createdAtMs'] as num?)?.toInt() ?? 0,
        desktopEntry: m['desktopEntry'] as String? ?? '',
        imagePath: m['imagePath'] as String? ?? '',
        urgency: (m['urgency'] as num?)?.toInt() ?? 1,
        expireTimeoutMs: (m['expireTimeoutMs'] as num?)?.toInt() ?? 5000,
        actions: [
          if (m['actions'] is List)
            for (final a in (m['actions'] as List))
              if (a is Map<String, dynamic>) NotificationAction.fromJson(a),
        ],
        read: m['read'] as bool? ?? false,
      );
}

class _NotificationsDbusObject extends DBusObject {
  _NotificationsDbusObject(this._owner)
      : super(DBusObjectPath('/org/freedesktop/Notifications'));

  final NotificationService _owner;

  @override
  List<DBusIntrospectInterface> introspect() {
    return [
      DBusIntrospectInterface(
        'org.freedesktop.Notifications',
        methods: [
          DBusIntrospectMethod(
            'GetCapabilities',
            args: [
              DBusIntrospectArgument(
                DBusSignature('as'),
                DBusArgumentDirection.out,
                name: 'capabilities',
              ),
            ],
          ),
          DBusIntrospectMethod(
            'GetServerInformation',
            args: [
              DBusIntrospectArgument(
                DBusSignature('s'),
                DBusArgumentDirection.out,
                name: 'name',
              ),
              DBusIntrospectArgument(
                DBusSignature('s'),
                DBusArgumentDirection.out,
                name: 'vendor',
              ),
              DBusIntrospectArgument(
                DBusSignature('s'),
                DBusArgumentDirection.out,
                name: 'version',
              ),
              DBusIntrospectArgument(
                DBusSignature('s'),
                DBusArgumentDirection.out,
                name: 'spec_version',
              ),
            ],
          ),
          DBusIntrospectMethod(
            'Notify',
            args: [
              DBusIntrospectArgument(
                DBusSignature('s'),
                DBusArgumentDirection.in_,
                name: 'app_name',
              ),
              DBusIntrospectArgument(
                DBusSignature('u'),
                DBusArgumentDirection.in_,
                name: 'replaces_id',
              ),
              DBusIntrospectArgument(
                DBusSignature('s'),
                DBusArgumentDirection.in_,
                name: 'app_icon',
              ),
              DBusIntrospectArgument(
                DBusSignature('s'),
                DBusArgumentDirection.in_,
                name: 'summary',
              ),
              DBusIntrospectArgument(
                DBusSignature('s'),
                DBusArgumentDirection.in_,
                name: 'body',
              ),
              DBusIntrospectArgument(
                DBusSignature('as'),
                DBusArgumentDirection.in_,
                name: 'actions',
              ),
              DBusIntrospectArgument(
                DBusSignature('a{sv}'),
                DBusArgumentDirection.in_,
                name: 'hints',
              ),
              DBusIntrospectArgument(
                DBusSignature('i'),
                DBusArgumentDirection.in_,
                name: 'expire_timeout',
              ),
              DBusIntrospectArgument(
                DBusSignature('u'),
                DBusArgumentDirection.out,
                name: 'id',
              ),
            ],
          ),
          DBusIntrospectMethod(
            'CloseNotification',
            args: [
              DBusIntrospectArgument(
                DBusSignature('u'),
                DBusArgumentDirection.in_,
                name: 'id',
              ),
            ],
          ),
        ],
        signals: [
          DBusIntrospectSignal(
            'NotificationClosed',
            args: [
              DBusIntrospectArgument(
                DBusSignature('u'),
                DBusArgumentDirection.out,
                name: 'id',
              ),
              DBusIntrospectArgument(
                DBusSignature('u'),
                DBusArgumentDirection.out,
                name: 'reason',
              ),
            ],
          ),
          DBusIntrospectSignal(
            'ActionInvoked',
            args: [
              DBusIntrospectArgument(
                DBusSignature('u'),
                DBusArgumentDirection.out,
                name: 'id',
              ),
              DBusIntrospectArgument(
                DBusSignature('s'),
                DBusArgumentDirection.out,
                name: 'action_key',
              ),
            ],
          ),
        ],
      ),
    ];
  }

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface != 'org.freedesktop.Notifications') {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch (call.name) {
      case 'GetCapabilities':
        return DBusMethodSuccessResponse([
          DBusArray.string(const [
            'body',
            'body-markup',
            'actions',
            'icon-static',
            'persistence',
          ]),
        ]);
      case 'GetServerInformation':
        return DBusMethodSuccessResponse(const [
          DBusString('Marial'),
          DBusString('marial'),
          DBusString('0.1.0'),
          DBusString('1.2'),
        ]);
      case 'Notify':
        if (call.values.length < 8) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final appName = (call.values[0] as DBusString).value;
        final replacesId = (call.values[1] as DBusUint32).value;
        final appIcon = (call.values[2] as DBusString).value;
        final summary = (call.values[3] as DBusString).value;
        final body = (call.values[4] as DBusString).value;
        final rawActions = (call.values[5] as DBusArray)
            .children
            .map((e) => (e as DBusString).value)
            .toList(growable: false);
        final actions = <NotificationAction>[];
        for (var i = 0; i + 1 < rawActions.length; i += 2) {
          actions.add(
            NotificationAction(key: rawActions[i], label: rawActions[i + 1]),
          );
        }
        final hints = <String, dynamic>{};
        if (call.values[6] is DBusDict) {
          for (final entry in (call.values[6] as DBusDict).children.entries) {
            final k = (entry.key as DBusString).value;
            final v = entry.value is DBusVariant
                ? (entry.value as DBusVariant).value
                : entry.value;
            hints[k] = v.toNative();
          }
        }
        final expireTimeout = (call.values[7] as DBusInt32).value;
        final id = _owner._handleIncoming(
          appName: appName,
          replacesId: replacesId,
          appIcon: appIcon,
          summary: summary,
          body: body,
          actions: actions,
          hints: hints,
          expireTimeout: expireTimeout,
        );
        return DBusMethodSuccessResponse([DBusUint32(id)]);
      case 'CloseNotification':
        if (call.values.isEmpty) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final id = (call.values[0] as DBusUint32).value;
        _owner.closeNotification(id, reason: 3);
        return DBusMethodSuccessResponse();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}

/// Implements the standard `org.freedesktop.Notifications` D-Bus daemon,
/// managing active toast popups, persistent history, DND filtering, and
/// click-to-focus/open callbacks.
class NotificationService extends ChangeNotifier {
  NotificationService({
    this.isDndEnabled,
    this.onActivateNotification,
  });

  static const int maxHistory = 100;

  final bool Function()? isDndEnabled;
  final Future<void> Function(MarialNotification n, String? actionKey)?
      onActivateNotification;

  DBusClient? _bus;
  _NotificationsDbusObject? _dbusObj;
  int _nextId = 1;
  final List<MarialNotification> _history = [];
  final List<MarialNotification> _activeToasts = [];
  final Map<int, Timer> _toastTimers = {};
  final Set<int> _pausedToasts = {};
  bool _disposed = false;

  List<MarialNotification> get history => List.unmodifiable(_history);
  List<MarialNotification> get activeToasts => List.unmodifiable(_activeToasts);
  int get unreadCount => _history.where((n) => !n.read).length;
  bool get hasActiveToasts => _activeToasts.isNotEmpty;

  String get _historyPath {
    final home = Platform.environment['HOME'] ?? '/tmp';
    return '$home/.local/share/marial/notifications.json';
  }

  Future<void> start() async {
    await _loadHistory();
    try {
      final bus = MarialDbusHub.session;
      _bus = bus;
      final obj = _NotificationsDbusObject(this);
      _dbusObj = obj;
      await bus.registerObject(obj);
      await bus.requestName(
        'org.freedesktop.Notifications',
        flags: {
          DBusRequestNameFlag.replaceExisting,
          DBusRequestNameFlag.allowReplacement,
        },
      );
    } catch (_) {
      // Session D-Bus unavailable in unit tests or headless mode.
    }
  }

  Future<void> _loadHistory() async {
    try {
      final file = File(_historyPath);
      if (!await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List) {
        _history.clear();
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            final n = MarialNotification.fromJson(item);
            _history.add(n);
            if (n.id >= _nextId) _nextId = n.id + 1;
          }
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  void _saveHistory() {
    unawaited(() async {
      try {
        final file = File(_historyPath);
        await file.parent.create(recursive: true);
        await file.writeAsString(
          jsonEncode([for (final n in _history) n.toJson()]),
        );
      } catch (_) {}
    }());
  }

  static String _stripMarkup(String input) {
    return input
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .trim();
  }

  int _handleIncoming({
    required String appName,
    required int replacesId,
    required String appIcon,
    required String summary,
    required String body,
    required List<NotificationAction> actions,
    required Map<String, dynamic> hints,
    required int expireTimeout,
  }) {
    final id = (replacesId > 0) ? replacesId : _nextId++;
    if (id >= _nextId) _nextId = id + 1;

    final desktopEntry = (hints['desktop-entry'] as String? ?? '').trim();
    final imagePath = _extractImagePath(hints, id);
    final rawUrgency = hints['urgency'];
    final urgency = rawUrgency is int ? rawUrgency.clamp(0, 2) : 1;
    final resident = hints['resident'] == true;
    // KDE-style expiry tiers:
    // - critical urgency, resident hint, or explicit 0 timeout => stay until manually dismissed
    // - explicit positive timeout from app => respect app's choice (up to 30s)
    // - default (-1) => low=5s, normal=8s
    final timeoutMs = (urgency == 2 || resident || expireTimeout == 0)
        ? 0
        : (expireTimeout < 0
            ? (urgency == 0 ? 5000 : 8000)
            : expireTimeout.clamp(1500, 30000));

    final notification = MarialNotification(
      id: id,
      appName: appName.trim(),
      appIcon: appIcon.trim(),
      summary: _stripMarkup(summary),
      body: _stripMarkup(body),
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      desktopEntry: desktopEntry,
      imagePath: imagePath,
      urgency: urgency,
      expireTimeoutMs: timeoutMs,
      actions: actions,
      read: false,
    );

    _history.removeWhere((n) => n.id == id);
    _history.insert(0, notification);
    if (_history.length > maxHistory) {
      _history.removeRange(maxHistory, _history.length);
    }
    _saveHistory();

    final dnd = isDndEnabled?.call() ?? false;
    if (!dnd || urgency == 2) {
      _activeToasts.removeWhere((n) => n.id == id);
      _activeToasts.insert(0, notification);
      if (_activeToasts.length > 3) {
        final dropped = _activeToasts.removeLast();
        _toastTimers.remove(dropped.id)?.cancel();
      }
      _scheduleToastExpiry(notification);
    }

    if (!_disposed) notifyListeners();
    return id;
  }

  /// Sends a local test or system notification without needing external tools.
  int pushLocal({
    required String appName,
    required String summary,
    String body = '',
    String appIcon = '',
    String desktopEntry = '',
    int urgency = 1,
    int expireTimeoutMs = 5000,
  }) {
    return _handleIncoming(
      appName: appName,
      replacesId: 0,
      appIcon: appIcon,
      summary: summary,
      body: body,
      actions: const [],
      hints: {
        if (desktopEntry.isNotEmpty) 'desktop-entry': desktopEntry,
        'urgency': urgency,
      },
      expireTimeout: expireTimeoutMs,
    );
  }

  void _scheduleToastExpiry(MarialNotification n, {int? overrideMs}) {
    _toastTimers.remove(n.id)?.cancel();
    if (_pausedToasts.contains(n.id)) return;
    final ms = overrideMs ?? n.expireTimeoutMs;
    if (ms <= 0) return;
    _toastTimers[n.id] = Timer(
      Duration(milliseconds: ms),
      () => dismissToast(n.id, reason: 1),
    );
  }

  /// Pauses auto-dismiss while the user is hovering or touching a toast.
  void pauseToastTimer(int id) {
    if (_pausedToasts.add(id)) {
      _toastTimers.remove(id)?.cancel();
    }
  }

  /// Resumes auto-dismiss after hover/touch ends by resetting to full timeout.
  void resumeToastTimer(int id) {
    if (!_pausedToasts.remove(id)) return;
    final idx = _activeToasts.indexWhere((n) => n.id == id);
    if (idx < 0) return;
    final n = _activeToasts[idx];
    if (n.expireTimeoutMs <= 0) return;
    _scheduleToastExpiry(n, overrideMs: n.expireTimeoutMs);
  }

  void dismissToast(int id, {int reason = 2}) {
    _pausedToasts.remove(id);
    _toastTimers.remove(id)?.cancel();
    final before = _activeToasts.length;
    _activeToasts.removeWhere((n) => n.id == id);
    if (_activeToasts.length != before) {
      _emitClosed(id, reason);
      if (!_disposed) notifyListeners();
    }
  }

  void closeNotification(int id, {int reason = 3}) {
    _toastTimers.remove(id)?.cancel();
    _activeToasts.removeWhere((n) => n.id == id);
    _history.removeWhere((n) => n.id == id);
    _saveHistory();
    _emitClosed(id, reason);
    if (!_disposed) notifyListeners();
  }

  void removeFromHistory(int id) {
    _toastTimers.remove(id)?.cancel();
    _activeToasts.removeWhere((n) => n.id == id);
    _history.removeWhere((n) => n.id == id);
    _saveHistory();
    _emitClosed(id, 2);
    if (!_disposed) notifyListeners();
  }

  void clearHistory() {
    for (final t in _toastTimers.values) {
      t.cancel();
    }
    _toastTimers.clear();
    final ids = [for (final n in _history) n.id];
    _activeToasts.clear();
    _history.clear();
    _saveHistory();
    for (final id in ids) {
      _emitClosed(id, 2);
    }
    if (!_disposed) notifyListeners();
  }

  void markAllRead() {
    var changed = false;
    for (var i = 0; i < _history.length; i++) {
      if (!_history[i].read) {
        _history[i] = _history[i].copyWith(read: true);
        changed = true;
      }
    }
    if (changed) {
      _saveHistory();
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> activate(MarialNotification n, {String? actionKey}) async {
    final key = actionKey ?? (n.hasDefaultAction ? 'default' : null);
    if (key != null) {
      _emitActionInvoked(n.id, key);
    }
    removeFromHistory(n.id);
    await onActivateNotification?.call(n, key);
    if (!_disposed) notifyListeners();
  }

  String _extractImagePath(Map<String, dynamic> hints, int id) {
    final rawPath =
        (hints['image-path'] ?? hints['image_path']) as String? ?? '';
    if (rawPath.trim().isNotEmpty) {
      var p = rawPath.trim();
      if (p.startsWith('file://')) {
        p = Uri.decodeFull(p.substring(7));
      }
      return p;
    }

    final rawData =
        hints['image-data'] ?? hints['image_data'] ?? hints['icon_data'];
    if (rawData is List && rawData.length >= 7) {
      try {
        final w = (rawData[0] as num).toInt();
        final h = (rawData[1] as num).toInt();
        final rowstride = (rawData[2] as num).toInt();
        final hasAlpha = rawData[3] == true;
        final bitsPerSample = (rawData[4] as num).toInt();
        final channels = (rawData[5] as num).toInt();
        final pixelList = rawData[6];
        if (w > 0 &&
            h > 0 &&
            w <= 1024 &&
            h <= 1024 &&
            bitsPerSample == 8 &&
            (channels == 3 || channels == 4) &&
            pixelList is List) {
          final pixels = Uint8List.fromList(
            pixelList.map((e) => (e as num).toInt() & 0xFF).toList(),
          );
          final png = _encodePng(w, h, rowstride, channels, hasAlpha, pixels);
          if (png != null) {
            final home = Platform.environment['HOME'] ?? '/tmp';
            final dir = Directory('$home/.cache/marial/notif-icons');
            if (!dir.existsSync()) dir.createSync(recursive: true);
            final file = File('${dir.path}/notif_$id.png');
            file.writeAsBytesSync(png, flush: true);
            return file.path;
          }
        }
      } catch (_) {}
    }
    return '';
  }

  static Uint8List? _encodePng(
    int width,
    int height,
    int rowstride,
    int channels,
    bool hasAlpha,
    Uint8List pixels,
  ) {
    final colorType = (hasAlpha && channels == 4) ? 6 : 2;
    final outChannels = colorType == 6 ? 4 : 3;
    final rowBytes = width * outChannels;
    if (pixels.length < (height - 1) * rowstride + width * channels) {
      return null;
    }

    final raw = BytesBuilder(copy: false);
    for (var y = 0; y < height; y++) {
      raw.addByte(0); // filter type: None
      final srcStart = y * rowstride;
      if (channels == outChannels) {
        raw.add(Uint8List.sublistView(pixels, srcStart, srcStart + rowBytes));
      } else {
        for (var x = 0; x < width; x++) {
          final p = srcStart + x * channels;
          raw.addByte(pixels[p]);
          raw.addByte(pixels[p + 1]);
          raw.addByte(pixels[p + 2]);
          if (outChannels == 4) {
            raw.addByte(channels >= 4 ? pixels[p + 3] : 255);
          }
        }
      }
    }

    final ihdr = ByteData(13)
      ..setUint32(0, width)
      ..setUint32(4, height)
      ..setUint8(8, 8) // bit depth
      ..setUint8(9, colorType)
      ..setUint8(10, 0)
      ..setUint8(11, 0)
      ..setUint8(12, 0);

    final out = BytesBuilder(copy: false)
      ..add(const [137, 80, 78, 71, 13, 10, 26, 10])
      ..add(_pngChunk('IHDR', ihdr.buffer.asUint8List()))
      ..add(_pngChunk('IDAT', Uint8List.fromList(zlib.encode(raw.takeBytes()))))
      ..add(_pngChunk('IEND', Uint8List(0)));
    return out.takeBytes();
  }

  static Uint8List _pngChunk(String type, Uint8List data) {
    final len = ByteData(4)..setUint32(0, data.length);
    final typeBytes = ascii.encode(type);
    final crcInput = BytesBuilder(copy: false)
      ..add(typeBytes)
      ..add(data);
    final crcVal = _crc32(crcInput.takeBytes());
    final crc = ByteData(4)..setUint32(0, crcVal);
    return (BytesBuilder(copy: false)
          ..add(len.buffer.asUint8List())
          ..add(typeBytes)
          ..add(data)
          ..add(crc.buffer.asUint8List()))
        .takeBytes();
  }

  static int _crc32(Uint8List bytes) {
    var crc = 0xFFFFFFFF;
    for (final b in bytes) {
      crc ^= b;
      for (var i = 0; i < 8; i++) {
        crc = (crc & 1) != 0 ? ((crc >>> 1) ^ 0xEDB88320) : (crc >>> 1);
      }
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }

  void _emitClosed(int id, int reason) {
    final obj = _dbusObj;
    if (obj == null) return;
    unawaited(
      obj.emitSignal(
        'org.freedesktop.Notifications',
        'NotificationClosed',
        [DBusUint32(id), DBusUint32(reason)],
      ),
    );
  }

  void _emitActionInvoked(int id, String actionKey) {
    final obj = _dbusObj;
    if (obj == null) return;
    unawaited(
      obj.emitSignal(
        'org.freedesktop.Notifications',
        'ActionInvoked',
        [DBusUint32(id), DBusString(actionKey)],
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    for (final t in _toastTimers.values) {
      t.cancel();
    }
    _toastTimers.clear();
    final bus = _bus;
    final obj = _dbusObj;
    _bus = null;
    _dbusObj = null;
    if (bus != null) {
      if (obj != null) {
        unawaited(bus.unregisterObject(obj).catchError((_) {}));
      }
      unawaited(
        bus
            .releaseName('org.freedesktop.Notifications')
            .then<void>((_) {}, onError: (_) {}),
      );
    }
    super.dispose();
  }
}
