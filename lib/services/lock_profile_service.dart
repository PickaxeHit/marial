import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';

import 'dbus_hub.dart';

class LockProfileConfig {
  const LockProfileConfig({
    this.requirePassword = true,
    this.displayName = '',
    this.avatarPath = '',
  });

  final bool requirePassword;
  final String displayName;
  final String avatarPath;

  bool get hasAvatar =>
      avatarPath.trim().isNotEmpty && File(avatarPath.trim()).existsSync();

  String effectiveNameFor(String username) {
    final trimmed = displayName.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return username.trim().isNotEmpty ? username.trim() : 'User';
  }

  /// Returns the first visible character (uppercased for ASCII letters) of
  /// [displayName] when set, otherwise [username].
  String placeholderInitialFor(String username) {
    final name = effectiveNameFor(username);
    if (name.isEmpty) return '?';
    final first = String.fromCharCode(name.runes.first);
    return first.toUpperCase();
  }

  LockProfileConfig copyWith({
    bool? requirePassword,
    String? displayName,
    String? avatarPath,
  }) {
    return LockProfileConfig(
      requirePassword: requirePassword ?? this.requirePassword,
      displayName: displayName ?? this.displayName,
      avatarPath: avatarPath ?? this.avatarPath,
    );
  }

  Map<String, dynamic> toJson() => {
        'requirePassword': requirePassword,
        'displayName': displayName,
        'avatarPath': avatarPath,
      };

  static LockProfileConfig fromJson(Map<String, dynamic> map) =>
      LockProfileConfig(
        requirePassword: map['requirePassword'] as bool? ?? true,
        displayName: map['displayName'] as String? ?? '',
        avatarPath: map['avatarPath'] as String? ?? '',
      );
}

/// Manages lock screen authentication settings, user display name & avatar,
/// real PAM/unix_chkpwd password verification, and Display Manager user switching.
class LockProfileService extends ChangeNotifier {
  LockProfileService({String? configPath}) : _overridePath = configPath {
    _username = _detectUsername();
  }

  final String? _overridePath;
  LockProfileConfig _config = const LockProfileConfig();
  late String _username;
  bool _loaded = false;
  bool _disposed = false;

  LockProfileConfig get config => _config;
  String get username => _username;
  bool get loaded => _loaded;
  String get effectiveName => _config.effectiveNameFor(_username);
  String get placeholderInitial => _config.placeholderInitialFor(_username);

  String get _configPath {
    if (_overridePath != null) return _overridePath;
    final home = Platform.environment['HOME'] ?? '/tmp';
    return '$home/.config/marial/lock_profile.json';
  }

  static String _detectUsername() {
    final envUser = Platform.environment['USER']?.trim();
    if (envUser != null && envUser.isNotEmpty) return envUser;
    final envLog = Platform.environment['LOGNAME']?.trim();
    if (envLog != null && envLog.isNotEmpty) return envLog;
    try {
      final res = Process.runSync('whoami', const []);
      if (res.exitCode == 0) {
        final name = '${res.stdout}'.trim();
        if (name.isNotEmpty) return name;
      }
    } catch (_) {}
    return 'user';
  }

  Future<void> load() async {
    try {
      final file = File(_configPath);
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map<String, dynamic>) {
          _config = LockProfileConfig.fromJson(decoded);
        }
      }
    } catch (_) {
      // Keep default config on failure.
    }
    _loaded = true;
    if (!_disposed) notifyListeners();
  }

  Future<void> _save() async {
    try {
      final file = File(_configPath);
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(_config.toJson()));
    } catch (_) {
      // Best-effort persistence.
    }
  }

  Future<void> applyConfig(
    LockProfileConfig next, {
    bool persist = true,
  }) async {
    final changed = jsonEncode(next.toJson()) != jsonEncode(_config.toJson());
    _config = next;
    if (persist) {
      await _save();
    }
    if (changed && !_disposed) {
      notifyListeners();
    }
  }

  Future<void> setRequirePassword(bool value) async {
    await applyConfig(_config.copyWith(requirePassword: value));
  }

  Future<void> setDisplayName(String value) async {
    await applyConfig(_config.copyWith(displayName: value.trim()));
  }

  Future<bool> setAvatarPath(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      await applyConfig(_config.copyWith(avatarPath: ''));
      return true;
    }
    final file = File(trimmed);
    if (!await file.exists()) {
      return false;
    }
    await applyConfig(_config.copyWith(avatarPath: trimmed));
    return true;
  }

  /// Verifies the user's Linux account password using the standard SUID helper
  /// `unix_chkpwd` (same backend used by `pam_unix.so`). Never logs passwords.
  Future<bool> verifyPassword(String password) async {
    final helperPaths = const ['/sbin/unix_chkpwd', '/usr/sbin/unix_chkpwd'];
    String? helper;
    for (final p in helperPaths) {
      if (await File(p).exists()) {
        helper = p;
        break;
      }
    }
    if (helper == null) return false;

    try {
      final proc = await Process.start(helper, [_username, 'nullok']);
      proc.stdin.add(utf8.encode(password));
      proc.stdin.add(const [0]);
      await proc.stdin.flush();
      await proc.stdin.close();
      final code = await proc.exitCode.timeout(
        const Duration(seconds: 5),
        onTimeout: () {
          proc.kill();
          return -1;
        },
      );
      return code == 0;
    } catch (_) {
      return false;
    }
  }

  /// Starts a Polkit-authenticated password change session.
  ///
  /// Pops the Polkit dialog FIRST via `pkexec`; once authorized, the helper
  /// prints `READY` and waits on `chpasswd` stdin so the caller can show the
  /// new-password dialog and commit without triggering a second Polkit prompt.
  Future<PolkitPasswordSession?> beginPasswordChangeWithPolkit() async {
    try {
      final proc = await Process.start(
        'pkexec',
        const ['sh', '-c', 'echo READY; exec /usr/bin/chpasswd'],
      );
      final readyCompleter = Completer<bool>();
      final sub = proc.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
        if (line.trim() == 'READY' && !readyCompleter.isCompleted) {
          readyCompleter.complete(true);
        }
      });
      final exitBeforeReady = proc.exitCode.then((_) {
        if (!readyCompleter.isCompleted) readyCompleter.complete(false);
      });
      unawaited(exitBeforeReady);

      final ok = await readyCompleter.future.timeout(
        const Duration(seconds: 90),
        onTimeout: () {
          proc.kill();
          return false;
        },
      );
      await sub.cancel();
      if (!ok) {
        try {
          proc.kill();
        } catch (_) {}
        return null;
      }
      return PolkitPasswordSession._(proc, _username);
    } catch (_) {
      return null;
    }
  }

  /// Switches back to the Display Manager greeter (e.g. SDDM) so another user
  /// can sign in without terminating the current session.
  Future<bool> switchToDisplayManager() async {
    final seatPath = Platform.environment['XDG_SEAT_PATH']?.trim();
    final objectPath = (seatPath != null && seatPath.isNotEmpty)
        ? seatPath
        : '/org/freedesktop/DisplayManager/Seat0';

    try {
      final bus = MarialDbusHub.system;
      final seat = DBusRemoteObject(
        bus,
        name: 'org.freedesktop.DisplayManager',
        path: DBusObjectPath(objectPath),
      );
      await seat
          .callMethod(
            'org.freedesktop.DisplayManager.Seat',
            'SwitchToGreeter',
            const [],
          )
          .timeout(const Duration(seconds: 3));
      return true;
    } catch (_) {
      // Fallback to dm-tool if present.
      try {
        final res = await Process.run('dm-tool', const ['switch-to-greeter'])
            .timeout(const Duration(seconds: 3));
        return res.exitCode == 0;
      } catch (_) {
        return false;
      }
    }
  }

  /// Discovers local images that can be picked as user avatar.
  static Future<List<String>> discoverAvatarImages() async {
    final home = Platform.environment['HOME'] ?? '';
    if (home.isEmpty) return const [];
    const exts = {'.png', '.jpg', '.jpeg', '.webp'};
    final found = <String>[];
    final seen = <String>{};

    bool isImg(String p) {
      final lower = p.toLowerCase();
      for (final e in exts) {
        if (lower.endsWith(e)) return true;
      }
      return false;
    }

    for (final direct in ['$home/.face', '$home/.face.icon']) {
      final f = File(direct);
      if (await f.exists() && seen.add(f.path)) {
        found.add(f.path);
      }
    }

    for (final dirPath in [
      '$home/.local/share/avatars',
      '$home/Pictures/Avatars',
      '$home/Pictures',
      '$home/Downloads',
    ]) {
      final dir = Directory(dirPath);
      if (!await dir.exists()) continue;
      try {
        final entries = await dir.list(followLinks: true).toList();
        entries.sort((a, b) => a.path.compareTo(b.path));
        for (final entity in entries) {
          if (entity is File && isImg(entity.path) && seen.add(entity.path)) {
            found.add(entity.path);
            if (found.length >= 24) return found;
          }
        }
      } catch (_) {}
    }
    return found;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Active Polkit-authorized `chpasswd` handle waiting for the user's new
/// password over stdin.
class PolkitPasswordSession {
  PolkitPasswordSession._(this._proc, this._username);

  final Process _proc;
  final String _username;
  bool _closed = false;

  Future<bool> commit(String newPassword) async {
    if (_closed || newPassword.isEmpty || newPassword.contains('\n')) {
      await cancel();
      return false;
    }
    _closed = true;
    try {
      _proc.stdin.add(utf8.encode('$_username:$newPassword\n'));
      await _proc.stdin.flush();
      await _proc.stdin.close();
      final code = await _proc.exitCode.timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          _proc.kill();
          return -1;
        },
      );
      return code == 0;
    } catch (_) {
      try {
        _proc.kill();
      } catch (_) {}
      return false;
    }
  }

  Future<void> cancel() async {
    if (_closed) return;
    _closed = true;
    try {
      await _proc.stdin.close();
    } catch (_) {}
    try {
      _proc.kill();
    } catch (_) {}
  }
}
