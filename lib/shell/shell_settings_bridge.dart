part of '../main.dart';

extension _ShellSettingsBridge on _MarialShellRootState {
  String _encodeShellSettingsJson() {
    final sys = _systemControlService.current;
    final brightness = double.parse(
      _quickSettingsController.lightLevelFor(LightChannel.display)
          .toStringAsFixed(4),
    );
    final hasExternalBrightness = _quickSettingsController
        .availableLightChannels
        .contains(LightChannel.externalDisplay);
    final externalBrightness = double.parse(
      _quickSettingsController
          .lightLevelFor(LightChannel.externalDisplay)
          .toStringAsFixed(4),
    );
    return jsonEncode({
      'darkTheme': _quickSettingsController.darkThemeEnabled,
      'nightLight': _quickSettingsController.nightLightEnabled,
      'dnd': _quickSettingsController.dndEnabled,
      'autoRotate': _quickSettingsController.autoRotateEnabled,
      'hasAccelerometer': sys.hasAccelerometer,
      'brightness': brightness,
      'hasExternalBrightness': hasExternalBrightness,
      'externalBrightness': externalBrightness,
      'externalDisplayName': _lightService.current.externalDisplayName ?? '',
      'autoBrightness': _quickSettingsController.autoBrightness,
      'hasAmbientLightSensor': _quickSettingsController.hasAmbientLightSensor,
      'powerKeyShortAction': sys.powerKeyShortAction.name,
      'localePreference': _localeController.preference,
      'localeCode': _localeController.locale.languageCode,
      'interaction': MarialInteractionPreferences.instance.config.toJson(),
      'appearance': _appearanceService.config.toJson(),
      'use24HourFormat': _timeService.use24HourFormat,
      'lockProfile': _lockProfileService.config.toJson(),
    });
  }

  void _emitShellSettings() {
    if (!mounted) return;
    _systemControlService.emitShellSettingsChanged(_encodeShellSettingsJson());
  }

  Future<bool> _applyShellSetting(String key, String value) async {
    switch (key) {
      case 'darkTheme':
        await _systemControlService.setDarkTheme(value == 'true');
        return true;
      case 'nightLight':
        await _systemControlService.setNightLight(value == 'true');
        return true;
      case 'dnd':
        await _systemControlService.setDnd(value == 'true');
        return true;
      case 'autoRotate':
        await _systemControlService.setAutoRotate(value == 'true');
        return true;
      case 'brightness':
        final v = double.tryParse(value);
        if (v == null || !v.isFinite) return false;
        await _lightService.setLevel(LightChannelId.display, v.clamp(0.0, 1.0));
        return true;
      case 'externalBrightness':
        final v = double.tryParse(value);
        if (v == null || !v.isFinite) return false;
        await _lightService.setLevel(
          LightChannelId.externalDisplay,
          v.clamp(0.0, 1.0),
        );
        return true;
      case 'autoBrightness':
        await _lightService.setAutoBrightness(value == 'true');
        return true;
      case 'resetAutoBrightness':
        await _lightService.resetAutoBrightnessCurve();
        return true;
      case 'powerKeyShortAction':
        final parsed = PowerKeyShortAction.values
            .where((a) => a.name == value)
            .firstOrNull;
        if (parsed == null) return false;
        await _systemControlService.setPowerKeyShortAction(parsed);
        return true;
      case 'locale':
        if (value == 'system' || value == 'zh' || value == 'en') {
          await _localeController.setPreference(value);
          return true;
        }
        return false;
      case 'interaction':
        try {
          final decoded = jsonDecode(value);
          if (decoded is Map<String, dynamic>) {
            await MarialInteractionPreferences.instance.update(
              InteractionConfig.fromJson(decoded),
            );
            return true;
          }
        } catch (_) {}
        return false;
      case 'appearance':
        try {
          final decoded = jsonDecode(value);
          if (decoded is Map<String, dynamic>) {
            await _appearanceService.applyConfig(
              AppearanceConfig.fromJson(decoded),
            );
            return true;
          }
        } catch (_) {}
        return false;
      case 'use24HourFormat':
        await _timeService.setUse24HourFormat(value == 'true');
        return true;
      case 'lockProfile':
        try {
          final decoded = jsonDecode(value);
          if (decoded is Map<String, dynamic>) {
            await _lockProfileService.applyConfig(
              LockProfileConfig.fromJson(decoded),
            );
            return true;
          }
        } catch (_) {}
        return false;
      default:
        return false;
    }
  }

  Future<void> _openSettingsApp([String page = '']) async {
    await _closeAllPopovers();
    try {
      final bus = MarialDbusHub.session;
      final obj = DBusRemoteObject(
        bus,
        name: 'org.marial.Settings',
        path: DBusObjectPath('/org/marial/Settings'),
      );
      await obj.callMethod(
        'org.marial.Settings1',
        'OpenPage',
        [DBusString(page)],
      ).timeout(const Duration(milliseconds: 400));
      final win = _niriIpc.currentWindows
          .where((w) => w.appId == 'marial-settings')
          .firstOrNull;
      if (win != null) {
        await _niriIpc.focusWindow(win.id);
      }
      return;
    } catch (_) {}

    try {
      await Process.start(
        Platform.resolvedExecutable,
        [
          '--renderer=vulkan',
          '--settings',
          if (page.isNotEmpty) '--page=$page',
        ],
        mode: ProcessStartMode.detached,
      );
    } catch (_) {}
  }
}
