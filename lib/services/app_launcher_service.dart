import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Locale;
import 'package:flutter_svg/flutter_svg.dart';
import '../l10n/l10n.dart';

enum AppCategory {
  recent('最近'),
  all('全部'),
  office('办公'),
  game('游戏'),
  network('网络'),
  audiovideo('影音'),
  graphics('图像'),
  development('开发'),
  education('教育'),
  science('科学'),
  healthFitness('健康'),
  android('Android'),
  settings('设置'),
  system('系统'),
  utility('工具');

  const AppCategory(this.label);
  final String label;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
        AppCategory.recent => l10n.launcherCategoryRecent,
        AppCategory.all => l10n.launcherCategoryAll,
        AppCategory.office => l10n.launcherCategoryOffice,
        AppCategory.game => l10n.launcherCategoryGame,
        AppCategory.network => l10n.launcherCategoryNetwork,
        AppCategory.audiovideo => l10n.launcherCategoryAudioVideo,
        AppCategory.graphics => l10n.launcherCategoryGraphics,
        AppCategory.development => l10n.launcherCategoryDevelopment,
        AppCategory.education => l10n.launcherCategoryEducation,
        AppCategory.science => l10n.launcherCategoryScience,
        AppCategory.healthFitness => l10n.launcherCategoryHealth,
        AppCategory.android => l10n.launcherCategoryAndroid,
        AppCategory.settings => l10n.launcherCategorySettings,
        AppCategory.system => l10n.launcherCategorySystem,
        AppCategory.utility => l10n.launcherCategoryUtility,
      };
}

class DesktopAppEntry {
  const DesktopAppEntry({
    required this.id,
    required this.name,
    required this.englishName,
    required this.exec,
    required this.categories,
    required this.sectionLetter,
    this.iconName = '',
    this.iconPath,
    this.svgBytes,
    this.svgPicture,
    this.genericName = '',
    this.terminal = false,
  });

  final String id;
  final String name;
  final String englishName;
  final String exec;
  final Set<AppCategory> categories;
  final String sectionLetter;
  final String iconName;
  final String? iconPath;
  final Uint8List? svgBytes;
  final PictureInfo? svgPicture;
  final String genericName;
  final bool terminal;

  bool get isSvgIcon =>
      svgBytes != null ||
      (iconPath != null && iconPath!.toLowerCase().endsWith('.svg'));
}

class AppLauncherService {
  final Map<String, String?> _iconCache = {};
  final List<String> _recentIds = [];

  List<String> get recentIds => List.unmodifiable(_recentIds);

  static String get _homeDir => Platform.environment['HOME'] ?? '/root';

  static String get _recentFilePath =>
      '$_homeDir/.local/state/marial/launcher_recent.json';

  List<String> get applicationDirs {
    final dirs = <String>[
      '$_homeDir/.local/share/applications',
      '$_homeDir/.local/share/flatpak/exports/share/applications',
      '/usr/local/share/applications',
      '/usr/share/applications',
      '/var/lib/flatpak/exports/share/applications',
    ];
    final xdgDirs = Platform.environment['XDG_DATA_DIRS'];
    if (xdgDirs != null && xdgDirs.isNotEmpty) {
      for (final d in xdgDirs.split(':')) {
        if (d.trim().isEmpty) continue;
        final appDir = '${d.trim()}/applications';
        if (!dirs.contains(appDir)) dirs.add(appDir);
      }
    }
    return dirs;
  }

  void clearIconCache() => _iconCache.clear();

  Future<Map<String, int>> snapshotDirMtimes() async {
    final result = <String, int>{};
    for (final dirPath in applicationDirs) {
      try {
        final stat = await Directory(dirPath).stat();
        result[dirPath] = stat.type == FileSystemEntityType.directory
            ? stat.modified.millisecondsSinceEpoch
            : -1;
      } catch (_) {
        result[dirPath] = -1;
      }
    }
    return result;
  }

  Future<void> loadRecent() async {
    try {
      final file = File(_recentFilePath);
      if (!await file.exists()) return;
      final raw = jsonDecode(await file.readAsString());
      if (raw is List) {
        _recentIds
          ..clear()
          ..addAll(raw.whereType<String>());
      }
    } catch (_) {}
  }

  Future<void> _saveRecent() async {
    try {
      final file = File(_recentFilePath);
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(_recentIds));
    } catch (_) {}
  }

  Future<List<DesktopAppEntry>> loadApps({
    bool darkTheme = true,
    bool clearIconCache = false,
  }) async {
    if (clearIconCache) {
      _iconCache.clear();
    }
    await loadRecent();

    final dirs = applicationDirs;

    final seenIds = <String>{};
    final entries = <DesktopAppEntry>[];
    final locale = MarialL10n.currentLocale;

    for (final dirPath in dirs) {
      final dir = Directory(dirPath);
      if (!await dir.exists()) continue;
      List<FileSystemEntity> files;
      try {
        files = await dir.list(followLinks: true).toList();
      } catch (_) {
        continue;
      }
      for (final entity in files) {
        if (entity is! File || !entity.path.endsWith('.desktop')) continue;
        final id = entity.uri.pathSegments.last;
        if (!seenIds.add(id)) continue;

        final parsed = await _parseDesktopFile(
          entity,
          id: id,
          locale: locale,
          darkTheme: darkTheme,
        );
        if (parsed != null) {
          entries.add(parsed);
        }
      }
    }

    entries.sort((a, b) {
      final aHash = a.sectionLetter == '#';
      final bHash = b.sectionLetter == '#';
      if (aHash != bHash) return aHash ? 1 : -1;
      final letterCmp = a.sectionLetter.compareTo(b.sectionLetter);
      if (letterCmp != 0) return letterCmp;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return entries;
  }

  Future<DesktopAppEntry?> _parseDesktopFile(
    File file, {
    required String id,
    required Locale locale,
    required bool darkTheme,
  }) async {
    String content;
    try {
      content = await file.readAsString();
    } catch (_) {
      return null;
    }

    bool inDesktopEntry = false;
    final kv = <String, String>{};
    for (final rawLine in content.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      if (line.startsWith('[') && line.endsWith(']')) {
        inDesktopEntry = line == '[Desktop Entry]';
        continue;
      }
      if (!inDesktopEntry) continue;
      final eq = line.indexOf('=');
      if (eq <= 0) continue;
      final key = line.substring(0, eq).trim();
      final value = line.substring(eq + 1).trim();
      kv.putIfAbsent(key, () => value);
    }

    if (kv['Type'] != 'Application') return null;
    if ((kv['NoDisplay'] ?? '').toLowerCase() == 'true') return null;
    if ((kv['Hidden'] ?? '').toLowerCase() == 'true') return null;

    final exec = kv['Exec'] ?? '';
    final englishName = kv['Name'] ?? '';
    if (exec.isEmpty || englishName.isEmpty) return null;

    final localizedName = MarialL10n.pickDesktopLocalized(kv, 'Name', locale);
    final genericName =
        MarialL10n.pickDesktopLocalized(kv, 'GenericName', locale);
    final iconName = kv['Icon'] ?? '';
    final terminal = (kv['Terminal'] ?? '').toLowerCase() == 'true';
    final categories = _mapCategories(kv['Categories'] ?? '');
    final iconPath = await _resolveIconPath(iconName, darkTheme: darkTheme);
    Uint8List? svgBytes;
    PictureInfo? svgPicture;
    if (iconPath != null && iconPath.toLowerCase().endsWith('.svg')) {
      try {
        svgBytes = await File(iconPath).readAsBytes();
        svgPicture = await vg.loadPicture(SvgBytesLoader(svgBytes), null);
      } catch (_) {}
    }
    final sectionLetter = _computeSectionLetter(localizedName, englishName);

    return DesktopAppEntry(
      id: id,
      name: localizedName,
      englishName: englishName,
      exec: exec,
      categories: categories,
      sectionLetter: sectionLetter,
      iconName: iconName,
      iconPath: iconPath,
      svgBytes: svgBytes,
      svgPicture: svgPicture,
      genericName: genericName,
      terminal: terminal,
    );
  }

  static Set<AppCategory> _mapCategories(String raw) {
    final tokens = raw
        .split(';')
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet();
    final mapped = <AppCategory>{};

    if (tokens.contains('office') ||
        tokens.contains('wordprocessor') ||
        tokens.contains('spreadsheet') ||
        tokens.contains('presentation') ||
        tokens.contains('calendar')) {
      mapped.add(AppCategory.office);
    }
    if (tokens.contains('game') || tokens.contains('arcade')) {
      mapped.add(AppCategory.game);
    }
    if (tokens.contains('network') ||
        tokens.contains('webbrowser') ||
        tokens.contains('email') ||
        tokens.contains('instantmessaging') ||
        tokens.contains('chat')) {
      mapped.add(AppCategory.network);
    }
    if (tokens.contains('audiovideo') ||
        tokens.contains('audio') ||
        tokens.contains('video') ||
        tokens.contains('player') ||
        tokens.contains('music')) {
      mapped.add(AppCategory.audiovideo);
    }
    if (tokens.contains('graphics') ||
        tokens.contains('2dgraphics') ||
        tokens.contains('3dgraphics') ||
        tokens.contains('photography')) {
      mapped.add(AppCategory.graphics);
    }
    if (tokens.contains('development') ||
        tokens.contains('ide') ||
        tokens.contains('texteditor')) {
      mapped.add(AppCategory.development);
    }
    if (tokens.contains('education')) {
      mapped.add(AppCategory.education);
    }
    if (tokens.contains('science')) {
      mapped.add(AppCategory.science);
    }
    if (tokens.contains('healthfitness')) {
      mapped.add(AppCategory.healthFitness);
    }
    if (tokens.contains('x-droidloom') || tokens.contains('waydroid')) {
      mapped.add(AppCategory.android);
    }
    if (tokens.contains('settings') ||
        tokens.contains('desktopsettings') ||
        tokens.contains('hardwaresettings')) {
      mapped.add(AppCategory.settings);
    }
    if (tokens.contains('system') ||
        tokens.contains('monitor') ||
        tokens.contains('terminalemulator') ||
        tokens.contains('filemanager')) {
      mapped.add(AppCategory.system);
    }
    if (tokens.contains('utility') ||
        tokens.contains('accessories') ||
        tokens.contains('archiving') ||
        tokens.contains('calculator')) {
      mapped.add(AppCategory.utility);
    }
    if (mapped.isEmpty) {
      mapped.add(AppCategory.utility);
    }
    return mapped;
  }

  static String _computeSectionLetter(String displayName, String englishName) {
    final c1 = displayName.trim();
    if (c1.isNotEmpty) {
      final code = c1.codeUnitAt(0);
      if ((code >= 65 && code <= 90) || (code >= 97 && code <= 122)) {
        return c1[0].toUpperCase();
      }
    }
    final c2 = englishName.trim();
    if (c2.isNotEmpty) {
      final code = c2.codeUnitAt(0);
      if ((code >= 65 && code <= 90) || (code >= 97 && code <= 122)) {
        return c2[0].toUpperCase();
      }
    }
    return '#';
  }

  Future<String?> _resolveIconPath(
    String iconName, {
    required bool darkTheme,
  }) async {
    if (iconName.isEmpty) return null;
    final cacheKey = '${darkTheme ? 'd' : 'l'}:$iconName';
    if (_iconCache.containsKey(cacheKey)) return _iconCache[cacheKey];

    // Absolute path in .desktop Icon=
    if (iconName.startsWith('/')) {
      final f = File(iconName);
      final found = await f.exists() ? iconName : null;
      _iconCache[cacheKey] = found;
      return found;
    }

    var base = iconName;
    for (final ext in const ['.png', '.svg', '.webp', '.jpg', '.jpeg', '.xpm']) {
      if (base.toLowerCase().endsWith(ext)) {
        base = base.substring(0, base.length - ext.length);
        break;
      }
    }

    final breezePrimary = darkTheme ? 'breeze-dark' : 'breeze';
    final breezeAlt = darkTheme ? 'breeze' : 'breeze-dark';
    const hicolorSizes = [
      '128x128',
      '256x256',
      '512x512',
      '192x192',
      '96x96',
      '64x64',
      '48x48',
      '32x32',
      '1024x1024',
      'scalable',
    ];

    final searchDirs = <String>[
      for (final sz in hicolorSizes)
        '$_homeDir/.local/share/icons/hicolor/$sz/apps',
      '$_homeDir/.local/share/icons',
      for (final sz in hicolorSizes) '/usr/share/icons/hicolor/$sz/apps',
      '/usr/share/icons/$breezePrimary/apps/64',
      '/usr/share/icons/$breezePrimary/apps/48',
      '/usr/share/icons/$breezePrimary/apps/32',
      '/usr/share/icons/$breezePrimary/preferences/32',
      '/usr/share/icons/$breezePrimary/categories/32',
      '/usr/share/icons/$breezePrimary/devices/64',
      '/usr/share/icons/$breezePrimary/devices/48',
      '/usr/share/icons/$breezePrimary/places/64',
      '/usr/share/icons/$breezePrimary/places/48',
      '/usr/share/icons/$breezeAlt/apps/64',
      '/usr/share/icons/$breezeAlt/apps/48',
      '/usr/share/icons/$breezeAlt/apps/32',
      '/usr/share/icons/$breezeAlt/preferences/32',
      '/usr/share/icons/$breezeAlt/categories/32',
      '/usr/share/icons/Adwaita/scalable/apps',
      '/usr/share/icons/Adwaita/scalable/categories',
      '/usr/share/icons/Adwaita/scalable/devices',
      '/usr/share/icons/Adwaita/48x48/apps',
      '/usr/share/pixmaps',
      for (final sz in hicolorSizes)
        '/var/lib/flatpak/exports/share/icons/hicolor/$sz/apps',
    ];

    const exts = ['.png', '.svg', '.webp', '.jpg'];
    for (final dir in searchDirs) {
      for (final ext in exts) {
        final candidate = '$dir/$base$ext';
        if (await File(candidate).exists()) {
          _iconCache[cacheKey] = candidate;
          return candidate;
        }
      }
    }

    _iconCache[cacheKey] = null;
    return null;
  }

  Future<bool> launch(DesktopAppEntry app) async {
    final args = _parseExecCommand(app.exec);
    if (args.isEmpty) return false;

    final launchArgs = app.terminal ? ['konsole', '-e', ...args] : args;

    // Record in recent history immediately.
    _recentIds.remove(app.id);
    _recentIds.insert(0, app.id);
    if (_recentIds.length > 24) {
      _recentIds.removeRange(24, _recentIds.length);
    }
    unawaited(_saveRecent());

    var dbusAddr = Platform.environment['DBUS_SESSION_BUS_ADDRESS'] ?? '';
    if (dbusAddr.isEmpty) {
      final xdgRuntime = Platform.environment['XDG_RUNTIME_DIR'] ?? '';
      if (xdgRuntime.isNotEmpty) {
        final busPath = '$xdgRuntime/bus';
        if (FileSystemEntity.typeSync(busPath) !=
            FileSystemEntityType.notFound) {
          dbusAddr = 'unix:path=$busPath';
        }
      }
    }
    final spawnArgs = dbusAddr.isNotEmpty
        ? ['env', 'DBUS_SESSION_BUS_ADDRESS=$dbusAddr', ...launchArgs]
        : launchArgs;

    try {
      final res = await Process.run(
        'niri',
        ['msg', 'action', 'spawn', '--', ...spawnArgs],
      ).timeout(const Duration(seconds: 2));
      if (res.exitCode == 0) return true;
    } catch (_) {}

    try {
      await Process.start(
        launchArgs.first,
        launchArgs.sublist(1),
        mode: ProcessStartMode.detached,
        environment: dbusAddr.isNotEmpty
            ? {'DBUS_SESSION_BUS_ADDRESS': dbusAddr}
            : null,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static List<String> _parseExecCommand(String exec) {
    final tokens = <String>[];
    final buf = StringBuffer();
    String? quote;
    bool escaped = false;

    for (var i = 0; i < exec.length; i++) {
      final ch = exec[i];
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
    if (buf.isNotEmpty) {
      tokens.add(buf.toString());
    }

    // Strip XDG Desktop Entry field codes (%u, %U, %f, %F, %i, %c, %k, etc.)
    final cleaned = <String>[];
    for (final tok in tokens) {
      if (tok.startsWith('%') && tok.length == 2) {
        if (tok == '%%') cleaned.add('%');
        continue;
      }
      final replaced = tok
          .replaceAll(RegExp(r'%[fFuUdDnNickvm]'), '')
          .replaceAll('%%', '%');
      if (replaced.isNotEmpty) {
        cleaned.add(replaced);
      }
    }
    return cleaned;
  }
}
