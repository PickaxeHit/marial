part of '../main.dart';

extension _ShellMultiDisplay on _MarialShellRootState {
  void _scheduleSyncMultiDisplayViews({bool immediate = false}) {
    _multiDisplaySyncTimer?.cancel();
    if (immediate) {
      unawaited(_syncMultiDisplayViews());
      return;
    }
    _multiDisplaySyncTimer = Timer(const Duration(milliseconds: 250), () {
      if (mounted) unawaited(_syncMultiDisplayViews());
    });
  }

  Future<List<String>> _queryEnabledOutputs() async {
    try {
      final res = await Process.run('niri', const ['msg', '-j', 'outputs'])
          .timeout(const Duration(seconds: 2));
      if (res.exitCode != 0) return const [];
      final decoded = jsonDecode(res.stdout as String);
      if (decoded is! Map) return const [];
      final names = <String>[];
      for (final entry in decoded.entries) {
        final raw = entry.value;
        if (raw is Map && raw['logical'] != null) {
          names.add(entry.key.toString());
        }
      }
      bool isInternal(String n) {
        final u = n.toUpperCase();
        return u.startsWith('DSI-') ||
            u.startsWith('EDP-') ||
            u.startsWith('LVDS-');
      }
      names.sort((a, b) {
        final ai = isInternal(a);
        final bi = isInternal(b);
        if (ai != bi) return ai ? -1 : 1;
        return a.compareTo(b);
      });
      return names;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _syncMultiDisplayViews() async {
    if (_syncingMultiDisplay) {
      _syncMultiDisplayQueued = true;
      return;
    }
    _syncingMultiDisplay = true;
    try {
      final enabledOutputs = await _queryEnabledOutputs();
      if (!mounted) return;
      final cfg = _appearanceService.config;
      var changed = false;

      if (enabledOutputs.isEmpty) {
        // Fallback when niri outputs cannot be queried: keep one default wallpaper.
        if (_wallpaperViewIds.isEmpty) {
          final id = await _windowService.createLayerWindow(
            appId: 'marial-wallpaper',
            layer: 'background',
            anchors: const ['top', 'bottom', 'left', 'right'],
            width: 0,
            height: 0,
            exclusiveZone: -1,
            marginTop: 0,
            marginRight: 0,
            marginBottom: 0,
            marginLeft: 0,
            keyboardInteractivity: 'none',
          );
          if (mounted && id != null) {
            _wallpaperViewIds['__default__'] = id;
            changed = true;
          }
        }
        if (changed) _markNeedsRebuild();
        return;
      }

      final primaryOutput = (cfg.primaryDisplay.isNotEmpty &&
              enabledOutputs.contains(cfg.primaryDisplay))
          ? cfg.primaryDisplay
          : enabledOutputs.first;

      // Keep view 0 (primary Marial bar) bound to the primary output.
      if (_primaryBarOutput != primaryOutput) {
        final moved = await _windowService.setLayerOutput(
          viewId: 0,
          output: primaryOutput,
        );
        if (moved) {
          _primaryBarOutput = primaryOutput;
          _modeController.setOutputName(primaryOutput);
        }
      } else {
        _modeController.setOutputName(primaryOutput);
      }

      // Secondary bars (only when enabled in Display settings).
      final desiredSecondaryBars = cfg.showShellOnSecondary
          ? enabledOutputs.where((o) => o != primaryOutput).toSet()
          : <String>{};

      for (final existing in _secondaryBarViewIds.keys.toList()) {
        if (!desiredSecondaryBars.contains(existing)) {
          final id = _secondaryBarViewIds.remove(existing);
          _secondaryBarModeControllers.remove(existing)?.dispose();
          if (id != null) {
            unawaited(_windowService.closeWindow(id));
            changed = true;
          }
        }
      }
      for (final out in desiredSecondaryBars) {
        if (_secondaryBarViewIds.containsKey(out)) continue;
        final id = await _windowService.createLayerWindow(
          appId: 'marial-bar-$out',
          layer: 'top',
          anchors: const ['top', 'left', 'right'],
          width: 0,
          height: BarModeController.floatingSurfaceHeight,
          exclusiveZone: BarModeController.floatingVisualHeight,
          marginTop: 0,
          marginRight: 0,
          marginBottom: 0,
          marginLeft: 0,
          keyboardInteractivity: 'on_demand',
          output: out,
        );
        if (!mounted) return;
        if (id != null) {
          _secondaryBarViewIds[out] = id;
          final ctrl = BarModeController(
            _windowService,
            _niriIpc,
            viewId: id,
            outputName: out,
          )..start();
          _secondaryBarModeControllers[out] = ctrl;
          changed = true;
        }
      }

      // Per-output wallpaper layers (always on primary; synced to secondary if enabled).
      final desiredWallpapers = cfg.syncWallpaperToSecondary
          ? enabledOutputs.toSet()
          : <String>{primaryOutput};

      for (final existing in _wallpaperViewIds.keys.toList()) {
        if (!desiredWallpapers.contains(existing)) {
          final id = _wallpaperViewIds.remove(existing);
          if (id != null) {
            unawaited(_windowService.closeWindow(id));
            changed = true;
          }
        }
      }
      for (final out in desiredWallpapers) {
        if (_wallpaperViewIds.containsKey(out)) continue;
        final id = await _windowService.createLayerWindow(
          appId: 'marial-wallpaper-$out',
          layer: 'background',
          anchors: const ['top', 'bottom', 'left', 'right'],
          width: 0,
          height: 0,
          exclusiveZone: -1,
          marginTop: 0,
          marginRight: 0,
          marginBottom: 0,
          marginLeft: 0,
          keyboardInteractivity: 'none',
          output: out,
        );
        if (!mounted) return;
        if (id != null) {
          _wallpaperViewIds[out] = id;
          changed = true;
        }
      }

      if (changed) _markNeedsRebuild();
    } finally {
      _syncingMultiDisplay = false;
      if (_syncMultiDisplayQueued && mounted) {
        _syncMultiDisplayQueued = false;
        unawaited(_syncMultiDisplayViews());
      }
    }
  }
}
