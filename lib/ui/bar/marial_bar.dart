import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import '../../services/dnd_hover_service.dart';
import '../../state/app_launcher_controller.dart';
import '../../state/bar_mode_controller.dart';
import '../../state/clipboard_controller.dart';
import '../../state/clock_panel_controller.dart';
import '../../state/quick_settings_controller.dart';
import '../../state/tray_controller.dart';
import '../../state/virtual_keyboard_controller.dart';
import '../../state/workspace_controller.dart';
import '../theme/marial_theme.dart';
import '../widgets/marial_animated_icons.dart';
import '../widgets/marial_interaction.dart';
import 'pinned_tiles_strip.dart';
import 'system_tray_strip.dart';
import 'workspace_strip.dart';

class MarialBar extends StatefulWidget {
  const MarialBar({
    super.key,
    required this.modeController,
    required this.launcherController,
    required this.workspaceController,
    required this.trayController,
    required this.clipboardController,
    required this.clockPanelController,
    required this.quickSettingsController,
    required this.keyboardController,
    required this.dndService,
    required this.onToggleLauncher,
    required this.onTogglePager,
    required this.onToggleTray,
    required this.onActivateTrayItem,
    required this.onOpenTrayItemMenu,
    required this.onToggleClipboard,
    required this.onToggleClockPanel,
    required this.onToggleQuickSettings,
    required this.onToggleKeyboard,
    this.outputName,
    this.use24HourFormat = true,
    this.onOpenImeSettings,
    this.onPreparePopoverSwitch,
    this.onDismissPopovers,
  });

  final BarModeController modeController;
  final AppLauncherController launcherController;
  final WorkspaceController workspaceController;
  final TrayController trayController;
  final ClipboardController clipboardController;
  final ClockPanelController clockPanelController;
  final QuickSettingsController quickSettingsController;
  final VirtualKeyboardController keyboardController;
  final DndHoverService dndService;
  final VoidCallback onToggleLauncher;
  final VoidCallback onTogglePager;
  final VoidCallback onToggleTray;
  final ValueChanged<String> onActivateTrayItem;
  final ValueChanged<String> onOpenTrayItemMenu;
  final VoidCallback onToggleClipboard;
  final VoidCallback onToggleClockPanel;
  final VoidCallback onToggleQuickSettings;
  final VoidCallback onToggleKeyboard;
  final String? outputName;
  final bool use24HourFormat;
  final VoidCallback? onOpenImeSettings;
  final ValueChanged<String>? onPreparePopoverSwitch;
  final VoidCallback? onDismissPopovers;

  @override
  State<MarialBar> createState() => _MarialBarState();
}

class _MarialBarState extends State<MarialBar>
    with SingleTickerProviderStateMixin {
  final GlobalKey _launcherIslandKey = GlobalKey();
  final GlobalKey _workspaceIslandKey = GlobalKey();
  final GlobalKey _clockIslandKey = GlobalKey();
  final GlobalKey _trayIslandKey = GlobalKey();
  final GlobalKey _pinnedTilesIslandKey = GlobalKey();
  final GlobalKey _inputIslandKey = GlobalKey();
  final GlobalKey _clipboardAnchorKey = GlobalKey();
  final GlobalKey _qsIslandKey = GlobalKey();

  Timer? _blurSettleTimer;
  late final Ticker _blurTrackTicker;
  DateTime _blurTrackUntil = DateTime.fromMillisecondsSinceEpoch(0);
  int _blurStableFrames = 0;
  List<({int x, int y, int width, int height, int radius})>? _lastSentBlurRects;
  (BarMode, bool)? _lastBarState;
  bool _blurActive = true;
  bool _blurSyncScheduled = false;
  int _lastWsCount = -1;
  bool _lastTrayHasItems = false;
  (int, bool, bool) _lastTrayLayoutKey = (-1, false, false);
  (bool, bool, int) _lastQsLayoutKey = (false, false, 0);
  bool _lastPinnedTilesHasItems = false;
  (bool, bool, String) _lastInputLayoutKey = (true, false, '');
  double _immersiveDragDy = 0.0;

  @override
  void initState() {
    super.initState();
    _blurTrackTicker = createTicker(_onBlurTrackTick);
    _CapsLockMonitor.instance.acquire();
    _lastWsCount =
        widget.workspaceController.workspacesForOutput(widget.outputName).length;
    _lastTrayHasItems = widget.trayController.items.isNotEmpty;
    _lastPinnedTilesHasItems =
        widget.quickSettingsController.pinnedBarTiles.isNotEmpty;
    _lastTrayLayoutKey = _trayLayoutKey();
    _lastQsLayoutKey = _qsLayoutKey();
    _lastInputLayoutKey = _inputLayoutKey();
    widget.workspaceController.addListener(_onWorkspaceChanged);
    widget.trayController.addListener(_onTrayChanged);
    widget.quickSettingsController.addListener(_onQsChanged);
    widget.keyboardController.addListener(_onInputCapsuleChanged);
    _CapsLockMonitor.instance.addListener(_onInputCapsuleChanged);
    MarialShadeColors.barBlurEnabledNotifier.addListener(_onBlurPrefChanged);
  }

  @override
  void dispose() {
    widget.workspaceController.removeListener(_onWorkspaceChanged);
    widget.trayController.removeListener(_onTrayChanged);
    widget.quickSettingsController.removeListener(_onQsChanged);
    widget.keyboardController.removeListener(_onInputCapsuleChanged);
    _CapsLockMonitor.instance.removeListener(_onInputCapsuleChanged);
    MarialShadeColors.barBlurEnabledNotifier.removeListener(_onBlurPrefChanged);
    _CapsLockMonitor.instance.release();
    _blurSettleTimer?.cancel();
    _blurTrackTicker.dispose();
    super.dispose();
  }

  void _onBlurPrefChanged() {
    _lastSentBlurRects = null;
    if (mounted) setState(() {});
    _scheduleBlurSync();
  }

  void _onBlurTrackTick(Duration _) {
    if (!mounted) {
      _blurTrackTicker.stop();
      return;
    }
    _scheduleBlurSync();
    if (_blurStableFrames >= 4 || DateTime.now().isAfter(_blurTrackUntil)) {
      _blurTrackTicker.stop();
    }
  }

  /// Unified per-frame blur tracker for any animated bar capsule morph/resize.
  /// Samples exact post-layout RenderBox bounds on every frame until [duration]
  /// elapses or rects stabilize, deduplicating identical rect lists to avoid
  /// redundant Wayland IPC.
  void _startAnimatedBlurSync([
    Duration duration = const Duration(milliseconds: 280),
  ]) {
    if (!mounted) return;
    _blurStableFrames = 0;
    final until = DateTime.now().add(duration);
    if (until.isAfter(_blurTrackUntil)) {
      _blurTrackUntil = until;
    }
    _scheduleBlurSync();
    if (!_blurTrackTicker.isActive) {
      _blurTrackTicker.start();
    }
  }

  static bool _blurRectsEqual(
    List<({int x, int y, int width, int height, int radius})>? a,
    List<({int x, int y, int width, int height, int radius})> b,
  ) {
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  (int, bool, bool) _trayLayoutKey() {
    final t = widget.trayController;
    return (
      t.pinnedItems.length,
      t.hiddenItems.isNotEmpty || t.isDrawerOpen,
      t.items.isNotEmpty,
    );
  }

  (bool, bool, int) _qsLayoutKey() {
    final q = widget.quickSettingsController;
    return (
      q.bluetoothEnabled,
      q.batteryPercent != null,
      q.pinnedBarTiles.length,
    );
  }

  (bool, bool, String) _inputLayoutKey() {
    final k = widget.keyboardController;
    final caps = _CapsLockMonitor.instance.active || k.isCapsLocked;
    return (k.virtualKeyboardEnabled, caps, k.imBadgeLabel);
  }

  void _onInputCapsuleChanged() {
    final key = _inputLayoutKey();
    if (key == _lastInputLayoutKey) return;
    _lastInputLayoutKey = key;
    _startAnimatedBlurSync();
  }

  void _onWorkspaceChanged() {
    final count =
        widget.workspaceController.workspacesForOutput(widget.outputName).length;
    if (count == _lastWsCount) return;
    _lastWsCount = count;
    _startAnimatedBlurSync();
  }

  void _onTrayChanged() {
    final hasItems = widget.trayController.items.isNotEmpty;
    final key = _trayLayoutKey();
    if (hasItems != _lastTrayHasItems) {
      _lastTrayHasItems = hasItems;
      _lastTrayLayoutKey = key;
      if (mounted) setState(() {});
      _startAnimatedBlurSync();
      return;
    }
    if (key != _lastTrayLayoutKey) {
      _lastTrayLayoutKey = key;
      _startAnimatedBlurSync();
    }
  }

  void _onQsChanged() {
    final hasPinned =
        widget.quickSettingsController.pinnedBarTiles.isNotEmpty;
    final key = _qsLayoutKey();
    if (hasPinned != _lastPinnedTilesHasItems) {
      _lastPinnedTilesHasItems = hasPinned;
      _lastQsLayoutKey = key;
      if (mounted) setState(() {});
      _startAnimatedBlurSync();
      return;
    }
    if (key == _lastQsLayoutKey) return;
    _lastQsLayoutKey = key;
    _startAnimatedBlurSync();
  }

  void _scheduleBlurSync() {
    if (_blurSyncScheduled) return;
    final mode = widget.modeController.mode;
    final peeking = widget.modeController.isPeekingImmersive;
    final hidden = mode == BarMode.immersive && !peeking;
    final isFlat = mode == BarMode.flat || peeking;
    _syncPostFrame(isFlat, hidden);
  }

  void _handleBarStateChange(BarMode mode, bool peeking, bool hidden) {
    final nextState = (mode, peeking);
    if (_lastBarState == nextState) return;
    final isFirst = _lastBarState == null;
    _lastBarState = nextState;
    _blurSettleTimer?.cancel();
    if (hidden) {
      _blurActive = false;
      _lastSentBlurRects = const [];
      unawaited(widget.modeController.clearBlurRegion(deferCommit: true));
      return;
    }
    if (isFirst) {
      _blurActive = true;
      return;
    }
    _blurActive = false;
    _lastSentBlurRects = const [];
    unawaited(widget.modeController.clearBlurRegion(deferCommit: true));
    _blurSettleTimer = Timer(
      BarModeController.transitionDuration + const Duration(milliseconds: 16),
      () {
        if (!mounted) return;
        _blurActive = true;
        _applyBlurNow(mode == BarMode.flat || peeking, false);
      },
    );
  }

  void _applyBlurNow(bool isFlat, bool hidden) {
    final screenW = MediaQuery.sizeOf(context).width;
    final trayBox =
        _trayIslandKey.currentContext?.findRenderObject() as RenderBox?;
    if (trayBox != null && trayBox.hasSize) {
      final topLeft = trayBox.localToGlobal(Offset.zero);
      widget.trayController.updateBarTrayAnchor(
        topLeft & trayBox.size,
        screenWidth: screenW,
        isFlat: isFlat,
      );
    }
    final clipBox =
        _clipboardAnchorKey.currentContext?.findRenderObject() as RenderBox?;
    if (clipBox != null && clipBox.hasSize) {
      final rightEdge = clipBox.localToGlobal(Offset.zero).dx + clipBox.size.width;
      final rightInset = (screenW - rightEdge)
          .round()
          .clamp(12, math.max(12, screenW.round()))
          .toInt();
      widget.clipboardController.updateAnchorRight(rightInset);
    }

    if (hidden || !_blurActive || !MarialShadeColors.barBlurEnabled) {
      if (_lastSentBlurRects == null || _lastSentBlurRects!.isNotEmpty) {
        _lastSentBlurRects = const [];
        unawaited(widget.modeController.clearBlurRegion());
      }
      return;
    }
    if (isFlat) {
      final flatRects = [
        (
          x: 0,
          y: 0,
          width: screenW.ceil(),
          height: BarModeController.flatHeight,
          radius: 0,
        ),
      ];
      if (!_blurRectsEqual(_lastSentBlurRects, flatRects)) {
        _lastSentBlurRects = flatRects;
        unawaited(widget.modeController.setBlurRegions(flatRects));
      }
      return;
    }
    final keys = [
      _launcherIslandKey,
      _workspaceIslandKey,
      _clockIslandKey,
      _trayIslandKey,
      _pinnedTilesIslandKey,
      _inputIslandKey,
      _qsIslandKey,
    ];
    final rects = <({int x, int y, int width, int height, int radius})>[];
    for (final key in keys) {
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final pos = box.localToGlobal(Offset.zero);
      final w = box.size.width.round();
      final h = box.size.height.round();
      if (w <= 0 || h <= 0) continue;
      rects.add((
        x: pos.dx.round(),
        y: pos.dy.round(),
        width: w,
        height: h,
        radius: (h / 2).round(),
      ));
    }
    if (!_blurRectsEqual(_lastSentBlurRects, rects)) {
      _blurStableFrames = 0;
      _lastSentBlurRects = rects;
      unawaited(widget.modeController.setBlurRegions(rects));
    } else if (_blurTrackTicker.isActive) {
      _blurStableFrames++;
    }
  }

  void _syncPostFrame(bool isFlat, bool hidden) {
    if (_blurSyncScheduled) return;
    _blurSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _blurSyncScheduled = false;
      if (!mounted) return;
      _applyBlurNow(isFlat, hidden);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.modeController,
      builder: (context, _) {
        final mode = widget.modeController.mode;
        final peeking = widget.modeController.isPeekingImmersive;
        final hidden = mode == BarMode.immersive && !peeking;
        final isFlat = mode == BarMode.flat || peeking;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        _handleBarStateChange(mode, peeking, hidden);
        final barBlurColor = MarialShadeColors.barPanel(scheme);
        final flatBgColor = barBlurColor;
        final islandBgColor = barBlurColor;
        _syncPostFrame(isFlat, hidden);

        final barHeight = isFlat
            ? BarModeController.flatHeight.toDouble()
            : BarModeController.floatingHeight.toDouble();
        final outerPadding = isFlat
            ? EdgeInsets.zero
            : EdgeInsets.fromLTRB(
                12,
                BarModeController.floatingTopMargin.toDouble(),
                12,
                0,
              );

        return Stack(
          alignment: Alignment.topCenter,
          children: [
            if (hidden)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.modeController.peekFromImmersive,
                onVerticalDragStart: (_) => _immersiveDragDy = 0.0,
                onVerticalDragUpdate: (details) {
                  _immersiveDragDy += details.delta.dy;
                  if (_immersiveDragDy >= 10.0) {
                    _immersiveDragDy = -1000.0;
                    widget.modeController.peekFromImmersive();
                  }
                },
                onVerticalDragEnd: (details) {
                  _immersiveDragDy = 0.0;
                  if ((details.primaryVelocity ?? 0) > 60) {
                    widget.modeController.peekFromImmersive();
                  }
                },
                child: SizedBox(
                  height: BarModeController.immersiveTriggerHeight.toDouble(),
                  width: double.infinity,
                ),
              ),
            IgnorePointer(
              ignoring: hidden,
              child: AnimatedSlide(
                offset: hidden ? const Offset(0, -1.2) : Offset.zero,
                duration: BarModeController.transitionDuration,
                curve: MarialTheme.motionCurve,
                child: AnimatedOpacity(
                  opacity: hidden ? 0.0 : 1.0,
                  duration: BarModeController.transitionDuration,
                  curve: MarialTheme.motionCurve,
                  child: AnimatedPadding(
                    padding: outerPadding,
                    duration: BarModeController.transitionDuration,
                    curve: MarialTheme.motionCurve,
                    child: AnimatedContainer(
                      duration: BarModeController.transitionDuration,
                      curve: MarialTheme.motionCurve,
                      height: barHeight,
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(horizontal: isFlat ? 10 : 0),
                      decoration: BoxDecoration(
                        color: isFlat ? flatBgColor : Colors.transparent,
                      ),
                      child: NotificationListener<SizeChangedLayoutNotification>(
                        onNotification: (_) {
                          _startAnimatedBlurSync();
                          return false;
                        },
                        child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: widget.onDismissPopovers,
                        child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Row(
                            children: [
                              _LauncherTrigger(
                                islandKey: _launcherIslandKey,
                                controller: widget.launcherController,
                                outputName: widget.outputName,
                                isFlat: isFlat,
                                bgColor: islandBgColor,
                                onTap: widget.onToggleLauncher,
                                onPrepare: () => widget.onPreparePopoverSwitch
                                    ?.call('launcher'),
                              ),
                              SizedBox(width: isFlat ? 4 : 8),
                              _MorphingIsland(
                                key: _workspaceIslandKey,
                                isFlat: isFlat,
                                bgColor: islandBgColor,
                                floatingPadding:
                                    const EdgeInsets.symmetric(horizontal: 4.25),
                                child: WorkspaceStrip(
                                  controller: widget.workspaceController,
                                  dndService: widget.dndService,
                                  compact: isFlat,
                                  outputName: widget.outputName,
                                  onTogglePager: widget.onTogglePager,
                                  onPreparePager: () => widget
                                      .onPreparePopoverSwitch
                                      ?.call('pager'),
                                ),
                              ),
                              const Spacer(),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (widget.trayController.items.isNotEmpty) ...[
                                    _MorphingIsland(
                                      key: _trayIslandKey,
                                      isFlat: isFlat,
                                      bgColor: islandBgColor,
                                      floatingPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 4.25,
                                      ),
                                      child: SystemTrayStrip(
                                        controller: widget.trayController,
                                        compact: isFlat,
                                        outputName: widget.outputName,
                                        onToggleDrawer: widget.onToggleTray,
                                        onPrepareDrawer: () => widget
                                            .onPreparePopoverSwitch
                                            ?.call('tray'),
                                        onActivateItem:
                                            widget.onActivateTrayItem,
                                        onOpenItemMenu:
                                            widget.onOpenTrayItemMenu,
                                      ),
                                    ),
                                    SizedBox(width: isFlat ? 4 : 8),
                                  ],
                                  if (widget.quickSettingsController
                                      .pinnedBarTiles.isNotEmpty) ...[
                                    _MorphingIsland(
                                      key: _pinnedTilesIslandKey,
                                      isFlat: isFlat,
                                      bgColor: islandBgColor,
                                      floatingPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 4.25,
                                      ),
                                      child: PinnedTilesStrip(
                                        controller:
                                            widget.quickSettingsController,
                                        compact: isFlat,
                                      ),
                                    ),
                                    SizedBox(width: isFlat ? 4 : 8),
                                  ],
                                  _InputToolsCapsule(
                                    islandKey: _inputIslandKey,
                                    clipboardAnchorKey: _clipboardAnchorKey,
                                    clipboardController:
                                        widget.clipboardController,
                                    keyboardController:
                                        widget.keyboardController,
                                    outputName: widget.outputName,
                                    isFlat: isFlat,
                                    bgColor: islandBgColor,
                                    onToggleClipboard: widget.onToggleClipboard,
                                    onPrepareClipboard: () => widget
                                        .onPreparePopoverSwitch
                                        ?.call('clipboard'),
                                    onOpenImeSettings: widget.onOpenImeSettings,
                                    onToggleKeyboard: widget.onToggleKeyboard,
                                  ),
                                  SizedBox(width: isFlat ? 4 : 8),
                                  _QuickSettingsTrigger(
                                    islandKey: _qsIslandKey,
                                    controller:
                                        widget.quickSettingsController,
                                    outputName: widget.outputName,
                                    isFlat: isFlat,
                                    bgColor: islandBgColor,
                                    onTap: widget.onToggleQuickSettings,
                                    onPrepare: () => widget
                                        .onPreparePopoverSwitch
                                        ?.call('quick_settings'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Align(
                            alignment: Alignment.center,
                            child: ListenableBuilder(
                              listenable: widget.clockPanelController,
                              builder: (context, _) {
                                final open = widget.clockPanelController
                                    .isOpenOn(widget.outputName);
                                final unread = widget.clockPanelController
                                    .notificationService.unreadCount;
                                return _MorphingIsland(
                                  key: _clockIslandKey,
                                  isFlat: isFlat,
                                  bgColor: islandBgColor,
                                  active: open,
                                  onTap: widget.onToggleClockPanel,
                                  onPrepare: () => widget
                                      .onPreparePopoverSwitch
                                      ?.call('clock'),
                                  floatingPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: _ClockBadge(
                                    compact: isFlat,
                                    active: open,
                                    unreadCount: unread,
                                    use24HourFormat: widget.use24HourFormat,
                                    onTap: widget.onToggleClockPanel,
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                        ),
                      ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MorphingIsland extends StatelessWidget {
  const _MorphingIsland({
    super.key,
    required this.isFlat,
    required this.bgColor,
    required this.child,
    this.floatingPadding,
    this.floatingWidth,
    this.flatWidth,
    this.active = false,
    this.animateSize = true,
    this.onTap,
    this.onPrepare,
  });

  final bool isFlat;
  final Color bgColor;
  final Widget child;
  final EdgeInsetsGeometry? floatingPadding;
  final double? floatingWidth;
  final double? flatWidth;
  final bool active;
  final bool animateSize;
  final VoidCallback? onTap;
  final VoidCallback? onPrepare;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final height = isFlat
        ? BarModeController.flatHeight.toDouble()
        : BarModeController.floatingHeight.toDouble();
    final radius = isFlat ? 0.0 : height / 2;
    final effectiveBg = isFlat
        ? Colors.transparent
        : (active ? scheme.primaryContainer : bgColor);
    final content = Center(
      widthFactor: floatingWidth != null ? null : 1.0,
      child: RepaintBoundary(
        child: animateSize && floatingWidth == null && !isFlat
            ? AnimatedSize(
                duration: const Duration(milliseconds: 180),
                curve: MarialTheme.motionCurve,
                alignment: Alignment.center,
                child: child,
              )
            : child,
      ),
    );
    final inner = (!isFlat && onTap != null)
        ? Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(radius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(radius),
              hoverColor: scheme.primary.withValues(alpha: 0.10),
              highlightColor: scheme.primary.withValues(alpha: 0.14),
              child: Padding(
                padding: floatingPadding ?? EdgeInsets.zero,
                child: content,
              ),
            ),
          )
        : content;

    final bothWidthsFinite = floatingWidth != null && flatWidth != null;
    final pill = AnimatedContainer(
      duration: BarModeController.transitionDuration,
      curve: MarialTheme.motionCurve,
      width: bothWidthsFinite ? (isFlat ? flatWidth : floatingWidth) : null,
      constraints: bothWidthsFinite
          ? null
          : BoxConstraints(
              minWidth: (isFlat ? flatWidth : floatingWidth) ?? 0,
            ),
      height: height,
      padding: (!isFlat && onTap != null)
          ? EdgeInsets.zero
          : (isFlat
              ? const EdgeInsets.symmetric(horizontal: 2)
              : (floatingPadding ?? const EdgeInsets.symmetric(horizontal: 5))),
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: BorderRadius.circular(radius),
        border: isFlat
            ? null
            : Border.all(
                color: MarialShadeColors.panelBorder(scheme),
                width: 0.75,
              ),
        boxShadow: isFlat
            ? const []
            : [
                BoxShadow(
                  color: isDark
                      ? const Color(0x40000000)
                      : const Color(0x1E000000),
                  blurRadius: isDark ? 4 : 6,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: inner,
    );

    final trackedPill = SizeChangedLayoutNotifier(child: pill);

    if (onTap == null && onPrepare == null) {
      return trackedPill;
    }

    return _PressScale(
      enabled: !isFlat,
      onPointerDown: onPrepare,
      child: trackedPill,
    );
  }
}

class _PressScale extends StatefulWidget {
  const _PressScale({
    required this.child,
    this.enabled = true,
    this.onPointerDown,
  });

  final Widget child;
  final bool enabled;
  final VoidCallback? onPointerDown;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (_pressed == next || !mounted) return;
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        widget.onPointerDown?.call();
        if (widget.enabled) _setPressed(true);
      },
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: (widget.enabled && _pressed) ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 80),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class _LauncherTrigger extends StatelessWidget {
  const _LauncherTrigger({
    required this.islandKey,
    required this.controller,
    required this.isFlat,
    required this.bgColor,
    required this.onTap,
    this.outputName,
    this.onPrepare,
  });

  final Key islandKey;
  final AppLauncherController controller;
  final String? outputName;
  final bool isFlat;
  final Color bgColor;
  final VoidCallback onTap;
  final VoidCallback? onPrepare;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final flatPillSize = 28.0;
    final iconSize = isFlat ? 15.5 : 18.0;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final open = controller.isOpenOn(outputName);
        final fg = open ? scheme.onPrimaryContainer : scheme.onSurface;
        final icon = AnimatedMarialLauncherIcon(
          open: open,
          size: iconSize,
          color: fg,
        );

        return _MorphingIsland(
          key: islandKey,
          isFlat: isFlat,
          bgColor: bgColor,
          floatingWidth: BarModeController.floatingHeight.toDouble(),
          flatWidth: 38,
          active: open,
          onTap: onTap,
          onPrepare: onPrepare,
          child: isFlat
              ? MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTap,
                    child: SizedBox(
                      width: 34,
                      height: BarModeController.flatHeight.toDouble(),
                      child: Center(
                        child: Material(
                          type: MaterialType.transparency,
                          borderRadius: BorderRadius.circular(flatPillSize / 2),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: onTap,
                            borderRadius:
                                BorderRadius.circular(flatPillSize / 2),
                            hoverColor: scheme.primary.withValues(alpha: 0.10),
                            highlightColor:
                                scheme.primary.withValues(alpha: 0.14),
                            child: AnimatedContainer(
                              duration: MarialTheme.shortMotion,
                              curve: MarialTheme.motionCurve,
                              width: flatPillSize,
                              height: flatPillSize,
                              decoration: BoxDecoration(
                                color: open
                                    ? scheme.primaryContainer
                                    : Colors.transparent,
                                borderRadius:
                                    BorderRadius.circular(flatPillSize / 2),
                              ),
                              child: Center(child: icon),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : Center(child: icon),
        );
      },
    );
  }
}

class _CapsLockMonitor extends ChangeNotifier {
  _CapsLockMonitor._();

  static final _CapsLockMonitor instance = _CapsLockMonitor._();

  bool _active = false;
  int _refCount = 0;
  Timer? _timer;
  List<File> _ledFiles = const [];
  int _rescanCounter = 0;

  bool get active => _active;

  void acquire() {
    _refCount++;
    if (_refCount == 1) {
      _rescanLedFiles();
      HardwareKeyboard.instance.addHandler(_onKeyEvent);
      unawaited(_pollAsync());
      _timer = Timer.periodic(
        const Duration(milliseconds: 1500),
        (_) => unawaited(_pollAsync()),
      );
    }
  }

  void release() {
    if (_refCount <= 0) return;
    _refCount--;
    if (_refCount == 0) {
      HardwareKeyboard.instance.removeHandler(_onKeyEvent);
      _timer?.cancel();
      _timer = null;
    }
  }

  bool _onKeyEvent(KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.capsLock) {
      unawaited(_pollAsync());
    }
    return false;
  }

  void _rescanLedFiles() {
    final files = <File>[];
    try {
      final dir = Directory('/sys/class/leds');
      if (dir.existsSync()) {
        for (final entry in dir.listSync(followLinks: false)) {
          final name = entry.path.split('/').last;
          if (name.endsWith('::capslock')) {
            final f = File('${entry.path}/brightness');
            if (f.existsSync()) {
              files.add(f);
            }
          }
        }
      }
    } catch (_) {}
    _ledFiles = files;
  }

  Future<void> _pollAsync() async {
    _rescanCounter++;
    if (_rescanCounter >= 40) {
      _rescanCounter = 0;
      _rescanLedFiles();
    }
    var next = false;
    var needsRescan = false;
    for (final file in _ledFiles) {
      try {
        final raw = (await file.readAsString()).trim();
        if (raw.isNotEmpty && raw != '0') {
          next = true;
          break;
        }
      } catch (_) {
        needsRescan = true;
      }
    }
    if (needsRescan) {
      _rescanLedFiles();
    }
    if (!next) {
      try {
        next = HardwareKeyboard.instance.lockModesEnabled
            .contains(KeyboardLockMode.capsLock);
      } catch (_) {}
    }
    if (next != _active) {
      _active = next;
      notifyListeners();
    }
  }
}

class _InputToolsCapsule extends StatelessWidget {
  const _InputToolsCapsule({
    required this.islandKey,
    required this.clipboardAnchorKey,
    required this.clipboardController,
    required this.keyboardController,
    required this.isFlat,
    required this.bgColor,
    required this.onToggleClipboard,
    required this.onToggleKeyboard,
    this.outputName,
    this.onPrepareClipboard,
    this.onOpenImeSettings,
  });

  final Key islandKey;
  final Key clipboardAnchorKey;
  final ClipboardController clipboardController;
  final VirtualKeyboardController keyboardController;
  final String? outputName;
  final bool isFlat;
  final Color bgColor;
  final VoidCallback onToggleClipboard;
  final VoidCallback? onPrepareClipboard;
  final VoidCallback? onOpenImeSettings;
  final VoidCallback onToggleKeyboard;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fullHeight = isFlat
        ? BarModeController.flatHeight.toDouble()
        : BarModeController.floatingHeight.toDouble();
    final radius = isFlat ? 0.0 : fullHeight / 2;
    final iconSize = isFlat ? 16.0 : 18.0;

    return ListenableBuilder(
      listenable: Listenable.merge([
        clipboardController,
        keyboardController,
        _CapsLockMonitor.instance,
      ]),
      builder: (context, _) {
        final clipOpen = clipboardController.isOpenOn(outputName);
        final imeActive = keyboardController.isImeActive;
        final imeLabel = keyboardController.imBadgeLabel;
        final capsActive =
            _CapsLockMonitor.instance.active || keyboardController.isCapsLocked;
        final showVkb = keyboardController.virtualKeyboardEnabled;
        final vkbOpen = keyboardController.isOpen;
        final vkbPaused = keyboardController.userDisabled;

        final row = ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _CapsuleSegment(
                key: clipboardAnchorKey,
                height: fullHeight,
                isFlat: isFlat,
                isFirst: true,
                isLast: false,
                active: clipOpen,
                onPointerDown: onPrepareClipboard,
                onTap: onToggleClipboard,
                child: Icon(
                  Icons.content_paste_rounded,
                  size: iconSize,
                  color: clipOpen
                      ? scheme.onPrimaryContainer
                      : scheme.onSurface,
                ),
              ),
              MarialPointerAction(
                onSecondary: onOpenImeSettings,
                child: _CapsuleSegment(
                  height: fullHeight,
                  isFlat: isFlat,
                  isFirst: false,
                  isLast: !capsActive && !showVkb,
                  active: imeActive,
                  onTap: () => unawaited(keyboardController.toggleLanguage()),
                  child: Text(
                    imeLabel,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      color: imeActive
                          ? scheme.onPrimaryContainer
                          : scheme.onSurface,
                      fontSize: isFlat ? 11.5 : 12.0,
                      fontWeight: FontWeight.w700,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
              ClipRect(
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  curve: MarialTheme.motionCurve,
                  alignment: Alignment.centerRight,
                  child: capsActive
                      ? _CapsuleSegment(
                          height: fullHeight,
                          isFlat: isFlat,
                          isFirst: false,
                          isLast: !showVkb,
                          active: true,
                          onTap: null,
                          child: Icon(
                            Icons.keyboard_capslock_rounded,
                            size: iconSize,
                            color: scheme.onPrimaryContainer,
                          ),
                        )
                      : SizedBox(height: fullHeight, width: 0),
                ),
              ),
              ClipRect(
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  curve: MarialTheme.motionCurve,
                  alignment: Alignment.centerRight,
                  child: showVkb
                      ? MarialPointerAction(
                          onSecondary: keyboardController.toggleUserDisabled,
                          child: _CapsuleSegment(
                            height: fullHeight,
                            isFlat: isFlat,
                            isFirst: false,
                            isLast: true,
                            active: vkbOpen,
                            onTap: onToggleKeyboard,
                            child: Icon(
                              vkbPaused
                                  ? Symbols.keyboard_off_rounded
                                  : (vkbOpen
                                      ? Icons.keyboard_hide_rounded
                                      : Icons.keyboard_rounded),
                              size: iconSize,
                              color: vkbOpen
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurface,
                            ),
                          ),
                        )
                      : SizedBox(height: fullHeight, width: 0),
                ),
              ),
            ],
          ),
        );

        return _MorphingIsland(
          key: islandKey,
          isFlat: isFlat,
          bgColor: bgColor,
          floatingPadding: EdgeInsets.zero,
          animateSize: false,
          child: row,
        );
      },
    );
  }
}

/// Full-height seamless touch segment inside [_InputToolsCapsule].
/// Edge-to-edge hit target with zero dead gaps; visual pill inset cleanly inside.
class _CapsuleSegment extends StatefulWidget {
  const _CapsuleSegment({
    super.key,
    required this.height,
    required this.isFlat,
    required this.isFirst,
    required this.isLast,
    required this.active,
    required this.child,
    this.onTap,
    this.onPointerDown,
  });

  final double height;
  final bool isFlat;
  final bool isFirst;
  final bool isLast;
  final bool active;
  final VoidCallback? onTap;
  final VoidCallback? onPointerDown;
  final Widget child;

  @override
  State<_CapsuleSegment> createState() => _CapsuleSegmentState();
}

class _CapsuleSegmentState extends State<_CapsuleSegment> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final interactive = widget.onTap != null;
    // Concentric with BarModeController.floatingHeight (42px, 0.75px border):
    // 32px inner pill (R=16) + 5px outer gap (4.25px pad + 0.75px border) = 21px R_out.
    final pillH = widget.isFlat ? 28.0 : 32.0;
    final edgePad = widget.isFlat ? 2.0 : 4.25;
    final innerPad = widget.isFlat ? 2.0 : 2.5;
    final leftPad = widget.isFirst ? edgePad : innerPad;
    final rightPad = widget.isLast ? edgePad : innerPad;

    final Color bg;
    if (widget.active) {
      bg = scheme.primaryContainer;
    } else if (_pressed && interactive) {
      bg = scheme.primary.withValues(alpha: 0.16);
    } else if (_hovered && interactive) {
      bg = scheme.primary.withValues(alpha: 0.10);
    } else {
      bg = Colors.transparent;
    }

    final pill = AnimatedScale(
      scale: (_pressed && interactive) ? 0.92 : 1.0,
      duration: const Duration(milliseconds: 80),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: MarialTheme.shortMotion,
        curve: MarialTheme.motionCurve,
        constraints: BoxConstraints(minWidth: pillH, minHeight: pillH),
        height: pillH,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(pillH / 2),
        ),
        child: Center(widthFactor: 1.0, child: widget.child),
      ),
    );

    final segment = SizedBox(
      height: widget.height,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: MarialTheme.motionCurve,
        padding: EdgeInsets.only(left: leftPad, right: rightPad),
        child: Center(widthFactor: 1.0, child: pill),
      ),
    );

    if (!interactive) {
      return segment;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) {
        if (!_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered || _pressed) {
          setState(() {
            _hovered = false;
            _pressed = false;
          });
        }
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) {
          widget.onPointerDown?.call();
          if (!_pressed) setState(() => _pressed = true);
        },
        onPointerUp: (_) {
          if (_pressed) setState(() => _pressed = false);
        },
        onPointerCancel: (_) {
          if (_pressed) setState(() => _pressed = false);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: segment,
        ),
      ),
    );
  }
}

class _QuickSettingsTrigger extends StatelessWidget {
  const _QuickSettingsTrigger({
    required this.islandKey,
    required this.controller,
    required this.isFlat,
    required this.bgColor,
    required this.onTap,
    this.outputName,
    this.onPrepare,
  });

  final Key islandKey;
  final QuickSettingsController controller;
  final String? outputName;
  final bool isFlat;
  final Color bgColor;
  final VoidCallback onTap;
  final VoidCallback? onPrepare;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final flatPillH = 28.0;
    final iconSize = isFlat ? 15.0 : 16.5;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final open = controller.isOpenOn(outputName);
        final fg = open ? scheme.onPrimaryContainer : scheme.onSurface;
        final iconsRow = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (controller.bluetoothEnabled) ...[
              AnimatedBluetoothIcon(
                enabled: true,
                connected: controller.connectedBluetooths.isNotEmpty,
                size: iconSize,
                color: fg,
              ),
              SizedBox(width: isFlat ? 5 : 7),
            ],
            if (controller.activeInternet != null &&
                (controller.activeInternet!.id.startsWith('eth:') ||
                    controller.activeInternet!.id.startsWith('eth-')))
              Icon(
                Icons.settings_ethernet_rounded,
                size: iconSize,
                color: fg,
              )
            else
              AnimatedWifiIcon(
                enabled: controller.wifiEnabled,
                connected: controller.connectedInternets.isNotEmpty,
                size: iconSize,
                color: fg,
              ),
            SizedBox(width: isFlat ? 6 : 8),
            AnimatedVolumeIcon(
              volume: controller.volume,
              muted: controller.muted || controller.volume <= 0.01,
              size: iconSize,
              color: fg,
            ),
            if (controller.batteryPercent != null) ...[
              SizedBox(width: isFlat ? 6 : 8),
              AnimatedBatteryIcon(
                percent: controller.batteryPercent!,
                charging: controller.batteryCharging,
                powerSave: controller.activePowerProfile == 'power-saver',
                size: iconSize,
                color: fg,
                showPercentInside: true,
                backgroundColor: open ? scheme.primaryContainer : scheme.surface,
              ),
            ],
          ],
        );

        return _MorphingIsland(
          key: islandKey,
          isFlat: isFlat,
          bgColor: bgColor,
          floatingPadding: const EdgeInsets.symmetric(horizontal: 14),
          active: open,
          onTap: onTap,
          onPrepare: onPrepare,
          child: isFlat
              ? MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTap,
                    child: SizedBox(
                      height: BarModeController.flatHeight.toDouble(),
                      child: Center(
                        widthFactor: 1.0,
                        child: Material(
                          type: MaterialType.transparency,
                          borderRadius: BorderRadius.circular(flatPillH / 2),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: onTap,
                            borderRadius: BorderRadius.circular(flatPillH / 2),
                            hoverColor: scheme.primary.withValues(alpha: 0.10),
                            highlightColor:
                                scheme.primary.withValues(alpha: 0.14),
                            child: AnimatedContainer(
                              duration: MarialTheme.shortMotion,
                              curve: MarialTheme.motionCurve,
                              height: flatPillH,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 9),
                              decoration: BoxDecoration(
                                color: open
                                    ? scheme.primaryContainer
                                    : Colors.transparent,
                                borderRadius:
                                    BorderRadius.circular(flatPillH / 2),
                              ),
                              child: iconsRow,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : iconsRow,
        );
      },
    );
  }
}

class _ClockBadge extends StatefulWidget {
  const _ClockBadge({
    required this.compact,
    required this.active,
    required this.unreadCount,
    required this.use24HourFormat,
    required this.onTap,
  });

  final bool compact;
  final bool active;
  final int unreadCount;
  final bool use24HourFormat;
  final VoidCallback onTap;

  @override
  State<_ClockBadge> createState() => _ClockBadgeState();
}

class _ClockBadgeState extends State<_ClockBadge> {
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      final current = DateTime.now();
      if (current.minute != _now.minute || current.hour != _now.hour) {
        setState(() => _now = current);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mm = _now.minute.toString().padLeft(2, '0');
    final String timeText;
    if (widget.use24HourFormat) {
      final hh = _now.hour.toString().padLeft(2, '0');
      timeText = '$hh:$mm';
    } else {
      final h12 = _now.hour % 12 == 0 ? 12 : _now.hour % 12;
      final isPm = _now.hour >= 12;
      final isZh =
          Localizations.localeOf(context).languageCode.startsWith('zh');
      timeText = isZh
          ? '${isPm ? '下午' : '上午'} $h12:$mm'
          : '$h12:$mm ${isPm ? 'PM' : 'AM'}';
    }
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedDefaultTextStyle(
          duration: BarModeController.transitionDuration,
          curve: MarialTheme.motionCurve,
          style: TextStyle(
            fontFamily: 'NotoSans',
            fontFamilyFallback: const ['NotoSansCJK'],
            color:
                widget.active ? scheme.onPrimaryContainer : scheme.onSurface,
            fontSize: widget.compact ? 13 : 14,
            fontWeight: FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          child: Text(timeText),
        ),
        if (widget.unreadCount > 0) ...[
          const SizedBox(width: 6),
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: widget.active
                  ? scheme.onPrimaryContainer
                  : scheme.primary,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ],
    );

    if (!widget.compact) {
      return content;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: SizedBox(
          height: BarModeController.flatHeight.toDouble(),
          child: Center(
            widthFactor: 1.0,
            child: Material(
              type: MaterialType.transparency,
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: widget.onTap,
                borderRadius: BorderRadius.circular(14),
                hoverColor: scheme.primary.withValues(alpha: 0.10),
                highlightColor: scheme.primary.withValues(alpha: 0.14),
                child: AnimatedContainer(
                  duration: MarialTheme.shortMotion,
                  curve: MarialTheme.motionCurve,
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: widget.active
                        ? scheme.primaryContainer
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(widthFactor: 1.0, child: content),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
