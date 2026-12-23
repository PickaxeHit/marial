import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';

import 'dbus_hub.dart';

/// Parsed `[Desktop Entry]` launch specification for a file manager.
class FileManagerDesktopEntry {
  const FileManagerDesktopEntry({
    required this.desktopId,
    required this.command,
    this.terminal = false,
  });

  final String desktopId;
  final List<String> command;
  final bool terminal;
}

class _FileManager1DbusObject extends DBusObject {
  _FileManager1DbusObject(this._owner)
      : super(DBusObjectPath('/org/freedesktop/FileManager1'));

  final FileManager1Service _owner;

  static const _iface = 'org.freedesktop.FileManager1';

  @override
  List<DBusIntrospectInterface> introspect() {
    return [
      DBusIntrospectInterface(
        _iface,
        methods: [
          DBusIntrospectMethod(
            'ShowFolders',
            args: [
              DBusIntrospectArgument(
                DBusSignature('as'),
                DBusArgumentDirection.in_,
                name: 'URIs',
              ),
              DBusIntrospectArgument(
                DBusSignature('s'),
                DBusArgumentDirection.in_,
                name: 'StartupId',
              ),
            ],
          ),
          DBusIntrospectMethod(
            'ShowItems',
            args: [
              DBusIntrospectArgument(
                DBusSignature('as'),
                DBusArgumentDirection.in_,
                name: 'URIs',
              ),
              DBusIntrospectArgument(
                DBusSignature('s'),
                DBusArgumentDirection.in_,
                name: 'StartupId',
              ),
            ],
          ),
          DBusIntrospectMethod(
            'ShowItemProperties',
            args: [
              DBusIntrospectArgument(
                DBusSignature('as'),
                DBusArgumentDirection.in_,
                name: 'URIs',
              ),
              DBusIntrospectArgument(
                DBusSignature('s'),
                DBusArgumentDirection.in_,
                name: 'StartupId',
              ),
            ],
          ),
        ],
      ),
    ];
  }

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall methodCall) async {
    if (methodCall.interface != null && methodCall.interface != _iface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    if (methodCall.values.length < 2 ||
        methodCall.values[0] is! DBusArray ||
        methodCall.values[1] is! DBusString) {
      return DBusMethodErrorResponse.invalidArgs();
    }

    final uris = [
      for (final item in (methodCall.values[0] as DBusArray).children)
        if (item is DBusString && item.value.isNotEmpty) item.value,
    ];
    final startupId = (methodCall.values[1] as DBusString).value;

    switch (methodCall.name) {
      case 'ShowFolders':
        await _owner.showFolders(uris, startupId: startupId);
        return DBusMethodSuccessResponse();
      case 'ShowItems':
        await _owner.showItems(uris, startupId: startupId);
        return DBusMethodSuccessResponse();
      case 'ShowItemProperties':
        await _owner.showItemProperties(uris, startupId: startupId);
        return DBusMethodSuccessResponse();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}

/// Owns `org.freedesktop.FileManager1` on the session D-Bus and dispatches
/// `ShowFolders`, `ShowItems`, and `ShowItemProperties` requests to the
/// user's configured `inode/directory` default file manager.
///
/// This ensures apps such as Chromium/Chrome ("Show in folder") always follow
/// the file manager chosen in Marial Settings instead of whichever file manager
/// happens to win D-Bus activation for `org.freedesktop.FileManager1`.
class FileManager1Service {
  FileManager1Service();

  static const _busName = 'org.freedesktop.FileManager1';

  DBusClient? _bus;
  _FileManager1DbusObject? _dbusObj;
  bool _disposed = false;

  Future<void> start() async {
    if (_disposed) return;
    try {
      final bus = MarialDbusHub.session;
      _bus = bus;
      final obj = _FileManager1DbusObject(this);
      _dbusObj = obj;
      await bus.registerObject(obj);
      await bus.requestName(
        _busName,
        flags: {DBusRequestNameFlag.replaceExisting},
      );
    } catch (_) {
      // Session D-Bus unavailable in unit tests or headless mode.
    }
  }

  Future<void> showFolders(List<String> uris, {String startupId = ''}) async {
    await _dispatch(uris, selectItems: false, startupId: startupId);
  }

  Future<void> showItems(List<String> uris, {String startupId = ''}) async {
    await _dispatch(uris, selectItems: true, startupId: startupId);
  }

  Future<void> showItemProperties(
    List<String> uris, {
    String startupId = '',
  }) async {
    await _dispatch(uris, selectItems: true, startupId: startupId);
  }

  Future<void> _dispatch(
    List<String> uris, {
    required bool selectItems,
    required String startupId,
  }) async {
    if (uris.isEmpty) return;

    final desktopId = await _queryDefaultFileManager();
    final entry = desktopId != null ? await _loadDesktopEntry(desktopId) : null;

    final env = <String, String>{...Platform.environment};
    if (startupId.isNotEmpty) {
      env['DESKTOP_STARTUP_ID'] = startupId;
    }

    if (entry != null && entry.command.isNotEmpty) {
      final cmd = buildLaunchCommand(
        entry: entry,
        uris: uris,
        selectItems: selectItems,
        isDirectory: (path) => Directory(path).existsSync(),
      );
      if (cmd.isNotEmpty) {
        try {
          await Process.start(
            cmd.first,
            cmd.sublist(1),
            environment: env,
            mode: ProcessStartMode.detached,
          );
          return;
        } catch (e) {
          debugPrint('[FileManager1] Failed to launch ${cmd.first}: $e');
        }
      }
    }

    // Fallback: open parent folders via xdg-open.
    final fallbackDirs = resolveTargetDirectories(
      uris,
      isDirectory: (path) => Directory(path).existsSync(),
    );
    for (final dir in fallbackDirs) {
      try {
        await Process.start(
          'xdg-open',
          [dir],
          environment: env,
          mode: ProcessStartMode.detached,
        );
      } catch (_) {}
    }
  }

  Future<String?> _queryDefaultFileManager() async {
    try {
      final res = await Process.run(
        'xdg-mime',
        const ['query', 'default', 'inode/directory'],
      ).timeout(const Duration(milliseconds: 800));
      if (res.exitCode == 0) {
        final id = (res.stdout as String).trim();
        if (id.isNotEmpty) return id;
      }
    } catch (_) {}
    return null;
  }

  Future<FileManagerDesktopEntry?> _loadDesktopEntry(String desktopId) async {
    final dirs = <String>[];
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      dirs.add('$home/.local/share/applications');
    }
    final dataDirs =
        Platform.environment['XDG_DATA_DIRS'] ?? '/usr/local/share:/usr/share';
    for (final d in dataDirs.split(':')) {
      if (d.isNotEmpty) dirs.add('$d/applications');
    }

    for (final dir in dirs) {
      final file = File('$dir/$desktopId');
      if (!await file.exists()) continue;
      try {
        final content = await file.readAsString();
        final parsed = parseDesktopFile(desktopId, content);
        if (parsed != null) return parsed;
      } catch (_) {}
    }
    return null;
  }

  /// Convert a `file://` URI or raw path into a local filesystem path.
  @visibleForTesting
  static String uriToLocalPath(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('file://')) {
      try {
        return Uri.parse(trimmed).toFilePath();
      } catch (_) {
        return Uri.decodeFull(trimmed.substring('file://'.length));
      }
    }
    return trimmed;
  }

  /// Resolve a list of URIs to deduplicated directory paths.
  /// If a path points to a file (not an existing directory), returns its parent.
  @visibleForTesting
  static List<String> resolveTargetDirectories(
    List<String> uris, {
    required bool Function(String path) isDirectory,
  }) {
    final result = <String>[];
    final seen = <String>{};
    for (final raw in uris) {
      final path = uriToLocalPath(raw);
      if (path.isEmpty) continue;
      final dir = isDirectory(path) ? path : File(path).parent.path;
      if (dir.isNotEmpty && seen.add(dir)) {
        result.add(dir);
      }
    }
    return result;
  }

  /// Parse the `[Desktop Entry]` section of a `.desktop` file for `Exec` and `Terminal`.
  @visibleForTesting
  static FileManagerDesktopEntry? parseDesktopFile(
    String desktopId,
    String content,
  ) {
    var inDesktopEntry = false;
    String? execLine;
    var terminal = false;

    for (final rawLine in content.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      if (line.startsWith('[') && line.endsWith(']')) {
        if (inDesktopEntry) break;
        inDesktopEntry = line == '[Desktop Entry]';
        continue;
      }
      if (!inDesktopEntry) continue;
      if (line.startsWith('Exec=')) {
        execLine = line.substring('Exec='.length).trim();
      } else if (line.startsWith('Terminal=')) {
        terminal = line.substring('Terminal='.length).trim().toLowerCase() ==
            'true';
      }
    }

    if (execLine == null || execLine.isEmpty) return null;
    final command = parseExecLine(execLine);
    if (command.isEmpty) return null;
    return FileManagerDesktopEntry(
      desktopId: desktopId,
      command: command,
      terminal: terminal,
    );
  }

  /// Split a `.desktop` `Exec=` line into argv tokens and strip `%` field codes.
  @visibleForTesting
  static List<String> parseExecLine(String execLine) {
    final tokens = <String>[];
    final buf = StringBuffer();
    String? quote;
    var escaped = false;

    for (var i = 0; i < execLine.length; i++) {
      final ch = execLine[i];
      if (escaped) {
        buf.write(ch);
        escaped = false;
        continue;
      }
      if (ch == '\\' && quote != "'") {
        escaped = true;
        continue;
      }
      if (quote != null) {
        if (ch == quote) {
          quote = null;
        } else {
          buf.write(ch);
        }
        continue;
      }
      if (ch == '"' || ch == "'") {
        quote = ch;
        continue;
      }
      if (ch == ' ' || ch == '\t') {
        if (buf.isNotEmpty) {
          tokens.add(buf.toString());
          buf.clear();
        }
        continue;
      }
      buf.write(ch);
    }
    if (buf.isNotEmpty) tokens.add(buf.toString());

    final cleaned = <String>[];
    for (final token in tokens) {
      if (token.length == 2 && token.startsWith('%')) {
        continue;
      }
      final replaced = token.replaceAll('%%', '%');
      if (replaced.isNotEmpty) cleaned.add(replaced);
    }
    return cleaned;
  }

  /// Build the final command argv to launch [entry] for [uris].
  @visibleForTesting
  static List<String> buildLaunchCommand({
    required FileManagerDesktopEntry entry,
    required List<String> uris,
    required bool selectItems,
    required bool Function(String path) isDirectory,
  }) {
    final idLower = entry.desktopId.toLowerCase();
    final exeLower = entry.command.first.split('/').last.toLowerCase();

    final paths = [
      for (final u in uris)
        if (uriToLocalPath(u).isNotEmpty) uriToLocalPath(u),
    ];
    if (paths.isEmpty) return const [];

    final supportsSelectFlag = idLower.contains('dolphin') ||
        exeLower == 'dolphin' ||
        idLower.contains('nautilus') ||
        idLower.contains('org.gnome.files') ||
        exeLower == 'nautilus';

    if (selectItems && supportsSelectFlag) {
      return [...entry.command, '--select', ...paths];
    }

    final dirs = resolveTargetDirectories(uris, isDirectory: isDirectory);
    if (dirs.isEmpty) return const [];
    return [...entry.command, ...dirs];
  }

  Future<void> dispose() async {
    _disposed = true;
    final bus = _bus;
    final obj = _dbusObj;
    _bus = null;
    _dbusObj = null;
    if (bus != null) {
      try {
        await bus.releaseName(_busName);
      } catch (_) {}
      if (obj != null) {
        try {
          await bus.unregisterObject(obj);
        } catch (_) {}
      }
    }
  }
}
