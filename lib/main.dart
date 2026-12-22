import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:dbus/dbus.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'l10n/l10n.dart';
import 'settings/settings_app.dart';
import 'services/app_launcher_service.dart';
import 'services/appearance_service.dart';
import 'services/audio_service.dart';
import 'services/battery_service.dart';
import 'services/bluetooth_service.dart';
import 'services/clipboard_service.dart';
import 'services/dbus_hub.dart';
import 'services/dnd_hover_service.dart';
import 'services/fcitx5_service.dart';
import 'services/host_window_service.dart';
import 'services/interaction_preferences.dart';
import 'services/light_service.dart';
import 'services/lock_profile_service.dart';
import 'services/network_service.dart';
import 'services/niri_ipc_service.dart';
import 'services/notification_service.dart';
import 'services/polkit_agent_service.dart';
import 'services/proxy_service.dart';
import 'services/sqlite_clipboard_store.dart';
import 'services/system_control_service.dart';
import 'services/system_sound_service.dart';
import 'services/time_service.dart';
import 'services/tray_sni_service.dart';
import 'services/virtual_keyboard_service.dart';
import 'shell/selective_view_binding.dart';
import 'state/app_launcher_controller.dart';
import 'state/bar_mode_controller.dart';
import 'state/clipboard_controller.dart';
import 'state/clock_panel_controller.dart';
import 'state/lock_screen_controller.dart';
import 'state/overlay_hud_controller.dart';
import 'state/quick_settings_controller.dart';
import 'state/tray_controller.dart';
import 'state/virtual_keyboard_controller.dart';
import 'state/workspace_controller.dart';
import 'ui/bar/marial_bar.dart';
import 'ui/clipboard/clipboard_panel.dart';
import 'ui/clock/clock_calendar_panel.dart';
import 'ui/greeter/greeter_app.dart';
import 'ui/hud/overlay_hud_panels.dart';
import 'ui/keyboard/virtual_keyboard_panel.dart';
import 'ui/launcher/app_launcher_panel.dart';
import 'ui/lock/lock_screen_panel.dart';
import 'ui/notifications/notification_toast_panel.dart';
import 'ui/pager/workspace_pager_panel.dart';
import 'ui/polkit/polkit_auth_panel.dart';
import 'ui/quick_settings/quick_settings_panel.dart';
import 'ui/theme/marial_theme.dart';
import 'ui/tray/system_tray_panel.dart';
import 'ui/wallpaper/wallpaper_layer.dart';

part 'shell/shell_multi_display.dart';
part 'shell/shell_perf_debug.dart';
part 'shell/shell_popover_coordinator.dart';
part 'shell/shell_settings_bridge.dart';
part 'shell/shell_view_router.dart';

void main(List<String> args) {
  if (args.contains('--greeter')) {
    WidgetsFlutterBinding.ensureInitialized();
    runWidget(const MarialGreeterRoot());
    return;
  }
  if (args.contains('--settings')) {
    WidgetsFlutterBinding.ensureInitialized();
    var page = '';
    for (final a in args) {
      if (a.startsWith('--page=')) {
        page = a.substring('--page='.length);
      }
    }
    runWidget(MarialSettingsRoot(initialPage: page));
    return;
  }
  MarialWidgetsBinding.ensureInitialized();
  runWidget(const MarialShellRoot());
}

class MarialShellRoot extends StatefulWidget {
  const MarialShellRoot({super.key});

  @override
  State<MarialShellRoot> createState() => _MarialShellRootState();
}

class _MarialShellRootState extends State<MarialShellRoot>
    with WidgetsBindingObserver {
  late final HostWindowService _windowService;
  late final DndHoverService _dndService;
  late final NiriIpcService _niriIpc;
  late final VirtualKeyboardService _vkbService;
  late final Fcitx5Service _fcitx5Service;
  late final TraySniService _traySniService;
  late final ClipboardService _clipboardService;
  late final NetworkService _networkService;
  late final ProxyService _proxyService;
  late final BluetoothService _bluetoothService;
  late final AudioService _audioService;
  late final LightService _lightService;
  late final BatteryService _batteryService;
  late final SystemControlService _systemControlService;
  late final SystemSoundService _soundService;
  late final AppLauncherService _launcherService;
  late final MarialLocaleController _localeController;
  late final BarModeController _modeController;
  late final AppLauncherController _launcherController;
  late final WorkspaceController _workspaceController;
  late final TrayController _trayController;
  late final ClipboardController _clipboardController;
  late final NotificationService _notificationService;
  late final NotificationToastController _toastController;
  late final ClockPanelController _clockPanelController;
  late final LockScreenController _lockScreenController;
  late final PolkitAgentService _polkitAgentService;
  late final QuickSettingsController _quickSettingsController;
  late final VirtualKeyboardController _keyboardController;
  late final OverlayHudController _hudController;
  late final AppearanceService _appearanceService;
  late final TimeService _timeService;
  late final LockProfileService _lockProfileService;
  final Map<String, int> _wallpaperViewIds = <String, int>{};
  final Map<int, TrackedViewHandle> _trackedViews = <int, TrackedViewHandle>{};
  final Map<int, ({Object key, Widget widget})> _cachedWallpaperWidgets =
      <int, ({Object key, Widget widget})>{};
  final Map<String, int> _secondaryBarViewIds = <String, int>{};
  final Map<String, BarModeController> _secondaryBarModeControllers =
      <String, BarModeController>{};
  String? _primaryBarOutput;
  bool _syncingMultiDisplay = false;
  bool _syncMultiDisplayQueued = false;
  Timer? _multiDisplaySyncTimer;
  late ThemeData _darkTheme;
  late ThemeData _lightTheme;
  int _cachedSeedColorValue = 0;
  StreamSubscription<List<NiriWindowInfo>>? _niriWinSub;
  StreamSubscription<List<WorkspaceInfo>>? _niriWsSub;
  StreamSubscription<SystemControlSnapshot>? _sysSettingsSub;
  int? _lastFocusedWindowId;
  int? _lastActiveWorkspaceId;
  bool _cachedDarkTheme = true;
  int? _cachedLauncherViewId;
  int? _cachedPagerViewId;
  int? _cachedTrayViewId;
  int? _cachedTrayMenuViewId;
  int? _cachedClipboardViewId;
  int? _cachedClockViewId;
  int? _cachedToastViewId;
  int? _cachedLockViewId;
  int? _cachedPolkitViewId;
  int? _cachedQsViewId;
  int? _cachedKbViewId;
  int? _cachedVolViewId;
  int? _cachedRotViewId;
  Size? _lastPrimaryLogicalSize;
  bool _perfRecording = false;
  final List<ui.FrameTiming> _frameTimings = [];

  ThemeData get _theme =>
      _quickSettingsController.darkThemeEnabled ? _darkTheme : _lightTheme;

  Size? _readPrimaryLogicalSize() {
    for (final v in ui.PlatformDispatcher.instance.views) {
      if (v.viewId == 0) {
        return Size(
          v.physicalSize.width / v.devicePixelRatio,
          v.physicalSize.height / v.devicePixelRatio,
        );
      }
    }
    return null;
  }

  void _syncRoutingSnapshot() {
    _cachedDarkTheme = _quickSettingsController.darkThemeEnabled;
    _cachedLauncherViewId = _launcherController.viewId;
    _cachedPagerViewId = _workspaceController.pagerViewId;
    _cachedTrayViewId = _trayController.viewId;
    _cachedTrayMenuViewId = _trayController.menuViewId;
    _cachedClipboardViewId = _clipboardController.viewId;
    _cachedClockViewId = _clockPanelController.viewId;
    _cachedToastViewId = _toastController.viewId;
    _cachedLockViewId = _lockScreenController.viewId;
    _cachedPolkitViewId = _polkitAgentService.viewId;
    _cachedQsViewId = _quickSettingsController.viewId;
    _cachedKbViewId = _keyboardController.viewId;
    _cachedVolViewId = _hudController.volumeViewId;
    _cachedRotViewId = _hudController.rotateViewId;
  }

  void _onRoutingStateChanged() {
    if (!mounted) return;
    final dark = _quickSettingsController.darkThemeEnabled;
    final lId = _launcherController.viewId;
    final pId = _workspaceController.pagerViewId;
    final tId = _trayController.viewId;
    final tmId = _trayController.menuViewId;
    final cId = _clipboardController.viewId;
    final clkId = _clockPanelController.viewId;
    final tstId = _toastController.viewId;
    final lckId = _lockScreenController.viewId;
    final pkId = _polkitAgentService.viewId;
    final qId = _quickSettingsController.viewId;
    final kId = _keyboardController.viewId;
    final vId = _hudController.volumeViewId;
    final rId = _hudController.rotateViewId;
    if (dark != _cachedDarkTheme) {
      unawaited(_syncFcitxPanelPalette(darkOverride: dark));
    }
    if (pkId != null && _keyboardController.isOpen) {
      unawaited(_keyboardController.close());
    }
    if (dark != _cachedDarkTheme ||
        lId != _cachedLauncherViewId ||
        pId != _cachedPagerViewId ||
        tId != _cachedTrayViewId ||
        tmId != _cachedTrayMenuViewId ||
        cId != _cachedClipboardViewId ||
        clkId != _cachedClockViewId ||
        tstId != _cachedToastViewId ||
        lckId != _cachedLockViewId ||
        pkId != _cachedPolkitViewId ||
        qId != _cachedQsViewId ||
        kId != _cachedKbViewId ||
        vId != _cachedVolViewId ||
        rId != _cachedRotViewId) {
      _syncRoutingSnapshot();
      setState(() {});
    }
    if (!_launcherController.isOpen && _launcherSearchTapped) {
      _launcherSearchTapped = false;
    }
    if (!_clipboardController.isOpen && _clipboardOpenedWithKeyboard) {
      _clipboardOpenedWithKeyboard = false;
      _keyboardController.scheduleAutoCloseIfIdle();
    }
  }

  void _syncThemesForSeed(Color seedColor) {
    final val = seedColor.toARGB32();
    if (val == _cachedSeedColorValue) return;
    _cachedSeedColorValue = val;
    _darkTheme = MarialTheme.build(
      brightness: Brightness.dark,
      seedColor: seedColor,
    );
    _lightTheme = MarialTheme.build(
      brightness: Brightness.light,
      seedColor: seedColor,
    );
  }

  Future<void> _syncFcitxPanelPalette({bool? darkOverride}) async {
    final dark = darkOverride ?? _quickSettingsController.darkThemeEnabled;
    final scheme = (dark ? _darkTheme : _lightTheme).colorScheme;
    await _fcitx5Service.setPanelPalette(
      dark: dark,
      bg: scheme.surfaceContainerHigh.toARGB32(),
      border: scheme.outlineVariant.toARGB32(),
      primary: scheme.primary.toARGB32(),
      primaryContainer: scheme.primaryContainer.toARGB32(),
      onPrimaryContainer: scheme.onPrimaryContainer.toARGB32(),
      onSurface: scheme.onSurface.toARGB32(),
      onSurfaceVariant: scheme.onSurfaceVariant.toARGB32(),
    );
  }

  void _onAppearanceChanged() {
    MarialShadeColors.barBlurEnabled = _appearanceService.config.barBlurEnabled;
    MarialShadeColors.panelBlurEnabled =
        _appearanceService.config.panelBlurEnabled;
    _syncThemesForSeed(_appearanceService.seedColor);
    unawaited(_syncFcitxPanelPalette());
    _emitShellSettings();
    _scheduleSyncMultiDisplayViews(immediate: true);
    if (mounted) setState(() {});
  }

  void _onTimePrefsChanged() {
    _emitShellSettings();
    if (mounted) setState(() {});
  }

  void _onLockProfileChanged() {
    _emitShellSettings();
    if (mounted) setState(() {});
  }


  void _markNeedsRebuild() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appearanceService = AppearanceService();
    MarialShadeColors.barBlurEnabled = _appearanceService.config.barBlurEnabled;
    MarialShadeColors.panelBlurEnabled =
        _appearanceService.config.panelBlurEnabled;
    _syncThemesForSeed(_appearanceService.seedColor);
    _appearanceService.addListener(_onAppearanceChanged);
    _timeService = TimeService();
    _timeService.addListener(_onTimePrefsChanged);
    _lockProfileService = LockProfileService();
    _lockProfileService.addListener(_onLockProfileChanged);
    _windowService = HostWindowService();
    unawaited(_windowService.setKeyboardInteractivity(
      viewId: 0,
      mode: 'on_demand',
    ));
    _dndService = DndHoverService();
    _niriIpc = NiriIpcService();
    _vkbService = VirtualKeyboardService();
    _fcitx5Service = Fcitx5Service();
    _traySniService = TraySniService();
    _clipboardService = ClipboardService();
    _networkService = NetworkService();
    _proxyService = ProxyService();
    _bluetoothService = BluetoothService();
    _audioService = AudioService();
    _lightService = LightService();
    _batteryService = BatteryService();
    _systemControlService = SystemControlService(niriIpc: _niriIpc);
    _soundService = SystemSoundService();
    _launcherService = AppLauncherService();
    _localeController = MarialLocaleController();
    _localeController.addListener(_onLocaleChanged);
    _modeController = BarModeController(_windowService, _niriIpc);
    _launcherController = AppLauncherController(
      _windowService,
      _modeController,
      launcherService: _launcherService,
    );
    _workspaceController = WorkspaceController(
      _niriIpc,
      _windowService,
      _modeController,
    );
    _trayController = TrayController(
      _traySniService,
      _windowService,
      _modeController,
    );
    _clipboardController = ClipboardController(
      _clipboardService,
      _windowService,
      _modeController,
    );
    _notificationService = NotificationService(
      isDndEnabled: () => _quickSettingsController.dndEnabled,
      onActivateNotification: _activateNotification,
    );
    _toastController = NotificationToastController(
      windowService: _windowService,
      notificationService: _notificationService,
      barModeController: _modeController,
    );
    _clockPanelController = ClockPanelController(
      _windowService,
      _modeController,
      notificationService: _notificationService,
    );
    _lockScreenController = LockScreenController(_windowService);
    _polkitAgentService = PolkitAgentService(_windowService);
    _clipboardController.onTextInputFocusChanged =
        _handleClipboardTextInputChanged;
    _quickSettingsController = QuickSettingsController(
      _windowService,
      _modeController,
      networkService: _networkService,
      bluetoothService: _bluetoothService,
      audioService: _audioService,
      lightService: _lightService,
      batteryService: _batteryService,
      systemControlService: _systemControlService,
      proxyService: _proxyService,
      soundService: _soundService,
    );
    _keyboardController = VirtualKeyboardController(
      _windowService,
      _vkbService,
      fcitx5Service: _fcitx5Service,
    );
    _quickSettingsController.onTextInputFocusChanged = _handleQsTextInputChanged;
    _quickSettingsController.onOpenSettings =
        (page) => unawaited(_openSettingsApp(page));
    _keyboardController.shouldSuppressAutoOpen = _shouldSuppressAutoKeyboard;
    _keyboardController.shouldDeferAutoOpen = _shouldDeferAutoKeyboard;
    _keyboardController.shouldSuppressAutoClose =
        () => _clipboardController.isOpen && _clipboardOpenedWithKeyboard;
    _keyboardController.resolveTargetOutput =
        () => _workspaceController.focusedOutput ?? _primaryBarOutput;
    FocusManager.instance.addListener(_handleInternalFocusChanged);
    _hudController = OverlayHudController(
      windowService: _windowService,
      audioService: _audioService,
      systemControlService: _systemControlService,
      isQuickSettingsOpen: () => _quickSettingsController.isOpen,
      soundService: _soundService,
    );

    _dndService.start();
    unawaited(_soundService.start());
    unawaited(_localeController.start());
    unawaited(_appearanceService.load().then((_) {
      _appearanceService.startWatching();
      if (mounted) _scheduleSyncMultiDisplayViews(immediate: true);
    }));
    unawaited(_timeService.loadPreferences());
    unawaited(_lockProfileService.load());
    unawaited(_polkitAgentService.start(
      locale: Platform.environment['LANG'] ?? 'zh_CN.UTF-8',
    ));
    unawaited(MarialInteractionPreferences.instance.load());
    _modeController.start();
    _launcherController.start(
      darkTheme: _quickSettingsController.darkThemeEnabled,
    );
    _workspaceController.start();
    _trayController.start();
    unawaited(_clipboardController.start());
    unawaited(_notificationService.start());
    _toastController.start();
    _clockPanelController.start();
    _quickSettingsController.start();
    _keyboardController.start();
    _hudController.start();
    unawaited(_syncFcitxPanelPalette());
    _lastPrimaryLogicalSize = _readPrimaryLogicalSize();
    _syncRoutingSnapshot();
    SchedulerBinding.instance.addTimingsCallback(_onFrameTimings);
    _systemControlService.onLockScreen = _lockScreen;
    _systemControlService.onDebugCommand = _handleDebugCommand;
    _systemControlService.onOpenSettings = _openSettingsApp;
    _systemControlService.onGetShellSettings =
        () async => _encodeShellSettingsJson();
    _systemControlService.onSetShellSetting = _applyShellSetting;
    _launcherController.addListener(_onRoutingStateChanged);
    _workspaceController.addListener(_onRoutingStateChanged);
    _trayController.addListener(_onRoutingStateChanged);
    _clipboardController.addListener(_onRoutingStateChanged);
    _clockPanelController.addListener(_onRoutingStateChanged);
    _toastController.addListener(_onRoutingStateChanged);
    _lockScreenController.addListener(_onRoutingStateChanged);
    _polkitAgentService.addListener(_onRoutingStateChanged);
    _quickSettingsController.addListener(_onRoutingStateChanged);
    _quickSettingsController.addListener(_emitShellSettings);
    _localeController.addListener(_emitShellSettings);
    MarialInteractionPreferences.instance.addListener(_emitShellSettings);
    _sysSettingsSub =
        _systemControlService.snapshots.listen((_) => _emitShellSettings());
    _keyboardController.addListener(_onRoutingStateChanged);
    _hudController.addListener(_onRoutingStateChanged);
    _niriWinSub = _niriIpc.windows.listen((windows) {
      int? focusedId;
      for (final w in windows) {
        if (w.isFocused) {
          focusedId = w.id;
          break;
        }
      }
      if (focusedId != _lastFocusedWindowId) {
        final hadPrev = _lastFocusedWindowId != null;
        _lastFocusedWindowId = focusedId;
        if (hadPrev && focusedId != null) {
          unawaited(_closeAllPopovers());
        }
      }
    });
    _niriWsSub = _niriIpc.workspaces.listen((workspaces) {
      _scheduleSyncMultiDisplayViews();
      int? activeId;
      for (final ws in workspaces) {
        if (ws.isFocused || ws.isActive) {
          activeId = ws.id;
          break;
        }
      }
      if (activeId != _lastActiveWorkspaceId) {
        final hadPrev = _lastActiveWorkspaceId != null;
        _lastActiveWorkspaceId = activeId;
        if (hadPrev && activeId != null) {
          unawaited(_closeAllPopovers());
        }
      }
    });
  }


  @override
  void didChangeMetrics() {
    final openIds =
        ui.PlatformDispatcher.instance.views.map((v) => v.viewId).toSet();
    final launcherId = _launcherController.viewId;
    if (launcherId != null && !openIds.contains(launcherId)) {
      _launcherController.handleViewClosed(launcherId);
    }
    final pagerId = _workspaceController.pagerViewId;
    if (pagerId != null && !openIds.contains(pagerId)) {
      _workspaceController.handleViewClosed(pagerId);
    }
    final nextPrimarySize = _readPrimaryLogicalSize();
    if (nextPrimarySize != null && nextPrimarySize != _lastPrimaryLogicalSize) {
      _lastPrimaryLogicalSize = nextPrimarySize;
      _workspaceController.refreshForScreenResize();
    }
    final trayId = _trayController.viewId;
    if (trayId != null && !openIds.contains(trayId)) {
      _trayController.handleViewClosed(trayId);
    }
    final trayMenuId = _trayController.menuViewId;
    if (trayMenuId != null && !openIds.contains(trayMenuId)) {
      _trayController.handleViewClosed(trayMenuId);
    }
    final clipboardId = _clipboardController.viewId;
    if (clipboardId != null && !openIds.contains(clipboardId)) {
      _clipboardController.handleViewClosed(clipboardId);
    }
    final qsId = _quickSettingsController.viewId;
    if (qsId != null && !openIds.contains(qsId)) {
      _quickSettingsController.handleViewClosed(qsId);
    }
    final clockId = _clockPanelController.viewId;
    if (clockId != null && !openIds.contains(clockId)) {
      _clockPanelController.handleViewClosed(clockId);
    }
    final kbId = _keyboardController.viewId;
    if (kbId != null && !openIds.contains(kbId)) {
      _keyboardController.handleViewClosed(kbId);
    }
    final volId = _hudController.volumeViewId;
    if (volId != null && !openIds.contains(volId)) {
      _hudController.handleViewClosed(volId);
    }
    final rotId = _hudController.rotateViewId;
    if (rotId != null && !openIds.contains(rotId)) {
      _hudController.handleViewClosed(rotId);
    }
    final pkId = _polkitAgentService.viewId;
    if (pkId != null && !openIds.contains(pkId)) {
      _polkitAgentService.handleViewClosed(pkId);
    }
    setState(() {});
  }

  @override
  void didChangeViewFocus(ui.ViewFocusEvent event) {
    final popovers = [
      _launcherController.popover,
      _workspaceController.pagerPopover,
      _trayController.popover,
      _trayController.menuPopover,
      _clipboardController.popover,
      _clockPanelController.popover,
      _quickSettingsController.popover,
    ];
    for (final p in popovers) {
      if (p.viewId == event.viewId) {
        if (event.state == ui.ViewFocusState.focused) {
          p.handleViewFocused();
        } else {
          p.handleViewUnfocused();
        }
        break;
      }
    }
    if (event.state == ui.ViewFocusState.unfocused) {
      for (final p in popovers) {
        if (p.isOpen && p.parentViewId == event.viewId) {
          p.handleParentViewUnfocused();
        }
      }
    }
  }

  bool _qsTextInputActive = false;
  bool _clipboardTextInputActive = false;
  bool _clipboardOpenedWithKeyboard = false;
  bool _flutterEditableFocused = false;
  bool _launcherSearchTapped = false;

  bool _shouldSuppressAutoKeyboard() {
    if (_polkitAgentService.viewId != null ||
        _lockScreenController.viewId != null) {
      return true;
    }
    if (_launcherController.isOpen) return !_launcherSearchTapped;
    if (_quickSettingsController.isOpen) return !_qsTextInputActive;
    if (_clipboardController.isOpen) return !_clipboardTextInputActive;
    if (_workspaceController.isPagerOpen || _trayController.isOpen) {
      return true;
    }
    return false;
  }

  bool _shouldDeferAutoKeyboard() {
    final popovers = [
      _launcherController.popover,
      _workspaceController.pagerPopover,
      _trayController.popover,
      _trayController.menuPopover,
      _clipboardController.popover,
      _clockPanelController.popover,
      _quickSettingsController.popover,
    ];
    return popovers.any((p) => p.isMounted && !p.isVisible);
  }

  void _handleLauncherSearchTapped() {
    _launcherSearchTapped = true;
    unawaited(_keyboardController.openForUserInputTap());
  }

  void _handleClipboardSearchTapped() {
    _clipboardTextInputActive = true;
    _syncInternalTextInput();
    unawaited(_keyboardController.openForUserInputTap());
  }

  void _syncInternalTextInput() {
    _keyboardController.setInternalTextInputActive(
      _qsTextInputActive ||
          _clipboardTextInputActive ||
          _flutterEditableFocused,
    );
  }

  void _handleClipboardTextInputChanged(bool active) {
    _clipboardTextInputActive = active;
    _syncInternalTextInput();
  }

  void _handleQsTextInputChanged(bool active) {
    _qsTextInputActive = active;
    _syncInternalTextInput();
  }

  void _handleInternalFocusChanged() {
    final focus = FocusManager.instance.primaryFocus;
    final ctx = focus?.context;
    bool isEditable = false;
    if (ctx != null) {
      isEditable = ctx.widget is EditableText ||
          ctx.findAncestorWidgetOfExactType<EditableText>() != null;
    }
    if (_flutterEditableFocused != isEditable) {
      _flutterEditableFocused = isEditable;
      _syncInternalTextInput();
    }
  }


  @override
  void didChangeLocales(List<Locale>? locales) {
    _localeController.handleSystemLocalesChanged();
  }

  void _onLocaleChanged() {
    if (!mounted) return;
    setState(() {});
    unawaited(_launcherController.refresh());
    unawaited(_traySniService.reloadLocale());
    unawaited(_quickSettingsController.refreshForLocale());
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onFrameTimings);
    _systemControlService.onDebugCommand = null;
    _systemControlService.onOpenSettings = null;
    _systemControlService.onGetShellSettings = null;
    _systemControlService.onSetShellSetting = null;
    _sysSettingsSub?.cancel();
    MarialInteractionPreferences.instance.removeListener(_emitShellSettings);
    _localeController.removeListener(_emitShellSettings);
    _quickSettingsController.removeListener(_emitShellSettings);
    _localeController.removeListener(_onLocaleChanged);
    _launcherController.removeListener(_onRoutingStateChanged);
    _workspaceController.removeListener(_onRoutingStateChanged);
    _trayController.removeListener(_onRoutingStateChanged);
    _clipboardController.removeListener(_onRoutingStateChanged);
    _clockPanelController.removeListener(_onRoutingStateChanged);
    _toastController.removeListener(_onRoutingStateChanged);
    _lockScreenController.removeListener(_onRoutingStateChanged);
    _polkitAgentService.removeListener(_onRoutingStateChanged);
    _quickSettingsController.removeListener(_onRoutingStateChanged);
    _keyboardController.removeListener(_onRoutingStateChanged);
    _hudController.removeListener(_onRoutingStateChanged);
    _multiDisplaySyncTimer?.cancel();
    _niriWinSub?.cancel();
    _niriWsSub?.cancel();
    FocusManager.instance.removeListener(_handleInternalFocusChanged);
    WidgetsBinding.instance.removeObserver(this);
    _hudController.dispose();
    _keyboardController.dispose();
    _quickSettingsController.dispose();
    _clipboardController.dispose();
    _clockPanelController.dispose();
    _toastController.dispose();
    _lockScreenController.dispose();
    _polkitAgentService.dispose();
    _notificationService.dispose();
    _trayController.dispose();
    _workspaceController.dispose();
    _launcherController.dispose();
    for (final ctrl in _secondaryBarModeControllers.values) {
      ctrl.dispose();
    }
    _secondaryBarModeControllers.clear();
    _modeController.dispose();
    _localeController.dispose();
    _traySniService.dispose();
    _clipboardService.dispose();
    _networkService.dispose();
    _appearanceService.removeListener(_onAppearanceChanged);
    _appearanceService.dispose();
    _timeService.removeListener(_onTimePrefsChanged);
    _timeService.dispose();
    _lockProfileService.removeListener(_onLockProfileChanged);
    _lockProfileService.dispose();
    _proxyService.dispose();
    _bluetoothService.dispose();
    _audioService.dispose();
    _lightService.dispose();
    _batteryService.dispose();
    _systemControlService.dispose();
    _dndService.dispose();
    for (final handle in _trackedViews.values) {
      handle.dispose();
    }
    _trackedViews.clear();
    _niriIpc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final views = ui.PlatformDispatcher.instance.views.toList()
      ..sort((a, b) => a.viewId.compareTo(b.viewId));

    final activeIds = <int>{for (final v in views) v.viewId};
    final staleIds = _trackedViews.keys
        .where((id) => !activeIds.contains(id))
        .toList();
    for (final id in staleIds) {
      _cachedWallpaperWidgets.remove(id);
      final stale = _trackedViews.remove(id);
      if (stale != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => stale.dispose());
      }
    }

    return ViewCollection(
      views: [
        for (final view in views)
          () {
            final handle = _trackedViews.putIfAbsent(
              view.viewId,
              () => TrackedViewHandle(view),
            );
            return View(
              key: ValueKey(view.viewId),
              view: view,
              // ignore: deprecated_member_use
              deprecatedDoNotUseWillBeRemovedWithoutNoticePipelineOwner:
                  handle.pipelineOwner,
              // ignore: deprecated_member_use
              deprecatedDoNotUseWillBeRemovedWithoutNoticeRenderView:
                  handle.renderView,
              child: _buildViewContent(view),
            );
          }(),
      ],
    );
  }
}
