import 'dart:io';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/notification_service.dart';

/// Resolves FreeDesktop notification icons (imagePath -> appIcon -> .desktop Icon=
/// -> icon theme lookup) with lightweight in-memory caching.
class NotificationIconResolver {
  NotificationIconResolver._();

  static final Map<String, String?> _iconCache = {};
  static Map<String, String>? _desktopIconMap;
  static final String _homeDir = Platform.environment['HOME'] ?? '/tmp';

  static String? resolveSync(
    MarialNotification notification, {
    required bool darkTheme,
  }) {
    final candidates = <String>[
      if (notification.imagePath.isNotEmpty) notification.imagePath,
      if (notification.appIcon.isNotEmpty) notification.appIcon,
      if (notification.desktopEntry.isNotEmpty) notification.desktopEntry,
      if (notification.appName.isNotEmpty) notification.appName,
    ];
    for (final raw in candidates) {
      final path = _resolveCandidate(raw, darkTheme: darkTheme);
      if (path != null) return path;
    }
    return null;
  }

  static String? _resolveCandidate(String raw, {required bool darkTheme}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final key = '${darkTheme ? 'd' : 'l'}:$trimmed';
    if (_iconCache.containsKey(key)) return _iconCache[key];

    String cleaned = trimmed;
    if (cleaned.startsWith('file://')) {
      cleaned = Uri.decodeFull(cleaned.substring(7));
    }

    // 1. Direct filesystem path
    if (cleaned.startsWith('/')) {
      final found = File(cleaned).existsSync() ? cleaned : null;
      _iconCache[key] = found;
      return found;
    }

    // 2. Direct icon-theme lookup (as-is and lowercased)
    final direct = _lookupThemeIcon(cleaned, darkTheme: darkTheme) ??
        (cleaned.toLowerCase() != cleaned
            ? _lookupThemeIcon(cleaned.toLowerCase(), darkTheme: darkTheme)
            : null);
    if (direct != null) {
      _iconCache[key] = direct;
      return direct;
    }

    // 3. Look up Icon= from .desktop entries by id, Name=, or StartupWMClass=
    final desktopMap = _ensureDesktopIconMap();
    final lower = cleaned.toLowerCase();
    final stem = lower.endsWith('.desktop')
        ? lower.substring(0, lower.length - 8)
        : lower;
    final mappedIcon = desktopMap[stem] ?? desktopMap[lower];
    if (mappedIcon != null && mappedIcon.isNotEmpty) {
      final resolved = mappedIcon.startsWith('/')
          ? (File(mappedIcon).existsSync() ? mappedIcon : null)
          : _lookupThemeIcon(mappedIcon, darkTheme: darkTheme);
      _iconCache[key] = resolved;
      return resolved;
    }

    _iconCache[key] = null;
    return null;
  }

  static Map<String, String> _ensureDesktopIconMap() {
    if (_desktopIconMap != null) return _desktopIconMap!;
    final map = <String, String>{};
    final dirs = [
      '$_homeDir/.local/share/applications',
      '/usr/local/share/applications',
      '/usr/share/applications',
      '/var/lib/flatpak/exports/share/applications',
      '$_homeDir/.local/share/flatpak/exports/share/applications',
    ];
    for (final dirPath in dirs) {
      final dir = Directory(dirPath);
      if (!dir.existsSync()) continue;
      List<FileSystemEntity> entries;
      try {
        entries = dir.listSync(followLinks: true);
      } catch (_) {
        continue;
      }
      for (final entity in entries) {
        if (entity is! File || !entity.path.endsWith('.desktop')) continue;
        try {
          final lines = entity.readAsLinesSync();
          var inDesktopEntry = false;
          String? name;
          String? wmClass;
          String? icon;
          for (final line in lines) {
            final t = line.trim();
            if (t.isEmpty || t.startsWith('#')) continue;
            if (t.startsWith('[')) {
              inDesktopEntry = t == '[Desktop Entry]';
              continue;
            }
            if (!inDesktopEntry) continue;
            final eq = t.indexOf('=');
            if (eq <= 0) continue;
            final k = t.substring(0, eq).trim();
            final v = t.substring(eq + 1).trim();
            if (k == 'Name' && name == null) {
              name = v;
            } else if (k == 'StartupWMClass' && wmClass == null) {
              wmClass = v;
            } else if (k == 'Icon' && icon == null) {
              icon = v;
            }
          }
          if (icon == null || icon.isEmpty) continue;
          final baseName = entity.uri.pathSegments.last;
          final stem = baseName.endsWith('.desktop')
              ? baseName.substring(0, baseName.length - 8).toLowerCase()
              : baseName.toLowerCase();
          map.putIfAbsent(stem, () => icon!);
          if (name != null && name.isNotEmpty) {
            map.putIfAbsent(name.toLowerCase(), () => icon!);
          }
          if (wmClass != null && wmClass.isNotEmpty) {
            map.putIfAbsent(wmClass.toLowerCase(), () => icon!);
          }
        } catch (_) {}
      }
    }
    _desktopIconMap = map;
    return map;
  }

  static String? _lookupThemeIcon(String iconName, {required bool darkTheme}) {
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
      '64x64',
      '48x48',
      '96x96',
      '192x192',
      '32x32',
      'scalable',
    ];
    final dirs = <String>[
      for (final sz in hicolorSizes)
        '$_homeDir/.local/share/icons/hicolor/$sz/apps',
      '$_homeDir/.local/share/icons',
      for (final sz in hicolorSizes) '/usr/share/icons/hicolor/$sz/apps',
      '/usr/share/icons/$breezePrimary/apps/64',
      '/usr/share/icons/$breezePrimary/apps/48',
      '/usr/share/icons/$breezePrimary/apps/32',
      '/usr/share/icons/$breezeAlt/apps/64',
      '/usr/share/icons/$breezeAlt/apps/48',
      '/usr/share/pixmaps',
    ];
    const exts = ['.png', '.svg', '.webp', '.jpg', '.jpeg'];
    for (final dir in dirs) {
      for (final ext in exts) {
        final candidate = '$dir/$base$ext';
        if (File(candidate).existsSync()) return candidate;
      }
    }
    return null;
  }
}

/// Renders a notification's app icon or image avatar, falling back cleanly to a
/// Material tonal badge when no icon file is available.
class NotificationIconAvatar extends StatelessWidget {
  const NotificationIconAvatar({
    super.key,
    required this.notification,
    this.size = 36,
  });

  final MarialNotification notification;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final isUrgent = notification.urgency == 2;
    final path = NotificationIconResolver.resolveSync(
      notification,
      darkTheme: isDark,
    );

    if (path != null) {
      final isSvg = path.toLowerCase().endsWith('.svg');
      final radius = BorderRadius.circular(size * 0.28);
      return ClipRRect(
        borderRadius: radius,
        child: SizedBox(
          width: size,
          height: size,
          child: isSvg
              ? SvgPicture.file(
                  File(path),
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  placeholderBuilder: (_) => _buildFallback(scheme, isUrgent),
                )
              : Image.file(
                  File(path),
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => _buildFallback(scheme, isUrgent),
                ),
        ),
      );
    }

    return _buildFallback(scheme, isUrgent);
  }

  Widget _buildFallback(ColorScheme scheme, bool isUrgent) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isUrgent ? scheme.errorContainer : scheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Icon(
        isUrgent ? Icons.priority_high_rounded : Icons.notifications_rounded,
        size: size * 0.52,
        color: isUrgent ? scheme.onErrorContainer : scheme.onPrimaryContainer,
      ),
    );
  }
}
