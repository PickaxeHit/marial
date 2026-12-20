import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dbus/dbus.dart';
import 'dbus_hub.dart';

class FcitxInputMethodInfo {
  const FcitxInputMethodInfo({
    required this.uniqueName,
    required this.name,
    this.nativeName = '',
    this.icon = '',
    this.label = '',
    this.langCode = '',
    this.configurable = false,
  });

  final String uniqueName;
  final String name;
  final String nativeName;
  final String icon;
  final String label;
  final String langCode;
  final bool configurable;

  String get displayName => nativeName.isNotEmpty ? nativeName : name;

  /// Short 1-3 char badge label derived purely from fcitx5 metadata (works
  /// generically for any input method without hardcoding specific IMs).
  String get shortBadge {
    final trimmedLabel = label.trim();
    if (trimmedLabel.isNotEmpty) {
      if (trimmedLabel.length <= 3) return trimmedLabel;
      final spaceIdx = trimmedLabel.indexOf(' ');
      if (spaceIdx > 0 && spaceIdx <= 3) {
        return trimmedLabel.substring(0, spaceIdx).toUpperCase();
      }
      return trimmedLabel.substring(0, 2).toUpperCase();
    }
    if (langCode.isNotEmpty) {
      final base = langCode.split(RegExp(r'[-_]')).first;
      if (base.isNotEmpty) {
        return base.length <= 2
            ? base.toUpperCase()
            : base.substring(0, 2).toUpperCase();
      }
    }
    final clean = displayName.trim();
    if (clean.isEmpty) return 'IM';
    return clean.length <= 2 ? clean : clean.substring(0, 2);
  }

  bool get isDirectKeyboard => uniqueName.startsWith('keyboard-');
}

class FcitxGroupItem {
  const FcitxGroupItem({
    required this.uniqueName,
    this.layout = '',
  });

  final String uniqueName;
  final String layout;

  FcitxGroupItem copyWith({String? layout}) => FcitxGroupItem(
        uniqueName: uniqueName,
        layout: layout ?? this.layout,
      );
}

class FcitxAddonInfo {
  const FcitxAddonInfo({
    required this.uniqueName,
    required this.name,
    required this.comment,
    required this.category,
    required this.enabled,
    required this.onDemand,
    required this.configurable,
  });

  final String uniqueName;
  final String name;
  final String comment;

  /// fcitx5 AddonCategory: 0=InputMethod, 1=Frontend, 2=Loader, 3=Module, 4=UI
  final int category;
  final bool enabled;
  final bool onDemand;
  final bool configurable;
}

class FcitxConfigOption {
  const FcitxConfigOption({
    required this.section,
    required this.name,
    required this.type,
    required this.description,
    this.enumValues = const [],
    this.enumLabels = const {},
    this.intMin,
    this.intMax,
  });

  final String section;
  final String name;
  final String type;
  final String description;
  final List<String> enumValues;
  final Map<String, String> enumLabels;
  final int? intMin;
  final int? intMax;
}

class FcitxConfigDocument {
  const FcitxConfigDocument({
    required this.uri,
    required this.values,
    required this.groups,
    required this.rootType,
  });

  final String uri;
  final Map<String, dynamic> values;
  final Map<String, List<FcitxConfigOption>> groups;
  final String rootType;
}

class MarialImePopupConfig {
  const MarialImePopupConfig({
    this.enabled = true,
    this.vertical = false,
    this.pageSize = 5,
  });

  factory MarialImePopupConfig.fromJson(Map<String, dynamic> map) {
    return MarialImePopupConfig(
      enabled: map['enabled'] as bool? ?? true,
      vertical: map['vertical'] as bool? ?? false,
      pageSize: ((map['pageSize'] as num?)?.round() ?? 5).clamp(3, 10),
    );
  }

  final bool enabled;
  final bool vertical;
  final int pageSize;

  MarialImePopupConfig copyWith({
    bool? enabled,
    bool? vertical,
    int? pageSize,
  }) =>
      MarialImePopupConfig(
        enabled: enabled ?? this.enabled,
        vertical: vertical ?? this.vertical,
        pageSize: (pageSize ?? this.pageSize).clamp(3, 10),
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'vertical': vertical,
        'pageSize': pageSize,
      };
}

class Fcitx5Snapshot {
  const Fcitx5Snapshot({
    this.available = false,
    this.state = 0,
    this.currentGroup = 'Default',
    this.defaultLayout = 'us',
    this.currentIm = '',
    this.currentImInfo,
    this.groupItems = const [],
    this.availableMethods = const [],
    this.addons = const [],
    this.popupConfig = const MarialImePopupConfig(),
  });

  final bool available;

  /// fcitx5 Controller1.State(): 0 = closed, 1 = inactive (direct), 2 = active.
  final int state;
  final String currentGroup;
  final String defaultLayout;
  final String currentIm;
  final FcitxInputMethodInfo? currentImInfo;
  final List<FcitxGroupItem> groupItems;
  final List<FcitxInputMethodInfo> availableMethods;
  final List<FcitxAddonInfo> addons;
  final MarialImePopupConfig popupConfig;

  bool get isImeActive => state == 2;

  FcitxInputMethodInfo? infoFor(String uniqueName) {
    if (currentImInfo != null && currentImInfo!.uniqueName == uniqueName) {
      return currentImInfo;
    }
    for (final m in availableMethods) {
      if (m.uniqueName == uniqueName) return m;
    }
    return null;
  }

  String get currentShortBadge {
    final info = currentImInfo ?? infoFor(currentIm);
    if (info != null) return info.shortBadge;
    if (currentIm.startsWith('keyboard-')) {
      final layout = currentIm.substring('keyboard-'.length).split('-').first;
      return layout.isNotEmpty ? layout.toUpperCase() : 'KB';
    }
    if (currentIm.isNotEmpty) {
      return currentIm.length <= 2
          ? currentIm.toUpperCase()
          : currentIm.substring(0, 2).toUpperCase();
    }
    return 'IM';
  }
}

/// Universal D-Bus client for `org.fcitx.Fcitx5` (`org.fcitx.Fcitx.Controller1`).
///
/// Queries and mutates fcitx5 input method groups, active IM, and available IMs
/// generically without hardcoding any specific input method engine.
class Fcitx5Service {
  static const _service = 'org.fcitx.Fcitx5';
  static const _path = '/controller';
  static const _iface = 'org.fcitx.Fcitx.Controller1';
  static const _panelPath = '/org/marial/Fcitx5Panel';
  static const _panelIface = 'org.marial.Fcitx5Panel1';

  static String get _popupConfigPath {
    final xdg = Platform.environment['XDG_CONFIG_HOME'];
    final base = (xdg != null && xdg.isNotEmpty)
        ? xdg
        : '${Platform.environment['HOME'] ?? '/tmp'}/.config';
    return '$base/marial/ime_popup.json';
  }

  Future<MarialImePopupConfig> loadPopupConfig() async {
    try {
      final f = File(_popupConfigPath);
      if (await f.exists()) {
        final decoded = jsonDecode(await f.readAsString());
        if (decoded is Map<String, dynamic>) {
          return MarialImePopupConfig.fromJson(decoded);
        }
      }
    } catch (_) {}
    return const MarialImePopupConfig();
  }

  Future<void> savePopupConfig(MarialImePopupConfig cfg) async {
    try {
      final f = File(_popupConfigPath);
      await f.parent.create(recursive: true);
      await f.writeAsString('${jsonEncode(cfg.toJson())}\n');
    } catch (_) {}
    await syncPopupConfigToPanel(cfg);
    // Keep fcitx5 DefaultPageSize in sync so page navigation matches popup size.
    final globalDoc = await getConfig('fcitx://config/global');
    if (globalDoc != null) {
      final behavior = globalDoc.values['Behavior'];
      if (behavior is Map<String, dynamic>) {
        behavior['DefaultPageSize'] = '${cfg.pageSize}';
        await setConfig('fcitx://config/global', globalDoc.values);
      }
    }
    _emit(
      Fcitx5Snapshot(
        available: _current.available,
        state: _current.state,
        currentGroup: _current.currentGroup,
        defaultLayout: _current.defaultLayout,
        currentIm: _current.currentIm,
        currentImInfo: _current.currentImInfo,
        groupItems: _current.groupItems,
        availableMethods: _current.availableMethods,
        addons: _current.addons,
        popupConfig: cfg,
      ),
    );
  }

  Future<void> syncPopupConfigToPanel(MarialImePopupConfig cfg) async {
    final bus = _bus ??= MarialDbusHub.session;
    try {
      await DBusRemoteObject(
        bus,
        name: _service,
        path: DBusObjectPath(_panelPath),
      )
          .callMethod(
            _panelIface,
            'SetPopupConfig',
            [DBusString(jsonEncode(cfg.toJson()))],
          )
          .timeout(const Duration(seconds: 1));
    } catch (_) {}
  }

  Future<void> setPanelVkbOpen(bool open) async {
    final bus = _bus ??= MarialDbusHub.session;
    try {
      await DBusRemoteObject(
        bus,
        name: _service,
        path: DBusObjectPath(_panelPath),
      )
          .callMethod(_panelIface, 'SetVkbOpen', [DBusBoolean(open)])
          .timeout(const Duration(seconds: 1));
    } catch (_) {}
  }

  Future<void> setPanelTheme(bool dark) async {
    final bus = _bus ??= MarialDbusHub.session;
    try {
      await DBusRemoteObject(
        bus,
        name: _service,
        path: DBusObjectPath(_panelPath),
      )
          .callMethod(_panelIface, 'SetTheme', [DBusBoolean(dark)])
          .timeout(const Duration(seconds: 1));
    } catch (_) {}
  }

  static String _hexRgb(int argb) =>
      '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  Future<void> setPanelPalette({
    required bool dark,
    required int bg,
    required int border,
    required int primary,
    required int primaryContainer,
    required int onPrimaryContainer,
    required int onSurface,
    required int onSurfaceVariant,
  }) async {
    final payload = jsonEncode({
      'dark': dark,
      'bg': _hexRgb(bg),
      'border': _hexRgb(border),
      'primary': _hexRgb(primary),
      'primaryContainer': _hexRgb(primaryContainer),
      'onPrimaryContainer': _hexRgb(onPrimaryContainer),
      'onSurface': _hexRgb(onSurface),
      'onSurfaceVariant': _hexRgb(onSurfaceVariant),
    });
    try {
      final home = Platform.environment['HOME'];
      if (home != null && home.isNotEmpty) {
        final f = File('$home/.config/marial/ime_palette.json');
        await f.parent.create(recursive: true);
        await f.writeAsString(payload);
      }
    } catch (_) {}
    final bus = _bus ??= MarialDbusHub.session;
    try {
      await DBusRemoteObject(
        bus,
        name: _service,
        path: DBusObjectPath(_panelPath),
      )
          .callMethod(_panelIface, 'SetPalette', [DBusString(payload)])
          .timeout(const Duration(seconds: 1));
    } catch (_) {
      await setPanelTheme(dark);
    }
  }

  final StreamController<Fcitx5Snapshot> _controller =
      StreamController<Fcitx5Snapshot>.broadcast();

  DBusClient? _bus;
  StreamSubscription<DBusSignal>? _groupChangedSub;
  Fcitx5Snapshot _current = const Fcitx5Snapshot();
  bool _started = false;
  bool _disposed = false;
  bool _refreshing = false;
  bool _refreshQueued = false;

  Stream<Fcitx5Snapshot> get snapshots => _controller.stream;
  Fcitx5Snapshot get current => _current;

  DBusRemoteObject _remote(DBusClient bus) => DBusRemoteObject(
        bus,
        name: _service,
        path: DBusObjectPath(_path),
      );

  Future<void> start({bool loadAvailable = true}) async {
    if (_started || _disposed) return;
    _started = true;
    try {
      final bus = MarialDbusHub.session;
      _bus = bus;
      _groupChangedSub = DBusSignalStream(
        bus,
        sender: _service,
        interface: _iface,
        name: 'InputMethodGroupsChanged',
        path: DBusObjectPath(_path),
      ).listen((_) {
        unawaited(refresh(loadAvailable: loadAvailable));
      }, onError: (_) {});
      await refresh(loadAvailable: loadAvailable);
    } catch (_) {}
  }

  Future<void> refresh({bool loadAvailable = false}) async {
    if (_disposed) return;
    if (_refreshing) {
      _refreshQueued = true;
      return;
    }
    _refreshing = true;
    try {
      final bus = _bus ??= MarialDbusHub.session;
      final obj = _remote(bus);

      final groupRes = await obj
          .callMethod(_iface, 'CurrentInputMethodGroup', const [])
          .timeout(const Duration(seconds: 2));
      final currentGroup = groupRes.returnValues.isNotEmpty &&
              groupRes.returnValues[0] is DBusString
          ? (groupRes.returnValues[0] as DBusString).value
          : 'Default';

      final results = await Future.wait([
        obj
            .callMethod(_iface, 'State', const [])
            .timeout(const Duration(seconds: 2)),
        obj
            .callMethod(_iface, 'CurrentInputMethodInfo', const [])
            .timeout(const Duration(seconds: 2)),
        obj
            .callMethod(
              _iface,
              'InputMethodGroupInfo',
              [DBusString(currentGroup)],
            )
            .timeout(const Duration(seconds: 2)),
      ]);

      final stateVal = results[0].returnValues.isNotEmpty &&
              results[0].returnValues[0] is DBusInt32
          ? (results[0].returnValues[0] as DBusInt32).value
          : 0;

      FcitxInputMethodInfo? currentInfo;
      var currentIm = '';
      final infoVals = results[1].returnValues;
      if (infoVals.length >= 8) {
        currentIm = infoVals[0] is DBusString
            ? (infoVals[0] as DBusString).value
            : '';
        currentInfo = FcitxInputMethodInfo(
          uniqueName: currentIm,
          name: infoVals[1] is DBusString
              ? (infoVals[1] as DBusString).value
              : currentIm,
          nativeName: infoVals[2] is DBusString
              ? (infoVals[2] as DBusString).value
              : '',
          icon: infoVals[3] is DBusString
              ? (infoVals[3] as DBusString).value
              : '',
          label: infoVals[4] is DBusString
              ? (infoVals[4] as DBusString).value
              : '',
          langCode: infoVals[5] is DBusString
              ? (infoVals[5] as DBusString).value
              : '',
          configurable: infoVals[7] is DBusBoolean
              ? (infoVals[7] as DBusBoolean).value
              : false,
        );
      }

      var defaultLayout = 'us';
      final groupItems = <FcitxGroupItem>[];
      final grpVals = results[2].returnValues;
      if (grpVals.isNotEmpty && grpVals[0] is DBusString) {
        defaultLayout = (grpVals[0] as DBusString).value;
      }
      if (grpVals.length >= 2 && grpVals[1] is DBusArray) {
        for (final elem in (grpVals[1] as DBusArray).children) {
          if (elem is DBusStruct && elem.children.length >= 2) {
            final uName = elem.children[0] is DBusString
                ? (elem.children[0] as DBusString).value
                : '';
            final layout = elem.children[1] is DBusString
                ? (elem.children[1] as DBusString).value
                : '';
            if (uName.isNotEmpty) {
              groupItems.add(FcitxGroupItem(uniqueName: uName, layout: layout));
            }
          }
        }
      }

      var availableMethods = _current.availableMethods;
      var addons = _current.addons;
      if (loadAvailable || availableMethods.isEmpty) {
        availableMethods = await _fetchAvailableInputMethods(obj);
      }
      if (loadAvailable || addons.isEmpty) {
        addons = await _fetchAddons(obj);
      }
      final popupCfg = await loadPopupConfig();

      _emit(
        Fcitx5Snapshot(
          available: true,
          state: stateVal,
          currentGroup: currentGroup,
          defaultLayout: defaultLayout,
          currentIm: currentIm,
          currentImInfo: currentInfo,
          groupItems: groupItems,
          availableMethods: availableMethods,
          addons: addons,
          popupConfig: popupCfg,
        ),
      );
    } catch (_) {
      if (_current.available) {
        _emit(const Fcitx5Snapshot(available: false));
      }
    } finally {
      _refreshing = false;
      if (_refreshQueued && !_disposed) {
        _refreshQueued = false;
        unawaited(refresh(loadAvailable: loadAvailable));
      }
    }
  }

  Future<List<FcitxInputMethodInfo>> _fetchAvailableInputMethods(
    DBusRemoteObject obj,
  ) async {
    try {
      final res = await obj
          .callMethod(_iface, 'AvailableInputMethods', const [])
          .timeout(const Duration(seconds: 3));
      if (res.returnValues.isEmpty || res.returnValues[0] is! DBusArray) {
        return const [];
      }
      final list = <FcitxInputMethodInfo>[];
      for (final elem in (res.returnValues[0] as DBusArray).children) {
        if (elem is DBusStruct && elem.children.length >= 7) {
          final c = elem.children;
          final uName = c[0] is DBusString ? (c[0] as DBusString).value : '';
          if (uName.isEmpty) continue;
          list.add(
            FcitxInputMethodInfo(
              uniqueName: uName,
              name: c[1] is DBusString ? (c[1] as DBusString).value : uName,
              nativeName: c[2] is DBusString ? (c[2] as DBusString).value : '',
              icon: c[3] is DBusString ? (c[3] as DBusString).value : '',
              label: c[4] is DBusString ? (c[4] as DBusString).value : '',
              langCode: c[5] is DBusString ? (c[5] as DBusString).value : '',
              configurable:
                  c[6] is DBusBoolean ? (c[6] as DBusBoolean).value : false,
            ),
          );
        }
      }
      // Put non-keyboard IMEs (Pinyin, Rime, Mozc, Hangul, etc.) first, then
      // keyboard layouts sorted alphabetically by displayName.
      list.sort((a, b) {
        if (a.isDirectKeyboard != b.isDirectKeyboard) {
          return a.isDirectKeyboard ? 1 : -1;
        }
        return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
      });
      return list;
    } catch (_) {
      return const [];
    }
  }

  Future<bool> setCurrentIm(String uniqueName) async {
    final bus = _bus;
    if (bus == null || uniqueName.isEmpty) return false;
    try {
      await _remote(bus)
          .callMethod(_iface, 'SetCurrentIM', [DBusString(uniqueName)])
          .timeout(const Duration(seconds: 2));
      await refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> cycleNextIm() async {
    final items = _current.groupItems;
    if (items.length <= 1) {
      return toggleActive();
    }
    final curIdx = items.indexWhere((e) => e.uniqueName == _current.currentIm);
    final nextIdx = curIdx < 0 ? 0 : (curIdx + 1) % items.length;
    return setCurrentIm(items[nextIdx].uniqueName);
  }

  Future<bool> toggleActive() async {
    final bus = _bus;
    if (bus == null) return false;
    try {
      await _remote(bus)
          .callMethod(_iface, 'Toggle', const [])
          .timeout(const Duration(seconds: 2));
      await refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> setActive(bool active) async {
    final bus = _bus;
    if (bus == null) return false;
    try {
      await _remote(bus)
          .callMethod(_iface, active ? 'Activate' : 'Deactivate', const [])
          .timeout(const Duration(seconds: 2));
      await refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> saveGroupItems(
    List<FcitxGroupItem> items, {
    String? defaultLayout,
  }) async {
    final bus = _bus;
    if (bus == null || items.isEmpty) return false;
    try {
      final obj = _remote(bus);
      final layout = defaultLayout ?? _current.defaultLayout;
      final structs = DBusArray(
        DBusSignature('(ss)'),
        [
          for (final item in items)
            DBusStruct([
              DBusString(item.uniqueName),
              DBusString(item.layout),
            ]),
        ],
      );
      await obj.callMethod(_iface, 'SetInputMethodGroupInfo', [
        DBusString(_current.currentGroup),
        DBusString(layout),
        structs,
      ]).timeout(const Duration(seconds: 3));
      await obj
          .callMethod(_iface, 'Save', const [])
          .timeout(const Duration(seconds: 2));
      await refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> addInputMethod(String uniqueName, {String layout = ''}) async {
    if (_current.groupItems.any((e) => e.uniqueName == uniqueName)) {
      return true;
    }
    return saveGroupItems([
      ..._current.groupItems,
      FcitxGroupItem(uniqueName: uniqueName, layout: layout),
    ]);
  }

  Future<bool> removeInputMethod(String uniqueName) async {
    if (_current.groupItems.length <= 1) return false;
    final next = _current.groupItems
        .where((e) => e.uniqueName != uniqueName)
        .toList(growable: false);
    if (next.isEmpty) return false;
    return saveGroupItems(next);
  }

  Future<bool> reorderInputMethod(int oldIndex, int newIndex) async {
    final list = List<FcitxGroupItem>.from(_current.groupItems);
    if (oldIndex < 0 ||
        oldIndex >= list.length ||
        newIndex < 0 ||
        newIndex >= list.length ||
        oldIndex == newIndex) {
      return false;
    }
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    return saveGroupItems(list);
  }

  Future<bool> updateInputMethodLayout(String uniqueName, String layout) async {
    final next = [
      for (final item in _current.groupItems)
        if (item.uniqueName == uniqueName)
          item.copyWith(layout: layout.trim())
        else
          item,
    ];
    return saveGroupItems(next);
  }

  Future<List<FcitxAddonInfo>> _fetchAddons(DBusRemoteObject obj) async {
    try {
      final res = await obj
          .callMethod(_iface, 'GetAddonsV2', const [])
          .timeout(const Duration(seconds: 3));
      if (res.returnValues.isEmpty || res.returnValues[0] is! DBusArray) {
        return const [];
      }
      final list = <FcitxAddonInfo>[];
      for (final elem in (res.returnValues[0] as DBusArray).children) {
        if (elem is DBusStruct && elem.children.length >= 7) {
          final c = elem.children;
          final uName = c[0] is DBusString ? (c[0] as DBusString).value : '';
          if (uName.isEmpty) continue;
          list.add(
            FcitxAddonInfo(
              uniqueName: uName,
              name: c[1] is DBusString ? (c[1] as DBusString).value : uName,
              comment: c[2] is DBusString ? (c[2] as DBusString).value : '',
              category: c[3] is DBusInt32 ? (c[3] as DBusInt32).value : 3,
              enabled: c[4] is DBusBoolean ? (c[4] as DBusBoolean).value : false,
              onDemand:
                  c[5] is DBusBoolean ? (c[5] as DBusBoolean).value : false,
              configurable:
                  c[6] is DBusBoolean ? (c[6] as DBusBoolean).value : false,
            ),
          );
        }
      }
      return list;
    } catch (_) {
      return const [];
    }
  }

  Future<bool> setAddonEnabled(String uniqueName, bool enabled) async {
    final bus = _bus;
    if (bus == null) return false;
    try {
      final obj = _remote(bus);
      await obj.callMethod(_iface, 'SetAddonsState', [
        DBusArray(
          DBusSignature('(sb)'),
          [
            DBusStruct([DBusString(uniqueName), DBusBoolean(enabled)]),
          ],
        ),
      ]).timeout(const Duration(seconds: 3));
      await obj
          .callMethod(_iface, 'Save', const [])
          .timeout(const Duration(seconds: 2));
      await refresh(loadAvailable: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  static dynamic _dbusToDart(DBusValue v) {
    if (v is DBusVariant) return _dbusToDart(v.value);
    if (v is DBusString) return v.value;
    if (v is DBusBoolean) return v.value ? 'True' : 'False';
    if (v is DBusInt32) return '${v.value}';
    if (v is DBusUint32) return '${v.value}';
    if (v is DBusDict) {
      final out = <String, dynamic>{};
      for (final e in v.children.entries) {
        final k = e.key is DBusString ? (e.key as DBusString).value : '${e.key}';
        out[k] = _dbusToDart(e.value);
      }
      return out;
    }
    if (v is DBusArray) {
      return [for (final item in v.children) _dbusToDart(item)];
    }
    return v.toString();
  }

  static DBusValue _dartToDbus(dynamic v) {
    if (v is Map) {
      return DBusDict.stringVariant({
        for (final e in v.entries)
          e.key.toString(): _dartToDbus(e.value),
      });
    }
    if (v is List) {
      return DBusDict.stringVariant({
        for (var i = 0; i < v.length; i++) '$i': DBusString('${v[i]}'),
      });
    }
    return DBusString('$v');
  }

  Future<FcitxConfigDocument?> getConfig(String uri) async {
    final bus = _bus ??= MarialDbusHub.session;
    try {
      final res = await _remote(bus)
          .callMethod(_iface, 'GetConfig', [DBusString(uri)])
          .timeout(const Duration(seconds: 3));
      if (res.returnValues.length < 2) return null;
      final rawVals = _dbusToDart(res.returnValues[0]);
      final values = rawVals is Map<String, dynamic>
          ? rawVals
          : <String, dynamic>{};
      final groups = <String, List<FcitxConfigOption>>{};
      var rootType = '';

      final schemaArr = res.returnValues[1];
      if (schemaArr is DBusArray) {
        for (final groupStruct in schemaArr.children) {
          if (groupStruct is! DBusStruct || groupStruct.children.length < 2) {
            continue;
          }
          final typeName = groupStruct.children[0] is DBusString
              ? (groupStruct.children[0] as DBusString).value
              : '';
          if (typeName.isEmpty) continue;
          if (rootType.isEmpty) rootType = typeName;
          final opts = <FcitxConfigOption>[];
          final optArr = groupStruct.children[1];
          if (optArr is DBusArray) {
            for (final optStruct in optArr.children) {
              if (optStruct is! DBusStruct || optStruct.children.length < 5) {
                continue;
              }
              final c = optStruct.children;
              final name = c[0] is DBusString ? (c[0] as DBusString).value : '';
              final type = c[1] is DBusString ? (c[1] as DBusString).value : '';
              final desc = c[2] is DBusString ? (c[2] as DBusString).value : name;
              final hintsRaw = _dbusToDart(c[4]);
              final hints = hintsRaw is Map<String, dynamic>
                  ? hintsRaw
                  : const <String, dynamic>{};
              final enumVals = <String>[];
              final enumLabels = <String, String>{};
              if (hints['Enum'] is Map) {
                final em = hints['Enum'] as Map;
                final i18n = hints['EnumI18n'] is Map ? hints['EnumI18n'] as Map : const {};
                final keys = em.keys.map((k) => int.tryParse('$k') ?? 0).toList()
                  ..sort();
                for (final idx in keys) {
                  final val = '${em['$idx'] ?? ''}';
                  if (val.isEmpty) continue;
                  enumVals.add(val);
                  final label = '${i18n['$idx'] ?? val}';
                  enumLabels[val] = label.isNotEmpty ? label : val;
                }
              }
              final intMin = int.tryParse('${hints['IntMin'] ?? ''}');
              final intMax = int.tryParse('${hints['IntMax'] ?? ''}');
              opts.add(
                FcitxConfigOption(
                  section: typeName,
                  name: name,
                  type: type,
                  description: desc.isNotEmpty ? desc : name,
                  enumValues: enumVals,
                  enumLabels: enumLabels,
                  intMin: intMin,
                  intMax: intMax,
                ),
              );
            }
          }
          groups[typeName] = opts;
        }
      }
      return FcitxConfigDocument(
        uri: uri,
        values: values,
        groups: groups,
        rootType: rootType,
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> setConfig(String uri, Map<String, dynamic> values) async {
    final bus = _bus ??= MarialDbusHub.session;
    try {
      final obj = _remote(bus);
      await obj.callMethod(_iface, 'SetConfig', [
        DBusString(uri),
        DBusVariant(_dartToDbus(values)),
      ]).timeout(const Duration(seconds: 3));
      await obj
          .callMethod(_iface, 'Save', const [])
          .timeout(const Duration(seconds: 2));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> reloadConfig() async {
    final bus = _bus;
    if (bus == null) return false;
    try {
      await _remote(bus)
          .callMethod(_iface, 'ReloadConfig', const [])
          .timeout(const Duration(seconds: 2));
      await refresh(loadAvailable: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _emit(Fcitx5Snapshot next) {
    _current = next;
    if (!_controller.isClosed && !_disposed) {
      _controller.add(next);
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await _groupChangedSub?.cancel();
    _bus = null;
    await _controller.close();
  }
}
