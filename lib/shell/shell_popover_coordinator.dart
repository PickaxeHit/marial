part of '../main.dart';

extension _ShellPopoverCoordinator on _MarialShellRootState {
  Future<void> _closeAllPopovers() async {
    if (_launcherController.isOpen) {
      await _launcherController.closePanel();
    }
    if (_workspaceController.isPagerOpen) {
      await _workspaceController.closePager();
    }
    if (_quickSettingsController.isOpen) {
      await _quickSettingsController.closePanel();
    }
    if (_clipboardController.isOpen) {
      await _clipboardController.closePanel();
    }
    if (_clockPanelController.isOpen) {
      await _clockPanelController.closePanel();
    }
    if (_trayController.isOpen) {
      await _trayController.closePanel();
    }
  }

  Future<void> _closeOtherPopovers({required Object except}) async {
    if (except != _launcherController && _launcherController.isOpen) {
      await _launcherController.popover.close();
    }
    if (except != _workspaceController && _workspaceController.isPagerOpen) {
      await _workspaceController.pagerPopover.close();
    }
    if (except != _quickSettingsController &&
        _quickSettingsController.isOpen) {
      await _quickSettingsController.popover.close();
    }
    if (except != _clipboardController && _clipboardController.isOpen) {
      await _clipboardController.popover.close();
    }
    if (except != _clockPanelController && _clockPanelController.isOpen) {
      await _clockPanelController.popover.close();
    }
    if (except != _trayController && _trayController.isOpen) {
      await _trayController.closePanel();
    }
  }


  void _preparePopoverSwitch(String target) {
    final except = switch (target) {
      'launcher' => _launcherController as Object,
      'pager' => _workspaceController as Object,
      'tray' => _trayController as Object,
      'clipboard' => _clipboardController as Object,
      'clock' => _clockPanelController as Object,
      'quick_settings' => _quickSettingsController as Object,
      _ => Object(),
    };
    unawaited(_closeOtherPopovers(except: except));
  }

  Future<void> _toggleLauncher({String? output, int parentView = 0}) async {
    if (!_launcherController.isOpen) {
      _launcherSearchTapped = false;
      _keyboardController.dismissIfAutoOpened();
    }
    await _closeOtherPopovers(except: _launcherController);
    await _launcherController.togglePanel(
      darkTheme: _quickSettingsController.darkThemeEnabled,
      output: output,
      parentView: parentView,
    );
  }

  Future<void> _togglePager({String? output, int parentView = 0}) async {
    if (!_workspaceController.isPagerOpen) {
      _keyboardController.dismissIfAutoOpened();
    }
    await _closeOtherPopovers(except: _workspaceController);
    await _workspaceController.togglePager(
      output: output,
      parentView: parentView,
    );
  }

  Future<void> _toggleTray({String? output, int parentView = 0}) async {
    if (!_trayController.isDrawerOpen) {
      _keyboardController.dismissIfAutoOpened();
    }
    await _closeOtherPopovers(except: _trayController);
    await _trayController.toggleDrawer(
      output: output,
      parentView: parentView,
    );
  }

  Future<void> _activateTrayItem(
    String itemId, {
    String? output,
    int parentView = 0,
  }) async {
    final target = _trayController.items.where((e) => e.id == itemId).firstOrNull;
    if (target?.itemIsMenu == true) {
      await _closeOtherPopovers(except: _trayController);
    }
    await _trayController.activateItem(
      itemId,
      output: output,
      parentView: parentView,
    );
  }

  Future<void> _openTrayItemMenu(
    String itemId, {
    String? output,
    int parentView = 0,
  }) async {
    await _closeOtherPopovers(except: _trayController);
    await _trayController.openContextMenu(
      itemId,
      output: output,
      parentView: parentView,
    );
  }

  Future<void> _toggleClockPanel({String? output, int parentView = 0}) async {
    await _closeOtherPopovers(except: _clockPanelController);
    await _clockPanelController.togglePanel(
      output: output,
      parentView: parentView,
    );
  }

  Future<void> _lockScreen() async {
    await _closeAllPopovers();
    if (_keyboardController.isOpen) {
      await _keyboardController.close();
    }
    await _lockScreenController.lock();
  }

  Future<void> _activateNotification(
    MarialNotification n,
    String? actionKey,
  ) async {
    final hints = <String>[
      if (n.desktopEntry.isNotEmpty) n.desktopEntry.toLowerCase(),
      if (n.appName.isNotEmpty) n.appName.toLowerCase(),
    ];
    if (hints.isEmpty) return;

    int? findMatchingWindowId() {
      for (final w in _niriIpc.currentWindows) {
        final appId = w.appId.toLowerCase();
        final title = w.title.toLowerCase();
        for (final h in hints) {
          if (appId == h ||
              appId.contains(h) ||
              (appId.isNotEmpty && h.contains(appId)) ||
              title.contains(h)) {
            return w.id;
          }
        }
      }
      return null;
    }

    // Close notification center popover when activating a notification.
    if (_clockPanelController.isOpen) {
      unawaited(_clockPanelController.closePanel());
    }

    // 1. Focus an already-open matching Niri window if present.
    final existingId = findMatchingWindowId();
    if (existingId != null) {
      await _niriIpc.focusWindow(existingId);
      return;
    }

    // 2. Non-default action buttons (e.g. "Reply", "Mark read") are handled
    // solely via ActionInvoked without forcing the app window open.
    if (actionKey != null && actionKey != 'default') return;

    // For 'default' action, give the app a brief window to react to
    // ActionInvoked itself (e.g. live toast); if it already opened a window,
    // focus it and stop.
    if (actionKey == 'default') {
      await Future<void>.delayed(const Duration(milliseconds: 180));
      final openedId = findMatchingWindowId();
      if (openedId != null) {
        await _niriIpc.focusWindow(openedId);
        return;
      }
    }

    // 3. If the app is minimized to the system tray (e.g. QQ), activate its
    // tray icon instead of spawning a second instance.
    for (final item in _trayController.items) {
      final tName = item.name.toLowerCase();
      final tId = item.id.toLowerCase();
      for (final h in hints) {
        if (tName == h || tName.contains(h) || tId.contains(h)) {
          await _trayController.activateItem(item.id);
          return;
        }
      }
    }

    // 4. Otherwise launch matching desktop entry if known.
    final apps = await _launcherService.loadApps();
    for (final app in apps) {
      final id = app.id.toLowerCase().replaceAll('.desktop', '');
      final name = app.name.toLowerCase();
      for (final h in hints) {
        if (id == h || id.contains(h) || name == h) {
          await _launcherService.launch(app);
          return;
        }
      }
    }
  }

  Future<void> _toggleQuickSettings({String? output, int parentView = 0}) async {
    if (!_quickSettingsController.isOpen) {
      _keyboardController.dismissIfAutoOpened();
    }
    await _closeOtherPopovers(except: _quickSettingsController);
    await _quickSettingsController.togglePanel(
      output: output,
      parentView: parentView,
    );
  }

  Future<void> _toggleClipboard({
    bool keepKeyboard = false,
    String? output,
    int parentView = 0,
  }) async {
    if (!_clipboardController.isOpen) {
      _clipboardOpenedWithKeyboard =
          keepKeyboard || _keyboardController.isOpen;
    }
    await _closeOtherPopovers(except: _clipboardController);
    await _clipboardController.togglePanel(
      output: output,
      parentView: parentView,
    );
  }

  Future<void> _handlePasteClipboardEntry(ClipboardEntry entry) async {
    final ok = await _clipboardController.selectAndCopy(entry);
    if (!ok) return;
    await Future<void>.delayed(const Duration(milliseconds: 90));
    await _keyboardController.sendShortcutPaste();
  }

  Future<void> _toggleKeyboard({String? output}) async {
    await _keyboardController.toggle(output: output);
  }
}
