import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

enum ExternalTileKind { action, toggle }

class ExternalTileSpec {
  const ExternalTileSpec({
    required this.id,
    required this.label,
    this.subtitle,
    required this.iconName,
    required this.kind,
    required this.defaultSpan,
    required this.closePanel,
    required this.exec,
    this.altExec,
    this.statusExec,
  });

  final String id;
  final String label;
  final String? subtitle;
  final String iconName;
  final ExternalTileKind kind;
  final int defaultSpan; // 1 or 2
  final bool closePanel;
  final List<String> exec;
  final List<String>? altExec;
  final List<String>? statusExec;

  IconData get iconData => ExternalTileService.resolveIcon(iconName);

  static ExternalTileSpec? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = raw['id'];
    final label = raw['label'];
    final execRaw = raw['exec'];
    if (id is! String || id.trim().isEmpty) return null;
    if (label is! String || label.trim().isEmpty) return null;
    final exec = _parseCommand(execRaw);
    if (exec == null || exec.isEmpty) return null;

    final subtitle = raw['subtitle'];
    final icon = raw['icon'];
    final kindRaw = raw['kind'];
    final spanRaw = raw['default_span'] ?? raw['span'];
    final closeRaw = raw['close_panel'];
    final altExec = _parseCommand(raw['alt_exec']);
    final statusExec = _parseCommand(raw['status_exec']);

    final kind = (kindRaw is String && kindRaw.toLowerCase() == 'toggle')
        ? ExternalTileKind.toggle
        : ExternalTileKind.action;

    return ExternalTileSpec(
      id: id.trim(),
      label: label.trim(),
      subtitle: (subtitle is String && subtitle.trim().isNotEmpty)
          ? subtitle.trim()
          : null,
      iconName: (icon is String && icon.trim().isNotEmpty)
          ? icon.trim().toLowerCase()
          : 'extension',
      kind: kind,
      defaultSpan: (spanRaw is int && spanRaw == 1) ? 1 : 2,
      closePanel: closeRaw is bool ? closeRaw : (kind == ExternalTileKind.action),
      exec: exec,
      altExec: (altExec != null && altExec.isNotEmpty) ? altExec : null,
      statusExec:
          (statusExec != null && statusExec.isNotEmpty) ? statusExec : null,
    );
  }

  static List<String>? _parseCommand(dynamic raw) {
    if (raw is String && raw.trim().isNotEmpty) {
      return [raw.trim()];
    }
    if (raw is List) {
      final out = <String>[];
      for (final item in raw) {
        if (item is String && item.isNotEmpty) out.add(item);
      }
      return out.isEmpty ? null : out;
    }
    return null;
  }
}

class ExternalTileService {
  List<Directory> get _searchDirs {
    final home = Platform.environment['HOME'] ?? '/tmp';
    final candidates = <String>[];

    // Prefer paths relative to the running executable so portable bundles
    // (e.g. /opt/marial/tiles) and prefix installs (<prefix>/share/marial/tiles)
    // work without hardcoded system paths.
    try {
      final exeDir = File(Platform.resolvedExecutable).parent;
      final prefixShare = Directory('${exeDir.parent.path}/share/marial/tiles').path;
      candidates.add(prefixShare);
      candidates.add('${exeDir.path}/data/tiles');
      candidates.add('${exeDir.path}/tiles');
    } catch (_) {}

    candidates.add('/usr/share/marial/tiles');
    candidates.add('$home/.config/marial/tiles');

    final seen = <String>{};
    final dirs = <Directory>[];
    for (final raw in candidates) {
      final norm = Directory(raw).absolute.uri.toFilePath();
      if (seen.add(norm)) {
        dirs.add(Directory(raw));
      }
    }
    return dirs;
  }

  List<ExternalTileSpec> loadAll() {
    final byId = <String, ExternalTileSpec>{};
    for (final dir in _searchDirs) {
      if (!dir.existsSync()) continue;
      final files = dir
          .listSync(followLinks: true)
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      for (final file in files) {
        try {
          final decoded = jsonDecode(file.readAsStringSync());
          final spec = ExternalTileSpec.fromJson(decoded);
          if (spec != null) {
            byId[spec.id] = spec;
          }
        } catch (_) {}
      }
    }
    return byId.values.toList(growable: false);
  }

  Future<bool> checkToggleStatus(ExternalTileSpec spec) async {
    final cmd = spec.statusExec;
    if (cmd == null || cmd.isEmpty) return false;
    try {
      final exe = _resolveExecutable(cmd.first);
      final res = await Process.run(exe, cmd.sublist(1));
      return res.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<void> launchCommand(List<String> cmd) async {
    if (cmd.isEmpty) return;
    try {
      final exe = _resolveExecutable(cmd.first);
      await Process.start(
        exe,
        cmd.sublist(1),
        mode: ProcessStartMode.detached,
      );
    } catch (_) {}
  }

  String _resolveExecutable(String bin) {
    if (bin.contains('/')) return bin;
    try {
      final siblingDir = File(Platform.resolvedExecutable).parent.path;
      final candidate = File('$siblingDir/$bin');
      if (candidate.existsSync()) return candidate.path;
    } catch (_) {}
    return bin;
  }

  static IconData resolveIcon(String name) {
    return switch (name) {
      'screenshot' || 'crop' || 'capture' => Icons.screenshot_monitor_rounded,
      'camera' || 'photo' => Icons.photo_camera_rounded,
      'screen_record' || 'record' || 'videocam' => Icons.videocam_rounded,
      'colorize' || 'eyedropper' || 'picker' => Icons.colorize_rounded,
      'qr_code' || 'qr' || 'scanner' => Icons.qr_code_scanner_rounded,
      'folder' || 'files' => Icons.folder_rounded,
      'terminal' || 'console' => Icons.terminal_rounded,
      'coffee' || 'caffeine' || 'awake' => Icons.coffee_rounded,
      'lock' => Icons.lock_rounded,
      'bolt' || 'flash' => Icons.bolt_rounded,
      'tune' || 'settings' => Icons.tune_rounded,
      'apps' || 'widgets' => Icons.widgets_rounded,
      'mic' || 'microphone' => Icons.mic_rounded,
      'cast' || 'screen_share' => Icons.cast_rounded,
      'vpn' || 'shield' => Icons.vpn_key_rounded,
      'flashlight' => Icons.flashlight_on_rounded,
      'timer' || 'alarm' => Icons.timer_rounded,
      'note' || 'edit' => Icons.edit_note_rounded,
      _ => Icons.extension_rounded,
    };
  }
}
