import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';

import 'appearance_service.dart';
import 'dbus_hub.dart';
import 'lock_profile_service.dart';

class GreeterUser {
  const GreeterUser({
    required this.username,
    required this.displayName,
    required this.homeDir,
    this.avatarPath = '',
    this.appearance,
  });

  final String username;
  final String displayName;
  final String homeDir;
  final String avatarPath;
  final AppearanceConfig? appearance;

  String get effectiveName {
    final trimmed = displayName.trim();
    return trimmed.isNotEmpty ? trimmed : username;
  }

  String get initial {
    final name = effectiveName;
    if (name.isEmpty) return '?';
    return String.fromCharCode(name.runes.first).toUpperCase();
  }
}

class GreeterSession {
  const GreeterSession({
    required this.id,
    required this.name,
    required this.exec,
    required this.cmd,
    required this.isWayland,
    this.desktopNames = const [],
  });

  final String id;
  final String name;
  final String exec;
  final List<String> cmd;
  final bool isWayland;
  final List<String> desktopNames;

  List<String> buildEnv() {
    final env = <String>[
      'XDG_SESSION_TYPE=${isWayland ? 'wayland' : 'x11'}',
    ];
    if (desktopNames.isNotEmpty) {
      env.add('XDG_CURRENT_DESKTOP=${desktopNames.join(':')}');
      env.add('XDG_SESSION_DESKTOP=${desktopNames.first}');
    }
    return env;
  }
}

class GreeterSystemStatus {
  const GreeterSystemStatus({
    this.batteryPercent = 100,
    this.batteryCharging = false,
    this.hasBattery = false,
    this.networkConnected = false,
  });

  final int batteryPercent;
  final bool batteryCharging;
  final bool hasBattery;
  final bool networkConnected;
}

class GreeterSavedState {
  const GreeterSavedState({
    this.lastUsername = '',
    this.lastSessionId = '',
  });

  final String lastUsername;
  final String lastSessionId;
}

/// Discovers local login users, Wayland/X11 desktop sessions, lightweight
/// sysfs battery/network status, and login1 power actions for `marial --greeter`.
class GreeterDiscoveryService {
  static const List<String> _nologinShells = [
    '/nologin',
    '/false',
    '/sync',
    '/halt',
    '/shutdown',
  ];

  static String get _statePath {
    final xdgState = Platform.environment['XDG_STATE_HOME']?.trim();
    if (xdgState != null && xdgState.isNotEmpty) {
      return '$xdgState/marial/greeter_state.json';
    }
    final home = Platform.environment['HOME']?.trim() ?? '/tmp';
    return '$home/.local/state/marial/greeter_state.json';
  }

  Future<GreeterSavedState> loadSavedState() async {
    try {
      final f = File(_statePath);
      if (await f.exists()) {
        final decoded = jsonDecode(await f.readAsString());
        if (decoded is Map<String, dynamic>) {
          return GreeterSavedState(
            lastUsername: decoded['lastUsername'] as String? ?? '',
            lastSessionId: decoded['lastSessionId'] as String? ?? '',
          );
        }
      }
    } catch (_) {}
    return const GreeterSavedState();
  }

  Future<void> saveState({
    required String username,
    required String sessionId,
  }) async {
    try {
      final f = File(_statePath);
      await f.parent.create(recursive: true);
      await f.writeAsString(jsonEncode({
        'lastUsername': username,
        'lastSessionId': sessionId,
      }));
    } catch (_) {}
  }

  Future<List<GreeterUser>> discoverUsers() async {
    final users = <GreeterUser>[];
    try {
      final lines = await File('/etc/passwd').readAsLines();
      for (final raw in lines) {
        final line = raw.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        final parts = line.split(':');
        if (parts.length < 7) continue;
        final username = parts[0].trim();
        final uid = int.tryParse(parts[2]) ?? -1;
        final gecos = parts[4].trim();
        final homeDir = parts[5].trim();
        final shell = parts[6].trim();
        if (username.isEmpty || uid < 1000 || uid >= 65534) continue;
        if (_nologinShells.any((s) => shell.endsWith(s))) continue;

        final gecosName = gecos.split(',').first.trim();
        var displayName = gecosName.isNotEmpty ? gecosName : username;
        var avatarPath = '';
        AppearanceConfig? appearance;

        // Best-effort read of user's Marial profile & appearance when readable.
        try {
          final lockFile = File('$homeDir/.config/marial/lock_profile.json');
          if (await lockFile.exists()) {
            final decoded = jsonDecode(await lockFile.readAsString());
            if (decoded is Map<String, dynamic>) {
              final cfg = LockProfileConfig.fromJson(decoded);
              if (cfg.displayName.trim().isNotEmpty) {
                displayName = cfg.displayName.trim();
              }
              if (cfg.hasAvatar) {
                avatarPath = cfg.avatarPath.trim();
              }
            }
          }
        } catch (_) {}

        if (avatarPath.isEmpty) {
          for (final candidate in [
            '$homeDir/.face',
            '$homeDir/.face.icon',
            '/var/lib/AccountsService/icons/$username',
          ]) {
            try {
              if (await File(candidate).exists()) {
                avatarPath = candidate;
                break;
              }
            } catch (_) {}
          }
        }

        try {
          final appFile = File('$homeDir/.config/marial/appearance.json');
          if (await appFile.exists()) {
            final decoded = jsonDecode(await appFile.readAsString());
            if (decoded is Map<String, dynamic>) {
              appearance = AppearanceConfig.fromJson(decoded);
            }
          }
        } catch (_) {}

        users.add(GreeterUser(
          username: username,
          displayName: displayName,
          homeDir: homeDir,
          avatarPath: avatarPath,
          appearance: appearance,
        ));
      }
    } catch (_) {}

    users.sort((a, b) => a.username.compareTo(b.username));
    return users;
  }

  Future<List<GreeterSession>> discoverSessions() async {
    final sessions = <GreeterSession>[];
    final seenIds = <String>{};

    Future<void> scanDir(String dirPath, {required bool isWayland}) async {
      final dir = Directory(dirPath);
      if (!await dir.exists()) return;
      try {
        final entries = await dir.list(followLinks: true).toList();
        entries.sort((a, b) => a.path.compareTo(b.path));
        for (final entity in entries) {
          if (entity is! File || !entity.path.endsWith('.desktop')) continue;
          final parsed = await _parseDesktopSession(
            entity,
            isWayland: isWayland,
          );
          if (parsed != null && seenIds.add(parsed.id)) {
            sessions.add(parsed);
          }
        }
      } catch (_) {}
    }

    await scanDir('/usr/share/wayland-sessions', isWayland: true);
    await scanDir('/usr/local/share/wayland-sessions', isWayland: true);
    await scanDir('/usr/share/xsessions', isWayland: false);
    await scanDir('/usr/local/share/xsessions', isWayland: false);

    // Prefer Niri first among Wayland sessions if present, then alphabetical.
    sessions.sort((a, b) {
      if (a.isWayland != b.isWayland) return a.isWayland ? -1 : 1;
      final aNiri = a.id.toLowerCase().contains('niri');
      final bNiri = b.id.toLowerCase().contains('niri');
      if (aNiri != bNiri) return aNiri ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return sessions;
  }

  Future<GreeterSession?> _parseDesktopSession(
    File file, {
    required bool isWayland,
  }) async {
    try {
      final lines = await file.readAsLines();
      var inEntry = false;
      final kv = <String, String>{};
      for (final raw in lines) {
        final line = raw.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        if (line.startsWith('[') && line.endsWith(']')) {
          inEntry = line == '[Desktop Entry]';
          continue;
        }
        if (!inEntry) continue;
        final eq = line.indexOf('=');
        if (eq <= 0) continue;
        final k = line.substring(0, eq).trim();
        final v = line.substring(eq + 1).trim();
        kv.putIfAbsent(k, () => v);
      }

      if (kv['Hidden']?.toLowerCase() == 'true' ||
          kv['NoDisplay']?.toLowerCase() == 'true') {
        return null;
      }

      final name = kv['Name'] ?? '';
      final exec = kv['Exec'] ?? '';
      if (name.isEmpty || exec.isEmpty) return null;

      final cmd = splitExecCommand(exec);
      if (cmd.isEmpty) return null;

      final desktopNamesRaw = kv['DesktopNames'] ?? '';
      final desktopNames = desktopNamesRaw
          .split(';')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      final baseName = file.uri.pathSegments.last;
      final id = '${isWayland ? 'wayland' : 'x11'}:$baseName';

      return GreeterSession(
        id: id,
        name: name,
        exec: exec,
        cmd: cmd,
        isWayland: isWayland,
        desktopNames: desktopNames,
      );
    } catch (_) {
      return null;
    }
  }

  /// Splits a `.desktop` Exec string into argv tokens respecting quotes.
  static List<String> splitExecCommand(String exec) {
    final result = <String>[];
    final current = StringBuffer();
    var inSingle = false;
    var inDouble = false;
    var escape = false;

    for (var i = 0; i < exec.length; i++) {
      final ch = exec[i];
      if (escape) {
        current.write(ch);
        escape = false;
        continue;
      }
      if (ch == '\\' && !inSingle) {
        escape = true;
        continue;
      }
      if (ch == "'" && !inDouble) {
        inSingle = !inSingle;
        continue;
      }
      if (ch == '"' && !inSingle) {
        inDouble = !inDouble;
        continue;
      }
      if ((ch == ' ' || ch == '\t') && !inSingle && !inDouble) {
        if (current.isNotEmpty) {
          final token = current.toString();
          if (!_isDesktopFieldCode(token)) result.add(token);
          current.clear();
        }
        continue;
      }
      current.write(ch);
    }
    if (current.isNotEmpty) {
      final token = current.toString();
      if (!_isDesktopFieldCode(token)) result.add(token);
    }
    return result;
  }

  static bool _isDesktopFieldCode(String token) {
    return token.length == 2 &&
        token.startsWith('%') &&
        'fFuUdDnNickvm'.contains(token[1]);
  }

  /// Lightweight sysfs reader for battery & network status (zero D-Bus overhead).
  Future<GreeterSystemStatus> readSystemStatus() async {
    var hasBattery = false;
    var batteryPercent = 100;
    var batteryCharging = false;

    try {
      final psDir = Directory('/sys/class/power_supply');
      if (await psDir.exists()) {
        await for (final entity in psDir.list(followLinks: true)) {
          final typeFile = File('${entity.path}/type');
          if (!await typeFile.exists()) continue;
          final type = (await typeFile.readAsString()).trim().toLowerCase();
          if (type != 'battery') continue;

          final capFile = File('${entity.path}/capacity');
          if (!await capFile.exists()) continue;
          final cap = int.tryParse((await capFile.readAsString()).trim());
          if (cap == null) continue;

          hasBattery = true;
          batteryPercent = cap.clamp(0, 100);

          final statusFile = File('${entity.path}/status');
          if (await statusFile.exists()) {
            final st = (await statusFile.readAsString()).trim().toLowerCase();
            batteryCharging = st == 'charging' || st == 'full';
          }
          break;
        }
      }
    } catch (_) {}

    var networkConnected = false;
    try {
      final netDir = Directory('/sys/class/net');
      if (await netDir.exists()) {
        await for (final entity in netDir.list(followLinks: true)) {
          final iface = entity.uri.pathSegments
              .where((s) => s.isNotEmpty)
              .last;
          if (iface == 'lo' || iface.startsWith('docker') || iface.startsWith('veth')) {
            continue;
          }
          final stateFile = File('${entity.path}/operstate');
          if (!await stateFile.exists()) continue;
          final state = (await stateFile.readAsString()).trim().toLowerCase();
          if (state == 'up') {
            networkConnected = true;
            break;
          }
        }
      }
    } catch (_) {}

    return GreeterSystemStatus(
      batteryPercent: batteryPercent,
      batteryCharging: batteryCharging,
      hasBattery: hasBattery,
      networkConnected: networkConnected,
    );
  }

  /// Loads optional system-wide greeter appearance config from `/etc/marial/appearance.json`.
  Future<AppearanceConfig?> loadSystemAppearance() async {
    try {
      final f = File('/etc/marial/appearance.json');
      if (await f.exists()) {
        final decoded = jsonDecode(await f.readAsString());
        if (decoded is Map<String, dynamic>) {
          return AppearanceConfig.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Invokes `org.freedesktop.login1.Manager` (elogind / systemd-logind)
  /// power actions, falling back to `loginctl`.
  Future<bool> performPowerAction(String action) async {
    final method = switch (action) {
      'suspend' => 'Suspend',
      'reboot' => 'Reboot',
      'poweroff' => 'PowerOff',
      _ => null,
    };
    if (method == null) return false;

    try {
      final bus = MarialDbusHub.system;
      final obj = DBusRemoteObject(
        bus,
        name: 'org.freedesktop.login1',
        path: DBusObjectPath('/org/freedesktop/login1'),
      );
      await obj
          .callMethod(
            'org.freedesktop.login1.Manager',
            method,
            const [DBusBoolean(false)],
          )
          .timeout(const Duration(seconds: 3));
      return true;
    } catch (_) {
      try {
        final res = await Process.run('loginctl', [action])
            .timeout(const Duration(seconds: 3));
        return res.exitCode == 0;
      } catch (_) {
        return false;
      }
    }
  }
}
