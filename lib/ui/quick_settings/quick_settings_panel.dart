import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scroll_animator/scroll_animator.dart';
import '../../l10n/l10n.dart';
import '../../services/battery_service.dart';
import '../../services/bluetooth_service.dart';
import '../../services/external_tile_service.dart';
import '../../services/proxy_service.dart';
import '../../state/quick_settings_controller.dart';
import '../theme/marial_theme.dart';
import '../widgets/marial_animated_icons.dart';
import '../widgets/marial_button_group.dart';
import '../widgets/marial_interaction.dart';
import '../widgets/marial_marquee_text.dart';
import '../widgets/marial_paced_progress_bar.dart';
import '../widgets/marial_popover_shell.dart';
import '../widgets/marial_slider.dart';
import '../widgets/marial_status_icons.dart';

part 'qs_morphing_menu.dart';
part 'qs_tiles_and_controls.dart';
part 'qs_audio_card.dart';
part 'qs_network_bluetooth_card.dart';
part 'qs_battery_card.dart';

@visibleForTesting
double computeQuickTileExpandedHeight({
  required int extraConnectedCount,
  required int candidateCount,
  required int expandedDetailLineCount,
  required bool expandedDetailHasForgetAction,
  required bool hasPrompt,
  required bool hasError,
  double? maxAvailable,
}) {
  const headerH = 56.0;
  const dividerH = 2.0;
  const rowH = 46.0;
  const rowGap = 4.0;
  const detailRowH = 22.5;
  const detailRowGap = 2.0;

  final extraH = extraConnectedCount == 0
      ? 0.0
      : (extraConnectedCount * rowH + (extraConnectedCount - 1) * rowGap + 8.0);
  final hasDetailBlock =
      expandedDetailLineCount > 0 || expandedDetailHasForgetAction;
  final detailLinesH = expandedDetailLineCount == 0
      ? 0.0
      : (expandedDetailLineCount * detailRowH +
          (expandedDetailLineCount - 1) * detailRowGap);
  final detailH = hasDetailBlock
      ? (24.0 + detailLinesH + (expandedDetailHasForgetAction ? 32.0 : 0.0))
      : 0.0;
  final candidateRows = candidateCount.clamp(0, 4);
  final candidatesH = candidateRows == 0
      ? 44.0
      : (candidateRows * rowH + (candidateRows - 1) * rowGap + 20.0);
  final promptExtra = hasPrompt ? 142.0 : 0.0;
  final errorExtra = hasError ? 44.0 : 0.0;

  final desired = headerH +
      detailH +
      extraH +
      dividerH +
      promptExtra +
      errorExtra +
      candidatesH;
  if (maxAvailable == null) {
    return math.max(104.0, desired);
  }
  return desired.clamp(104.0, math.max(104.0, maxAvailable));
}

class QuickSettingsPanel extends StatefulWidget {
  const QuickSettingsPanel({
    super.key,
    required this.controller,
  });

  final QuickSettingsController controller;

  @override
  State<QuickSettingsPanel> createState() => _QuickSettingsPanelState();
}

class _QuickSettingsPanelState extends State<QuickSettingsPanel>
    with TickerProviderStateMixin {
  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _lightBtnKey = GlobalKey();
  final GlobalKey _powerBtnKey = GlobalKey();
  final GlobalKey _volumeRowKey = GlobalKey();
  final Map<QuickTileId, GlobalKey> _tileKeys = {
    QuickTileId.internet: GlobalKey(),
    QuickTileId.bluetooth: GlobalKey(),
    QuickTileId.battery: GlobalKey(),
  };
  int _lastPowerMenuNonce = 0;

  late final AnimationController _expandAnim;
  late final CurvedAnimation _expandCurve;
  late final AnimationController _lightMenuAnim;
  late final CurvedAnimation _lightMenuCurve;
  late final AnimationController _powerMenuAnim;
  late final CurvedAnimation _powerMenuCurve;

  QuickTileId? _expandedTile;
  Rect? _sourceRect;
  Rect? _targetRect;
  bool _sourceCompact = false;
  double _sourceWidth = 0.0;
  String? _expandedDetailId;
  bool _hasPromptOpen = false;
  bool _closingOverlay = false;

  bool _lightMenuOpen = false;
  bool _closingLightMenu = false;
  Rect? _lightBtnRect;

  bool _powerMenuOpen = false;
  bool _closingPowerMenu = false;
  Rect? _powerBtnRect;
  bool _editingTiles = false;
  String? _selectedEditTile;
  String? _draggingTileId;
  final GlobalKey _tileGridKey = GlobalKey();
  DateTime? _lastDragReorderAt;
  String? _lastDragSwapTargetId;
  String? _resizingTileId;
  double? _resizeLiveWidth;
  bool _blurApplied = false;

  static const double _panelOuterRadius = 24.0;
  static const double _expandedInset = 6.0;
  static const double _expandedBottomInset = 4.0;
  static const double _cardRadius = _panelOuterRadius - _expandedInset;
  static const double _panelPadding = 14.0;

  @override
  void initState() {
    super.initState();
    _expandAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      reverseDuration: const Duration(milliseconds: 220),
    )..addStatusListener((status) {
        if (status == AnimationStatus.dismissed &&
            _closingOverlay &&
            mounted) {
          setState(() {
            _closingOverlay = false;
            _expandedTile = null;
            _sourceRect = null;
            _targetRect = null;
            _expandedDetailId = null;
          });
        }
      });
    _expandCurve = MarialTheme.curved(_expandAnim);

    _lightMenuAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 190),
      reverseDuration: const Duration(milliseconds: 180),
    )..addStatusListener((status) {
        if (status == AnimationStatus.dismissed &&
            _closingLightMenu &&
            mounted) {
          setState(() {
            _closingLightMenu = false;
            _lightMenuOpen = false;
            _lightBtnRect = null;
          });
        }
      });
    _lightMenuCurve = MarialTheme.curved(_lightMenuAnim);

    _powerMenuAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 210),
      reverseDuration: const Duration(milliseconds: 190),
    )..addStatusListener((status) {
        if (status == AnimationStatus.dismissed &&
            _closingPowerMenu &&
            mounted) {
          setState(() {
            _closingPowerMenu = false;
            _powerMenuOpen = false;
            _powerBtnRect = null;
          });
        }
      });
    _powerMenuCurve = MarialTheme.curved(_powerMenuAnim);

    widget.controller.popover.addListener(_onPopoverChanged);
    widget.controller.addListener(_onControllerUpdated);
    _lastPowerMenuNonce = widget.controller.powerMenuRequestNonce;
  }

  void _onControllerUpdated() {
    if (!mounted) return;
    final nonce = widget.controller.powerMenuRequestNonce;
    if (nonce != _lastPowerMenuNonce) {
      _lastPowerMenuNonce = nonce;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.controller.isOpen && !_powerMenuOpen) {
          _openPowerMenu();
        }
      });
    }
  }

  void _onPopoverChanged() {
    final popover = widget.controller.popover;
    if (!popover.isMounted || !popover.isVisible || popover.isClosing) {
      _blurApplied = false;
    }
    // Do not run sub-overlay close morphs simultaneously with the parent
    // popover exit animation; reset internal sub-overlay state silently once
    // the parent panel has finished hiding.
    if (!popover.isMounted &&
        (_expandedTile != null ||
            _lightMenuOpen ||
            _powerMenuOpen ||
            _expandedDetailId != null)) {
      _expandAnim.reset();
      _lightMenuAnim.reset();
      _powerMenuAnim.reset();
      widget.controller.clearTileUndoHistory();
      setState(() {
        _closingOverlay = false;
        _expandedTile = null;
        _sourceRect = null;
        _targetRect = null;
        _expandedDetailId = null;
        _hasPromptOpen = false;
        _closingLightMenu = false;
        _lightMenuOpen = false;
        _lightBtnRect = null;
        _closingPowerMenu = false;
        _powerMenuOpen = false;
        _powerBtnRect = null;
        _editingTiles = false;
        _selectedEditTile = null;
        _draggingTileId = null;
        _resizingTileId = null;
        _resizeLiveWidth = null;
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerUpdated);
    widget.controller.popover.removeListener(_onPopoverChanged);
    _expandCurve.dispose();
    _expandAnim.dispose();
    _lightMenuCurve.dispose();
    _lightMenuAnim.dispose();
    _powerMenuCurve.dispose();
    _powerMenuAnim.dispose();
    super.dispose();
  }

  double _computeTileExpandedHeight(QuickTileId id, {double? maxAvailable}) {
    final c = widget.controller;
    final items =
        id == QuickTileId.internet ? c.internetNetworks : c.bluetoothDevices;
    final connected = id == QuickTileId.internet
        ? c.connectedInternets
        : c.connectedBluetooths;
    final extraConnected = connected.length > 1 ? connected.length - 1 : 0;
    final candidates = items.where((e) => !e.connected).length;
    final primaryId = connected.firstOrNull?.id;
    final expandedItem = _expandedDetailId == null
        ? null
        : connected.where((e) => e.id == _expandedDetailId).firstOrNull;
    final detailLineCount = expandedItem?.detailLines.length ?? 0;
    final hasForget = expandedItem != null &&
        expandedItem.id == primaryId &&
        expandedItem.saved;
    final hasPrompt = (_hasPromptOpen && id == QuickTileId.internet) ||
        (id == QuickTileId.bluetooth && c.bluetoothPairingRequest != null);
    final hasError = c.errorMessage(id) != null;

    return computeQuickTileExpandedHeight(
      extraConnectedCount: extraConnected,
      candidateCount: candidates,
      expandedDetailLineCount: detailLineCount,
      expandedDetailHasForgetAction: hasForget,
      hasPrompt: hasPrompt,
      hasError: hasError,
      maxAvailable: maxAvailable,
    );
  }

  double _computeBatteryExpandedHeight({double? maxAvailable}) {
    final c = widget.controller;
    final primary = c.primaryBattery;
    final hasMetrics = primary != null &&
        (primary.energyRateW > 0.05 ||
            primary.temperatureC > 0.5 ||
            primary.healthPercent > 0.5);
    final metricsH = hasMetrics ? 38.0 : 0.0;
    final deviceRows = c.batteryDevices.length.clamp(1, 3);
    final devicesH = deviceRows * 46.0 + (deviceRows - 1) * 4.0 + 18.0;
    final ceiling = maxAvailable != null
        ? math.max(200.0, math.min(420.0, maxAvailable))
        : 360.0;
    // 58 header + 1 divider + metrics + 84 power mode + divider + devices
    return (58.0 + 1.0 + metricsH + 88.0 + devicesH).clamp(220.0, ceiling);
  }

  double _resolveExpandedCardHeight(QuickTileId id, {required double maxAvailable}) {
    return switch (id) {
      QuickTileId.audio => _targetRect?.height ?? 316.0,
      QuickTileId.battery =>
        _computeBatteryExpandedHeight(maxAvailable: maxAvailable),
      _ => _computeTileExpandedHeight(id, maxAvailable: maxAvailable),
    };
  }

  void _openTileOverlay(QuickTileId id) {
    if (_editingTiles) return;
    if (_lightMenuOpen) _closeLightMenu();
    if (_powerMenuOpen) _closePowerMenu();
    final stackBox = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final sourceKey =
        id == QuickTileId.audio ? _volumeRowKey : _tileKeys[id];
    final sourceBox =
        sourceKey?.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null || sourceBox == null || !stackBox.hasSize) return;

    final topLeft = sourceBox.localToGlobal(Offset.zero, ancestor: stackBox);
    final rawSrc = topLeft & sourceBox.size;

    final totalW = QuickSettingsController.panelWidth.toDouble();
    final surfaceH =
        widget.controller.popover.maxPopupHeight?.toDouble() ??
        stackBox.size.height;

    if (id == QuickTileId.audio) {
      // Z=2 floating Volume card: lifts slightly upward and extends downward
      // within the parent panel width.
      const expandedH = 316.0;
      final top = math.max(_expandedInset, rawSrc.top - 10.0);
      final dst = Rect.fromLTWH(
        _expandedInset,
        top,
        totalW - _expandedInset * 2,
        expandedH,
      );
      setState(() {
        _expandedTile = id;
        _sourceRect = rawSrc;
        _targetRect = dst;
        _sourceCompact = false;
        _sourceWidth = rawSrc.width;
        _expandedDetailId = null;
      });
    } else {
      // Unified Z=2 floating Tile card (Internet, Bluetooth, Battery):
      // lifts slightly above its source tile and extends smoothly downward
      // within the parent panel width, capped only by the screen bottom edge.
      _expandedDetailId = null;
      final preferredTop = math.max(_expandedInset, rawSrc.top - 8.0);
      final maxAvail =
          math.max(180.0, surfaceH - _expandedInset - _expandedBottomInset);
      final rawExpandedH = id == QuickTileId.battery
          ? _computeBatteryExpandedHeight(maxAvailable: maxAvail)
          : _computeTileExpandedHeight(id, maxAvailable: maxAvail);
      final maxTop = math.max(
        _expandedInset,
        surfaceH - rawExpandedH - _expandedBottomInset,
      );
      final top = math.min(preferredTop, maxTop);
      final expandedH = math.min(
        rawExpandedH,
        math.max(160.0, surfaceH - top - _expandedBottomInset),
      );
      final dst = Rect.fromLTWH(
        _expandedInset,
        top,
        totalW - _expandedInset * 2,
        expandedH,
      );
      final isCompact = rawSrc.width < 115.0;
      setState(() {
        _expandedTile = id;
        _sourceRect = rawSrc;
        _targetRect = dst;
        _sourceCompact = isCompact;
        _sourceWidth = rawSrc.width;
      });
    }
    widget.controller.startPanelScan(id);
    _closingOverlay = false;
    _expandAnim.forward(from: 0.0);
  }

  void _closeTileOverlay() {
    if (_expandedTile == null) return;
    widget.controller.setPopoverKeyboardExclusive(false);
    widget.controller.stopPanelScan(_expandedTile!);
    _hasPromptOpen = false;
    setState(() => _closingOverlay = true);
    _expandAnim.reverse();
  }

  void _onExpandedDetailChanged(String? itemId) {
    if (_expandedDetailId == itemId) return;
    setState(() => _expandedDetailId = itemId);
  }

  void _onPromptVisibilityChanged(bool visible) {
    if (_hasPromptOpen == visible) return;
    setState(() => _hasPromptOpen = visible);
  }

  void _openLightMenu() {
    if (_expandedTile != null) _closeTileOverlay();
    if (_powerMenuOpen) _closePowerMenu();
    final stackBox = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final btnBox =
        _lightBtnKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null || btnBox == null || !stackBox.hasSize) return;

    final topLeft = btnBox.localToGlobal(Offset.zero, ancestor: stackBox);
    setState(() {
      _closingLightMenu = false;
      _lightMenuOpen = true;
      _lightBtnRect = topLeft & btnBox.size;
    });
    _lightMenuAnim.forward(from: 0.0);
  }

  void _closeLightMenu() {
    if (!_lightMenuOpen) return;
    _closingLightMenu = true;
    _lightMenuAnim.reverse();
  }

  void _openPowerMenu() {
    if (_expandedTile != null) _closeTileOverlay();
    if (_lightMenuOpen) _closeLightMenu();
    final stackBox = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final btnBox =
        _powerBtnKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null || btnBox == null || !stackBox.hasSize) return;

    final topLeft = btnBox.localToGlobal(Offset.zero, ancestor: stackBox);
    setState(() {
      _closingPowerMenu = false;
      _powerMenuOpen = true;
      _powerBtnRect = topLeft & btnBox.size;
    });
    _powerMenuAnim.forward(from: 0.0);
  }

  void _closePowerMenu() {
    if (!_powerMenuOpen) return;
    _closingPowerMenu = true;
    _powerMenuAnim.reverse();
  }

  bool _handleEscape() {
    if (_powerMenuOpen) {
      _closePowerMenu();
      return true;
    }
    if (_lightMenuOpen) {
      _closeLightMenu();
      return true;
    }
    if (_expandedTile != null) {
      _closeTileOverlay();
      return true;
    }
    if (_editingTiles) {
      setState(() {
        _editingTiles = false;
        _selectedEditTile = null;
      });
      return true;
    }
    return false;
  }

  String _tileDisplayName(AppLocalizations l10n, QuickTileId id) => switch (id) {
        QuickTileId.internet => l10n.qsTileInternet,
        QuickTileId.bluetooth => l10n.qsTileBluetooth,
        QuickTileId.proxy => l10n.qsTileProxy,
        QuickTileId.dnd => l10n.qsTileDnd,
        QuickTileId.darkTheme => l10n.qsTileDarkTheme,
        QuickTileId.autoRotate => l10n.qsTileAutoRotate,
        QuickTileId.nightLight => l10n.qsTileNightLight,
        QuickTileId.battery => l10n.qsTileBattery,
        QuickTileId.audio => l10n.qsTileAudio,
      };

  bool _isTileActive(QuickSettingsController c, QuickTileId id) => switch (id) {
        QuickTileId.internet => c.wifiEnabled,
        QuickTileId.bluetooth => c.bluetoothEnabled,
        QuickTileId.proxy => c.proxyEnabled,
        QuickTileId.dnd => c.dndEnabled,
        QuickTileId.darkTheme => c.darkThemeEnabled,
        QuickTileId.autoRotate => c.autoRotateEnabled,
        QuickTileId.nightLight => c.nightLightEnabled,
        QuickTileId.battery => c.batteryCharging ||
            c.activePowerProfile == 'power-saver' ||
            c.activePowerProfile == 'performance',
        QuickTileId.audio => !c.muted && c.volume > 0.01,
      };

  static bool _isEthernetItem(QuickConnectItem? item) =>
      item != null &&
      (item.id.startsWith('eth:') || item.id.startsWith('eth-'));

  IconData _tileIconFor(QuickSettingsController c, QuickTileId id) => switch (id) {
        QuickTileId.internet => _isEthernetItem(c.activeInternet)
            ? Icons.settings_ethernet_rounded
            : (c.wifiEnabled ? Icons.wifi_rounded : Icons.wifi_off_rounded),
        QuickTileId.bluetooth => c.bluetoothEnabled
            ? Icons.bluetooth_rounded
            : Icons.bluetooth_disabled_rounded,
        QuickTileId.proxy => Icons.public_rounded,
        QuickTileId.dnd => Icons.do_not_disturb_on_rounded,
        QuickTileId.darkTheme => Icons.dark_mode_rounded,
        QuickTileId.autoRotate => Icons.screen_rotation_rounded,
        QuickTileId.nightLight => Icons.nightlight_round,
        QuickTileId.battery =>
          marialBatteryIcon(c.batteryPercent, c.batteryCharging),
        QuickTileId.audio => Icons.volume_up_rounded,
      };

  String _proxyTileSubtitle(AppLocalizations l10n, QuickSettingsController c) {
    final cfg = c.proxyConfig;
    return switch (cfg.mode) {
      ProxyMode.none => l10n.qsProxyOff,
      ProxyMode.manual => cfg.primaryEndpoint.isNotEmpty
          ? cfg.primaryEndpoint
          : l10n.qsProxyManual,
      ProxyMode.auto => cfg.autoconfigUrl.isNotEmpty
          ? cfg.autoconfigUrl
          : l10n.qsProxyAuto,
    };
  }

  String _tileDisplayNameForConfig(
    AppLocalizations l10n,
    QuickSettingsController c,
    QsTileConfig cfg,
  ) {
    if (cfg.builtinId != null) {
      return _tileDisplayName(l10n, cfg.builtinId!);
    }
    return c.externalTileFor(cfg.key)?.label ?? cfg.key;
  }

  IconData _tileIconForConfig(QuickSettingsController c, QsTileConfig cfg) {
    if (cfg.builtinId != null) {
      return _tileIconFor(c, cfg.builtinId!);
    }
    return c.externalTileFor(cfg.key)?.iconData ?? Icons.extension_rounded;
  }

  Widget _buildTileForConfig(
    QuickSettingsController c,
    QsTileConfig cfg, {
    required double colWidth,
    bool forFeedback = false,
  }) {
    final l10n = AppLocalizations.of(context);
    final compact = cfg.span == 1;
    final selected =
        !forFeedback && _editingTiles && _selectedEditTile == cfg.key;
    final isResizing =
        !forFeedback && _editingTiles && _resizingTileId == cfg.key;
    final liveWidth = isResizing ? _resizeLiveWidth : null;

    if (cfg.builtinId == null) {
      final spec = c.externalTileFor(cfg.key);
      if (spec == null) return const SizedBox.shrink();
      final isToggle = spec.kind == ExternalTileKind.toggle;
      return _QuickTile(
        icon: spec.iconData,
        title: spec.label,
        subtitle: spec.subtitle,
        active: isToggle && c.isExternalTileActive(spec.id),
        expandable: false,
        hasToggle: isToggle,
        compact: compact,
        editing: _editingTiles,
        selected: selected,
        colWidth: colWidth,
        liveWidth: liveWidth,
        isResizing: isResizing,
        onSelectEdit: () => setState(() => _selectedEditTile = cfg.key),
        onToggle: () => c.triggerExternalTile(spec.id),
        onOpenSettings: spec.altExec != null
            ? () => c.triggerExternalTile(spec.id, alt: true)
            : null,
      );
    }

    final tile = switch (cfg.builtinId!) {
      QuickTileId.internet => _QuickTile(
          key: forFeedback ? null : _tileKeys[QuickTileId.internet],
          icon: _isEthernetItem(c.activeInternet)
              ? Icons.settings_ethernet_rounded
              : (c.wifiEnabled ? Icons.wifi_rounded : Icons.wifi_off_rounded),
          iconBuilder: _isEthernetItem(c.activeInternet)
              ? null
              : (color, size) => AnimatedWifiIcon(
                    enabled: c.wifiEnabled,
                    scanning: c.isScanning(QuickTileId.internet) &&
                        c.connectedInternets.isEmpty &&
                        _expandedTile != QuickTileId.internet,
                    connected: c.connectedInternets.isNotEmpty,
                    size: size,
                    color: color,
                  ),
          title: c.activeInternet?.name ?? l10n.qsTileInternet,
          subtitle: !c.wifiEnabled && c.connectedInternets.isEmpty
              ? null
              : (c.connectedInternets.isEmpty
                  ? l10n.qsNotConnected
                  : (c.connectedInternets.length == 1
                      ? l10n.qsConnected
                      : l10n.qsConnectedExtra(c.connectedInternets.length - 1))),
          active: c.wifiEnabled || c.connectedInternets.isNotEmpty,
          expandable: true,
          hasToggle: true,
          compact: compact,
          hiddenByOverlay: !forFeedback && _expandedTile == QuickTileId.internet,
          editing: _editingTiles,
          selected: selected,
          colWidth: colWidth,
          liveWidth: liveWidth,
          isResizing: isResizing,
          onSelectEdit: () => setState(() => _selectedEditTile = cfg.key),
          onToggle: c.toggleWifi,
          onExpand: () => _openTileOverlay(QuickTileId.internet),
          onOpenSettings: () => c.openSettings('network:wifi'),
        ),
      QuickTileId.bluetooth => _QuickTile(
          key: forFeedback ? null : _tileKeys[QuickTileId.bluetooth],
          icon: c.bluetoothEnabled
              ? Icons.bluetooth_rounded
              : Icons.bluetooth_disabled_rounded,
          iconBuilder: (color, size) => AnimatedBluetoothIcon(
            enabled: c.bluetoothEnabled,
            scanning: c.isScanning(QuickTileId.bluetooth) &&
                c.connectedBluetooths.isEmpty &&
                _expandedTile != QuickTileId.bluetooth,
            connected: c.connectedBluetooths.isNotEmpty,
            size: size,
            color: color,
          ),
          title: !c.bluetoothEnabled || c.connectedBluetooths.isEmpty
              ? l10n.qsTileBluetooth
              : (c.connectedBluetooths.length == 1
                  ? c.connectedBluetooths.first.name
                  : l10n.qsConnected),
          subtitle: !c.bluetoothEnabled || c.connectedBluetooths.isEmpty
              ? null
              : (c.connectedBluetooths.length == 1
                  ? c.connectedBluetooths.first.subtitle
                  : l10n.qsBluetoothDevicesCount(c.connectedBluetooths.length)),
          active: c.bluetoothEnabled,
          expandable: true,
          hasToggle: true,
          compact: compact,
          hiddenByOverlay:
              !forFeedback && _expandedTile == QuickTileId.bluetooth,
          editing: _editingTiles,
          selected: selected,
          colWidth: colWidth,
          liveWidth: liveWidth,
          isResizing: isResizing,
          onSelectEdit: () => setState(() => _selectedEditTile = cfg.key),
          onToggle: c.toggleBluetooth,
          onExpand: () => _openTileOverlay(QuickTileId.bluetooth),
          onOpenSettings: () => c.openSettings('bluetooth:power'),
        ),
      QuickTileId.proxy => _QuickTile(
          icon: Icons.public_rounded,
          title: l10n.qsTileProxy,
          subtitle: _proxyTileSubtitle(l10n, c),
          active: c.proxyEnabled,
          expandable: false,
          hasToggle: true,
          compact: compact,
          editing: _editingTiles,
          selected: selected,
          colWidth: colWidth,
          liveWidth: liveWidth,
          isResizing: isResizing,
          onSelectEdit: () => setState(() => _selectedEditTile = cfg.key),
          onToggle: () async {
            final toggled = await c.toggleProxy();
            if (!toggled && mounted) {
              c.openSettings('proxy:mode');
            }
          },
          onOpenSettings: () => c.openSettings('proxy:mode'),
        ),
      QuickTileId.dnd => _QuickTile(
          icon: Icons.do_not_disturb_on_rounded,
          iconBuilder: (color, size) => AnimatedDndIcon(
            enabled: c.dndEnabled,
            size: size,
            color: color,
          ),
          title: l10n.qsTileDnd,
          active: c.dndEnabled,
          hasToggle: true,
          compact: compact,
          editing: _editingTiles,
          selected: selected,
          colWidth: colWidth,
          liveWidth: liveWidth,
          isResizing: isResizing,
          onSelectEdit: () => setState(() => _selectedEditTile = cfg.key),
          onToggle: c.toggleDnd,
          onOpenSettings: () => c.openSettings('modes:dnd'),
        ),
      QuickTileId.darkTheme => _QuickTile(
          icon: Icons.dark_mode_rounded,
          iconBuilder: (color, size) => AnimatedDarkModeIcon(
            enabled: c.darkThemeEnabled,
            size: size,
            color: color,
          ),
          title: l10n.qsTileDarkTheme,
          active: c.darkThemeEnabled,
          hasToggle: true,
          compact: compact,
          editing: _editingTiles,
          selected: selected,
          colWidth: colWidth,
          liveWidth: liveWidth,
          isResizing: isResizing,
          onSelectEdit: () => setState(() => _selectedEditTile = cfg.key),
          onToggle: c.toggleDarkTheme,
          onOpenSettings: () => c.openSettings('display:dark_theme'),
        ),
      QuickTileId.autoRotate => _QuickTile(
          icon: Icons.screen_rotation_rounded,
          iconBuilder: (color, size) => AnimatedAutoRotateIcon(
            enabled: c.hasAccelerometer && c.autoRotateEnabled,
            size: size,
            color: color,
          ),
          title: l10n.qsTileAutoRotate,
          active: c.hasAccelerometer && c.autoRotateEnabled,
          unavailable: !c.hasAccelerometer,
          hasToggle: true,
          compact: compact,
          editing: _editingTiles,
          selected: selected,
          colWidth: colWidth,
          liveWidth: liveWidth,
          isResizing: isResizing,
          onSelectEdit: () => setState(() => _selectedEditTile = cfg.key),
          onToggle: c.toggleAutoRotate,
          onOpenSettings: () => c.openSettings('display:auto_rotate'),
        ),
      QuickTileId.nightLight => _QuickTile(
          icon: Icons.nightlight_round,
          iconBuilder: (color, size) => AnimatedNightLightIcon(
            enabled: c.hasNightLight && c.nightLightEnabled,
            size: size,
            color: color,
          ),
          title: l10n.qsTileNightLight,
          active: c.hasNightLight && c.nightLightEnabled,
          unavailable: !c.hasNightLight,
          hasToggle: true,
          compact: compact,
          editing: _editingTiles,
          selected: selected,
          colWidth: colWidth,
          liveWidth: liveWidth,
          isResizing: isResizing,
          onSelectEdit: () => setState(() => _selectedEditTile = cfg.key),
          onToggle: c.toggleNightLight,
          onOpenSettings: () => c.openSettings('display:night_light'),
        ),
      QuickTileId.battery => _QuickTile(
          key: forFeedback ? null : _tileKeys[QuickTileId.battery],
          icon: marialBatteryIcon(c.batteryPercent, c.batteryCharging),
          iconBuilder: (color, size) => VerticalBatterySymbolIcon(
            percent: c.batteryPercent ?? 100,
            charging: c.batteryCharging,
            powerProfile: c.activePowerProfile,
            size: size,
            color: color,
          ),
          title: c.batteryPercent != null
              ? l10n.qsBatteryPercentTitle(c.batteryPercent!)
              : l10n.qsTileBattery,
          subtitle: _batteryTileSubtitle(l10n, c),
          active: c.batteryCharging ||
              c.activePowerProfile == 'power-saver' ||
              c.activePowerProfile == 'performance',
          expandable: true,
          hasToggle: false,
          compact: compact,
          hiddenByOverlay: !forFeedback && _expandedTile == QuickTileId.battery,
          editing: _editingTiles,
          selected: selected,
          colWidth: colWidth,
          liveWidth: liveWidth,
          isResizing: isResizing,
          onSelectEdit: () => setState(() => _selectedEditTile = cfg.key),
          onToggle: () => _openTileOverlay(QuickTileId.battery),
          onExpand: () => _openTileOverlay(QuickTileId.battery),
          onOpenSettings: () => c.openSettings('battery:profile'),
        ),
      QuickTileId.audio => const SizedBox.shrink(),
    };
    return tile;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final l10n = AppLocalizations.of(context);
        final basePanelH =
            c.computeBasePanelHeight(editing: _editingTiles).toDouble();
        final scheme = Theme.of(context).colorScheme;
        final parentW = QuickSettingsController.panelWidth.toDouble();
        return MarialPopoverShell(
          controller: widget.controller.popover,
          onEscape: _handleEscape,
          alignment: Alignment.topRight,
          scaleAlignment: Alignment.topRight,
          borderRadius: _panelOuterRadius,
          padding: EdgeInsets.zero,
          clipContent: false,
          baseCardHeight: basePanelH,
          backgroundColor: scheme.surfaceContainerHigh,
          blurBackgroundColor: MarialShadeColors.shadePanel(scheme),
          onApplyBlur: () async {
            _blurApplied = true;
            final h = widget.controller
                .computeBasePanelHeight(editing: _editingTiles)
                .ceil();
            await widget.controller.popover.setBlurRegionAsync(
              y: widget.controller.popover.surfaceTopInset,
              width: QuickSettingsController.panelWidth,
              height: h,
              radius: _panelOuterRadius.round(),
            );
          },
          child: Builder(
            builder: (context) {
              final hasOverlay =
                  _expandedTile != null || _lightMenuOpen || _powerMenuOpen;
              final surfaceH =
                  widget.controller.popover.maxPopupHeight?.toDouble() ??
                  (MediaQuery.sizeOf(context).height -
                      widget.controller.popover.surfaceTopInset);
              double activeInputH = basePanelH;
              if (_expandedTile != null &&
                  _targetRect != null &&
                  !_closingOverlay) {
                final maxAvail = math.max(
                  180.0,
                  surfaceH - _targetRect!.top - _expandedBottomInset,
                );
                final targetH = _resolveExpandedCardHeight(
                  _expandedTile!,
                  maxAvailable: maxAvail,
                );
                activeInputH = math.max(
                  basePanelH,
                  math.min(surfaceH, _targetRect!.top + targetH + _expandedBottomInset),
                );
              }
              widget.controller.popover.setInputHeight(activeInputH.ceil());
              if (_blurApplied) {
                widget.controller.popover.setBlurRegion(
                  y: widget.controller.popover.surfaceTopInset,
                  width: QuickSettingsController.panelWidth,
                  height: basePanelH.ceil(),
                  radius: _panelOuterRadius.round(),
                );
              }
              final rows = c.packedTileRows;
              final hiddenList = c.hiddenTiles;
              final scheme = Theme.of(context).colorScheme;

              Widget buildTileGrid() {
                return LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 10.0;
                    const tileH = 60.0;
                    const handleHitW = 48.0;
                    const handleHitH = 68.0;
                    final pad = _editingTiles ? 8.0 : 0.0;
                    final fullW = constraints.maxWidth;
                    final gridW = math.max(120.0, fullW - pad * 2);
                    final colW = math.max(40.0, (gridW - gap * 3) / 4.0);
                    final slots = <({
                      QsTileConfig cfg,
                      int row,
                      int col,
                      double left,
                      double top,
                      double width,
                    })>[];
                    for (var r = 0; r < rows.length; r++) {
                      final row = rows[r];
                      var col = 0;
                      for (final cfg in row) {
                        final span = cfg.span.clamp(1, 2);
                        final w = colW * span + gap * (span - 1);
                        slots.add((
                          cfg: cfg,
                          row: r,
                          col: col,
                          left: pad + col * (colW + gap),
                          top: pad + r * (tileH + gap),
                          width: w,
                        ));
                        col += span;
                      }
                    }

                    // Keep selected or actively resized tile painted on top so
                    // its right-edge handle and live width never get covered.
                    final orderedSlots = List.of(slots);
                    final priorityId = _resizingTileId ?? _selectedEditTile;
                    if (_editingTiles && priorityId != null) {
                      final pIdx = orderedSlots.indexWhere(
                        (s) => s.cfg.key == priorityId,
                      );
                      if (pIdx >= 0) {
                        final p = orderedSlots.removeAt(pIdx);
                        orderedSlots.add(p);
                      }
                    }

                    final selectedSlot = (_editingTiles && priorityId != null)
                        ? orderedSlots
                            .where((s) => s.cfg.key == priorityId)
                            .firstOrNull
                        : null;

                    final innerH = rows.isEmpty
                        ? tileH
                        : rows.length * tileH + (rows.length - 1) * gap;
                    final totalH = innerH + pad * 2;

                    final gridWidget = AnimatedContainer(
                      key: _tileGridKey,
                      duration: MarialTheme.shortMotion,
                      curve: MarialTheme.motionCurve,
                      height: totalH,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          if (orderedSlots.isEmpty)
                            Center(
                              child: Text(
                                l10n.qsEditEmptyHint,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          for (final slot in orderedSlots)
                            AnimatedPositioned(
                              key: ValueKey(slot.cfg.key),
                              duration: _resizingTileId == slot.cfg.key
                                  ? Duration.zero
                                  : MarialTheme.shortMotion,
                              curve: MarialTheme.motionCurve,
                              left: slot.left,
                              top: slot.top,
                              width: (_resizingTileId == slot.cfg.key &&
                                      _resizeLiveWidth != null)
                                  ? _resizeLiveWidth!
                                  : slot.width,
                              height: tileH,
                              child: _editingTiles
                                  ? LongPressDraggable<String>(
                                      data: slot.cfg.key,
                                      delay: const Duration(
                                        milliseconds: 220,
                                      ),
                                      onDragStarted: () => setState(() {
                                        _selectedEditTile = null;
                                        _draggingTileId = slot.cfg.key;
                                        _lastDragSwapTargetId = null;
                                        _lastDragReorderAt = null;
                                      }),
                                      onDragEnd: (_) => setState(() {
                                        _draggingTileId = null;
                                        _lastDragSwapTargetId = null;
                                        _lastDragReorderAt = null;
                                      }),
                                      onDraggableCanceled: (_, _) =>
                                          setState(() {
                                        _draggingTileId = null;
                                        _lastDragSwapTargetId = null;
                                        _lastDragReorderAt = null;
                                      }),
                                      feedback: Material(
                                        type: MaterialType.transparency,
                                        child: Opacity(
                                          opacity: 0.9,
                                          child: SizedBox(
                                            width: slot.width,
                                            height: tileH,
                                            child: _buildTileForConfig(
                                              c,
                                              slot.cfg,
                                              colWidth: colW,
                                              forFeedback: true,
                                            ),
                                          ),
                                        ),
                                      ),
                                      childWhenDragging: Container(
                                        width: slot.width,
                                        height: tileH,
                                        decoration: BoxDecoration(
                                          color: MarialShadeColors
                                              .surfaceEffect1(scheme),
                                          borderRadius:
                                              BorderRadius.circular(30.0),
                                        ),
                                      ),
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          _buildTileForConfig(
                                            c,
                                            slot.cfg,
                                            colWidth: colW,
                                          ),
                                          if (slot.cfg.pinnedToBar)
                                            Positioned(
                                              top: 6,
                                              right: 8,
                                              child: IgnorePointer(
                                                child: Container(
                                                  width: 18,
                                                  height: 18,
                                                  decoration: BoxDecoration(
                                                    color: scheme.primary,
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: Icon(
                                                    Icons.push_pin_rounded,
                                                    size: 11,
                                                    color: scheme.onPrimary,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    )
                                  : _buildTileForConfig(
                                      c,
                                      slot.cfg,
                                      colWidth: colW,
                                    ),
                            ),
                          // Unified selection border + 48x68 zero-slop resize
                          // handle: border and pill glide/morph together in
                          // lockstep when switching selection or resizing, and
                          // fade out together while dragging a tile.
                          if (selectedSlot != null) ...[
                            Builder(
                              builder: (context) {
                                final isActivelyResizing =
                                    _resizingTileId == selectedSlot.cfg.key;
                                final liveW = (isActivelyResizing &&
                                        _resizeLiveWidth != null)
                                    ? _resizeLiveWidth!
                                    : selectedSlot.width;
                                // All tiles render in their inactive 30px pill
                                // shape while editing, so match that radius.
                                const selRadius = 30.0;
                                final visible = _draggingTileId == null;
                                return AnimatedPositioned(
                                  key: const ValueKey('__qs_selection_border__'),
                                  duration: isActivelyResizing
                                      ? Duration.zero
                                      : MarialTheme.shortMotion,
                                  curve: MarialTheme.motionCurve,
                                  left: selectedSlot.left,
                                  top: selectedSlot.top,
                                  width: liveW,
                                  height: tileH,
                                  child: IgnorePointer(
                                    child: AnimatedOpacity(
                                      opacity: visible ? 1.0 : 0.0,
                                      duration: const Duration(
                                        milliseconds: 120,
                                      ),
                                      child: AnimatedContainer(
                                        duration: MarialTheme.shortMotion,
                                        curve: MarialTheme.motionCurve,
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(selRadius),
                                          border: Border.all(
                                            color: scheme.primary,
                                            width: 2.0,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                            Builder(
                              builder: (context) {
                                final isActivelyResizing =
                                    _resizingTileId == selectedSlot.cfg.key;
                                final liveW = (isActivelyResizing &&
                                        _resizeLiveWidth != null)
                                    ? _resizeLiveWidth!
                                    : selectedSlot.width;
                                final rightEdgeX = selectedSlot.left + liveW;
                                // Bias hit box slightly outward (+4px) so
                                // grabbing from outside the tile edge is easy.
                                final hitLeft =
                                    (rightEdgeX - handleHitW / 2 + 4.0)
                                        .clamp(
                                          0.0,
                                          math.max(0.0, fullW - handleHitW),
                                        )
                                        .toDouble();
                                final hitTop = (selectedSlot.top -
                                        (handleHitH - tileH) / 2)
                                    .clamp(
                                      0.0,
                                      math.max(0.0, totalH - handleHitH),
                                    )
                                    .toDouble();
                                final pillCenterX = rightEdgeX - hitLeft;
                                final pillTop =
                                    (selectedSlot.top + 21.0) - hitTop;
                                final minW = colW;
                                final maxW = colW * 2 + gap;
                                final midpoint = colW * 1.5 + gap * 0.5;
                                final visible = _draggingTileId == null;
                                return AnimatedPositioned(
                                  key: const ValueKey('__qs_resize_handle__'),
                                  duration: isActivelyResizing
                                      ? Duration.zero
                                      : MarialTheme.shortMotion,
                                  curve: MarialTheme.motionCurve,
                                  left: hitLeft,
                                  top: hitTop,
                                  width: handleHitW,
                                  height: handleHitH,
                                  child: IgnorePointer(
                                    ignoring: !visible,
                                    child: AnimatedOpacity(
                                      opacity: visible ? 1.0 : 0.0,
                                      duration: const Duration(
                                        milliseconds: 120,
                                      ),
                                      child: _TileResizeHandle(
                                        pillCenterX: pillCenterX,
                                        pillTop: pillTop,
                                        initialWidth: selectedSlot.width,
                                        onTap: () => c.toggleTileSpan(
                                          selectedSlot.cfg.key,
                                        ),
                                        onResizeStart: (startWidth) {
                                          setState(() {
                                            _resizingTileId =
                                                selectedSlot.cfg.key;
                                            _resizeLiveWidth = startWidth;
                                          });
                                        },
                                        onResizeAbsoluteWidth: (rawWidth) {
                                          if (_resizingTileId !=
                                              selectedSlot.cfg.key) {
                                            return;
                                          }
                                          final nextW =
                                              rawWidth.clamp(minW, maxW);
                                          setState(
                                            () => _resizeLiveWidth = nextW,
                                          );
                                          final targetSpan =
                                              nextW >= midpoint ? 2 : 1;
                                          if (selectedSlot.cfg.span !=
                                                  targetSpan &&
                                              (targetSpan == 1 ||
                                                  selectedSlot.col <= 2)) {
                                            c.setTileSpan(
                                              selectedSlot.cfg.key,
                                              targetSpan,
                                            );
                                          }
                                        },
                                        onResizeEnd: (wasTap) {
                                          if (_resizingTileId ==
                                              selectedSlot.cfg.key) {
                                            if (!wasTap) {
                                              final finalW = _resizeLiveWidth ??
                                                  selectedSlot.width;
                                              final targetSpan =
                                                  finalW >= midpoint ? 2 : 1;
                                              if (selectedSlot.cfg.span !=
                                                  targetSpan) {
                                                c.setTileSpan(
                                                  selectedSlot.cfg.key,
                                                  targetSpan,
                                                );
                                              }
                                            }
                                              setState(() {
                                                _resizingTileId = null;
                                                _resizeLiveWidth = null;
                                              });
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      );
                    if (!_editingTiles) return gridWidget;
                    return DragTarget<String>(
                      onWillAcceptWithDetails: (_) => true,
                      onLeave: (_) {
                        _lastDragSwapTargetId = null;
                      },
                      onAcceptWithDetails: (_) {
                        _lastDragSwapTargetId = null;
                        _lastDragReorderAt = null;
                      },
                      onMove: (details) {
                        final box = _tileGridKey.currentContext
                            ?.findRenderObject() as RenderBox?;
                        if (box == null || !box.hasSize) return;
                        final draggedSlot = slots
                            .where((s) => s.cfg.key == details.data)
                            .firstOrNull;
                        final dragW = draggedSlot?.width ?? colW;
                        final localTopLeft = box.globalToLocal(details.offset);
                        final center = Offset(
                          localTopLeft.dx + dragW / 2,
                          localTopLeft.dy + tileH / 2,
                        );
                        ({
                          QsTileConfig cfg,
                          int row,
                          int col,
                          double left,
                          double top,
                          double width,
                        })? hitSlot;
                        for (final s in slots) {
                          if (center.dx >= s.left &&
                              center.dx <= s.left + s.width &&
                              center.dy >= s.top &&
                              center.dy <= s.top + tileH) {
                            hitSlot = s;
                            break;
                          }
                        }
                        if (hitSlot == null) {
                          _lastDragSwapTargetId = null;
                          // Allow dropping into the empty trailing space of a
                          // partially-filled row (e.g. col 3 when 3/4 cols used).
                          final dragSpan =
                              (draggedSlot?.cfg.span ?? 1).clamp(1, 2);
                          for (var r = 0; r < rows.length; r++) {
                            final rowTop = pad + r * (tileH + gap);
                            if (center.dy < rowTop + 6.0 ||
                                center.dy > rowTop + tileH - 6.0) {
                              continue;
                            }
                            final row = rows[r];
                            if (row.isEmpty) continue;
                            var rowUsed = 0;
                            var alreadyInRow = false;
                            for (final t in row) {
                              rowUsed += t.span.clamp(1, 2);
                              if (t.key == details.data) alreadyInRow = true;
                            }
                            final effectiveUsed =
                                alreadyInRow ? rowUsed - dragSpan : rowUsed;
                            if (effectiveUsed + dragSpan > 4) break;
                            final lastKey = row.last.key;
                            if (lastKey == details.data) break;
                            final lastSlot = slots
                                .where((s) => s.cfg.key == lastKey)
                                .firstOrNull;
                            if (lastSlot == null) break;
                            if (center.dx <=
                                lastSlot.left + lastSlot.width + 6.0) {
                              break;
                            }
                            final now = DateTime.now();
                            if (_lastDragReorderAt != null &&
                                now.difference(_lastDragReorderAt!) <
                                    const Duration(milliseconds: 180)) {
                              return;
                            }
                            _lastDragReorderAt = now;
                            c.moveTileAfter(details.data, lastKey);
                            return;
                          }
                          return;
                        }
                        if (hitSlot.cfg.key == details.data) {
                          _lastDragSwapTargetId = null;
                          return;
                        }
                        final now = DateTime.now();
                        if (_lastDragReorderAt != null &&
                            now.difference(_lastDragReorderAt!) <
                                const Duration(milliseconds: 180)) {
                          return;
                        }
                        // Edge deadzone so grazing a neighbor border does not
                        // prematurely trigger a swap.
                        const insetX = 8.0;
                        const insetY = 6.0;
                        if (center.dx < hitSlot.left + insetX ||
                            center.dx > hitSlot.left + hitSlot.width - insetX ||
                            center.dy < hitSlot.top + insetY ||
                            center.dy > hitSlot.top + tileH - insetY) {
                          return;
                        }
                        // Same-target hysteresis for mixed span-1/span-2 swaps:
                        // after swapping past a wider tile, center can still
                        // lie inside its new rect; require crossing past its
                        // midpoint away from the dragged tile's current slot.
                        if (_lastDragSwapTargetId == hitSlot.cfg.key &&
                            draggedSlot != null) {
                          if ((hitSlot.top - draggedSlot.top).abs() < 1.0) {
                            final midX = hitSlot.left + hitSlot.width * 0.5;
                            if (draggedSlot.left > hitSlot.left &&
                                center.dx >= midX - 4.0) {
                              return;
                            }
                            if (draggedSlot.left < hitSlot.left &&
                                center.dx <= midX + 4.0) {
                              return;
                            }
                          } else {
                            final midY = hitSlot.top + tileH * 0.5;
                            if (draggedSlot.top > hitSlot.top &&
                                center.dy >= midY - 4.0) {
                              return;
                            }
                            if (draggedSlot.top < hitSlot.top &&
                                center.dy <= midY + 4.0) {
                              return;
                            }
                          }
                        }
                        _lastDragReorderAt = now;
                        _lastDragSwapTargetId = hitSlot.cfg.key;
                        c.reorderTile(
                          details.data,
                          hitSlot.cfg.key,
                          targetRow: hitSlot.row,
                        );
                      },
                      builder: (context, _, _) => gridWidget,
                    );
                  },
                );
              }

              return Stack(
                key: _stackKey,
                clipBehavior: Clip.none,
                children: [
                  AnimatedPositioned(
                    duration: MarialTheme.shortMotion,
                    curve: MarialTheme.motionCurve,
                    top: 0,
                    right: 0,
                    width: parentW,
                    height: basePanelH,
                    child: ExcludeFocus(
                      excluding: hasOverlay,
                      child: Padding(
                        padding: const EdgeInsets.all(_panelPadding),
                        child: ClipRect(
                          child: SingleChildScrollView(
                            physics: const NeverScrollableScrollPhysics(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                            if (_editingTiles) ...[
                              Row(
                                children: [
                                  _UtilityIconButton(
                                    icon: Icons.arrow_back_rounded,
                                    onTap: () {
                                      c.clearTileUndoHistory();
                                      setState(() {
                                        _editingTiles = false;
                                        _selectedEditTile = null;
                                        _draggingTileId = null;
                                        _resizingTileId = null;
                                        _resizeLiveWidth = null;
                                      });
                                    },
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    l10n.qsEditTitle,
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const Spacer(),
                                  Opacity(
                                    opacity: c.canUndoTileLayout ? 1.0 : 0.38,
                                    child: _UtilityIconButton(
                                      icon: Icons.undo_rounded,
                                      onTap: c.canUndoTileLayout
                                          ? () {
                                              c.undoTileLayout();
                                              setState(
                                                () => _selectedEditTile = null,
                                              );
                                            }
                                          : () {},
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Opacity(
                                    opacity: _selectedEditTile != null
                                        ? 1.0
                                        : 0.38,
                                    child: Tooltip(
                                      message: _selectedEditTile != null &&
                                              c.isTilePinnedToBar(
                                                _selectedEditTile!,
                                              )
                                          ? '从顶栏取消固定'
                                          : '固定到顶栏',
                                      child: _UtilityIconButton(
                                        icon: _selectedEditTile != null &&
                                                c.isTilePinnedToBar(
                                                  _selectedEditTile!,
                                                )
                                            ? Icons.push_pin_rounded
                                            : Icons.push_pin_outlined,
                                        active: _selectedEditTile != null &&
                                            c.isTilePinnedToBar(
                                              _selectedEditTile!,
                                            ),
                                        onTap: _selectedEditTile != null
                                            ? () => c.toggleTilePinnedToBar(
                                                  _selectedEditTile!,
                                                )
                                            : () {},
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Material(
                                    color: _selectedEditTile == null
                                        ? scheme.surfaceContainerHighest
                                            .withValues(alpha: 0.45)
                                        : scheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(17),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: _selectedEditTile == null
                                          ? null
                                          : () {
                                              final id = _selectedEditTile!;
                                              c.setTileVisible(id, false);
                                              setState(
                                                () => _selectedEditTile = null,
                                              );
                                            },
                                      child: SizedBox(
                                        height: 34,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                          ),
                                          child: Center(
                                            child: Text(
                                              l10n.qsEditRemove,
                                              style: TextStyle(
                                                color: _selectedEditTile == null
                                                    ? scheme.onSurfaceVariant
                                                        .withValues(alpha: 0.45)
                                                    : scheme.onPrimaryContainer,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                height: 1.0,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.qsEditHint,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 11.5,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color:
                                        scheme.primary.withValues(alpha: 0.7),
                                    width: 1.5,
                                  ),
                                ),
                                child: buildTileGrid(),
                              ),
                              const SizedBox(height: 12),
                              DragTarget<String>(
                                onWillAcceptWithDetails: (_) => true,
                                onAcceptWithDetails: (details) {
                                  final id = details.data;
                                  c.setTileVisible(id, false);
                                  setState(() {
                                    if (_selectedEditTile == id) {
                                      _selectedEditTile = null;
                                    }
                                    _draggingTileId = null;
                                  });
                                },
                                builder: (context, candidateData, _) {
                                  final hovering = candidateData.isNotEmpty;
                                  return AnimatedContainer(
                                    duration: MarialTheme.shortMotion,
                                    curve: MarialTheme.motionCurve,
                                    height: 118,
                                    padding: const EdgeInsets.fromLTRB(
                                      12,
                                      10,
                                      12,
                                      8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: hovering
                                          ? scheme.primaryContainer
                                              .withValues(alpha: 0.28)
                                          : MarialShadeColors.surfaceEffect1(
                                              scheme,
                                            ),
                                      borderRadius: BorderRadius.circular(22),
                                      border: Border.all(
                                        color: hovering
                                            ? scheme.primary
                                            : scheme.outlineVariant
                                                .withValues(alpha: 0.45),
                                        width: hovering ? 1.5 : 1.0,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.visibility_off_rounded,
                                              size: 13,
                                              color: hovering
                                                  ? scheme.primary
                                                  : scheme.onSurfaceVariant,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              hovering
                                                  ? l10n.qsEditReleaseToHide
                                                  : l10n.qsEditHiddenTiles,
                                              style: TextStyle(
                                                color: hovering
                                                    ? scheme.primary
                                                    : scheme.onSurfaceVariant,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Expanded(
                                          child: hiddenList.isEmpty
                                              ? Center(
                                                  child: Text(
                                                    l10n.qsEditHiddenEmptyHint,
                                                    style: TextStyle(
                                                      color: scheme
                                                          .onSurfaceVariant
                                                          .withValues(
                                                        alpha: 0.72,
                                                      ),
                                                      fontSize: 11.5,
                                                    ),
                                                  ),
                                                )
                                              : ListView.separated(
                                                  scrollDirection:
                                                      Axis.horizontal,
                                                  itemCount: hiddenList.length,
                                                  separatorBuilder: (_, _) =>
                                                      const SizedBox(width: 12),
                                                  itemBuilder: (context, idx) {
                                                    final h = hiddenList[idx];
                                                    return GestureDetector(
                                                      onTap: () =>
                                                          c.setTileVisible(
                                                        h.key,
                                                        true,
                                                      ),
                                                      child: SizedBox(
                                                        width: 60,
                                                        child: Column(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Stack(
                                                              clipBehavior:
                                                                  Clip.none,
                                                              children: [
                                                                Container(
                                                                  width: 48,
                                                                  height: 48,
                                                                  decoration:
                                                                      BoxDecoration(
                                                                    color: scheme
                                                                        .surfaceContainerHighest,
                                                                    shape: BoxShape
                                                                        .circle,
                                                                  ),
                                                                  child: Icon(
                                                                    _tileIconForConfig(
                                                                      c,
                                                                      h,
                                                                    ),
                                                                    size: 23,
                                                                    color: scheme
                                                                        .onSurfaceVariant,
                                                                  ),
                                                                ),
                                                                Positioned(
                                                                  right: -2,
                                                                  top: -2,
                                                                  child:
                                                                      Container(
                                                                    width: 19,
                                                                    height: 19,
                                                                    decoration:
                                                                        BoxDecoration(
                                                                      color: scheme
                                                                          .primaryContainer,
                                                                      shape: BoxShape
                                                                          .circle,
                                                                    ),
                                                                    child: Icon(
                                                                      Icons
                                                                          .add_rounded,
                                                                      size: 13,
                                                                      color: scheme
                                                                          .onPrimaryContainer,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                            const SizedBox(
                                                              height: 5,
                                                            ),
                                                            Text(
                                                              _tileDisplayNameForConfig(
                                                                l10n,
                                                                c,
                                                                h,
                                                              ),
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              textAlign:
                                                                  TextAlign
                                                                      .center,
                                                              style: TextStyle(
                                                                color: scheme
                                                                    .onSurfaceVariant,
                                                                fontSize: 10,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ] else ...[
                              _TopUtilityBar(
                                powerButtonKey: _powerBtnKey,
                                hidePowerButton: _powerMenuOpen,
                                editingTiles: false,
                                onSettingsTap: () => c.openSettings(''),
                                onEditTap: () {
                                  if (_expandedTile != null) _closeTileOverlay();
                                  if (_lightMenuOpen) _closeLightMenu();
                                  if (_powerMenuOpen) _closePowerMenu();
                                  setState(() {
                                    _editingTiles = true;
                                    _selectedEditTile = null;
                                  });
                                },
                                onPowerTap: _powerMenuOpen
                                    ? _closePowerMenu
                                    : _openPowerMenu,
                              ),
                              if (c.hasLightControl || c.hasAudioOutput)
                                const SizedBox(height: 12),
                              // Row 1: Brightness / Light slider
                              if (c.hasLightControl)
                                Row(
                                  children: [
                                    Opacity(
                                      opacity: _lightMenuOpen ? 0.0 : 1.0,
                                      child: _SliderSideButton(
                                        key: _lightBtnKey,
                                        icon: _lightChannelIcon(c.lightChannel),
                                        active: _lightMenuOpen,
                                        onTap: _lightMenuOpen
                                            ? _closeLightMenu
                                            : _openLightMenu,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: MarialSlider(
                                        value: c.lightValue,
                                        onChanged: c.setLightValue,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    _SliderSideTextButton(
                                      label: 'A',
                                      enabled: c.lightChannel ==
                                              LightChannel.display &&
                                          c.hasAmbientLightSensor,
                                      active: c.lightChannel ==
                                              LightChannel.display &&
                                          c.hasAmbientLightSensor &&
                                          c.autoBrightness,
                                      onTap: c.lightChannel ==
                                                  LightChannel.display &&
                                              c.hasAmbientLightSensor
                                          ? c.toggleAutoBrightness
                                          : null,
                                    ),
                                  ],
                                ),
                              if (c.hasLightControl && c.hasAudioOutput)
                                const SizedBox(height: 10),
                              // Row 2: Volume slider (below Brightness)
                              if (c.hasAudioOutput)
                                Row(
                                  key: _volumeRowKey,
                                  children: [
                                    _SliderSideButton(
                                      icon: Icons.volume_up_rounded,
                                      iconBuilder: (color, size) =>
                                          AnimatedVolumeIcon(
                                        volume: c.volume,
                                        muted: c.muted || c.volume <= 0.01,
                                        size: size,
                                        color: color,
                                      ),
                                      active: !c.muted && c.volume > 0.01,
                                      onTap: c.toggleMute,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: MarialSlider(
                                        value: c.volume,
                                        onChanged: c.setVolume,
                                        onChangeEnd: c.commitVolumeSound,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    _SliderSideButton(
                                      icon: Icons.keyboard_arrow_down_rounded,
                                      active: _expandedTile == QuickTileId.audio,
                                      onTap: () =>
                                          _openTileOverlay(QuickTileId.audio),
                                    ),
                                  ],
                                ),
                              const SizedBox(height: 14),
                              buildTileGrid(),
                            ],
                          ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              // Morphing flyout menu for Brightness / Light channels (hardware-backed)
              if (_lightMenuOpen && _lightBtnRect != null)
                Builder(
                  builder: (context) {
                    final scheme = Theme.of(context).colorScheme;
                    final channels = LightChannel.values
                        .where(c.availableLightChannels.contains)
                        .toList();
                    if (channels.isEmpty) channels.add(LightChannel.display);
                    final activeIdx = channels.indexOf(c.lightChannel);
                    return _MorphingActionMenu(
                      animation: _lightMenuCurve,
                      anchor: _lightBtnRect!,
                      alignRight: false,
                      anchorIndex: activeIdx < 0 ? 0 : activeIdx,
                      sourceBgColor: MarialShadeColors.surfaceEffect1(scheme),
                      sourceIconColor: scheme.onSurface,
                      menuWidth: 232,
                      panelOuterRadius: _panelOuterRadius,
                      scrimWidth: parentW,
                      scrimHeight: basePanelH,
                      onDismiss: _closeLightMenu,
                      entries: [
                        for (final ch in channels)
                          _MorphingMenuEntry(
                            icon: _lightChannelIcon(ch),
                            title: _lightChannelTitle(l10n, ch),
                            subtitle: _lightChannelSubtitle(l10n, c, ch),
                            selected: c.lightChannel == ch,
                            onTap: () {
                              c.selectLightChannel(ch);
                              _closeLightMenu();
                            },
                          ),
                        if (c.autoBrightness)
                          _MorphingMenuEntry(
                            icon: Icons.restart_alt_rounded,
                            title: l10n.qsResetAutoCurve,
                            subtitle: l10n.qsResetAutoCurveSub,
                            onTap: () {
                              c.resetAutoBrightnessCurve();
                              _closeLightMenu();
                            },
                          ),
                      ],
                    );
                  },
                ),
              // Morphing flyout menu for Power actions (power button flies left to row 0)
              if (_powerMenuOpen && _powerBtnRect != null)
                _MorphingActionMenu(
                  animation: _powerMenuCurve,
                  anchor: _powerBtnRect!,
                  alignRight: true,
                  anchorIndex: 0,
                  sourceBgColor: MarialShadeColors.surfaceEffect1(scheme),
                  sourceIconColor: scheme.onSurface,
                  menuWidth: 204,
                  panelOuterRadius: _panelOuterRadius,
                  scrimWidth: parentW,
                  scrimHeight: basePanelH,
                  onDismiss: _closePowerMenu,
                  entries: [
                    _MorphingMenuEntry(
                      icon: Icons.power_settings_new_rounded,
                      title: l10n.qsPowerOff,
                      subtitle: l10n.qsPowerOffSub,
                      destructive: true,
                      confirmLabel: l10n.qsPowerConfirm,
                      onTap: () => c.triggerPowerAction(PowerAction.powerOff),
                    ),
                    _MorphingMenuEntry(
                      icon: Icons.restart_alt_rounded,
                      title: l10n.qsReboot,
                      subtitle: l10n.qsRebootSub,
                      confirmLabel: l10n.qsPowerConfirm,
                      onTap: () => c.triggerPowerAction(PowerAction.reboot),
                    ),
                    _MorphingMenuEntry(
                      icon: Icons.bedtime_rounded,
                      title: l10n.qsSuspend,
                      subtitle: l10n.qsSuspendSub,
                      onTap: () => c.triggerPowerAction(PowerAction.suspend),
                    ),
                    _MorphingMenuEntry(
                      icon: Icons.lock_rounded,
                      title: l10n.qsLock,
                      subtitle: l10n.qsLockSub,
                      onTap: () => c.triggerPowerAction(PowerAction.lock),
                    ),
                    _MorphingMenuEntry(
                      icon: Icons.logout_rounded,
                      title: l10n.qsLogOut,
                      subtitle: l10n.qsLogOutSub,
                      confirmLabel: l10n.qsPowerConfirm,
                      onTap: () => c.triggerPowerAction(PowerAction.logout),
                    ),
                  ],
                ),
              // Flush full-width elevated overlay card for Internet / Bluetooth / Audio
              if (_expandedTile != null &&
                  _sourceRect != null &&
                  _targetRect != null)
                FocusScope(
                  autofocus: true,
                  child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(
                    end: _resolveExpandedCardHeight(
                      _expandedTile!,
                      maxAvailable: math.max(
                        180.0,
                        surfaceH - _targetRect!.top - _expandedBottomInset,
                      ),
                    ),
                  ),
                  duration: MarialTheme.shortMotion,
                  curve: MarialTheme.motionCurve,
                  builder: (context, animatedH, _) {
                    return AnimatedBuilder(
                      animation: _expandCurve,
                      builder: (context, _) {
                        final t = _expandCurve.value;
                        final effectiveTarget = Rect.fromLTWH(
                          _targetRect!.left,
                          _targetRect!.top,
                          _targetRect!.width,
                          animatedH,
                        );
                        final rect =
                            Rect.lerp(_sourceRect!, effectiveTarget, t)!;
                        final liveSourceRadius =
                            _expandedTile == QuickTileId.audio
                                ? _cardRadius
                                : (_isTileActive(c, _expandedTile!)
                                    ? 16.0
                                    : 30.0);
                        final radius =
                            lerpDouble(liveSourceRadius, _cardRadius, t)!;

                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              top: 0,
                              right: 0,
                              width: parentW,
                              height: basePanelH,
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(_panelOuterRadius),
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: _closeTileOverlay,
                                  child: ColoredBox(
                                    color: Colors.black.withValues(
                                      alpha: (Theme.of(context).brightness ==
                                                  Brightness.dark
                                              ? 0.44
                                              : 0.22) *
                                          t,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned.fromRect(
                              rect: rect,
                              child: _expandedTile == QuickTileId.audio
                                  ? _ExpandedAudioCard(
                                      controller: c,
                                      targetHeight: effectiveTarget.height,
                                      borderRadius: radius,
                                      expandProgress: t,
                                      onCollapse: _closeTileOverlay,
                                    )
                                  : _expandedTile == QuickTileId.battery
                                      ? _ExpandedBatteryCard(
                                          controller: c,
                                          targetWidth: effectiveTarget.width,
                                          targetHeight: effectiveTarget.height,
                                          sourceCompact: _sourceCompact,
                                          sourceWidth: _sourceWidth,
                                          borderRadius: radius,
                                          expandProgress: t,
                                          onCollapse: _closeTileOverlay,
                                        )
                                      : _ExpandedTileCard(
                                          tileId: _expandedTile!,
                                          controller: c,
                                          targetWidth: effectiveTarget.width,
                                          targetHeight: effectiveTarget.height,
                                          sourceCompact: _sourceCompact,
                                          sourceWidth: _sourceWidth,
                                          borderRadius: radius,
                                          expandProgress: t,
                                          expandedDetailId: _expandedDetailId,
                                          onExpandedDetailChanged:
                                              _onExpandedDetailChanged,
                                          onPromptVisibilityChanged:
                                              _onPromptVisibilityChanged,
                                        ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
                ),
            ],
          );
            },
          ),
        );
      },
    );
  }

  IconData _lightChannelIcon(LightChannel ch) {
    return switch (ch) {
      LightChannel.display => Icons.wb_sunny_rounded,
      LightChannel.externalDisplay => Icons.desktop_windows_rounded,
      LightChannel.flashlight => Icons.flashlight_on_rounded,
      LightChannel.keyboard => Icons.keyboard_rounded,
    };
  }

  String _lightChannelTitle(AppLocalizations l10n, LightChannel ch) {
    return switch (ch) {
      LightChannel.display => l10n.qsLightBuiltIn,
      LightChannel.externalDisplay => l10n.qsLightExternal,
      LightChannel.flashlight => l10n.qsLightFlashlight,
      LightChannel.keyboard => l10n.qsLightKeyboard,
    };
  }

  String _lightChannelSubtitle(
    AppLocalizations l10n,
    QuickSettingsController c,
    LightChannel ch,
  ) {
    final pct = (c.lightLevelFor(ch) * 100).round();
    return switch (ch) {
      LightChannel.display => c.autoBrightness
          ? l10n.qsLightAutoPct(pct)
          : l10n.qsLightInternalPct(pct),
      LightChannel.externalDisplay => l10n.qsLightExternalPct(pct),
      LightChannel.flashlight =>
        pct == 0 ? l10n.qsLightTorchOff : l10n.qsLightTorchPct(pct),
      LightChannel.keyboard =>
        pct == 0 ? l10n.qsOff : l10n.qsLightBacklightPct(pct),
    };
  }
}
