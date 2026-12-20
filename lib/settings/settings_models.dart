part of 'settings_controller.dart';

enum SettingsPageId {
  account,
  network,
  proxy,
  bluetooth,
  apps,
  sound,
  modes,
  display,
  wallpaper,
  storage,
  battery,
  system,
  interaction,
  ime,
  time,
  lockProfile,
  about,
}

class DisplayModeInfo {
  const DisplayModeInfo({
    required this.index,
    required this.width,
    required this.height,
    required this.refreshMhz,
    required this.isPreferred,
  });

  final int index;
  final int width;
  final int height;
  final int refreshMhz;
  final bool isPreferred;

  double get refreshHz => refreshMhz / 1000.0;
  String get refreshLabel => '${refreshHz.round()} Hz';
  String get modeArg => '${width}x$height@${refreshHz.toStringAsFixed(3)}';
}

enum DisplayTopologyMode {
  extend,
  mirror,
  internalOnly,
  externalOnly,
}

enum DisplayPlacement {
  left,
  right,
  above,
  below,
}

enum DisplayCrossAlign {
  start,
  center,
  end,
}

class DisplayResolutionOption {
  const DisplayResolutionOption(this.width, this.height);

  final int width;
  final int height;

  String get label => '$width×$height';

  @override
  bool operator ==(Object other) =>
      other is DisplayResolutionOption &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(width, height);
}

class DisplayOutputInfo {
  const DisplayOutputInfo({
    required this.name,
    this.make = '',
    this.model = '',
    required this.currentModeIndex,
    required this.modes,
    required this.isEnabled,
    required this.scale,
    required this.transform,
    required this.logicalX,
    required this.logicalY,
    required this.logicalWidth,
    required this.logicalHeight,
  });

  final String name;
  final String make;
  final String model;
  final int? currentModeIndex;
  final List<DisplayModeInfo> modes;
  final bool isEnabled;
  final double scale;
  final String transform;
  final int logicalX;
  final int logicalY;
  final int logicalWidth;
  final int logicalHeight;

  bool get _isQuarterTurn =>
      transform == '90' ||
      transform == '270' ||
      transform == 'Flipped90' ||
      transform == 'Flipped270' ||
      transform == 'flipped-90' ||
      transform == 'flipped-270';

  /// Effective non-overlapping logical width matching Niri's fractional-scale
  /// ceiling geometry (`ceil(phys / scale)`), preventing 1px overlap fallback.
  int get layoutWidth {
    final m = currentMode;
    if (m != null && scale > 0) {
      final phys = _isQuarterTurn ? m.height : m.width;
      return math.max(logicalWidth, (phys / scale).ceil());
    }
    return logicalWidth;
  }

  /// Effective non-overlapping logical height matching Niri's fractional-scale
  /// ceiling geometry (`ceil(phys / scale)`), preventing 1px overlap fallback.
  int get layoutHeight {
    final m = currentMode;
    if (m != null && scale > 0) {
      final phys = _isQuarterTurn ? m.width : m.height;
      return math.max(logicalHeight, (phys / scale).ceil());
    }
    return logicalHeight;
  }

  bool get isInternal =>
      name.startsWith('DSI-') ||
      name.startsWith('eDP-') ||
      name.startsWith('LVDS-');

  String get friendlyName {
    final m = model.trim();
    if (m.isNotEmpty && m.toLowerCase() != 'unknown') {
      return '$m ($name)';
    }
    return name;
  }

  DisplayModeInfo? get currentMode =>
      (currentModeIndex != null &&
              currentModeIndex! >= 0 &&
              currentModeIndex! < modes.length)
          ? modes[currentModeIndex!]
          : modes.firstOrNull;

  /// Deduplicated resolutions sorted by pixel count descending.
  List<DisplayResolutionOption> get uniqueResolutions {
    final seen = <DisplayResolutionOption>{};
    final list = <DisplayResolutionOption>[];
    for (final m in modes) {
      if (m.width <= 0 || m.height <= 0) continue;
      final opt = DisplayResolutionOption(m.width, m.height);
      if (seen.add(opt)) list.add(opt);
    }
    list.sort((a, b) {
      final areaCmp = (b.width * b.height).compareTo(a.width * a.height);
      return areaCmp != 0 ? areaCmp : b.width.compareTo(a.width);
    });
    return list;
  }

  /// Deduplicated refresh rate modes for a given resolution, sorted descending.
  List<DisplayModeInfo> modesForResolution(int width, int height) {
    final byHz = <int, DisplayModeInfo>{};
    for (final m in modes) {
      if (m.width != width || m.height != height) continue;
      final hz = m.refreshHz.round();
      final existing = byHz[hz];
      if (existing == null ||
          m.index == currentModeIndex ||
          (existing.index != currentModeIndex && m.isPreferred && !existing.isPreferred)) {
        byHz[hz] = m;
      }
    }
    final list = byHz.values.toList()
      ..sort((a, b) => b.refreshMhz.compareTo(a.refreshMhz));
    return list;
  }
}

class StorageMountInfo {
  const StorageMountInfo({
    required this.device,
    required this.fsType,
    required this.mountPoint,
    required this.totalBytes,
    required this.usedBytes,
    required this.availableBytes,
  });

  final String device;
  final String fsType;
  final String mountPoint;
  final int totalBytes;
  final int usedBytes;
  final int availableBytes;

  double get usedFraction =>
      totalBytes > 0 ? (usedBytes / totalBytes).clamp(0.0, 1.0) : 0.0;
  int get usedPercent => (usedFraction * 100).round();
}

class DeviceAboutInfo {
  const DeviceAboutInfo({
    this.model = '',
    this.osName = '',
    this.kernel = '',
    this.cpu = '',
    this.memoryTotalBytes = 0,
    this.hostname = '',
    this.uptimeLabel = '',
    this.timezone = '',
  });

  final String model;
  final String osName;
  final String kernel;
  final String cpu;
  final int memoryTotalBytes;
  final String hostname;
  final String uptimeLabel;
  final String timezone;
}

class SettingsSearchHit {
  const SettingsSearchHit({
    required this.page,
    required this.title,
    required this.subtitle,
  });

  final SettingsPageId page;
  final String title;
  final String subtitle;
}
