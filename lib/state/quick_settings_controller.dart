import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../services/audio_service.dart';
import '../services/battery_service.dart';
import '../services/bluetooth_service.dart';
import '../services/external_tile_service.dart';
import '../services/host_window_service.dart';
import '../services/light_service.dart';
import '../services/network_service.dart';
import '../services/proxy_service.dart';
import '../services/qs_layout_service.dart';
import '../services/system_control_service.dart';
import '../services/system_sound_service.dart';
import 'bar_mode_controller.dart';
import 'popover_controller.dart';

enum QuickTileId {
  internet,
  bluetooth,
  proxy,
  audio,
  battery,
  dnd,
  darkTheme,
  autoRotate,
  nightLight,
}

class QsTileConfig {
  const QsTileConfig({
    required this.key,
    this.builtinId,
    required this.span,
    required this.visible,
    this.pinnedToBar = false,
    this.newRow = false,
  });

  QsTileConfig.builtin({
    required QuickTileId id,
    required int span,
    required bool visible,
    bool pinnedToBar = false,
    bool newRow = false,
  }) : this(
          key: id.name,
          builtinId: id,
          span: span,
          visible: visible,
          pinnedToBar: pinnedToBar,
          newRow: newRow,
        );

  final String key;
  final QuickTileId? builtinId;
  final int span; // 1 (compact), 2 (medium/half), 4 (wide/full)
  final bool visible;
  final bool pinnedToBar;
  final bool newRow;

  bool get isExternal => builtinId == null;

  QsTileConfig copyWith({
    int? span,
    bool? visible,
    bool? pinnedToBar,
    bool? newRow,
  }) =>
      QsTileConfig(
        key: key,
        builtinId: builtinId,
        span: span ?? this.span,
        visible: visible ?? this.visible,
        pinnedToBar: pinnedToBar ?? this.pinnedToBar,
        newRow: newRow ?? this.newRow,
      );
}

enum LightChannel {
  display,
  externalDisplay,
  flashlight,
  keyboard,
}

enum PowerAction {
  lock,
  logout,
  suspend,
  reboot,
  powerOff,
}

class QuickConnectItem {
  const QuickConnectItem({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.detailLines,
    this.connected = false,
    this.saved = false,
    this.requiresPassword = false,
    this.security,
    this.securityLabel,
    this.bluetoothKind,
    this.strength,
  });

  final String id;
  final String name;
  final String subtitle;
  final List<(String, String)> detailLines;
  final bool connected;
  final bool saved;
  final bool requiresPassword;
  final String? security;
  final String? securityLabel;
  final BluetoothDeviceKind? bluetoothKind;
  final int? strength;

  QuickConnectItem copyWith({bool? connected}) {
    return QuickConnectItem(
      id: id,
      name: name,
      subtitle: subtitle,
      detailLines: detailLines,
      connected: connected ?? this.connected,
      saved: saved,
      requiresPassword: requiresPassword,
      security: security,
      securityLabel: securityLabel,
      bluetoothKind: bluetoothKind,
      strength: strength,
    );
  }
}

class AudioDeviceItem {
  const AudioDeviceItem({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.isInput,
    required this.volume,
    this.muted = false,
    this.isDefault = false,
  });

  final String id;
  final String name;
  final String subtitle;
  final bool isInput;
  final double volume;
  final bool muted;
  final bool isDefault;

  double get effectiveVolume => muted ? 0.0 : volume;

  AudioDeviceItem copyWith({
    double? volume,
    bool? muted,
    bool? isDefault,
  }) {
    return AudioDeviceItem(
      id: id,
      name: name,
      subtitle: subtitle,
      isInput: isInput,
      volume: volume ?? this.volume,
      muted: muted ?? this.muted,
      isDefault: isDefault ?? this.isDefault,
    );
  }
}

class QuickSettingsController extends ChangeNotifier {
  QuickSettingsController(
    HostWindowService windowService,
    BarModeController barModeController, {
    required NetworkService networkService,
    required BluetoothService bluetoothService,
    required AudioService audioService,
    required LightService lightService,
    required BatteryService batteryService,
    required SystemControlService systemControlService,
    required ProxyService proxyService,
    SystemSoundService? soundService,
  })  : _network = networkService,
        _bluetooth = bluetoothService,
        _audio = audioService,
        _light = lightService,
        _battery = batteryService,
        _system = systemControlService,
        _proxy = proxyService,
        _sound = soundService,
        popover = PopoverController(
          appId: 'marial-quick-settings',
          windowService: windowService,
          barModeController: barModeController,
          usePopup: true,
          keepWarm: false,
          layer: 'overlay',
          fullScreen: false,
          extendToBottom: true,
          anchors: const ['top', 'right'],
          marginLeft: 0,
          marginRight: 12,
          marginBottom: 12,
          gap: 8,
          animDuration: const Duration(milliseconds: 160),
          initialWidth: panelWidth,
          initialHeight: panelHeight,
        ) {
    popover.addListener(_onPopoverChanged);
  }

  final NetworkService _network;
  final BluetoothService _bluetooth;
  final AudioService _audio;
  final LightService _light;
  final BatteryService _battery;
  final SystemControlService _system;
  final ProxyService _proxy;
  final SystemSoundService? _sound;
  final QsLayoutService _layoutService = QsLayoutService();
  final ExternalTileService _externalTileService = ExternalTileService();
  final PopoverController popover;

  StreamSubscription<NetworkSnapshot>? _netSub;
  StreamSubscription<BluetoothSnapshot>? _btSub;
  StreamSubscription<List<AudioDeviceData>>? _audioSub;
  StreamSubscription<LightSnapshot>? _lightSub;
  StreamSubscription<BatterySnapshot>? _batterySub;
  StreamSubscription<SystemControlSnapshot>? _sysSub;
  StreamSubscription<ProxyConfig>? _proxySub;
  StreamSubscription<void>? _powerMenuSub;
  Timer? _postOpenRefreshTimer;
  DateTime _lastPostOpenRefresh = DateTime.fromMillisecondsSinceEpoch(0);

  void Function(String page)? onOpenSettings;

  void openSettings([String page = '']) {
    unawaited(closePanel());
    onOpenSettings?.call(page);
  }

  static const int panelWidth = 368;
  static const int panelHeight = 434;

  static const List<QsTileConfig> _defaultTileConfigs = [
    QsTileConfig(key: 'internet', builtinId: QuickTileId.internet, span: 2, visible: true),
    QsTileConfig(key: 'bluetooth', builtinId: QuickTileId.bluetooth, span: 2, visible: true),
    QsTileConfig(key: 'proxy', builtinId: QuickTileId.proxy, span: 2, visible: true),
    QsTileConfig(key: 'battery', builtinId: QuickTileId.battery, span: 2, visible: true),
    QsTileConfig(key: 'dnd', builtinId: QuickTileId.dnd, span: 2, visible: true),
    QsTileConfig(key: 'darkTheme', builtinId: QuickTileId.darkTheme, span: 2, visible: true),
    QsTileConfig(key: 'autoRotate', builtinId: QuickTileId.autoRotate, span: 2, visible: true),
    QsTileConfig(key: 'nightLight', builtinId: QuickTileId.nightLight, span: 2, visible: true),
  ];

  List<QsTileConfig> _tileConfigs = List<QsTileConfig>.from(_defaultTileConfigs);
  final List<List<QsTileConfig>> _tileUndoStack = [];
  Map<String, ExternalTileSpec> _externalTiles = {};
  final Map<String, bool> _externalTileActive = {};

  ExternalTileSpec? externalTileFor(String key) => _externalTiles[key];
  bool isExternalTileActive(String key) => _externalTileActive[key] ?? false;

  bool get canUndoTileLayout => _tileUndoStack.isNotEmpty;

  void _pushTileUndo() {
    _tileUndoStack.add(List<QsTileConfig>.from(_tileConfigs));
    if (_tileUndoStack.length > 30) {
      _tileUndoStack.removeAt(0);
    }
  }

  void clearTileUndoHistory() {
    if (_tileUndoStack.isEmpty) return;
    _tileUndoStack.clear();
  }

  List<QsTileConfig> get visibleTiles =>
      _tileConfigs.where((t) => t.visible).toList(growable: false);

  List<QsTileConfig> get hiddenTiles =>
      _tileConfigs.where((t) => !t.visible).toList(growable: false);

  List<QsTileConfig> get pinnedBarTiles =>
      _tileConfigs.where((t) => t.pinnedToBar).toList(growable: false);

  bool isTilePinnedToBar(String key) {
    final idx = _tileConfigs.indexWhere((t) => t.key == key);
    return idx >= 0 && _tileConfigs[idx].pinnedToBar;
  }

  void toggleTilePinnedToBar(String key) {
    final idx = _tileConfigs.indexWhere((t) => t.key == key);
    if (idx < 0) return;
    _pushTileUndo();
    _tileConfigs[idx] = _tileConfigs[idx].copyWith(
      pinnedToBar: !_tileConfigs[idx].pinnedToBar,
    );
    _saveTileLayout();
    notifyListeners();
  }

  bool isBarTileUnavailable(QsTileConfig cfg) => switch (cfg.builtinId) {
        QuickTileId.autoRotate => !_hasAccelerometer,
        QuickTileId.nightLight => !_hasNightLight,
        _ => false,
      };

  bool isBarTileActive(QsTileConfig cfg) {
    if (cfg.builtinId == null) {
      final spec = _externalTiles[cfg.key];
      return spec != null &&
          spec.kind == ExternalTileKind.toggle &&
          isExternalTileActive(spec.id);
    }
    return switch (cfg.builtinId!) {
      QuickTileId.internet => _wifiEnabled || connectedInternets.isNotEmpty,
      QuickTileId.bluetooth => _bluetoothEnabled,
      QuickTileId.proxy => proxyEnabled,
      QuickTileId.dnd => _dndEnabled,
      QuickTileId.darkTheme => _darkThemeEnabled,
      QuickTileId.autoRotate => _hasAccelerometer && _autoRotateEnabled,
      QuickTileId.nightLight => _hasNightLight && _nightLightEnabled,
      QuickTileId.battery => batteryCharging ||
          activePowerProfile == 'power-saver' ||
          activePowerProfile == 'performance',
      QuickTileId.audio => !muted && volume > 0.01,
    };
  }

  IconData barTileIcon(QsTileConfig cfg) {
    if (cfg.builtinId == null) {
      return _externalTiles[cfg.key]?.iconData ?? Icons.extension_rounded;
    }
    final activeNet = activeInternet;
    final isEth = activeNet != null &&
        (activeNet.id.startsWith('eth:') || activeNet.id.startsWith('eth-'));
    return switch (cfg.builtinId!) {
      QuickTileId.internet => isEth
          ? Icons.settings_ethernet_rounded
          : (_wifiEnabled ? Icons.wifi_rounded : Icons.wifi_off_rounded),
      QuickTileId.bluetooth => _bluetoothEnabled
          ? Icons.bluetooth_rounded
          : Icons.bluetooth_disabled_rounded,
      QuickTileId.proxy => Icons.public_rounded,
      QuickTileId.dnd => Icons.do_not_disturb_on_rounded,
      QuickTileId.darkTheme => Icons.dark_mode_rounded,
      QuickTileId.autoRotate => Icons.screen_rotation_rounded,
      QuickTileId.nightLight => Icons.nightlight_round,
      QuickTileId.battery => batteryCharging
          ? Icons.battery_charging_full_rounded
          : Icons.battery_std_rounded,
      QuickTileId.audio => Icons.volume_up_rounded,
    };
  }

  String barTileLabel(QsTileConfig cfg) {
    if (cfg.builtinId == null) {
      return _externalTiles[cfg.key]?.label ?? cfg.key;
    }
    return switch (cfg.builtinId!) {
      QuickTileId.internet => '网络',
      QuickTileId.bluetooth => '蓝牙',
      QuickTileId.proxy => '系统代理',
      QuickTileId.dnd => '勿扰',
      QuickTileId.darkTheme => '深色主题',
      QuickTileId.autoRotate => '自动旋转',
      QuickTileId.nightLight => '夜间护眼',
      QuickTileId.battery => '电池',
      QuickTileId.audio => '音量',
    };
  }

  Future<void> triggerPinnedBarTile(String key, {bool alt = false}) async {
    final idx = _tileConfigs.indexWhere((t) => t.key == key);
    if (idx < 0) return;
    final cfg = _tileConfigs[idx];
    if (cfg.builtinId == null) {
      await triggerExternalTile(key, alt: alt);
      return;
    }
    if (alt) {
      final page = switch (cfg.builtinId!) {
        QuickTileId.internet => 'network:wifi',
        QuickTileId.bluetooth => 'bluetooth:power',
        QuickTileId.proxy => 'proxy:mode',
        QuickTileId.battery => 'battery:profile',
        QuickTileId.dnd => 'modes:dnd',
        QuickTileId.darkTheme => 'display:dark_theme',
        QuickTileId.autoRotate => 'display:auto_rotate',
        QuickTileId.nightLight => 'display:night_light',
        QuickTileId.audio => 'sound',
      };
      openSettings(page);
      return;
    }
    if (isBarTileUnavailable(cfg)) return;
    switch (cfg.builtinId!) {
      case QuickTileId.internet:
        toggleWifi();
      case QuickTileId.bluetooth:
        toggleBluetooth();
      case QuickTileId.proxy:
        final toggled = await toggleProxy();
        if (!toggled) {
          openSettings('proxy:mode');
        }
      case QuickTileId.dnd:
        toggleDnd();
      case QuickTileId.darkTheme:
        toggleDarkTheme();
      case QuickTileId.autoRotate:
        toggleAutoRotate();
      case QuickTileId.nightLight:
        toggleNightLight();
      case QuickTileId.battery:
        openSettings('battery:profile');
      case QuickTileId.audio:
        toggleMute();
    }
  }

  /// Packs visible tiles greedily into 4-column rows (span 1, 2, or 4),
  /// honoring explicit [QsTileConfig.newRow] breaks.
  static List<List<QsTileConfig>> _packRows(List<QsTileConfig> tiles) {
    final rows = <List<QsTileConfig>>[];
    var current = <QsTileConfig>[];
    var used = 0;
    for (final tile in tiles) {
      if (!tile.visible) continue;
      final s = tile.span.clamp(1, 4);
      if (current.isNotEmpty && (tile.newRow || used + s > 4)) {
        rows.add(current);
        current = <QsTileConfig>[];
        used = 0;
      }
      current.add(tile);
      used += s;
      if (used >= 4) {
        rows.add(current);
        current = <QsTileConfig>[];
        used = 0;
      }
    }
    if (current.isNotEmpty) {
      rows.add(current);
    }
    return rows;
  }

  static int _rowOfKey(List<QsTileConfig> tiles, String key) {
    final rows = _packRows(tiles);
    for (var r = 0; r < rows.length; r++) {
      for (final t in rows[r]) {
        if (t.key == key) return r;
      }
    }
    return -1;
  }

  List<List<QsTileConfig>> get packedTileRows => _packRows(_tileConfigs);

  /// Dynamic base QS card height based on actual packed rows (+ optional edit footer).
  int computeBasePanelHeight({bool editing = false}) {
    final rowCount = packedTileRows.length;
    final tilesH = rowCount == 0 ? 60 : (rowCount * 60 + (rowCount - 1) * 10);
    if (!editing) {
      // Base: 14 top pad + 34 utility bar + 14 gap before tiles + 14 bottom pad = 76
      // Brightness slider: +36, Volume slider: +36, 12 gap after utility bar when any slider present,
      // +10 gap between sliders when both are present.
      var headerAndSliders = 76;
      if (hasLightControl && hasAudioOutput) {
        headerAndSliders += 12 + 36 + 10 + 36;
      } else if (hasLightControl || hasAudioOutput) {
        headerAndSliders += 12 + 36;
      }
      return headerAndSliders + tilesH;
    }
    // In edit mode: sliders hidden, replaced by edit header + bordered grid + always-visible hidden tray
    // 14 top + 34 edit bar + 8 gap + 18 hint + 10 gap + 18 grid border pad + tilesH + 12 gap + 120 hidden tray + 14 bottom
    const hiddenTrayH = 132;
    return 116 + tilesH + hiddenTrayH;
  }

  void reloadExternalTiles({bool notify = true}) {
    final loaded = _externalTileService.loadAll();
    final nextMap = <String, ExternalTileSpec>{
      for (final spec in loaded) spec.id: spec,
    };
    final builtinKeys = {for (final d in _defaultTileConfigs) d.key};
    _externalTiles = nextMap;

    // Remove deleted external tiles while preserving order of existing ones.
    _tileConfigs = [
      for (final cfg in _tileConfigs)
        if (!cfg.isExternal || nextMap.containsKey(cfg.key)) cfg,
    ];
    final presentKeys = {for (final cfg in _tileConfigs) cfg.key};
    for (final spec in loaded) {
      if (builtinKeys.contains(spec.id) || presentKeys.contains(spec.id)) {
        continue;
      }
      _tileConfigs.add(QsTileConfig(
        key: spec.id,
        builtinId: null,
        span: spec.defaultSpan,
        visible: true,
      ));
    }

    unawaited(_refreshExternalToggleStates());
    if (notify) notifyListeners();
  }

  Future<void> _refreshExternalToggleStates() async {
    var changed = false;
    for (final spec in _externalTiles.values) {
      if (spec.kind != ExternalTileKind.toggle || spec.statusExec == null) {
        continue;
      }
      final active = await _externalTileService.checkToggleStatus(spec);
      if (_externalTileActive[spec.id] != active) {
        _externalTileActive[spec.id] = active;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  Future<void> triggerExternalTile(String key, {bool alt = false}) async {
    final spec = _externalTiles[key];
    if (spec == null) return;
    final cmd = (alt && spec.altExec != null) ? spec.altExec! : spec.exec;
    if (spec.closePanel) {
      await closePanel();
      await Future<void>.delayed(const Duration(milliseconds: 140));
    }
    await _externalTileService.launchCommand(cmd);
    if (spec.kind == ExternalTileKind.toggle && spec.statusExec != null) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      await _refreshExternalToggleStates();
    }
  }

  void _loadTileLayout() {
    final saved = _layoutService.load();
    final builtinByKey = {
      for (final d in _defaultTileConfigs) d.key: d,
    };
    if (saved == null) {
      _tileConfigs = [
        ..._defaultTileConfigs,
        for (final spec in _externalTiles.values)
          if (!builtinByKey.containsKey(spec.id))
            QsTileConfig(
              key: spec.id,
              builtinId: null,
              span: spec.defaultSpan,
              visible: true,
            ),
      ];
      return;
    }
    final seen = <String>{};
    final merged = <QsTileConfig>[];
    for (final e in saved) {
      if (seen.contains(e.id)) continue;
      final builtin = builtinByKey[e.id];
      if (builtin != null) {
        seen.add(e.id);
        merged.add(QsTileConfig(
          key: builtin.key,
          builtinId: builtin.builtinId,
          span: e.span == 1 ? 1 : 2,
          visible: e.visible,
          pinnedToBar: e.pinnedToBar,
          newRow: e.newRow,
        ));
      } else if (_externalTiles.containsKey(e.id)) {
        seen.add(e.id);
        merged.add(QsTileConfig(
          key: e.id,
          builtinId: null,
          span: e.span == 1 ? 1 : 2,
          visible: e.visible,
          pinnedToBar: e.pinnedToBar,
          newRow: e.newRow,
        ));
      }
    }
    for (final d in _defaultTileConfigs) {
      if (!seen.contains(d.key)) merged.add(d);
    }
    for (final spec in _externalTiles.values) {
      if (!seen.contains(spec.id) && !builtinByKey.containsKey(spec.id)) {
        merged.add(QsTileConfig(
          key: spec.id,
          builtinId: null,
          span: spec.defaultSpan,
          visible: true,
        ));
      }
    }
    _tileConfigs = merged;
  }

  void _saveTileLayout() {
    _layoutService.save(
      _tileConfigs
          .map((t) => QsTileLayoutEntry(
                id: t.key,
                span: t.span,
                visible: t.visible,
                pinnedToBar: t.pinnedToBar,
                newRow: t.newRow,
              ))
          .toList(growable: false),
    );
  }

  void setTileSpan(String key, int span) {
    final clamped = span == 1 ? 1 : 2;
    final idx = _tileConfigs.indexWhere((t) => t.key == key);
    if (idx < 0 || _tileConfigs[idx].span == clamped) return;
    _pushTileUndo();
    _tileConfigs[idx] = _tileConfigs[idx].copyWith(span: clamped);
    _saveTileLayout();
    notifyListeners();
  }

  void toggleTileSpan(String key) {
    final idx = _tileConfigs.indexWhere((t) => t.key == key);
    if (idx < 0) return;
    setTileSpan(key, _tileConfigs[idx].span == 1 ? 2 : 1);
  }

  void setTileVisible(String key, bool visible) {
    final idx = _tileConfigs.indexWhere((t) => t.key == key);
    if (idx < 0) return;
    if (_tileConfigs[idx].visible == visible) return;
    _pushTileUndo();
    _tileConfigs[idx] = _tileConfigs[idx].copyWith(
      visible: visible,
      newRow: visible ? _tileConfigs[idx].newRow : false,
    );
    _saveTileLayout();
    notifyListeners();
  }

  void reorderTile(String fromKey, String toKey, {int? targetRow}) {
    if (fromKey == toKey) return;
    final fromIdx = _tileConfigs.indexWhere((t) => t.key == fromKey);
    final toIdx = _tileConfigs.indexWhere((t) => t.key == toKey);
    if (fromIdx < 0 || toIdx < 0) return;

    List<QsTileConfig> buildCandidate(
      int insertAt, {
      bool setNewRow = false,
      bool clearTargetNewRow = false,
    }) {
      final next = List<QsTileConfig>.from(_tileConfigs);
      final item = next.removeAt(fromIdx).copyWith(newRow: setNewRow);
      final clamped = insertAt.clamp(0, next.length);
      if (clearTargetNewRow &&
          clamped < next.length &&
          next[clamped].key == toKey) {
        next[clamped] = next[clamped].copyWith(newRow: false);
      }
      next.insert(clamped, item);
      return next;
    }

    List<QsTileConfig> chosen;
    if (targetRow == null) {
      chosen = buildCandidate(toIdx);
    } else if (fromIdx < toIdx) {
      // Dragging forward/downward: inserting after toKey can spill a tile onto
      // the row below targetRow when toKey's row is already full. If inserting
      // before toKey lands cleanly on targetRow, prefer that.
      final after = buildCandidate(toIdx);
      if (_rowOfKey(after, fromKey) > targetRow) {
        final before = buildCandidate(toIdx - 1, clearTargetNewRow: true);
        if (_rowOfKey(before, fromKey) == targetRow) {
          chosen = before;
        } else {
          final beforeBreak = buildCandidate(
            toIdx - 1,
            setNewRow: true,
            clearTargetNewRow: true,
          );
          chosen = _rowOfKey(beforeBreak, fromKey) == targetRow
              ? beforeBreak
              : after;
        }
      } else {
        chosen = after;
      }
    } else {
      // Dragging backward/leftward/upward: inserting before toKey can get
      // pulled up into a previous partially-filled row (e.g. 1x1 pulled into
      // an open 4th column above). Set newRow when needed to stay on targetRow.
      final before = buildCandidate(toIdx, clearTargetNewRow: true);
      if (_rowOfKey(before, fromKey) < targetRow) {
        final beforeBreak = buildCandidate(
          toIdx,
          setNewRow: true,
          clearTargetNewRow: true,
        );
        chosen = _rowOfKey(beforeBreak, fromKey) == targetRow
            ? beforeBreak
            : before;
      } else {
        chosen = before;
      }
    }

    _pushTileUndo();
    _tileConfigs = chosen;
    _saveTileLayout();
    notifyListeners();
  }

  void moveTileAfter(String fromKey, String afterKey) {
    if (fromKey == afterKey) return;
    final fromIdx = _tileConfigs.indexWhere((t) => t.key == fromKey);
    final afterIdx = _tileConfigs.indexWhere((t) => t.key == afterKey);
    if (fromIdx < 0 || afterIdx < 0) return;
    final targetIdx = fromIdx < afterIdx ? afterIdx : afterIdx + 1;
    if (fromIdx == targetIdx && !_tileConfigs[fromIdx].newRow) return;
    _pushTileUndo();
    final item = _tileConfigs.removeAt(fromIdx).copyWith(newRow: false);
    _tileConfigs.insert(targetIdx.clamp(0, _tileConfigs.length), item);
    _saveTileLayout();
    notifyListeners();
  }

  void undoTileLayout() {
    if (_tileUndoStack.isEmpty) return;
    _tileConfigs = _tileUndoStack.removeLast();
    _saveTileLayout();
    notifyListeners();
  }

  void resetTileLayout() {
    _pushTileUndo();
    _tileConfigs = [
      ..._defaultTileConfigs,
      for (final spec in _externalTiles.values)
        QsTileConfig(
          key: spec.id,
          builtinId: null,
          span: spec.defaultSpan,
          visible: true,
        ),
    ];
    _saveTileLayout();
    notifyListeners();
  }

  LightChannel _lightChannel = LightChannel.display;
  final Map<LightChannel, double> _lightLevels = {
    LightChannel.display: 0.5,
    LightChannel.externalDisplay: 0.5,
    LightChannel.flashlight: 0.0,
    LightChannel.keyboard: 0.0,
  };
  Set<LightChannel> _availableLightChannels = const {};
  bool _autoBrightness = false;
  bool _hasAmbientLightSensor = false;

  bool _wifiEnabled = false;
  bool _wifiScanning = false;
  String? _wifiConnectingId;
  String? _wifiErrorMessage;
  bool _bluetoothEnabled = false;
  bool _bluetoothScanning = false;
  String? _bluetoothConnectingId;
  String? _bluetoothErrorMessage;
  BluetoothPairingRequest? _bluetoothPairingRequest;
  bool _dndEnabled = false;
  bool _darkThemeEnabled = true;
  bool _autoRotateEnabled = false;
  bool _nightLightEnabled = false;
  bool _hasAccelerometer = false;
  bool _hasNightLight = false;
  ProxyConfig _proxyConfig = const ProxyConfig();

  BatterySnapshot _batterySnapshot = const BatterySnapshot(
    devices: [],
    activeProfile: 'balanced',
    availableProfiles: [],
    profileBackend: 'none',
  );

  int _powerMenuRequestNonce = 0;

  List<QuickConnectItem> _internetNetworks = const [];
  List<QuickConnectItem> _bluetoothDevices = const [];
  List<AudioDeviceItem> _audioDevices = const [];

  void _onPopoverChanged() {
    if (popover.isOpen) {
      reloadExternalTiles(notify: false);
    } else {
      stopAllPanelScans();
    }
    notifyListeners();
  }

  Future<void> start() async {
    reloadExternalTiles(notify: false);
    _loadTileLayout();
    _netSub = _network.snapshots.listen(_onNetwork);
    _btSub = _bluetooth.snapshots.listen(_onBluetooth);
    _audioSub = _audio.devices.listen(_onAudio);
    _lightSub = _light.snapshots.listen(_onLight);
    _batterySub = _battery.snapshots.listen(_onBattery);
    _sysSub = _system.snapshots.listen(_onSystem);
    _proxySub = _proxy.snapshots.listen(_onProxy);
    _powerMenuSub = _system.powerMenuRequests.listen((_) {
      unawaited(openWithPowerMenu());
    });

    await Future.wait([
      _network.start(),
      _bluetooth.start(),
      _audio.start(),
      _light.start(),
      _battery.start(),
      _system.start(),
      _proxy.start(),
    ]);
  }

  void _onNetwork(NetworkSnapshot s) {
    _wifiEnabled = s.wifiEnabled;
    _wifiScanning = s.scanning;
    _wifiConnectingId = s.connectingId;
    _wifiErrorMessage = s.errorMessage;
    _internetNetworks = [
      for (final item in s.items)
        QuickConnectItem(
          id: item.id,
          name: item.name,
          subtitle: item.subtitle,
          detailLines: item.detailLines,
          connected: item.connected,
          saved: item.saved,
          requiresPassword: item.requiresPassword,
          security: item.isWifi ? item.security : null,
          securityLabel: item.isWifi
              ? NetworkService.localizedSecurityLabel(item.security)
              : null,
          strength: item.isWifi ? item.strength : null,
        ),
    ];
    notifyListeners();
  }

  void _onBluetooth(BluetoothSnapshot s) {
    _bluetoothEnabled = s.powered;
    _bluetoothScanning = s.discovering;
    _bluetoothConnectingId = s.connectingPath;
    _bluetoothErrorMessage = s.errorMessage;
    _bluetoothPairingRequest = s.pairingRequest;
    _bluetoothDevices = [
      for (final d in s.devices)
        QuickConnectItem(
          id: d.path,
          name: d.name,
          subtitle: d.subtitle,
          detailLines: d.detailLines,
          connected: d.connected,
          saved: d.paired,
          bluetoothKind: d.kind,
        ),
    ];
    notifyListeners();
  }

  void _onAudio(List<AudioDeviceData> list) {
    _audioDevices = [
      for (final d in list)
        AudioDeviceItem(
          id: d.id,
          name: d.name,
          subtitle: d.subtitle,
          isInput: d.isInput,
          volume: d.volume,
          muted: d.muted,
          isDefault: d.isDefault,
        ),
    ];
    notifyListeners();
  }

  void _onLight(LightSnapshot s) {
    for (final entry in s.levels.entries) {
      _lightLevels[_fromLightId(entry.key)] = entry.value;
    }
    _availableLightChannels = {
      for (final ch in s.availableChannels) _fromLightId(ch),
    };
    if (_availableLightChannels.isNotEmpty &&
        !_availableLightChannels.contains(_lightChannel)) {
      const preferredOrder = [
        LightChannel.display,
        LightChannel.externalDisplay,
        LightChannel.keyboard,
        LightChannel.flashlight,
      ];
      _lightChannel = preferredOrder.firstWhere(
        _availableLightChannels.contains,
        orElse: () => _availableLightChannels.first,
      );
    }
    _autoBrightness = s.autoBrightness;
    _hasAmbientLightSensor = s.hasAmbientLightSensor;
    notifyListeners();
  }

  void _onBattery(BatterySnapshot s) {
    _batterySnapshot = s;
    notifyListeners();
  }

  void _onSystem(SystemControlSnapshot s) {
    _dndEnabled = s.dndEnabled;
    _darkThemeEnabled = s.darkThemeEnabled;
    _autoRotateEnabled = s.autoRotateEnabled;
    _nightLightEnabled = s.nightLightEnabled;
    _hasAccelerometer = s.hasAccelerometer;
    _hasNightLight = s.hasNightLight;
    notifyListeners();
  }

  void _onProxy(ProxyConfig cfg) {
    _proxyConfig = cfg;
    notifyListeners();
  }

  static LightChannel _fromLightId(LightChannelId id) => switch (id) {
        LightChannelId.display => LightChannel.display,
        LightChannelId.externalDisplay => LightChannel.externalDisplay,
        LightChannelId.flashlight => LightChannel.flashlight,
        LightChannelId.keyboard => LightChannel.keyboard,
      };

  static LightChannelId _toLightId(LightChannel ch) => switch (ch) {
        LightChannel.display => LightChannelId.display,
        LightChannel.externalDisplay => LightChannelId.externalDisplay,
        LightChannel.flashlight => LightChannelId.flashlight,
        LightChannel.keyboard => LightChannelId.keyboard,
      };

  int? get viewId => popover.viewId;
  bool get isOpen => popover.isOpen;
  int get powerMenuRequestNonce => _powerMenuRequestNonce;

  LightChannel get lightChannel => _lightChannel;
  double get lightValue => _lightLevels[_lightChannel] ?? 0.5;
  double lightLevelFor(LightChannel ch) => _lightLevels[ch] ?? 0.0;
  Set<LightChannel> get availableLightChannels => _availableLightChannels;
  bool get hasLightControl => _availableLightChannels.isNotEmpty;
  bool get hasAudioOutput => _audioDevices.any((d) => !d.isInput);
  bool get autoBrightness => _autoBrightness;
  bool get hasAmbientLightSensor => _hasAmbientLightSensor;

  AudioDeviceItem? get activeAudioOutput =>
      _audioDevices.where((d) => !d.isInput && d.isDefault).firstOrNull ??
      _audioDevices.where((d) => !d.isInput).firstOrNull;

  double get volume => activeAudioOutput?.effectiveVolume ?? 0.0;
  bool get muted => activeAudioOutput?.muted ?? true;
  bool get wifiEnabled => _wifiEnabled;
  bool get bluetoothEnabled => _bluetoothEnabled;
  bool get dndEnabled => _dndEnabled;
  bool get darkThemeEnabled => _darkThemeEnabled;
  bool get autoRotateEnabled => _autoRotateEnabled;
  bool get nightLightEnabled => _nightLightEnabled;
  bool get hasAccelerometer => _hasAccelerometer;
  bool get hasNightLight => _hasNightLight;
  ProxyConfig get proxyConfig => _proxyConfig;
  bool get proxyEnabled => _proxyConfig.isEnabled;
  ProxyMode get proxyMode => _proxyConfig.mode;
  String get proxyEndpointSummary {
    if (_proxyConfig.mode == ProxyMode.auto) {
      return _proxyConfig.autoconfigUrl;
    }
    return _proxyConfig.primaryEndpoint;
  }

  // Battery & Power Profile getters
  List<BatteryDeviceData> get batteryDevices => _batterySnapshot.devices;
  BatteryDeviceData? get primaryBattery => _batterySnapshot.primaryBattery;
  int? get batteryPercent => primaryBattery?.percentage;
  bool get batteryCharging => primaryBattery?.isCharging ?? false;
  String get activePowerProfile => _batterySnapshot.activeProfile;
  List<String> get availablePowerProfiles => _batterySnapshot.availableProfiles;
  String get powerProfileBackend => _batterySnapshot.profileBackend;

  List<QuickConnectItem> get internetNetworks => _internetNetworks;
  List<QuickConnectItem> get bluetoothDevices => _bluetoothDevices;
  List<AudioDeviceItem> get audioOutputs =>
      _audioDevices.where((d) => !d.isInput).toList();
  List<AudioDeviceItem> get audioInputs =>
      _audioDevices.where((d) => d.isInput).toList();

  List<QuickConnectItem> get connectedInternets => _wifiEnabled
      ? _internetNetworks.where((e) => e.connected).toList()
      : _internetNetworks
          .where((e) => e.connected && !e.id.startsWith('wifi:'))
          .toList();
  List<QuickConnectItem> get connectedBluetooths => _bluetoothEnabled
      ? _bluetoothDevices.where((e) => e.connected).toList()
      : const [];

  QuickConnectItem? get activeInternet => connectedInternets.firstOrNull;
  QuickConnectItem? get activeBluetooth => connectedBluetooths.firstOrNull;

  bool isScanning(QuickTileId id) => switch (id) {
        QuickTileId.internet => _wifiScanning,
        QuickTileId.bluetooth => _bluetoothScanning,
        _ => false,
      };

  String? connectingId(QuickTileId id) => switch (id) {
        QuickTileId.internet => _wifiConnectingId,
        QuickTileId.bluetooth => _bluetoothConnectingId,
        _ => null,
      };

  String? errorMessage(QuickTileId id) => switch (id) {
        QuickTileId.internet => _wifiErrorMessage,
        QuickTileId.bluetooth => _bluetoothErrorMessage,
        _ => null,
      };

  BluetoothPairingRequest? get bluetoothPairingRequest =>
      _bluetoothPairingRequest;

  void clearError(QuickTileId id) {
    if (id == QuickTileId.internet) {
      _network.clearError();
    } else if (id == QuickTileId.bluetooth) {
      _bluetooth.clearError();
    }
  }

  void respondBluetoothPairing({required bool accept, String? input}) {
    _bluetooth.respondToPairing(accept: accept, input: input);
  }

  void Function(bool active)? onTextInputFocusChanged;

  void setPopoverKeyboardExclusive(bool exclusive) {
    unawaited(popover.setKeyboardExclusive(exclusive));
    onTextInputFocusChanged?.call(exclusive);
  }

  bool isOpenOn(String? output) => popover.isOpenOn(output);

  Future<void> togglePanel({String? output, int parentView = 0}) async {
    _postOpenRefreshTimer?.cancel();
    _postOpenRefreshTimer = null;
    if (popover.isOpen && output != null && !popover.isOpenOn(output)) {
      await popover.close();
    }
    final wasOpen = popover.isOpen;
    if (wasOpen) {
      onTextInputFocusChanged?.call(false);
    }
    await popover.toggle(
      width: panelWidth,
      height: computeBasePanelHeight(),
      output: output,
      parentView: parentView,
    );
    if (!wasOpen && popover.isOpen) {
      final stale = DateTime.now().difference(_lastPostOpenRefresh) >
          const Duration(seconds: 20);
      if (stale) {
        _postOpenRefreshTimer = Timer(
          popover.animDuration + const Duration(milliseconds: 220),
          () {
            if (!popover.isOpen) return;
            _lastPostOpenRefresh = DateTime.now();
            // Services are live-subscribed via D-Bus/streams; only trigger a
            // light background refresh if stale and well after the open anim.
            unawaited(_network.refresh());
            if (_wifiEnabled &&
                _network.current.items.where((e) => e.isWifi).length <= 1) {
              unawaited(_network.requestScan(enableIfOff: false));
            }
            unawaited(_battery.refresh());
          },
        );
      }
    }
  }

  Future<void> openWithPowerMenu() async {
    if (!popover.isOpen) {
      await popover.toggle(
        width: panelWidth,
        height: computeBasePanelHeight(),
      );
    }
    _powerMenuRequestNonce++;
    notifyListeners();
  }

  Future<void> closePanel() async {
    _postOpenRefreshTimer?.cancel();
    _postOpenRefreshTimer = null;
    stopAllPanelScans();
    onTextInputFocusChanged?.call(false);
    await popover.close();
  }

  void handleViewClosed(int closedViewId) {
    _postOpenRefreshTimer?.cancel();
    _postOpenRefreshTimer = null;
    stopAllPanelScans();
    onTextInputFocusChanged?.call(false);
    popover.handleViewClosed(closedViewId);
  }

  void startPanelScan(QuickTileId tile) {
    if (tile == QuickTileId.internet) {
      unawaited(_network.startPeriodicScan());
    } else if (tile == QuickTileId.bluetooth) {
      unawaited(_bluetooth.startContinuousScan());
    } else if (tile == QuickTileId.battery) {
      unawaited(_battery.refresh());
    }
  }

  void stopPanelScan(QuickTileId tile) {
    if (tile == QuickTileId.internet) {
      _network.stopPeriodicScan();
    } else if (tile == QuickTileId.bluetooth) {
      unawaited(_bluetooth.stopScan());
    }
  }

  void stopAllPanelScans() {
    _network.stopPeriodicScan();
    if (_bluetoothScanning) {
      unawaited(_bluetooth.stopScan());
    }
  }

  void setPowerProfile(String profile) {
    unawaited(_battery.setPowerProfile(profile));
  }

  void selectLightChannel(LightChannel channel) {
    if (_lightChannel == channel) return;
    _lightChannel = channel;
    notifyListeners();
  }

  void setLightValue(double v) {
    final next = v.clamp(0.0, 1.0);
    if ((next - lightValue).abs() < 0.002 && next > 0.0 && next < 1.0) return;
    _lightLevels[_lightChannel] = next;
    notifyListeners();
    unawaited(_light.setLevel(_toLightId(_lightChannel), next));
  }

  void toggleAutoBrightness() {
    unawaited(_light.setAutoBrightness(!_autoBrightness));
  }

  void resetAutoBrightnessCurve() {
    unawaited(_light.resetAutoBrightnessCurve());
  }

  void triggerPowerAction(PowerAction action) {
    unawaited(closePanel());
    final sysAction = switch (action) {
      PowerAction.lock => SystemPowerAction.lock,
      PowerAction.logout => SystemPowerAction.logout,
      PowerAction.suspend => SystemPowerAction.suspend,
      PowerAction.reboot => SystemPowerAction.reboot,
      PowerAction.powerOff => SystemPowerAction.powerOff,
    };
    unawaited(_system.triggerPowerAction(sysAction));
  }

  void setVolume(double v) {
    final out = activeAudioOutput;
    if (out == null) return;
    setAudioDeviceVolume(out.id, v);
  }

  void toggleMute() {
    final out = activeAudioOutput;
    if (out == null) return;
    toggleAudioDeviceMute(out.id);
  }

  void setAudioDeviceVolume(String deviceId, double v) {
    final next = v.clamp(0.0, 1.0);
    final target = _audioDevices.where((d) => d.id == deviceId).firstOrNull;
    final wasMuted = target?.muted ?? false;
    _audioDevices = [
      for (final d in _audioDevices)
        if (d.id == deviceId)
          d.copyWith(volume: next, muted: next <= 0.005)
        else
          d,
    ];
    notifyListeners();
    unawaited(_audio.setVolume(deviceId, next));
    if (wasMuted && next > 0.005) {
      unawaited(_audio.setMute(deviceId, false));
    }
  }

  /// Plays the volume feedback sound once an adjustment is finished (pointer
  /// released, wheel notch applied, key step applied).
  void commitVolumeSound() {
    final out = activeAudioOutput;
    if (out == null || out.muted || out.volume <= 0.005) return;
    unawaited(_sound?.playVolumeChange());
  }

  void toggleAudioDeviceMute(String deviceId) {
    final target = _audioDevices.where((d) => d.id == deviceId).firstOrNull;
    if (target == null) return;
    final nextMuted = !target.muted;
    _audioDevices = [
      for (final d in _audioDevices)
        if (d.id == deviceId) d.copyWith(muted: nextMuted) else d,
    ];
    notifyListeners();
    unawaited(_audio.setMute(deviceId, nextMuted));
    if (!target.isInput && !nextMuted && target.volume > 0.005) {
      unawaited(_sound?.playVolumeChange());
    }
  }

  void setDefaultAudioDevice(String deviceId) {
    final target = _audioDevices.where((d) => d.id == deviceId).firstOrNull;
    if (target == null) return;
    _audioDevices = [
      for (final d in _audioDevices)
        if (d.isInput == target.isInput)
          d.copyWith(isDefault: d.id == deviceId)
        else
          d,
    ];
    notifyListeners();
    unawaited(_audio.setDefault(deviceId));
  }

  void toggleWifi() {
    unawaited(_network.setWifiEnabled(!_wifiEnabled));
  }

  void toggleBluetooth() {
    unawaited(_bluetooth.setPowered(!_bluetoothEnabled));
  }

  void toggleDnd() {
    unawaited(_system.setDnd(!_dndEnabled));
  }

  void toggleDarkTheme() {
    unawaited(_system.setDarkTheme(!_darkThemeEnabled));
  }

  void toggleAutoRotate() {
    unawaited(_system.setAutoRotate(!_autoRotateEnabled));
  }

  void toggleNightLight() {
    unawaited(_system.setNightLight(!_nightLightEnabled));
  }

  Future<bool> toggleProxy() => _proxy.toggleEnabled();

  void triggerScan(QuickTileId tile) {
    if (tile == QuickTileId.internet) {
      unawaited(_network.requestScan());
    } else if (tile == QuickTileId.bluetooth) {
      unawaited(_bluetooth.startContinuousScan());
    } else if (tile == QuickTileId.battery) {
      unawaited(_battery.refresh());
    }
  }

  void connectItem(QuickTileId tile, String itemId) {
    switch (tile) {
      case QuickTileId.internet:
        unawaited(_network.connect(itemId));
      case QuickTileId.bluetooth:
        unawaited(_bluetooth.connectDevice(itemId));
      case QuickTileId.audio:
        setDefaultAudioDevice(itemId);
      default:
        return;
    }
  }

  void connectWifiWithPassword(String itemId, String password) {
    unawaited(_network.connect(itemId, password: password));
  }

  void forgetItem(QuickTileId tile, String itemId) {
    switch (tile) {
      case QuickTileId.internet:
        unawaited(_network.forget(itemId));
      case QuickTileId.bluetooth:
        unawaited(_bluetooth.forgetDevice(itemId));
      default:
        return;
    }
  }

  void disconnectItem(QuickTileId tile, String itemId) {
    switch (tile) {
      case QuickTileId.internet:
        unawaited(_network.disconnect(itemId));
      case QuickTileId.bluetooth:
        unawaited(_bluetooth.disconnectDevice(itemId));
      case QuickTileId.audio:
        toggleAudioDeviceMute(itemId);
      default:
        return;
    }
  }

  void disconnectActive(QuickTileId tile) {
    switch (tile) {
      case QuickTileId.internet:
        unawaited(_network.disconnectAll());
      case QuickTileId.bluetooth:
        unawaited(_bluetooth.disconnectAll());
      case QuickTileId.audio:
        toggleMute();
      default:
        return;
    }
  }

  Future<void> refreshForLocale() async {
    await Future.wait([
      _network.refresh(),
      _bluetooth.refresh(),
      _battery.refresh(),
      _audio.refresh(),
    ]);
  }

  @override
  void dispose() {
    _postOpenRefreshTimer?.cancel();
    stopAllPanelScans();
    _netSub?.cancel();
    _btSub?.cancel();
    _audioSub?.cancel();
    _lightSub?.cancel();
    _batterySub?.cancel();
    _sysSub?.cancel();
    _proxySub?.cancel();
    _powerMenuSub?.cancel();
    popover.removeListener(_onPopoverChanged);
    popover.dispose();
    super.dispose();
  }
}
