part of '../main.dart';

extension _ShellPerfDebug on _MarialShellRootState {
  void _onFrameTimings(List<ui.FrameTiming> timings) {
    if (!_perfRecording) return;
    _frameTimings.addAll(timings);
  }

  Future<String> _handleDebugCommand(String cmd) async {
    switch (cmd) {
      case 'perf:start':
        _frameTimings.clear();
        _perfRecording = true;
        return 'ok';
      case 'perf:stop':
        _perfRecording = false;
        return _summarizeFrameTimings();
      case 'panel:pager':
        _preparePopoverSwitch('pager');
        await _togglePager();
        return 'ok';
      case 'panel:launcher':
        _preparePopoverSwitch('launcher');
        await _toggleLauncher();
        return 'ok';
      case 'panel:qs':
        _preparePopoverSwitch('quick_settings');
        await _toggleQuickSettings();
        return 'ok';
      case 'panel:qs:proxy':
        await _openSettingsApp('proxy');
        return 'ok';
      case 'settings:open':
        await _openSettingsApp('');
        return 'ok';
      case 'settings:proxy':
        await _openSettingsApp('proxy');
        return 'ok';
      case 'panel:tray':
        _preparePopoverSwitch('tray');
        await _toggleTray();
        return 'ok';
      case 'panel:clipboard':
        _preparePopoverSwitch('clipboard');
        await _toggleClipboard();
        return 'ok';
      case 'panel:clock':
        _preparePopoverSwitch('clock');
        await _toggleClockPanel();
        return 'ok';
      case 'panel:lock':
        await _lockScreen();
        return 'ok';
      case 'panel:unlock':
        await _lockScreenController.completeUnlock();
        return 'ok';
      case 'panel:notify':
        _notificationService.pushLocal(
          appName: 'Marial',
          summary: '测试通知',
          body: '点击即可跳转对应应用，支持历史记录与滑动消除。',
        );
        return 'ok';
      case 'proxy:on':
        await _proxyService.setMode(ProxyMode.manual);
        return 'ok';
      case 'proxy:off':
        await _proxyService.setMode(ProxyMode.none);
        return 'ok';
      case 'panel:close':
        await _closeAllPopovers();
        return 'ok';
      case 'hud:volume_drag:start':
        _hudController.setExternalVolumeDragActive(true);
        return 'ok';
      case 'hud:volume_drag:end':
        _hudController.setExternalVolumeDragActive(false);
        return 'ok';
      case 'panel:state':
        return jsonEncode({
          'launcher': {
            'viewId': _launcherController.viewId,
            'open': _launcherController.isOpen,
            'mounted': _launcherController.isMounted,
            'apps': _launcherController.appCount,
          },
          'pager': {
            'viewId': _workspaceController.pagerViewId,
            'open': _workspaceController.isPagerOpen,
            'mounted': _workspaceController.pagerPopover.isMounted,
          },
          'qs': {
            'viewId': _quickSettingsController.viewId,
            'open': _quickSettingsController.isOpen,
            'mounted': _quickSettingsController.popover.isMounted,
          },
          'tray': {
            'viewId': _trayController.viewId,
            'open': _trayController.isDrawerOpen,
            'mounted': _trayController.popover.isMounted,
          },
          'trayMenu': {
            'viewId': _trayController.menuViewId,
            'open': _trayController.hasContextMenu,
            'mounted': _trayController.menuPopover.isMounted,
          },
          'clipboard': {
            'viewId': _clipboardController.viewId,
            'open': _clipboardController.isOpen,
            'mounted': _clipboardController.isMounted,
            'available': _clipboardController.available,
            'count': _clipboardController.items.length,
          },
          'proxy': {
            'mode': _proxyService.current.mode.name,
            'enabled': _proxyService.current.isEnabled,
            'endpoint': _proxyService.current.primaryEndpoint,
            'httpEnabled': _proxyService.current.httpEnabled,
            'gsettings': _proxyService.current.gsettingsAvailable,
            'kdeSynced': _proxyService.current.kdeSynced,
          },
          'audio': {
            'outputs': _quickSettingsController.audioOutputs.length,
            'inputs': _quickSettingsController.audioInputs.length,
          },
        });
      case 'switch:pager':
        _preparePopoverSwitch('pager');
        await Future<void>.delayed(const Duration(milliseconds: 45));
        await _togglePager();
        return 'ok';
      case 'switch:launcher':
        _preparePopoverSwitch('launcher');
        await Future<void>.delayed(const Duration(milliseconds: 45));
        await _toggleLauncher();
        return 'ok';
      case 'bar:floating':
        await _modeController.setMode(BarMode.floating);
        return 'ok';
      case 'bar:flat':
        await _modeController.setMode(BarMode.flat);
        return 'ok';
      case 'bar:immersive':
        await _modeController.setMode(BarMode.immersive);
        return 'ok';
      case 'locale:get':
        return '${_localeController.preference}:${_localeController.locale.languageCode}';
      case 'locale:zh':
        await _localeController.setPreference('zh');
        return 'ok';
      case 'locale:en':
        await _localeController.setPreference('en');
        return 'ok';
      case 'locale:system':
        await _localeController.setPreference('system');
        return 'ok';
      default:
        return 'unknown:$cmd';
    }
  }

  String _summarizeFrameTimings() {
    if (_frameTimings.isEmpty) {
      return jsonEncode({'frames': 0});
    }
    List<double> sortedMs(Iterable<int> us) {
      final list = [for (final v in us) v / 1000.0]..sort();
      return list;
    }

    Map<String, double> stats(List<double> sorted) {
      final n = sorted.length;
      double pct(double p) => sorted[(p * (n - 1)).round().clamp(0, n - 1)];
      final avg = sorted.fold<double>(0, (a, b) => a + b) / n;
      return {
        'avg': double.parse(avg.toStringAsFixed(2)),
        'p50': double.parse(pct(0.50).toStringAsFixed(2)),
        'p95': double.parse(pct(0.95).toStringAsFixed(2)),
        'p99': double.parse(pct(0.99).toStringAsFixed(2)),
        'max': double.parse(sorted.last.toStringAsFixed(2)),
      };
    }

    final builds = sortedMs(_frameTimings.map((t) => t.buildDuration.inMicroseconds));
    final rasters = sortedMs(_frameTimings.map((t) => t.rasterDuration.inMicroseconds));
    final totals = sortedMs(_frameTimings.map((t) => t.totalSpan.inMicroseconds));
    final vsyncs = sortedMs(_frameTimings.map((t) => t.vsyncOverhead.inMicroseconds));

    final finishes = [
      for (final t in _frameTimings)
        t.timestampInMicroseconds(ui.FramePhase.rasterFinish),
    ]..sort();
    final dts = <double>[];
    for (var i = 1; i < finishes.length; i++) {
      final dt = (finishes[i] - finishes[i - 1]) / 1000.0;
      if (dt > 0.5 && dt < 120.0) {
        dts.add(dt);
      }
    }
    dts.sort();
    Map<String, dynamic> dtStats = {'samples': 0};
    if (dts.isNotEmpty) {
      final n = dts.length;
      final topCount = math.max(1, (n * 0.01).ceil());
      final worst1Pct = dts.sublist(n - topCount);
      final worstAvg = worst1Pct.fold<double>(0, (a, b) => a + b) / worst1Pct.length;
      final avgDt = dts.fold<double>(0, (a, b) => a + b) / n;
      dtStats = {
        'samples': n,
        'p50_ms': double.parse(dts[(0.5 * (n - 1)).round()].toStringAsFixed(2)),
        'p95_ms': double.parse(dts[(0.95 * (n - 1)).round()].toStringAsFixed(2)),
        'p99_ms': double.parse(dts[(0.99 * (n - 1)).round()].toStringAsFixed(2)),
        'max_ms': double.parse(dts.last.toStringAsFixed(2)),
        'avg_fps': double.parse((1000.0 / avgDt).toStringAsFixed(1)),
        'low_1pct_fps': double.parse((1000.0 / worstAvg).toStringAsFixed(1)),
      };
    }

    return jsonEncode({
      'frames': _frameTimings.length,
      'build_ms': stats(builds),
      'raster_ms': stats(rasters),
      'total_ms': stats(totals),
      'vsync_overhead_ms': stats(vsyncs),
      'raster_finish_dt': dtStats,
    });
  }
}
