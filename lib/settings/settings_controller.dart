import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Color, Locale;
import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';
import '../l10n/l10n.dart';
import '../services/app_launcher_service.dart';
import '../services/appearance_service.dart';
import '../services/audio_service.dart';
import '../services/battery_service.dart';
import '../services/bluetooth_service.dart';
import '../services/dbus_hub.dart';
import '../services/fcitx5_service.dart';
import '../services/interaction_preferences.dart';
import '../services/lock_profile_service.dart';
import '../services/network_service.dart';
import '../services/proxy_service.dart';
import '../services/sqlite_clipboard_store.dart';
import '../services/system_sound_service.dart';
import '../services/time_service.dart';

part 'settings_models.dart';
part 'settings_display_controller.dart';
part 'settings_system_actions.dart';

class _SettingsDbusObject extends DBusObject {
  _SettingsDbusObject(this._owner)
      : super(DBusObjectPath('/org/marial/Settings'));

  final SettingsController _owner;
  static const _iface = 'org.marial.Settings1';

  @override
  List<DBusIntrospectInterface> introspect() => [
        DBusIntrospectInterface(
          _iface,
          methods: [
            DBusIntrospectMethod(
              'OpenPage',
              args: [
                DBusIntrospectArgument(
                  DBusSignature('s'),
                  DBusArgumentDirection.in_,
                  name: 'page',
                ),
              ],
            ),
            DBusIntrospectMethod('Focus'),
          ],
        ),
      ];

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall methodCall) async {
    if (methodCall.interface != null && methodCall.interface != _iface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch (methodCall.name) {
      case 'OpenPage':
        if (methodCall.values.length > 1 ||
            (methodCall.values.isNotEmpty &&
                methodCall.values[0] is! DBusString)) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final raw = methodCall.values.isNotEmpty
            ? (methodCall.values[0] as DBusString).value
            : '';
        await _owner.handleRemoteOpenPage(raw);
        return DBusMethodSuccessResponse();
      case 'Focus':
        unawaited(_owner.focusSelfWindow());
        return DBusMethodSuccessResponse();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}

class SettingsController extends ChangeNotifier {
  SettingsController({String initialPage = ''})
      : _initialPageArg = initialPage;

  static const _shellBusName = 'org.marial.Shell';
  static const _shellPath = '/org/marial/Shell';
  static const _shellIface = 'org.marial.Shell1';
  static const _settingsBusName = 'org.marial.Settings';

  final String _initialPageArg;

  final NetworkService networkService = NetworkService();
  final ProxyService proxyService = ProxyService(syncDownstream: false);
  final BluetoothService bluetoothService =
      BluetoothService(agentPath: '/org/marial/SettingsBluetoothAgent');
  final AudioService audioService = AudioService();
  final BatteryService batteryService = BatteryService();
  final AppLauncherService appLauncherService = AppLauncherService();
  final SystemSoundService soundService = SystemSoundService();
  final Fcitx5Service fcitx5Service = Fcitx5Service();
  final AppearanceService appearance = AppearanceService();
  final TimeService timeService = TimeService();
  final LockProfileService lockProfileService = LockProfileService();
  final MarialLocaleController localeController = MarialLocaleController();

  DBusClient? _sessBus;
  _SettingsDbusObject? _dbusObj;
  StreamSubscription<DBusSignal>? _shellSignalSub;
  StreamSubscription<NetworkSnapshot>? _netSub;
  StreamSubscription<ProxyConfig>? _proxySub;
  Timer? _proxyPollTimer;
  StreamSubscription<BluetoothSnapshot>? _btSub;
  StreamSubscription<List<AudioDeviceData>>? _audioSub;
  StreamSubscription<BatterySnapshot>? _batterySub;
  StreamSubscription<Fcitx5Snapshot>? _fcitx5Sub;

  bool _disposed = false;
  Timer? _pageRefreshTimer;
  SettingsPageId _selectedPage = SettingsPageId.network;
  bool _hasSelectedInitial = false;
  int _remoteOpenNonce = 0;
  int _highlightNonce = 0;
  SettingsPageId? _highlightPage;
  String _highlightTarget = '';
  String _searchQuery = '';

  NetworkSnapshot _network = const NetworkSnapshot(
    wifiEnabled: false,
    scanning: false,
    items: [],
  );
  ProxyConfig _proxy = const ProxyConfig();
  BluetoothSnapshot _bluetooth = const BluetoothSnapshot(
    powered: false,
    discovering: false,
    hasAdapter: false,
    devices: [],
  );
  List<AudioDeviceData> _audioDevices = const [];
  BatterySnapshot _battery = const BatterySnapshot(
    devices: [],
    activeProfile: 'balanced',
    availableProfiles: [],
    profileBackend: 'none',
  );
  Fcitx5Snapshot _fcitx5 = const Fcitx5Snapshot();
  List<DesktopAppEntry> _apps = const [];
  bool _loadingApps = true;
  String _defaultBrowserDesktop = '';
  String _defaultFileManagerDesktop = '';
  bool _eventSoundsEnabled = true;
  String _soundThemeName = 'freedesktop';

  // Shell-synced settings
  bool _darkTheme = true;
  bool _nightLight = false;
  bool _dnd = false;
  bool _autoRotate = false;
  bool _hasAccelerometer = false;
  double _brightness = 0.5;
  bool _hasExternalBrightness = false;
  double _externalBrightness = 0.5;
  String _externalDisplayName = '';
  bool _autoBrightness = false;
  bool _hasAmbientLightSensor = false;
  String _powerKeyShortAction = 'toggleScreen';

  List<DisplayOutputInfo> _displayOutputs = const [];
  bool _mirrorActive = false;
  List<StorageMountInfo> _storageMounts = const [];
  int _clipboardDbBytes = 0;
  DeviceAboutInfo _aboutInfo = const DeviceAboutInfo();

  SettingsPageId get selectedPage => _selectedPage;
  bool get hasExplicitInitialPage => _hasSelectedInitial;
  int get remoteOpenNonce => _remoteOpenNonce;
  int highlightNonceFor(SettingsPageId page) =>
      _highlightPage == page ? _highlightNonce : 0;
  String get highlightTarget => _highlightTarget;
  String get searchQuery => _searchQuery;

  NetworkSnapshot get network => _network;
  ProxyConfig get proxy => _proxy;
  BluetoothSnapshot get bluetooth => _bluetooth;
  List<AudioDeviceData> get audioOutputs =>
      _audioDevices.where((d) => !d.isInput).toList(growable: false);
  List<AudioDeviceData> get audioInputs =>
      _audioDevices.where((d) => d.isInput).toList(growable: false);
  AudioDeviceData? get primaryAudioOutput =>
      audioOutputs.where((d) => d.isDefault).firstOrNull ??
      audioOutputs.firstOrNull;
  BatterySnapshot get battery => _battery;
  Fcitx5Snapshot get fcitx5 => _fcitx5;
  List<DesktopAppEntry> get apps => _apps;
  bool get loadingApps => _loadingApps;
  String get defaultBrowserDesktop => _defaultBrowserDesktop;
  String get defaultFileManagerDesktop => _defaultFileManagerDesktop;
  bool get eventSoundsEnabled => _eventSoundsEnabled;
  String get soundThemeName => _soundThemeName;

  bool get darkTheme => _darkTheme;
  bool get nightLight => _nightLight;
  bool get dnd => _dnd;
  bool get autoRotate => _autoRotate;
  bool get hasAccelerometer => _hasAccelerometer;
  double get brightness => _brightness;
  bool get hasExternalBrightness => _hasExternalBrightness;
  double get externalBrightness => _externalBrightness;
  String get externalDisplayName => _externalDisplayName;
  bool get autoBrightness => _autoBrightness;
  bool get hasAmbientLightSensor => _hasAmbientLightSensor;
  String get powerKeyShortAction => _powerKeyShortAction;
  Locale get locale => localeController.locale;
  String get localePreference => localeController.preference;

  List<DisplayOutputInfo> get displayOutputs => _displayOutputs;
  bool get hasMultipleDisplays => _displayOutputs.length > 1;
  bool get isMirrorActive => _mirrorActive;
  DisplayOutputInfo? get internalDisplay =>
      _displayOutputs.where((d) => d.isInternal).firstOrNull ??
      _displayOutputs.firstOrNull;
  DisplayOutputInfo? get externalDisplay {
    final internal = internalDisplay;
    if (internal == null) return null;
    return _displayOutputs
        .where((d) => d.name != internal.name)
        .firstOrNull;
  }

  DisplayOutputInfo? get primaryDisplay =>
      _displayOutputs.where((d) => d.isEnabled).firstOrNull ??
      _displayOutputs.firstOrNull;

  DisplayTopologyMode get displayTopology {
    if (_mirrorActive) return DisplayTopologyMode.mirror;
    final internal = internalDisplay;
    final external = externalDisplay;
    if (internal != null && external != null) {
      if (internal.isEnabled && !external.isEnabled) {
        return DisplayTopologyMode.internalOnly;
      }
      if (!internal.isEnabled && external.isEnabled) {
        return DisplayTopologyMode.externalOnly;
      }
    }
    return DisplayTopologyMode.extend;
  }
  List<StorageMountInfo> get storageMounts => _storageMounts;
  StorageMountInfo? get rootStorage =>
      _storageMounts.where((m) => m.mountPoint == '/').firstOrNull ??
      _storageMounts.firstOrNull;
  int get clipboardDbBytes => _clipboardDbBytes;
  DeviceAboutInfo get aboutInfo => _aboutInfo;

  static SettingsPageId? parsePageName(String raw) {
    final clean = raw.trim().toLowerCase();
    final colon = clean.indexOf(':');
    final norm = colon >= 0 ? clean.substring(0, colon) : clean;
    return switch (norm) {
      'network' || 'wifi' || 'internet' => SettingsPageId.network,
      'proxy' => SettingsPageId.proxy,
      'bluetooth' || 'devices' => SettingsPageId.bluetooth,
      'apps' || 'applications' => SettingsPageId.apps,
      'sound' || 'audio' => SettingsPageId.sound,
      'modes' || 'dnd' => SettingsPageId.modes,
      'display' || 'screen' => SettingsPageId.display,
      'wallpaper' || 'style' || 'theme' || 'appearance' =>
        SettingsPageId.wallpaper,
      'storage' || 'disk' => SettingsPageId.storage,
      'battery' || 'power' => SettingsPageId.battery,
      'system' || 'language' => SettingsPageId.system,
      'interaction' || 'input' || 'gestures' => SettingsPageId.interaction,
      'ime' || 'fcitx' || 'fcitx5' || 'keyboard' || 'input_method' =>
        SettingsPageId.ime,
      'time' || 'date' || 'datetime' || 'timezone' || 'ntp' =>
        SettingsPageId.time,
      'lock' || 'lockscreen' => SettingsPageId.lockProfile,
      'account' || 'profile' || 'avatar' || 'password' =>
        SettingsPageId.account,
      'about' => SettingsPageId.about,
      _ => null,
    };
  }

  static String parsePageTarget(String raw) {
    final clean = raw.trim().toLowerCase();
    final colon = clean.indexOf(':');
    return colon >= 0 ? clean.substring(colon + 1).trim() : '';
  }

  /// Maps sub-pages back to their top-level rail item.
  static SettingsPageId railCategoryFor(SettingsPageId page) => switch (page) {
        SettingsPageId.proxy => SettingsPageId.network,
        SettingsPageId.interaction => SettingsPageId.system,
        SettingsPageId.ime => SettingsPageId.system,
        SettingsPageId.time => SettingsPageId.system,
        SettingsPageId.lockProfile => SettingsPageId.system,
        _ => page,
      };

  Future<void> start() async {
    final parsed = parsePageName(_initialPageArg);
    if (parsed != null) {
      _selectedPage = parsed;
      _hasSelectedInitial = true;
      _highlightPage = parsed;
      _highlightTarget = parsePageTarget(_initialPageArg);
      _highlightNonce++;
    }

    await localeController.start();
    localeController.addListener(_onLocaleChanged);
    await MarialInteractionPreferences.instance.load();
    MarialInteractionPreferences.instance.addListener(_onInteractionChanged);
    await appearance.load();
    appearance.addListener(_onAppearanceChanged);
    await lockProfileService.load();
    lockProfileService.addListener(_onLockProfileChanged);

    _netSub = networkService.snapshots.listen((s) {
      _network = s;
      notifyListeners();
    });
    _proxySub = proxyService.snapshots.listen((cfg) {
      final changed = !cfg.sameSettingsAs(_proxy) ||
          cfg.kdeSynced != _proxy.kdeSynced ||
          cfg.gsettingsAvailable != _proxy.gsettingsAvailable;
      _proxy = cfg;
      if (changed) notifyListeners();
    });
    // Safety net: the shell toggles the system proxy from another process;
    // re-read it periodically in case a dconf change notification is missed.
    _proxyPollTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(proxyService.refresh()),
    );
    _btSub = bluetoothService.snapshots.listen((s) {
      _bluetooth = s;
      notifyListeners();
    });
    _audioSub = audioService.devices.listen((list) {
      _audioDevices = list;
      notifyListeners();
    });
    _batterySub = batteryService.snapshots.listen((s) {
      _battery = s;
      notifyListeners();
    });
    _fcitx5Sub = fcitx5Service.snapshots.listen((s) {
      _fcitx5 = s;
      notifyListeners();
    });

    await _initDbusBridge();

    await Future.wait([
      networkService.start(),
      proxyService.start(),
      bluetoothService.start(),
      audioService.start(),
      batteryService.start(),
      fcitx5Service.start(loadAvailable: true),
      soundService.start(),
      refreshDisplayOutputs(),
      refreshStorage(),
      refreshApps(),
      refreshSoundPreferences(),
      refreshAboutInfo(),
    ]);

    if (_selectedPage == SettingsPageId.bluetooth) {
      unawaited(bluetoothService.startContinuousScan());
    }
    notifyListeners();
  }

  void _onInteractionChanged() {
    if (!_disposed) notifyListeners();
  }

  void _onAppearanceChanged() {
    if (!_disposed) notifyListeners();
  }

  Future<void> selectWallpaperPreset(String presetId) async {
    await appearance.selectPreset(presetId);
    await _setShellSetting('appearance', jsonEncode(appearance.config.toJson()));
  }

  Future<void> setThemeColorSource(ThemeColorSource source) async {
    await appearance.setColorSource(source);
    await _setShellSetting('appearance', jsonEncode(appearance.config.toJson()));
  }

  Future<void> setFixedSeedColor(Color color) async {
    await appearance.setFixedSeedColor(color);
    await _setShellSetting('appearance', jsonEncode(appearance.config.toJson()));
  }

  String get effectivePrimaryDisplay {
    final configured = appearance.config.primaryDisplay;
    if (configured.isNotEmpty &&
        _displayOutputs.any((o) => o.name == configured && o.isEnabled)) {
      return configured;
    }
    final internal = internalDisplay;
    if (internal != null && internal.isEnabled) return internal.name;
    return _displayOutputs.where((o) => o.isEnabled).firstOrNull?.name ??
        _displayOutputs.firstOrNull?.name ??
        '';
  }

  Future<void> setPrimaryDisplay(String outputName) async {
    await appearance.setPrimaryDisplay(outputName);
    await _setShellSetting('appearance', jsonEncode(appearance.config.toJson()));
    notifyListeners();
  }

  Future<void> setShowShellOnSecondary(bool enabled) async {
    await appearance.setShowShellOnSecondary(enabled);
    await _setShellSetting('appearance', jsonEncode(appearance.config.toJson()));
    notifyListeners();
  }

  Future<void> setSyncWallpaperToSecondary(bool enabled) async {
    await appearance.setSyncWallpaperToSecondary(enabled);
    await _setShellSetting('appearance', jsonEncode(appearance.config.toJson()));
    notifyListeners();
  }

  Future<void> setBarBlurEnabled(bool enabled) async {
    await appearance.setBarBlurEnabled(enabled);
    await _setShellSetting('appearance', jsonEncode(appearance.config.toJson()));
    notifyListeners();
  }

  Future<void> setPanelBlurEnabled(bool enabled) async {
    await appearance.setPanelBlurEnabled(enabled);
    await _setShellSetting('appearance', jsonEncode(appearance.config.toJson()));
    notifyListeners();
  }

  void _onLockProfileChanged() {
    if (!_disposed) notifyListeners();
  }

  Future<void> setLockRequirePassword(bool value) async {
    await lockProfileService.setRequirePassword(value);
    await _setShellSetting(
      'lockProfile',
      jsonEncode(lockProfileService.config.toJson()),
    );
  }

  Future<void> setLockDisplayName(String value) async {
    await lockProfileService.setDisplayName(value);
    await _setShellSetting(
      'lockProfile',
      jsonEncode(lockProfileService.config.toJson()),
    );
  }

  Future<bool> setLockAvatarPath(String path) async {
    final ok = await lockProfileService.setAvatarPath(path);
    if (ok) {
      await _setShellSetting(
        'lockProfile',
        jsonEncode(lockProfileService.config.toJson()),
      );
    }
    return ok;
  }

  Future<void> setUse24HourFormat(bool value) async {
    await timeService.setUse24HourFormat(value);
    await _setShellSetting('use24HourFormat', '$value');
  }

  Future<bool> setCustomWallpaper(String path) async {
    final ok = await appearance.setCustomWallpaper(path);
    if (ok) {
      await _setShellSetting(
        'appearance',
        jsonEncode(appearance.config.toJson()),
      );
    }
    return ok;
  }

  void _onLocaleChanged() {
    if (_disposed) return;
    unawaited(refreshApps());
    unawaited(audioService.refresh());
    unawaited(networkService.refresh());
    unawaited(batteryService.refresh());
    notifyListeners();
  }

  Future<void> _initDbusBridge() async {
    try {
      final bus = MarialDbusHub.session;
      _sessBus = bus;

      final obj = _SettingsDbusObject(this);
      _dbusObj = obj;
      await bus.registerObject(obj);
      await bus.requestName(
        _settingsBusName,
        flags: {DBusRequestNameFlag.replaceExisting},
      );

      _shellSignalSub = DBusSignalStream(
        bus,
        sender: _shellBusName,
        interface: _shellIface,
        name: 'ShellSettingsChanged',
        path: DBusObjectPath(_shellPath),
      ).listen((sig) {
        if (sig.values.isNotEmpty && sig.values[0] is DBusString) {
          _applyShellSettingsJson((sig.values[0] as DBusString).value);
        }
      });

      final shell = DBusRemoteObject(
        bus,
        name: _shellBusName,
        path: DBusObjectPath(_shellPath),
      );
      try {
        final resp = await shell
            .callMethod(_shellIface, 'GetShellSettings', const [])
            .timeout(const Duration(milliseconds: 700));
        if (resp.returnValues.isNotEmpty &&
            resp.returnValues[0] is DBusString) {
          _applyShellSettingsJson((resp.returnValues[0] as DBusString).value);
          return;
        }
      } catch (_) {}
    } catch (_) {}

    // Fallback when Shell isn't reachable on D-Bus.
    await _readFallbackTheme();
  }

  void _applyShellSettingsJson(String raw) {
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return;
      _darkTheme = map['darkTheme'] as bool? ?? _darkTheme;
      _nightLight = map['nightLight'] as bool? ?? _nightLight;
      _dnd = map['dnd'] as bool? ?? _dnd;
      _autoRotate = map['autoRotate'] as bool? ?? _autoRotate;
      _hasAccelerometer = map['hasAccelerometer'] as bool? ?? _hasAccelerometer;
      _brightness = (map['brightness'] as num?)?.toDouble() ?? _brightness;
      _hasExternalBrightness =
          map['hasExternalBrightness'] as bool? ?? _hasExternalBrightness;
      _externalBrightness =
          (map['externalBrightness'] as num?)?.toDouble() ??
              _externalBrightness;
      _externalDisplayName =
          map['externalDisplayName'] as String? ?? _externalDisplayName;
      _autoBrightness = map['autoBrightness'] as bool? ?? _autoBrightness;
      _hasAmbientLightSensor =
          map['hasAmbientLightSensor'] as bool? ?? _hasAmbientLightSensor;
      _powerKeyShortAction =
          map['powerKeyShortAction'] as String? ?? _powerKeyShortAction;
      final pref = map['localePreference'] as String?;
      if (pref != null && pref != localeController.preference) {
        unawaited(localeController.setPreference(pref));
      }
      final rawInteraction = map['interaction'];
      if (rawInteraction is Map) {
        MarialInteractionPreferences.instance.applyFromRemoteJson(
          Map<String, dynamic>.from(rawInteraction),
        );
      }
      final rawAppearance = map['appearance'];
      if (rawAppearance is Map) {
        unawaited(
          appearance.applyConfig(
            AppearanceConfig.fromJson(Map<String, dynamic>.from(rawAppearance)),
            persist: false,
          ),
        );
      }
      if (map['use24HourFormat'] is bool) {
        unawaited(
          timeService.setUse24HourFormat(
            map['use24HourFormat'] as bool,
            persist: false,
          ),
        );
      }
      final rawLock = map['lockProfile'];
      if (rawLock is Map) {
        unawaited(
          lockProfileService.applyConfig(
            LockProfileConfig.fromJson(Map<String, dynamic>.from(rawLock)),
            persist: false,
          ),
        );
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _readFallbackTheme() async {
    try {
      final res = await Process.run(
        'gsettings',
        const ['get', 'org.gnome.desktop.interface', 'color-scheme'],
      ).timeout(const Duration(milliseconds: 600));
      if (res.exitCode == 0) {
        final out = (res.stdout as String).trim();
        if (out.contains('prefer-dark')) {
          _darkTheme = true;
        } else if (out.contains('prefer-light')) {
          _darkTheme = false;
        }
      }
    } catch (_) {}
  }

  Future<bool> _setShellSetting(String key, String value) async {
    final bus = _sessBus;
    if (bus != null) {
      try {
        final shell = DBusRemoteObject(
          bus,
          name: _shellBusName,
          path: DBusObjectPath(_shellPath),
        );
        final resp = await shell.callMethod(_shellIface, 'SetShellSetting', [
          DBusString(key),
          DBusString(value),
        ]).timeout(const Duration(milliseconds: 800));
        if (resp.returnValues.isNotEmpty &&
            resp.returnValues[0] is DBusBoolean) {
          return (resp.returnValues[0] as DBusBoolean).value;
        }
      } catch (_) {}
    }
    return false;
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  void selectPage(SettingsPageId page) {
    if (_selectedPage == page) return;
    final prev = _selectedPage;
    _selectedPage = page;
    _hasSelectedInitial = true;
    _pageRefreshTimer?.cancel();
    _pageRefreshTimer = Timer(const Duration(milliseconds: 350), () {
      if (_disposed || _selectedPage != page) return;
      if (prev == SettingsPageId.bluetooth && page != SettingsPageId.bluetooth) {
        unawaited(bluetoothService.stopScan());
      } else if (page == SettingsPageId.bluetooth && _bluetooth.powered) {
        unawaited(bluetoothService.startContinuousScan());
      }
      if (page == SettingsPageId.display) {
        unawaited(refreshDisplayOutputs());
      } else if (page == SettingsPageId.storage) {
        unawaited(refreshStorage());
      } else if (page == SettingsPageId.about) {
        unawaited(refreshAboutInfo());
      } else if (page == SettingsPageId.battery) {
        unawaited(batteryService.refresh());
      } else if (page == SettingsPageId.network) {
        unawaited(networkService.refresh());
      } else if (page == SettingsPageId.ime) {
        unawaited(fcitx5Service.refresh(loadAvailable: true));
      }
    });
    notifyListeners();
  }

  Future<void> handleRemoteOpenPage(String raw) async {
    final parsed = parsePageName(raw);
    _remoteOpenNonce++;
    if (_searchQuery.isNotEmpty) {
      _searchQuery = '';
    }
    if (parsed != null) {
      _highlightPage = parsed;
      _highlightTarget = parsePageTarget(raw);
      _highlightNonce++;
    }
    if (parsed != null && _selectedPage != parsed) {
      selectPage(parsed);
    } else {
      notifyListeners();
    }
    await focusSelfWindow();
  }

  Future<void> focusSelfWindow() async {
    try {
      final res = await Process.run('niri', const ['msg', '-j', 'windows'])
          .timeout(const Duration(milliseconds: 700));
      if (res.exitCode != 0) return;
      final list = jsonDecode(res.stdout as String);
      if (list is! List) return;
      for (final raw in list) {
        if (raw is Map && raw['app_id'] == 'marial-settings') {
          final id = (raw['id'] as num?)?.toInt();
          if (id != null) {
            await Process.run('niri', [
              'msg',
              'action',
              'focus-window',
              '--id',
              '$id',
            ]).timeout(const Duration(milliseconds: 500));
            return;
          }
        }
      }
    } catch (_) {}
  }

  // ---- Shell-synced toggles ----

  Future<void> setDarkTheme(bool enabled) async {
    final prev = _darkTheme;
    _darkTheme = enabled;
    notifyListeners();
    final ok = await _setShellSetting('darkTheme', '$enabled');
    if (!ok) {
      try {
        await Process.run('gsettings', [
          'set',
          'org.gnome.desktop.interface',
          'color-scheme',
          enabled ? 'prefer-dark' : 'prefer-light',
        ]).timeout(const Duration(seconds: 2));
      } catch (_) {
        _darkTheme = prev;
        notifyListeners();
      }
    }
    unawaited(refreshApps());
  }

  Future<void> setNightLight(bool enabled) async {
    _nightLight = enabled;
    notifyListeners();
    await _setShellSetting('nightLight', '$enabled');
  }

  Future<void> setDnd(bool enabled) async {
    _dnd = enabled;
    notifyListeners();
    final ok = await _setShellSetting('dnd', '$enabled');
    if (!ok) {
      try {
        await Process.run(
          'makoctl',
          ['mode', enabled ? '-a' : '-r', 'do-not-disturb'],
        ).timeout(const Duration(seconds: 1));
      } catch (_) {}
    }
  }

  Future<void> setAutoRotate(bool enabled) async {
    _autoRotate = enabled;
    notifyListeners();
    await _setShellSetting('autoRotate', '$enabled');
  }

  Future<void> setBrightness(double level) async {
    _brightness = level.clamp(0.0, 1.0);
    notifyListeners();
    await _setShellSetting('brightness', _brightness.toStringAsFixed(4));
  }

  Future<void> setExternalBrightness(double level) async {
    _externalBrightness = level.clamp(0.0, 1.0);
    notifyListeners();
    await _setShellSetting(
      'externalBrightness',
      _externalBrightness.toStringAsFixed(4),
    );
  }

  Future<void> setAutoBrightness(bool enabled) async {
    _autoBrightness = enabled;
    notifyListeners();
    await _setShellSetting('autoBrightness', '$enabled');
  }

  Future<void> resetAutoBrightnessCurve() async {
    await _setShellSetting('resetAutoBrightness', 'true');
  }

  Future<void> setPowerKeyShortAction(String action) async {
    _powerKeyShortAction = action;
    notifyListeners();
    await _setShellSetting('powerKeyShortAction', action);
  }

  InteractionConfig get interactionConfig =>
      MarialInteractionPreferences.instance.config;

  Future<void> setInteractionConfig(InteractionConfig next) async {
    await MarialInteractionPreferences.instance.update(next);
    await _setShellSetting('interaction', jsonEncode(next.toJson()));
  }

  Future<void> setLocalePreference(String pref) async {
    await localeController.setPreference(pref);
    await _setShellSetting('locale', pref);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pageRefreshTimer?.cancel();
    MarialInteractionPreferences.instance.removeListener(_onInteractionChanged);
    appearance.removeListener(_onAppearanceChanged);
    appearance.dispose();
    lockProfileService.removeListener(_onLockProfileChanged);
    lockProfileService.dispose();
    timeService.dispose();
    localeController.removeListener(_onLocaleChanged);
    localeController.dispose();
    _shellSignalSub?.cancel();
    _netSub?.cancel();
    _proxyPollTimer?.cancel();
    _proxySub?.cancel();
    _btSub?.cancel();
    _audioSub?.cancel();
    _batterySub?.cancel();
    _fcitx5Sub?.cancel();
    networkService.dispose();
    proxyService.dispose();
    bluetoothService.dispose();
    audioService.dispose();
    batteryService.dispose();
    unawaited(fcitx5Service.dispose());
    if (_dbusObj != null && _sessBus != null) {
      unawaited(_sessBus!.unregisterObject(_dbusObj!).catchError((_) {}));
      unawaited(
        _sessBus!
            .releaseName(_settingsBusName)
            .then<void>((_) {}, onError: (_) {}),
      );
    }
    _sessBus = null;
    super.dispose();
  }
}
