import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../ui/wallpaper/marial_wallpapers.dart';

enum ThemeColorSource { wallpaper, fixed }

class AppearanceConfig {
  const AppearanceConfig({
    this.wallpaperId = MarialWallpapers.defaultPresetId,
    this.customWallpaperPath = '',
    this.colorSource = ThemeColorSource.wallpaper,
    this.fixedSeedColorValue = 0xFF6750A4,
    this.extractedSeedColorValue = 0xFF6750A4,
    this.primaryDisplay = '',
    this.showShellOnSecondary = false,
    this.syncWallpaperToSecondary = true,
    this.barBlurEnabled = true,
    this.panelBlurEnabled = true,
  });

  final String wallpaperId;
  final String customWallpaperPath;
  final ThemeColorSource colorSource;
  final int fixedSeedColorValue;
  final int extractedSeedColorValue;
  final String primaryDisplay;
  final bool showShellOnSecondary;
  final bool syncWallpaperToSecondary;
  final bool barBlurEnabled;
  final bool panelBlurEnabled;

  bool get hasCustomWallpaper => customWallpaperPath.trim().isNotEmpty;

  MarialWallpaperPreset get preset => MarialWallpapers.byId(wallpaperId);

  Color get effectiveSeedColor {
    if (colorSource == ThemeColorSource.fixed) {
      return Color(fixedSeedColorValue);
    }
    if (hasCustomWallpaper) {
      return Color(extractedSeedColorValue);
    }
    return preset.seedColor;
  }

  AppearanceConfig copyWith({
    String? wallpaperId,
    String? customWallpaperPath,
    ThemeColorSource? colorSource,
    int? fixedSeedColorValue,
    int? extractedSeedColorValue,
    String? primaryDisplay,
    bool? showShellOnSecondary,
    bool? syncWallpaperToSecondary,
    bool? barBlurEnabled,
    bool? panelBlurEnabled,
  }) {
    return AppearanceConfig(
      wallpaperId: wallpaperId ?? this.wallpaperId,
      customWallpaperPath: customWallpaperPath ?? this.customWallpaperPath,
      colorSource: colorSource ?? this.colorSource,
      fixedSeedColorValue: fixedSeedColorValue ?? this.fixedSeedColorValue,
      extractedSeedColorValue:
          extractedSeedColorValue ?? this.extractedSeedColorValue,
      primaryDisplay: primaryDisplay ?? this.primaryDisplay,
      showShellOnSecondary: showShellOnSecondary ?? this.showShellOnSecondary,
      syncWallpaperToSecondary:
          syncWallpaperToSecondary ?? this.syncWallpaperToSecondary,
      barBlurEnabled: barBlurEnabled ?? this.barBlurEnabled,
      panelBlurEnabled: panelBlurEnabled ?? this.panelBlurEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'wallpaperId': wallpaperId,
        'customWallpaperPath': customWallpaperPath,
        'colorSource': colorSource.name,
        'fixedSeedColorValue': fixedSeedColorValue,
        'extractedSeedColorValue': extractedSeedColorValue,
        'primaryDisplay': primaryDisplay,
        'showShellOnSecondary': showShellOnSecondary,
        'syncWallpaperToSecondary': syncWallpaperToSecondary,
        'barBlurEnabled': barBlurEnabled,
        'panelBlurEnabled': panelBlurEnabled,
      };

  static AppearanceConfig fromJson(Map<String, dynamic> map) {
    final sourceStr = map['colorSource'] as String? ?? 'wallpaper';
    final legacyBlur = map['blurEnabled'] as bool? ?? true;
    return AppearanceConfig(
      wallpaperId:
          map['wallpaperId'] as String? ?? MarialWallpapers.defaultPresetId,
      customWallpaperPath: map['customWallpaperPath'] as String? ?? '',
      colorSource: sourceStr == 'fixed'
          ? ThemeColorSource.fixed
          : ThemeColorSource.wallpaper,
      fixedSeedColorValue:
          (map['fixedSeedColorValue'] as num?)?.toInt() ?? 0xFF6750A4,
      extractedSeedColorValue:
          (map['extractedSeedColorValue'] as num?)?.toInt() ?? 0xFF6750A4,
      primaryDisplay: map['primaryDisplay'] as String? ?? '',
      showShellOnSecondary: map['showShellOnSecondary'] as bool? ?? false,
      syncWallpaperToSecondary:
          map['syncWallpaperToSecondary'] as bool? ?? true,
      barBlurEnabled: map['barBlurEnabled'] as bool? ?? legacyBlur,
      panelBlurEnabled: map['panelBlurEnabled'] as bool? ?? legacyBlur,
    );
  }
}

/// Manages wallpaper selection, Material 3 dynamic color extraction from custom
/// images, fixed Android 17 seed color selection, and JSON persistence.
class AppearanceService extends ChangeNotifier {
  AppearanceService({String? configPath}) : _overridePath = configPath {
    _loadSync();
  }

  final String? _overridePath;
  AppearanceConfig _config = const AppearanceConfig();
  bool _loaded = false;
  StreamSubscription<FileSystemEvent>? _watchSub;
  Timer? _watchDebounce;

  void _loadSync() {
    try {
      final file = File(_configPath);
      if (file.existsSync()) {
        final raw = file.readAsStringSync();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _config = AppearanceConfig.fromJson(decoded);
        }
      }
      _loaded = true;
    } catch (_) {
      // Keep default appearance config on read failure.
    }
  }

  AppearanceConfig get config => _config;
  bool get loaded => _loaded;
  Color get seedColor => _config.effectiveSeedColor;

  void startWatching() {
    if (_watchSub != null) return;
    try {
      final dir = File(_configPath).parent;
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      _watchSub = dir.watch().listen((event) {
        if (!event.path.endsWith('appearance.json')) return;
        _watchDebounce?.cancel();
        _watchDebounce = Timer(const Duration(milliseconds: 120), () {
          unawaited(reloadFromDisk());
        });
      });
    } catch (_) {}
  }

  Future<void> reloadFromDisk() async {
    try {
      final file = File(_configPath);
      if (!await file.exists()) return;
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        await applyConfig(AppearanceConfig.fromJson(decoded), persist: false);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _watchDebounce?.cancel();
    unawaited(_watchSub?.cancel());
    super.dispose();
  }

  String get _configPath {
    if (_overridePath != null) return _overridePath;
    final home = Platform.environment['HOME'] ?? '/tmp';
    return '$home/.config/marial/appearance.json';
  }

  Future<void> load() async {
    try {
      final file = File(_configPath);
      if (await file.exists()) {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _config = AppearanceConfig.fromJson(decoded);
        }
      }
    } catch (_) {
      // Keep default appearance config on read failure.
    }
    _loaded = true;
    notifyListeners();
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

  Future<void> applyConfig(AppearanceConfig next, {bool persist = true}) async {
    final changed =
        jsonEncode(next.toJson()) != jsonEncode(_config.toJson());
    _config = next;
    if (persist) {
      await _save();
    }
    if (changed) {
      notifyListeners();
    }
  }

  Future<void> selectPreset(String presetId) async {
    final preset = MarialWallpapers.byId(presetId);
    await applyConfig(
      _config.copyWith(
        wallpaperId: preset.id,
        customWallpaperPath: '',
        extractedSeedColorValue: preset.seedColor.toARGB32(),
      ),
    );
  }

  Future<void> setColorSource(ThemeColorSource source) async {
    await applyConfig(_config.copyWith(colorSource: source));
  }

  Future<void> setFixedSeedColor(Color color) async {
    await applyConfig(
      _config.copyWith(
        colorSource: ThemeColorSource.fixed,
        fixedSeedColorValue: color.toARGB32(),
      ),
    );
  }

  Future<void> setPrimaryDisplay(String outputName) async {
    await applyConfig(_config.copyWith(primaryDisplay: outputName.trim()));
  }

  Future<void> setShowShellOnSecondary(bool enabled) async {
    await applyConfig(_config.copyWith(showShellOnSecondary: enabled));
  }

  Future<void> setSyncWallpaperToSecondary(bool enabled) async {
    await applyConfig(_config.copyWith(syncWallpaperToSecondary: enabled));
  }

  Future<void> setBarBlurEnabled(bool enabled) async {
    await applyConfig(_config.copyWith(barBlurEnabled: enabled));
  }

  Future<void> setPanelBlurEnabled(bool enabled) async {
    await applyConfig(_config.copyWith(panelBlurEnabled: enabled));
  }

  Future<bool> setCustomWallpaper(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      await selectPreset(_config.wallpaperId);
      return true;
    }
    final file = File(trimmed);
    if (!await file.exists()) {
      return false;
    }
    var extracted = _config.extractedSeedColorValue;
    try {
      final scheme = await ColorScheme.fromImageProvider(
        provider: FileImage(file),
        brightness: Brightness.dark,
      );
      extracted = scheme.primary.toARGB32();
    } catch (_) {
      // Fallback to previous seed if image decoding fails.
    }
    await applyConfig(
      _config.copyWith(
        customWallpaperPath: trimmed,
        extractedSeedColorValue: extracted,
      ),
    );
    return true;
  }

  /// Scans standard user and system wallpaper directories and returns one best
  /// image per KDE wallpaper package or standalone image file.
  static Future<List<LocalWallpaperEntry>> discoverLocalWallpapers() async {
    final home = Platform.environment['HOME'] ?? '';
    final roots = <String>[
      if (home.isNotEmpty) '$home/.local/share/wallpapers',
      if (home.isNotEmpty) '$home/Pictures/Wallpapers',
      '/usr/share/wallpapers',
      '/usr/share/backgrounds',
    ];
    const exts = {'.jpg', '.jpeg', '.png', '.webp'};
    final found = <LocalWallpaperEntry>[];
    final seenPaths = <String>{};

    bool isImg(String p) {
      final lower = p.toLowerCase();
      for (final e in exts) {
        if (lower.endsWith(e)) return true;
      }
      return false;
    }

    int scoreFile(File f) {
      final name = f.uri.pathSegments.isEmpty ? '' : f.uri.pathSegments.last;
      final m = RegExp(r'(\d+)x(\d+)').firstMatch(name);
      if (m != null) {
        final w = int.tryParse(m.group(1)!) ?? 0;
        final h = int.tryParse(m.group(2)!) ?? 0;
        return w * h;
      }
      try {
        return f.lengthSync();
      } catch (_) {
        return 0;
      }
    }

    String cleanLabel(String raw) {
      final dot = raw.lastIndexOf('.');
      final stem = dot > 0 ? raw.substring(0, dot) : raw;
      return stem.replaceAll(RegExp(r'[_-]+'), ' ').trim();
    }

    for (final rootPath in roots) {
      final dir = Directory(rootPath);
      if (!await dir.exists()) continue;
      try {
        final entries = await dir.list(followLinks: true).toList();
        entries.sort((a, b) => a.path.compareTo(b.path));
        for (final entity in entries) {
          if (entity is File && isImg(entity.path)) {
            if (seenPaths.add(entity.path)) {
              final name = entity.uri.pathSegments.last;
              found.add(
                LocalWallpaperEntry(
                  path: entity.path,
                  label: cleanLabel(name),
                ),
              );
            }
          } else if (entity is Directory) {
            final pkgName = entity.uri.pathSegments
                .where((s) => s.isNotEmpty)
                .lastOrNull ??
                '';
            // Prefer KDE package layout: <Pkg>/contents/images/*
            final kdeImgDir = Directory('${entity.path}/contents/images');
            final searchDir =
                await kdeImgDir.exists() ? kdeImgDir : entity;
            File? best;
            var bestScore = -1;
            try {
              await for (final f in searchDir.list(followLinks: true)) {
                if (f is File && isImg(f.path)) {
                  final sc = scoreFile(f);
                  if (sc > bestScore) {
                    bestScore = sc;
                    best = f;
                  }
                }
              }
            } catch (_) {}
            if (best != null && seenPaths.add(best.path)) {
              found.add(
                LocalWallpaperEntry(
                  path: best.path,
                  label: cleanLabel(
                    pkgName.isNotEmpty
                        ? pkgName
                        : best.uri.pathSegments.last,
                  ),
                ),
              );
            }
          }
        }
      } catch (_) {}
    }
    return found;
  }
}

class LocalWallpaperEntry {
  const LocalWallpaperEntry({required this.path, required this.label});

  final String path;
  final String label;
}
