part of 'settings_controller.dart';

extension SettingsSystemActions on SettingsController {
  // ---- Apps & Default Browser ----

  Future<void> refreshApps() async {
    try {
      final list = await appLauncherService.loadApps(
        darkTheme: _darkTheme,
        clearIconCache: true,
      );
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _apps = list;
      _loadingApps = false;

      final res = await Process.run(
        'xdg-settings',
        const ['get', 'default-web-browser'],
      ).timeout(const Duration(milliseconds: 600));
      if (res.exitCode == 0) {
        _defaultBrowserDesktop = (res.stdout as String).trim();
      }
      final fmRes = await Process.run(
        'xdg-mime',
        const ['query', 'default', 'inode/directory'],
      ).timeout(const Duration(milliseconds: 600));
      if (fmRes.exitCode == 0) {
        _defaultFileManagerDesktop = (fmRes.stdout as String).trim();
      }
      _notify();
    } catch (_) {
      _loadingApps = false;
      _notify();
    }
  }

  List<DesktopAppEntry> get browserCandidates => _apps.where((app) {
        final id = app.id.toLowerCase();
        return id.contains('chrome') ||
            id.contains('chromium') ||
            id.contains('firefox') ||
            id.contains('brave') ||
            id.contains('edge') ||
            id.contains('epiphany') ||
            id.contains('zen') ||
            id.contains('vivaldi');
      }).toList(growable: false);

  Future<void> setDefaultBrowser(String desktopId) async {
    try {
      final res = await Process.run(
        'xdg-settings',
        ['set', 'default-web-browser', desktopId],
      ).timeout(const Duration(seconds: 2));
      if (res.exitCode == 0) {
        _defaultBrowserDesktop = desktopId;
        _notify();
      }
    } catch (_) {}
  }

  List<DesktopAppEntry> get fileManagerCandidates => _apps.where((app) {
        final id = app.id.toLowerCase();
        final name = '${app.name} ${app.englishName} ${app.genericName}'
            .toLowerCase();
        return id.contains('dolphin') ||
            id.contains('nautilus') ||
            id.contains('thunar') ||
            id.contains('nemo') ||
            id.contains('pcmanfm') ||
            id.contains('caja') ||
            id.contains('konqueror') ||
            id.contains('yazi') ||
            id.contains('ranger') ||
            id.contains('org.gnome.files') ||
            name.contains('file manager') ||
            name.contains('文件管理器');
      }).toList(growable: false);

  Future<void> setDefaultFileManager(String desktopId) async {
    try {
      final res = await Process.run(
        'xdg-mime',
        ['default', desktopId, 'inode/directory'],
      ).timeout(const Duration(seconds: 2));
      if (res.exitCode == 0) {
        _defaultFileManagerDesktop = desktopId;
        _notify();
      }
    } catch (_) {}
  }

  // ---- Sound Preferences ----

  Future<void> refreshSoundPreferences() async {
    try {
      final ev = await Process.run(
        'gsettings',
        const ['get', 'org.gnome.desktop.sound', 'event-sounds'],
      ).timeout(const Duration(milliseconds: 500));
      if (ev.exitCode == 0) {
        _eventSoundsEnabled = (ev.stdout as String).trim().toLowerCase() != 'false';
      }
    } catch (_) {}
    try {
      final th = await Process.run(
        'gsettings',
        const ['get', 'org.gnome.desktop.sound', 'theme-name'],
      ).timeout(const Duration(milliseconds: 500));
      if (th.exitCode == 0) {
        var raw = (th.stdout as String).trim();
        if (raw.length >= 2 &&
            ((raw.startsWith("'") && raw.endsWith("'")) ||
                (raw.startsWith('"') && raw.endsWith('"')))) {
          raw = raw.substring(1, raw.length - 1);
        }
        if (raw.isNotEmpty) _soundThemeName = raw;
      }
    } catch (_) {}
    _notify();
  }

  Future<void> setEventSoundsEnabled(bool enabled) async {
    _eventSoundsEnabled = enabled;
    _notify();
    try {
      await Process.run('gsettings', [
        'set',
        'org.gnome.desktop.sound',
        'event-sounds',
        enabled ? 'true' : 'false',
      ]).timeout(const Duration(seconds: 1));
      await soundService.start();
    } catch (_) {}
  }

  Future<void> testSystemSound() async {
    await soundService.playVolumeChange();
  }

  Future<void> sendTestNotification() async {
    final isZh = localeController.locale.languageCode == 'zh';
    final appName = isZh ? 'Marial 设置' : 'Marial Settings';
    final summary = isZh ? '测试通知' : 'Test notification';
    final body = isZh
        ? '这是一条带操作按钮的测试通知，点击可打开应用或测试按钮大小。'
        : 'This is a test notification with action buttons.';
    final openLabel = isZh ? '打开设置' : 'Open';
    final replyLabel = isZh ? '回复' : 'Reply';
    final readLabel = isZh ? '已读' : 'Mark read';

    final bus = _sessBus;
    if (bus != null) {
      try {
        await bus.callMethod(
          destination: 'org.freedesktop.Notifications',
          path: DBusObjectPath('/org/freedesktop/Notifications'),
          interface: 'org.freedesktop.Notifications',
          name: 'Notify',
          values: [
            DBusString(appName),
            const DBusUint32(0),
            const DBusString('preferences-system-notifications'),
            DBusString(summary),
            DBusString(body),
            DBusArray.string([
              'default',
              openLabel,
              'reply',
              replyLabel,
              'read',
              readLabel,
            ]),
            DBusDict.stringVariant({
              'desktop-entry': const DBusString('marial-settings'),
              'urgency': const DBusByte(1),
            }),
            const DBusInt32(8000),
          ],
        ).timeout(const Duration(seconds: 2));
        return;
      } catch (_) {}
    }

    try {
      await Process.run('notify-send', [
        '-a',
        appName,
        '-i',
        'preferences-system-notifications',
        '-t',
        '8000',
        summary,
        body,
      ]).timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  void setDeviceVolume(String deviceId, double value) {
    final next = value.clamp(0.0, 1.0);
    _audioDevices = [
      for (final d in _audioDevices)
        if (d.id == deviceId)
          AudioDeviceData(
            id: d.id,
            nodeName: d.nodeName,
            name: d.name,
            subtitle: d.subtitle,
            isInput: d.isInput,
            volume: next,
            muted: next <= 0.005,
            isDefault: d.isDefault,
          )
        else
          d,
    ];
    _notify();
    unawaited(audioService.setVolume(deviceId, next));
  }

  void commitVolumeSound(String deviceId) {
    final dev = _audioDevices.where((d) => d.id == deviceId).firstOrNull;
    if (dev == null || dev.isInput || dev.muted || dev.volume <= 0.005) return;
    unawaited(soundService.playVolumeChange());
  }

  void setVolumeDragActive(bool active) {
    final bus = _sessBus;
    if (bus == null) return;
    unawaited(
      bus
          .callMethod(
            destination: 'org.marial.Shell',
            path: DBusObjectPath('/org/marial/Shell'),
            interface: 'org.marial.Shell1',
            name: 'DebugCommand',
            values: [
              DBusString(active ? 'hud:volume_drag:start' : 'hud:volume_drag:end'),
            ],
          )
          .catchError((Object _) => DBusMethodSuccessResponse()),
    );
  }

  // ---- Storage & Clipboard DB ----

  Future<void> refreshStorage() async {
    const ignoredFs = {
      'tmpfs',
      'devtmpfs',
      'none',
      'overlay',
      'squashfs',
      'efivarfs',
      'proc',
      'sysfs',
      'devpts',
      'cgroup2',
    };
    try {
      final res = await Process.run('df', const ['-B1', '-P', '-T'])
          .timeout(const Duration(seconds: 1));
      if (res.exitCode == 0) {
        final mounts = <StorageMountInfo>[];
        final seen = <String>{};
        final lines = const LineSplitter().convert(res.stdout as String);
        for (var i = 1; i < lines.length; i++) {
          final cols = lines[i].trim().split(RegExp(r'\s+'));
          if (cols.length < 7) continue;
          final fsType = cols[1];
          if (ignoredFs.contains(fsType)) continue;
          final total = int.tryParse(cols[2]) ?? 0;
          if (total <= 0) continue;
          final used = int.tryParse(cols[3]) ?? 0;
          final avail = int.tryParse(cols[4]) ?? 0;
          final mountPoint = cols.sublist(6).join(' ');
          if (!seen.add(mountPoint)) continue;
          mounts.add(StorageMountInfo(
            device: cols[0],
            fsType: fsType,
            mountPoint: mountPoint,
            totalBytes: total,
            usedBytes: used,
            availableBytes: avail,
          ));
        }
        _storageMounts = mounts;
      }
    } catch (_) {}

    try {
      final store = SqliteClipboardStore();
      var total = 0;
      for (final suffix in const ['', '-wal', '-shm']) {
        final f = File('${store.dbPath}$suffix');
        if (await f.exists()) {
          total += await f.length();
        }
      }
      _clipboardDbBytes = total;
    } catch (_) {}
    _notify();
  }

  Future<void> clearUnpinnedClipboardHistory() async {
    final store = SqliteClipboardStore();
    try {
      if (await store.open()) {
        store.clearUnpinned();
        store.close();
      }
    } catch (_) {}
    await refreshStorage();
  }

  // ---- About & System Info ----

  Future<void> refreshAboutInfo() async {
    var model = '';
    try {
      final f = File('/proc/device-tree/model');
      if (await f.exists()) {
        model = (await f.readAsString()).replaceAll('\u0000', '').trim();
      }
    } catch (_) {}

    var osName = Platform.operatingSystemVersion;
    try {
      final f = File('/etc/os-release');
      if (await f.exists()) {
        for (final line in await f.readAsLines()) {
          if (line.startsWith('PRETTY_NAME=')) {
            osName = line
                .substring('PRETTY_NAME='.length)
                .replaceAll('"', '')
                .trim();
            break;
          }
        }
      }
    } catch (_) {}

    var kernel = '';
    try {
      final r = await Process.run('uname', const ['-srm'])
          .timeout(const Duration(milliseconds: 500));
      if (r.exitCode == 0) kernel = (r.stdout as String).trim();
    } catch (_) {}

    var cpu = Platform.numberOfProcessors > 0
        ? '${Platform.numberOfProcessors} cores'
        : '';
    try {
      final f = File('/proc/cpuinfo');
      if (await f.exists()) {
        String? hw;
        for (final line in await f.readAsLines()) {
          if (line.startsWith('Model name') ||
              line.startsWith('model name') ||
              line.startsWith('Hardware')) {
            final idx = line.indexOf(':');
            if (idx > 0) {
              hw = line.substring(idx + 1).trim();
              break;
            }
          }
        }
        if (hw != null && hw.isNotEmpty) {
          cpu = '$hw (${Platform.numberOfProcessors} cores)';
        }
      }
    } catch (_) {}

    var memBytes = 0;
    try {
      final f = File('/proc/meminfo');
      if (await f.exists()) {
        for (final line in await f.readAsLines()) {
          if (line.startsWith('MemTotal:')) {
            final kb = int.tryParse(
                  line.replaceAll(RegExp(r'[^0-9]'), ''),
                ) ??
                0;
            memBytes = kb * 1024;
            break;
          }
        }
      }
    } catch (_) {}

    var uptimeLabel = '';
    try {
      final f = File('/proc/uptime');
      if (await f.exists()) {
        final raw = (await f.readAsString()).trim().split(' ').first;
        final secs = (double.tryParse(raw) ?? 0).floor();
        final days = secs ~/ 86400;
        final hrs = (secs % 86400) ~/ 3600;
        final mins = (secs % 3600) ~/ 60;
        if (days > 0) {
          uptimeLabel = '${days}d ${hrs}h ${mins}m';
        } else if (hrs > 0) {
          uptimeLabel = '${hrs}h ${mins}m';
        } else {
          uptimeLabel = '${mins}m';
        }
      }
    } catch (_) {}

    var timezone = '';
    try {
      final link = Link('/etc/localtime');
      if (await link.exists()) {
        final target = await link.target();
        final idx = target.indexOf('zoneinfo/');
        timezone = idx >= 0
            ? target.substring(idx + 'zoneinfo/'.length)
            : target;
      }
    } catch (_) {}

    _aboutInfo = DeviceAboutInfo(
      model: model,
      osName: osName,
      kernel: kernel,
      cpu: cpu,
      memoryTotalBytes: memBytes,
      hostname: Platform.localHostname,
      uptimeLabel: uptimeLabel,
      timezone: timezone,
    );
    _notify();
  }
}
