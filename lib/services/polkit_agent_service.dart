import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';

import 'dbus_hub.dart';
import 'host_window_service.dart';

class PolkitAuthRequest {
  const PolkitAuthRequest({
    required this.actionId,
    required this.message,
    required this.iconName,
    required this.details,
    required this.cookie,
    required this.username,
    this.uid,
  });

  final String actionId;
  final String message;
  final String iconName;
  final Map<String, String> details;
  final String cookie;
  final String username;
  final int? uid;
}

class _PolkitAgentDbusObject extends DBusObject {
  _PolkitAgentDbusObject(this._owner)
      : super(DBusObjectPath(PolkitAgentService.agentObjectPath));

  final PolkitAgentService _owner;

  @override
  List<DBusIntrospectInterface> introspect() => [
        DBusIntrospectInterface(
          'org.freedesktop.PolicyKit1.AuthenticationAgent',
          methods: [
            DBusIntrospectMethod(
              'BeginAuthentication',
              args: [
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.in_,
                  name: 'action_id',
                ),
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.in_,
                  name: 'message',
                ),
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.in_,
                  name: 'icon_name',
                ),
                DBusIntrospectArgument(
                  DBusSignature('a{ss}'),
                  DBusArgumentDirection.in_,
                  name: 'details',
                ),
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.in_,
                  name: 'cookie',
                ),
                DBusIntrospectArgument(
                  DBusSignature('a(sa{sv})'),
                  DBusArgumentDirection.in_,
                  name: 'identities',
                ),
              ],
            ),
            DBusIntrospectMethod(
              'CancelAuthentication',
              args: [
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.in_,
                  name: 'cookie',
                ),
              ],
            ),
          ],
        ),
      ];

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall methodCall) async {
    if (methodCall.interface != null &&
        methodCall.interface !=
            'org.freedesktop.PolicyKit1.AuthenticationAgent') {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch (methodCall.name) {
      case 'BeginAuthentication':
        return _owner._handleBeginAuth(methodCall.values);
      case 'CancelAuthentication':
        if (methodCall.values.isNotEmpty &&
            methodCall.values[0] is DBusString) {
          _owner._handleCancelAuth((methodCall.values[0] as DBusString).value);
        }
        return DBusMethodSuccessResponse();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}

/// System D-Bus `org.freedesktop.PolicyKit1.AuthenticationAgent` hosted inside
/// Marial Shell so every `pkexec` / polkit prompt desktop-wide renders with
/// Marial's Material 3 Expressive overlay UI and reusable virtual keyboard.
class PolkitAgentService extends ChangeNotifier {
  PolkitAgentService(this._windowService);

  static const String agentObjectPath = '/org/marial/PolkitAgent';
  static const String _authorityName = 'org.freedesktop.PolicyKit1';
  static const String _authorityPath = '/org/freedesktop/PolicyKit1/Authority';
  static const String _authorityIface = 'org.freedesktop.PolicyKit1.Authority';
  static const List<String> _helperCandidates = [
    '/usr/lib/polkit-1/polkit-agent-helper-1',
    '/usr/libexec/polkit-1/polkit-agent-helper-1',
    '/usr/lib/policykit-1/polkit-agent-helper-1',
  ];

  final HostWindowService _windowService;
  DBusClient? _sysBus;
  _PolkitAgentDbusObject? _agentObj;
  String? _sessionId;
  bool _registered = false;
  bool _disposed = false;

  int? _viewId;
  bool _openingWindow = false;
  PolkitAuthRequest? _activeRequest;
  Completer<DBusMethodResponse>? _pendingCompleter;
  Process? _activeHelper;
  bool _authenticating = false;
  String? _errorMessage;
  int _attempts = 0;

  int? get viewId => _viewId;
  bool get isRegistered => _registered;
  PolkitAuthRequest? get activeRequest => _activeRequest;
  bool get authenticating => _authenticating;
  String? get errorMessage => _errorMessage;

  Future<void> start({String locale = 'zh_CN.UTF-8'}) async {
    if (_registered || _disposed) return;
    final sid = await _detectSessionId();
    if (sid == null || sid.isEmpty) {
      debugPrint('[PolkitAgent] No XDG_SESSION_ID found; skipping registration.');
      return;
    }
    _sessionId = sid;

    try {
      final bus = MarialDbusHub.system;
      _sysBus = bus;
      final obj = _PolkitAgentDbusObject(this);
      _agentObj = obj;
      await bus.registerObject(obj);

      final authority = DBusRemoteObject(
        bus,
        name: _authorityName,
        path: DBusObjectPath(_authorityPath),
      );
      final subject = DBusStruct([
        const DBusString('unix-session'),
        DBusDict.stringVariant({'session-id': DBusString(sid)}),
      ]);
      await authority.callMethod(
        _authorityIface,
        'RegisterAuthenticationAgent',
        [subject, DBusString(locale), const DBusString(agentObjectPath)],
      );
      _registered = true;
      debugPrint('[PolkitAgent] Registered for session $sid at $agentObjectPath');
      if (!_disposed) notifyListeners();
    } catch (e) {
      debugPrint('[PolkitAgent] Registration failed: $e');
    }
  }

  Future<String?> _detectSessionId() async {
    final envSid = Platform.environment['XDG_SESSION_ID']?.trim();
    final envSeat = Platform.environment['XDG_SEAT']?.trim();
    if (envSid != null &&
        envSid.isNotEmpty &&
        envSeat != null &&
        envSeat.isNotEmpty) {
      return envSid;
    }
    // Prefer an active graphical seat session (e.g. seat0) via login1 D-Bus so
    // launching marial from SSH or a non-seat service still binds to seat0.
    try {
      final bus = MarialDbusHub.system;
      final mgr = DBusRemoteObject(
        bus,
        name: 'org.freedesktop.login1',
        path: DBusObjectPath('/org/freedesktop/login1'),
      );
      final resp = await mgr
          .callMethod('org.freedesktop.login1.Manager', 'ListSessions', const [])
          .timeout(const Duration(seconds: 2));
      if (resp.returnValues.isNotEmpty && resp.returnValues[0] is DBusArray) {
        final me = Platform.environment['USER'] ?? '';
        String? anySeatSid;
        for (final item in (resp.returnValues[0] as DBusArray).children) {
          if (item is! DBusStruct || item.children.length < 5) continue;
          final sid = item.children[0] is DBusString
              ? (item.children[0] as DBusString).value
              : '';
          final user = item.children[2] is DBusString
              ? (item.children[2] as DBusString).value
              : '';
          final seat = item.children[3] is DBusString
              ? (item.children[3] as DBusString).value
              : '';
          if (sid.isEmpty || (me.isNotEmpty && user != me)) continue;
          if (seat == 'seat0') return sid;
          if (seat.isNotEmpty) anySeatSid ??= sid;
        }
        if (anySeatSid != null) return anySeatSid;
      }
    } catch (_) {}
    if (envSid != null && envSid.isNotEmpty) return envSid;
    try {
      final f = File('/proc/self/sessionid');
      if (await f.exists()) {
        final raw = (await f.readAsString()).trim();
        if (raw.isNotEmpty && raw != '4294967295') return raw;
      }
    } catch (_) {}
    try {
      final res = await Process.run('loginctl', const ['list-sessions', '--no-legend'])
          .timeout(const Duration(seconds: 2));
      if (res.exitCode == 0) {
        final me = Platform.environment['USER'] ?? '';
        String? fallback;
        for (final line in '${res.stdout}'.split('\n')) {
          final parts = line.trim().split(RegExp(r'\s+'));
          if (parts.length >= 3 && (me.isEmpty || parts[2] == me)) {
            if (parts.length >= 4 && parts[3] == 'seat0') return parts[0];
            fallback ??= parts[0];
          }
        }
        if (fallback != null) return fallback;
      }
    } catch (_) {}
    return null;
  }

  Future<String> _resolveUsernameForUid(int? uid) async {
    if (uid != null) {
      try {
        final lines = await File('/etc/passwd').readAsLines();
        for (final line in lines) {
          final parts = line.split(':');
          if (parts.length >= 3 && int.tryParse(parts[2]) == uid) {
            return parts[0];
          }
        }
      } catch (_) {}
    }
    return Platform.environment['USER'] ??
        Platform.environment['LOGNAME'] ??
        'root';
  }

  Future<DBusMethodResponse> _handleBeginAuth(List<DBusValue> values) async {
    if (values.length < 6) {
      return DBusMethodErrorResponse.invalidArgs();
    }
    // Cancel any stale pending request.
    if (_pendingCompleter != null && !_pendingCompleter!.isCompleted) {
      _completeCancelled();
    }

    final actionId = (values[0] as DBusString).value;
    final message = (values[1] as DBusString).value;
    final iconName = (values[2] as DBusString).value;
    final details = <String, String>{};
    if (values[3] is DBusDict) {
      for (final entry in (values[3] as DBusDict).children.entries) {
        if (entry.key is DBusString && entry.value is DBusString) {
          details[(entry.key as DBusString).value] =
              (entry.value as DBusString).value;
        }
      }
    }
    final cookie = (values[4] as DBusString).value;

    int? selectedUid;
    final currentUidStr = Platform.environment['UID'];
    final currentUid = currentUidStr != null ? int.tryParse(currentUidStr) : null;
    if (values[5] is DBusArray) {
      for (final item in (values[5] as DBusArray).children) {
        if (item is DBusStruct && item.children.length >= 2) {
          final kind = item.children[0];
          final dict = item.children[1];
          if (kind is DBusString &&
              kind.value == 'unix-user' &&
              dict is DBusDict) {
            final uidVal = dict.children[const DBusString('uid')];
            final unwrapped = uidVal is DBusVariant ? uidVal.value : uidVal;
            if (unwrapped is DBusUint32) {
              selectedUid ??= unwrapped.value;
              if (currentUid != null && unwrapped.value == currentUid) {
                selectedUid = unwrapped.value;
                break;
              }
            }
          }
        }
      }
    }

    final username = await _resolveUsernameForUid(selectedUid);
    final req = PolkitAuthRequest(
      actionId: actionId,
      message: message,
      iconName: iconName,
      details: details,
      cookie: cookie,
      username: username,
      uid: selectedUid,
    );

    final completer = Completer<DBusMethodResponse>();
    _pendingCompleter = completer;
    _activeRequest = req;
    _authenticating = false;
    _errorMessage = null;
    _attempts = 0;

    await _ensureWindow();
    if (!_disposed) notifyListeners();
    return completer.future;
  }

  void _handleCancelAuth(String cookie) {
    if (_activeRequest?.cookie == cookie) {
      _completeCancelled();
    }
  }

  Future<bool> submitPassword(String password) async {
    final req = _activeRequest;
    if (req == null || _authenticating) return false;

    String? helperPath;
    for (final p in _helperCandidates) {
      if (await File(p).exists()) {
        helperPath = p;
        break;
      }
    }
    if (helperPath == null) {
      _errorMessage = 'polkit-agent-helper-1 not found';
      notifyListeners();
      return false;
    }

    _authenticating = true;
    _errorMessage = null;
    notifyListeners();

    var succeeded = false;
    String? pamError;
    try {
      final proc = await Process.start(helperPath, [req.username]);
      _activeHelper = proc;

      final done = Completer<bool>();
      final lineSub = proc.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
        final trimmed = line.trim();
        if (trimmed.startsWith('PAM_PROMPT_ECHO_OFF')) {
          try {
            proc.stdin.writeln(password);
          } catch (_) {}
        } else if (trimmed.startsWith('PAM_ERROR_MSG')) {
          final rest = trimmed.substring('PAM_ERROR_MSG'.length).trim();
          if (rest.isNotEmpty) pamError = rest;
        } else if (trimmed == 'SUCCESS') {
          if (!done.isCompleted) done.complete(true);
        } else if (trimmed == 'FAILURE') {
          if (!done.isCompleted) done.complete(false);
        }
      });

      // Official polkit-agent-helper-1 protocol: send cookie on first line.
      try {
        proc.stdin.writeln(req.cookie);
        await proc.stdin.flush();
      } catch (_) {}

      final exitFuture = proc.exitCode.then((code) => code == 0);
      succeeded = await Future.any([
        done.future,
        exitFuture.then((ok) async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          return done.isCompleted ? await done.future : ok;
        }),
      ]).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          proc.kill();
          return false;
        },
      );

      await lineSub.cancel();
      _activeHelper = null;
    } catch (e) {
      _activeHelper = null;
      pamError = '$e';
      succeeded = false;
    }

    if (_activeRequest?.cookie != req.cookie) {
      return false;
    }

    _authenticating = false;
    if (succeeded) {
      final completer = _pendingCompleter;
      _pendingCompleter = null;
      _activeRequest = null;
      _errorMessage = null;
      await _closeWindow();
      if (completer != null && !completer.isCompleted) {
        completer.complete(DBusMethodSuccessResponse());
      }
      if (!_disposed) notifyListeners();
      return true;
    }

    _attempts++;
    _errorMessage = (pamError != null && pamError!.isNotEmpty)
        ? pamError
        : 'AUTH_FAILED';
    if (_attempts >= 3) {
      _completeCancelled();
      return false;
    }
    if (!_disposed) notifyListeners();
    return false;
  }

  void cancel() {
    _completeCancelled();
  }

  void _completeCancelled() {
    try {
      _activeHelper?.kill();
    } catch (_) {}
    _activeHelper = null;
    final completer = _pendingCompleter;
    _pendingCompleter = null;
    _activeRequest = null;
    _authenticating = false;
    _errorMessage = null;
    unawaited(_closeWindow());
    if (completer != null && !completer.isCompleted) {
      completer.complete(
        DBusMethodErrorResponse(
          'org.freedesktop.PolicyKit1.Error.Cancelled',
          const [DBusString('Authentication cancelled by user')],
        ),
      );
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _ensureWindow() async {
    if (_viewId != null || _openingWindow) return;
    _openingWindow = true;
    try {
      final id = await _windowService.createLayerWindow(
        appId: 'marial-polkit',
        layer: 'overlay',
        anchors: const ['top', 'bottom', 'left', 'right'],
        width: 0,
        height: 0,
        exclusiveZone: -1,
        marginTop: 0,
        marginRight: 0,
        marginBottom: 0,
        marginLeft: 0,
        exclusiveKeyboard: true,
      );
      if (id != null) {
        _viewId = id;
        await _windowService.setKeyboardInteractivity(
          viewId: id,
          exclusive: true,
        );
      }
    } finally {
      _openingWindow = false;
    }
  }

  Future<void> _closeWindow() async {
    final id = _viewId;
    if (id == null) return;
    _viewId = null;
    try {
      await _windowService.closeWindow(id);
    } catch (_) {}
  }

  void handleViewClosed(int closedId) {
    if (_viewId != closedId) return;
    _viewId = null;
    if (_pendingCompleter != null && !_pendingCompleter!.isCompleted) {
      _completeCancelled();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _completeCancelled();
    final bus = _sysBus;
    final sid = _sessionId;
    if (_registered && bus != null && sid != null) {
      _registered = false;
      final authority = DBusRemoteObject(
        bus,
        name: _authorityName,
        path: DBusObjectPath(_authorityPath),
      );
      final subject = DBusStruct([
        const DBusString('unix-session'),
        DBusDict.stringVariant({'session-id': DBusString(sid)}),
      ]);
      final agentObj = _agentObj;
      _agentObj = null;
      unawaited(
        authority
            .callMethod(
              _authorityIface,
              'UnregisterAuthenticationAgent',
              [subject, const DBusString(agentObjectPath)],
            )
            .catchError((_) => DBusMethodSuccessResponse())
            .whenComplete(() {
              if (agentObj != null) {
                unawaited(bus.unregisterObject(agentObj).catchError((_) {}));
              }
            }),
      );
    } else if (bus != null && _agentObj != null) {
      final agentObj = _agentObj!;
      _agentObj = null;
      unawaited(bus.unregisterObject(agentObj).catchError((_) {}));
    }
    super.dispose();
  }
}
