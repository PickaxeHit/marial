part of '../main.dart';

extension _ShellViewRouter on _MarialShellRootState {
  Widget _buildViewContent(ui.FlutterView view) {
    final viewId = view.viewId;
    final locale = _localeController.locale;
    if (viewId == 0 || _secondaryBarViewIds.values.contains(viewId)) {
      final barOutput = viewId == 0
          ? _primaryBarOutput
          : _secondaryBarViewIds.entries
              .where((e) => e.value == viewId)
              .map((e) => e.key)
              .firstOrNull;
      final barModeController = viewId == 0
          ? _modeController
          : (_secondaryBarModeControllers[barOutput] ?? _modeController);
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        child: ColoredBox(
          color: Colors.transparent,
          child: Align(
            alignment: Alignment.topCenter,
            child: MarialBar(
              modeController: barModeController,
              launcherController: _launcherController,
              workspaceController: _workspaceController,
              trayController: _trayController,
              clipboardController: _clipboardController,
              clockPanelController: _clockPanelController,
              quickSettingsController: _quickSettingsController,
              keyboardController: _keyboardController,
              dndService: _dndService,
              onToggleLauncher: () =>
                  _toggleLauncher(output: barOutput, parentView: viewId),
              onTogglePager: () =>
                  _togglePager(output: barOutput, parentView: viewId),
              onToggleTray: () =>
                  _toggleTray(output: barOutput, parentView: viewId),
              onActivateTrayItem: (id) => _activateTrayItem(
                id,
                output: barOutput,
                parentView: viewId,
              ),
              onOpenTrayItemMenu: (id) => _openTrayItemMenu(
                id,
                output: barOutput,
                parentView: viewId,
              ),
              onToggleClipboard: () =>
                  _toggleClipboard(output: barOutput, parentView: viewId),
              onToggleClockPanel: () =>
                  _toggleClockPanel(output: barOutput, parentView: viewId),
              onToggleQuickSettings: () =>
                  _toggleQuickSettings(output: barOutput, parentView: viewId),
              onToggleKeyboard: () => _toggleKeyboard(output: barOutput),
              outputName: barOutput,
              use24HourFormat: _timeService.use24HourFormat,
              onOpenImeSettings: () => unawaited(_openSettingsApp('ime')),
              onPreparePopoverSwitch: _preparePopoverSwitch,
              onDismissPopovers: _closeAllPopovers,
            ),
          ),
        ),
      );
    }

    if (_wallpaperViewIds.values.contains(viewId)) {
      final config = _appearanceService.config;
      final brightness = _quickSettingsController.darkThemeEnabled
          ? Brightness.dark
          : Brightness.light;
      final cacheKey = (
        view,
        _theme,
        locale,
        config.wallpaperId,
        config.customWallpaperPath,
        brightness,
      );
      final cached = _cachedWallpaperWidgets[viewId];
      if (cached != null && cached.key == cacheKey) {
        return cached.widget;
      }
      final built = _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => unawaited(_closeAllPopovers()),
          child: MarialWallpaperCanvas(
            config: config,
            brightness: brightness,
          ),
        ),
      );
      _cachedWallpaperWidgets[viewId] = (key: cacheKey, widget: built);
      return built;
    }

    if (viewId == _clockPanelController.viewId) {
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        child: ColoredBox(
          color: Colors.transparent,
          child: ListenableBuilder(
            listenable: _quickSettingsController,
            builder: (context, _) => ClockCalendarPanel(
              controller: _clockPanelController,
              dndEnabled: _quickSettingsController.dndEnabled,
              onToggleDnd: _quickSettingsController.toggleDnd,
              use24HourFormat: _timeService.use24HourFormat,
            ),
          ),
        ),
      );
    }

    if (viewId == _toastController.viewId) {
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        child: ColoredBox(
          color: Colors.transparent,
          child: Align(
            alignment: Alignment.topCenter,
            child: NotificationToastOverlay(controller: _toastController),
          ),
        ),
      );
    }

    if (viewId == _lockScreenController.viewId) {
      final bat = _batteryService.current;
      final net = _networkService.current;
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        child: LockScreenPanel(
          controller: _lockScreenController,
          appearance: _appearanceService.config,
          brightness: _quickSettingsController.darkThemeEnabled
              ? Brightness.dark
              : Brightness.light,
          batteryPercent: bat.primaryBattery?.percentage ?? 100,
          batteryCharging: bat.primaryBattery?.isCharging ?? false,
          wifiConnected: net.items.any((e) => e.connected),
          unreadNotifications: _notificationService.unreadCount,
          profile: _lockProfileService.config,
          username: _lockProfileService.username,
          onVerifyPassword: _lockProfileService.verifyPassword,
          onSwitchUser: _lockProfileService.switchToDisplayManager,
          use24HourFormat: _timeService.use24HourFormat,
        ),
      );
    }

    if (viewId == _polkitAgentService.viewId) {
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        needsOverlay: true,
        needsTextEditing: true,
        child: PolkitAuthPanel(
          service: _polkitAgentService,
          profile: _lockProfileService.config,
        ),
      );
    }

    if (viewId == _launcherController.viewId) {
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        needsTextEditing: true,
        child: ColoredBox(
          color: Colors.transparent,
          child: AppLauncherPanel(
            controller: _launcherController,
            onRequestVirtualKeyboard: _handleLauncherSearchTapped,
          ),
        ),
      );
    }

    if (viewId == _workspaceController.pagerViewId) {
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        child: ColoredBox(
          color: Colors.transparent,
          child: WorkspacePagerPanel(controller: _workspaceController),
        ),
      );
    }

    if (viewId == _trayController.viewId) {
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        child: ColoredBox(
          color: Colors.transparent,
          child: SystemTrayPanel(controller: _trayController),
        ),
      );
    }

    if (viewId == _trayController.menuViewId) {
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        child: ColoredBox(
          color: Colors.transparent,
          child: SystemTrayMenuPanel(controller: _trayController),
        ),
      );
    }

    if (viewId == _clipboardController.viewId) {
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        needsTextEditing: true,
        child: ColoredBox(
          color: Colors.transparent,
          child: ClipboardPanel(
            controller: _clipboardController,
            keyboardListenable: _keyboardController,
            isVirtualKeyboardOpen: () => _keyboardController.isOpen,
            onRequestVirtualKeyboard: _handleClipboardSearchTapped,
            onPasteEntry: _handlePasteClipboardEntry,
          ),
        ),
      );
    }

    if (viewId == _quickSettingsController.viewId) {
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        needsOverlay: true,
        needsTextEditing: true,
        child: ColoredBox(
          color: Colors.transparent,
          child: QuickSettingsPanel(controller: _quickSettingsController),
        ),
      );
    }

    if (viewId == _keyboardController.viewId) {
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        child: ExcludeFocus(
          child: Material(
            type: MaterialType.transparency,
            child: VirtualKeyboardPanel(
              controller: _keyboardController,
            ),
          ),
        ),
      );
    }

    if (viewId == _hudController.volumeViewId) {
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        child: ColoredBox(
          color: Colors.transparent,
          child: VolumeOsdPanel(controller: _hudController),
        ),
      );
    }

    if (viewId == _hudController.rotateViewId) {
      return _MarialViewScope(
        view: view,
        theme: _theme,
        locale: locale,
        needsOverlay: true,
        child: ColoredBox(
          color: Colors.transparent,
          child: RotationHintFab(controller: _hudController),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class _MarialViewScope extends StatefulWidget {
  const _MarialViewScope({
    required this.view,
    required this.theme,
    required this.locale,
    required this.child,
    this.needsOverlay = true,
    this.needsTextEditing = false,
  });

  final ui.FlutterView view;
  final ThemeData theme;
  final Locale locale;
  final Widget child;
  final bool needsOverlay;
  final bool needsTextEditing;

  @override
  State<_MarialViewScope> createState() => _MarialViewScopeState();
}

class _MarialViewScopeState extends State<_MarialViewScope> {
  OverlayEntry? _overlayEntry;

  Widget _wrapWithMaterial(Widget child) =>
      Material(type: MaterialType.transparency, child: child);

  @override
  void initState() {
    super.initState();
    if (widget.needsOverlay) {
      _overlayEntry = OverlayEntry(builder: (_) => _wrapWithMaterial(widget.child));
    }
  }

  @override
  void didUpdateWidget(covariant _MarialViewScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.needsOverlay) {
      _overlayEntry ??= OverlayEntry(builder: (_) => _wrapWithMaterial(widget.child));
      if (widget.child != oldWidget.child || widget.locale != oldWidget.locale) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _overlayEntry?.markNeedsBuild();
        });
      }
    } else if (_overlayEntry != null) {
      _overlayEntry!.dispose();
      _overlayEntry = null;
    }
  }

  @override
  void dispose() {
    _overlayEntry?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget content = widget.needsOverlay
        ? Overlay(initialEntries: [_overlayEntry!])
        : _wrapWithMaterial(widget.child);

    if (widget.needsTextEditing) {
      content = Shortcuts(
        shortcuts: WidgetsApp.defaultShortcuts,
        child: DefaultTextEditingShortcuts(
          child: Actions(
            actions: WidgetsApp.defaultActions,
            child: content,
          ),
        ),
      );
    }

    return MediaQuery.fromView(
      view: widget.view,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Localizations(
          locale: widget.locale,
          delegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          child: Theme(
            data: widget.theme,
            child: DefaultTextStyle(
              style: widget.theme.textTheme.bodyMedium ?? const TextStyle(),
              child: IconTheme(
                data: widget.theme.iconTheme,
                child: ScrollConfiguration(
                  behavior: const MaterialScrollBehavior(),
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
