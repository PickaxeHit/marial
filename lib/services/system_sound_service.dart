import 'dart:async';
import 'dart:io';

/// Resolves and plays XDG / FreeDesktop Sound Theme system feedback sounds
/// (e.g. `audio-volume-change`) using `pw-play` (or `paplay` fallback).
class SystemSoundService {
  final Map<String, String?> _resolvedCache = {};
  final Map<String, DateTime> _lastPlayedAt = {};
  final Map<String, (List<String> dirs, List<String> inherits)> _themeIndexCache =
      {};

  String _themeName = 'freedesktop';
  bool _eventSoundsEnabled = true;
  bool _loadedSettings = false;
  String? _playerBin;
  bool _playerChecked = false;

  static String get _homeDir => Platform.environment['HOME'] ?? '/root';

  Future<void> start() async {
    await _loadSettings();
    await _detectPlayer();
  }

  Future<void> _loadSettings() async {
    _loadedSettings = true;
    try {
      final res = await Process.run(
        'gsettings',
        const ['get', 'org.gnome.desktop.sound', 'event-sounds'],
      ).timeout(const Duration(milliseconds: 500));
      if (res.exitCode == 0) {
        final raw = (res.stdout as String).trim().toLowerCase();
        _eventSoundsEnabled = raw != 'false';
      }
    } catch (_) {}

    String? detected;
    try {
      final res = await Process.run(
        'gsettings',
        const ['get', 'org.gnome.desktop.sound', 'theme-name'],
      ).timeout(const Duration(milliseconds: 500));
      if (res.exitCode == 0) {
        final raw = (res.stdout as String).trim();
        if (raw.length >= 2 &&
            ((raw.startsWith("'") && raw.endsWith("'")) ||
                (raw.startsWith('"') && raw.endsWith('"')))) {
          detected = raw.substring(1, raw.length - 1).trim();
        } else if (raw.isNotEmpty) {
          detected = raw;
        }
      }
    } catch (_) {}

    if (detected == null || detected.isEmpty) {
      detected = await _readKdeSoundTheme();
    }

    if (detected != null && detected.isNotEmpty && detected != _themeName) {
      _themeName = detected;
      _resolvedCache.clear();
    }
  }

  Future<String?> _readKdeSoundTheme() async {
    try {
      final f = File('$_homeDir/.config/kdeglobals');
      if (!await f.exists()) return null;
      var inSounds = false;
      for (final raw in await f.readAsLines()) {
        final line = raw.trim();
        if (line.startsWith('[') && line.endsWith(']')) {
          inSounds = line == '[Sounds]';
          continue;
        }
        if (!inSounds) continue;
        if (line.startsWith('Theme=')) {
          return line.substring('Theme='.length).trim();
        }
      }
    } catch (_) {}
    return null;
  }

  Future<String?> _detectPlayer() async {
    if (_playerChecked) return _playerBin;
    _playerChecked = true;
    for (final bin in const ['pw-play', 'paplay']) {
      try {
        final res = await Process.run('which', [bin])
            .timeout(const Duration(milliseconds: 400));
        if (res.exitCode == 0) {
          final out = (res.stdout as String).trim();
          if (out.isNotEmpty) {
            _playerBin = out.split('\n').first.trim();
            return _playerBin;
          }
        }
      } catch (_) {}
    }
    return null;
  }

  List<String> _soundBaseDirs() {
    final dirs = <String>[
      '$_homeDir/.local/share/sounds',
    ];
    final xdgDirs = Platform.environment['XDG_DATA_DIRS'];
    if (xdgDirs != null && xdgDirs.isNotEmpty) {
      for (final d in xdgDirs.split(':')) {
        final trimmed = d.trim();
        if (trimmed.isEmpty) continue;
        final sDir = '$trimmed/sounds';
        if (!dirs.contains(sDir)) dirs.add(sDir);
      }
    }
    for (final fallback in const [
      '/usr/local/share/sounds',
      '/usr/share/sounds',
    ]) {
      if (!dirs.contains(fallback)) dirs.add(fallback);
    }
    return dirs;
  }

  Future<(List<String> dirs, List<String> inherits)> _readThemeIndex(
    String theme,
  ) async {
    final cached = _themeIndexCache[theme];
    if (cached != null) return cached;

    var dirs = const <String>['stereo'];
    var inherits = const <String>[];
    for (final base in _soundBaseDirs()) {
      final idxFile = File('$base/$theme/index.theme');
      if (!await idxFile.exists()) continue;
      try {
        var inHeader = false;
        for (final raw in await idxFile.readAsLines()) {
          final line = raw.trim();
          if (line.isEmpty || line.startsWith('#')) continue;
          if (line.startsWith('[') && line.endsWith(']')) {
            inHeader = line == '[Sound Theme]';
            continue;
          }
          if (!inHeader) continue;
          final eq = line.indexOf('=');
          if (eq <= 0) continue;
          final k = line.substring(0, eq).trim();
          final v = line.substring(eq + 1).trim();
          if (k == 'Directories' && v.isNotEmpty) {
            final parsed = v
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList();
            if (parsed.isNotEmpty) dirs = parsed;
          } else if (k == 'Inherits' && v.isNotEmpty) {
            inherits = v
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList();
          }
        }
        break;
      } catch (_) {}
    }

    final res = (dirs, inherits);
    _themeIndexCache[theme] = res;
    return res;
  }

  Future<String?> _resolveSound(String soundId) async {
    if (!_loadedSettings) {
      await _loadSettings();
    }
    if (_resolvedCache.containsKey(soundId)) {
      return _resolvedCache[soundId];
    }

    final baseDirs = _soundBaseDirs();
    final visited = <String>{};
    final queue = <String>[_themeName, 'freedesktop'];
    const exts = ['.oga', '.ogg', '.wav', '.flac'];

    while (queue.isNotEmpty) {
      final theme = queue.removeAt(0);
      if (!visited.add(theme)) continue;
      final (subDirs, inherits) = await _readThemeIndex(theme);
      // Prefer stereo subdir first per typical desktop profile.
      final orderedSubDirs = [
        if (subDirs.contains('stereo')) 'stereo',
        for (final s in subDirs)
          if (s != 'stereo') s,
      ];

      for (final base in baseDirs) {
        final themeRoot = '$base/$theme';
        for (final sub in orderedSubDirs) {
          final dirPath = '$themeRoot/$sub';
          if (await File('$dirPath/$soundId.disabled').exists()) {
            _resolvedCache[soundId] = null;
            return null;
          }
          for (final ext in exts) {
            final cand = '$dirPath/$soundId$ext';
            if (await File(cand).exists()) {
              _resolvedCache[soundId] = cand;
              return cand;
            }
          }
        }
        // Fallback direct lookup inside themeRoot if index.theme omits subdirs.
        for (final ext in exts) {
          final cand = '$themeRoot/$soundId$ext';
          if (await File(cand).exists()) {
            _resolvedCache[soundId] = cand;
            return cand;
          }
        }
      }

      for (final parent in inherits) {
        if (!visited.contains(parent)) {
          queue.insert(0, parent);
        }
      }
    }

    _resolvedCache[soundId] = null;
    return null;
  }

  Future<void> playVolumeChange() => play(
        'audio-volume-change',
        minInterval: const Duration(milliseconds: 65),
      );

  Future<void> play(
    String soundId, {
    Duration minInterval = const Duration(milliseconds: 110),
  }) async {
    if (!_eventSoundsEnabled) return;
    final now = DateTime.now();
    final last = _lastPlayedAt[soundId];
    if (last != null && now.difference(last) < minInterval) return;
    _lastPlayedAt[soundId] = now;

    final player = await _detectPlayer();
    if (player == null) return;
    final path = await _resolveSound(soundId);
    if (path == null) return;

    try {
      await Process.run(player, [path]).timeout(const Duration(seconds: 2));
    } catch (_) {}
  }
}
