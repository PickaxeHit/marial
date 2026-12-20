import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dbus/dbus.dart';
import 'package:flutter/services.dart';

import 'dbus_hub.dart';

/// Linux evdev keycodes (from linux/input-event-codes.h).
class EvdevKey {
  EvdevKey._();

  static const int esc = 1;
  static const int digit1 = 2;
  static const int digit2 = 3;
  static const int digit3 = 4;
  static const int digit4 = 5;
  static const int digit5 = 6;
  static const int digit6 = 7;
  static const int digit7 = 8;
  static const int digit8 = 9;
  static const int digit9 = 10;
  static const int digit0 = 11;
  static const int minus = 12;
  static const int equal = 13;
  static const int backspace = 14;
  static const int tab = 15;
  static const int q = 16;
  static const int w = 17;
  static const int e = 18;
  static const int r = 19;
  static const int t = 20;
  static const int y = 21;
  static const int u = 22;
  static const int i = 23;
  static const int o = 24;
  static const int p = 25;
  static const int leftBrace = 26;
  static const int rightBrace = 27;
  static const int enter = 28;
  static const int a = 30;
  static const int s = 31;
  static const int d = 32;
  static const int f = 33;
  static const int g = 34;
  static const int h = 35;
  static const int j = 36;
  static const int k = 37;
  static const int l = 38;
  static const int semicolon = 39;
  static const int apostrophe = 40;
  static const int grave = 41;
  static const int backslash = 43;
  static const int z = 44;
  static const int x = 45;
  static const int c = 46;
  static const int v = 47;
  static const int b = 48;
  static const int n = 49;
  static const int m = 50;
  static const int comma = 51;
  static const int dot = 52;
  static const int slash = 53;
  static const int rightShift = 54;
  static const int leftAlt = 56;
  static const int space = 57;
  static const int capsLock = 58;
  static const int f1 = 59;
  static const int f2 = 60;
  static const int f3 = 61;
  static const int f4 = 62;
  static const int f5 = 63;
  static const int f6 = 64;
  static const int f7 = 65;
  static const int f8 = 66;
  static const int f9 = 67;
  static const int f10 = 68;
  static const int scrollLock = 70;
  static const int f11 = 87;
  static const int f12 = 88;
  static const int rightCtrl = 97;
  static const int sysrq = 99;
  static const int rightAlt = 100;
  static const int home = 102;
  static const int up = 103;
  static const int pageUp = 104;
  static const int left = 105;
  static const int right = 106;
  static const int end = 107;
  static const int down = 108;
  static const int pageDown = 109;
  static const int insert = 110;
  static const int delete = 111;
  static const int pause = 119;
  static const int leftMeta = 125;
  static const int menu = 127;
}

class FcitxState {
  const FcitxState({
    this.connected = false,
    this.focused = false,
    this.enabled = false,
    this.imName = '',
    this.imLabel = '',
    this.showPreedit = false,
    this.preedit = '',
    this.caret = 0,
    this.showCandidates = false,
    this.candidates = const [],
    this.labels = const [],
    this.hasPrev = false,
    this.hasNext = false,
  });

  factory FcitxState.fromJson(Map<dynamic, dynamic> json) {
    final rawCandidates = json['candidates'];
    final rawLabels = json['labels'];
    return FcitxState(
      connected: json['connected'] == true,
      focused: json['focused'] == true,
      enabled: json['enabled'] == true,
      imName: (json['imName'] as String?) ?? '',
      imLabel: (json['imLabel'] as String?) ?? '',
      showPreedit: json['showPreedit'] == true,
      preedit: (json['preedit'] as String?) ?? '',
      caret: (json['caret'] as num?)?.toInt() ?? 0,
      showCandidates: json['showCandidates'] == true,
      candidates: rawCandidates is List
          ? rawCandidates.map((e) => e.toString()).toList(growable: false)
          : const [],
      labels: rawLabels is List
          ? rawLabels.map((e) => e.toString()).toList(growable: false)
          : const [],
      hasPrev: json['hasPrev'] == true,
      hasNext: json['hasNext'] == true,
    );
  }

  final bool connected;
  final bool focused;
  final bool enabled;
  final String imName;
  final String imLabel;
  final bool showPreedit;
  final String preedit;
  final int caret;
  final bool showCandidates;
  final List<String> candidates;
  final List<String> labels;
  final bool hasPrev;
  final bool hasNext;

  bool get isComposing =>
      (showPreedit && preedit.isNotEmpty) ||
      (showCandidates && candidates.isNotEmpty);

  bool get isChineseIm {
    final lower = imName.toLowerCase();
    if (lower.isEmpty) return false;
    return lower.contains('pinyin') ||
        lower.contains('shuangpin') ||
        lower.contains('rime') ||
        lower.contains('wubi') ||
        lower.contains('zh');
  }
}

class VirtualKeyboardService {
  static const _marialPanelService = 'org.marial.InputPanel';
  static const _fcitxService = 'org.fcitx.Fcitx5';
  static const _marialPanelPath = '/org/marial/Fcitx5Panel';
  static const _marialPanelIface = 'org.marial.Fcitx5Panel1';
  static const _fcitxControllerPath = '/controller';
  static const _fcitxControllerIface = 'org.fcitx.Fcitx.Controller1';

  VirtualKeyboardService({
    MethodChannel? vkbChannel,
  }) : _vkbChannel = vkbChannel ??
            const MethodChannel(
              'flutter_wayland/virtual_keyboard',
              JSONMethodCodec(),
            );

  final MethodChannel _vkbChannel;

  DBusClient? _dbus;
  StreamSubscription<DBusSignal>? _stateSignalSub;
  StreamSubscription<DBusSignal>? _nameOwnerSub;
  void Function(FcitxState state)? _onFcitxState;
  FcitxState _lastFcitxState = const FcitxState();
  int _fcitxOffset = 0;
  bool _fcitxConnected = false;
  Future<void>? _fcitxStartFuture;
  bool _disposed = false;

  void setFcitxStateListener(void Function(FcitxState state) onState) {
    _onFcitxState = onState;
    unawaited(_ensureFcitxDbus());
  }

  Future<void> _ensureFcitxDbus() {
    if (_disposed) return Future.value();
    return _fcitxStartFuture ??= _startFcitxDbus();
  }

  Future<void> _startFcitxDbus() async {
    try {
      final bus = MarialDbusHub.session;
      if (_disposed) return;
      _dbus = bus;

      _stateSignalSub = DBusSignalStream(
        bus,
        sender: _fcitxService,
        interface: _marialPanelIface,
        name: 'StateChanged',
        path: DBusObjectPath(_marialPanelPath),
      ).listen((sig) {
        if (_disposed || sig.values.isEmpty) return;
        final v = sig.values.first;
        if (v is DBusString) {
          _applyFcitxStateJson(v.value);
        }
      }, onError: (_) {});

      _nameOwnerSub = DBusSignalStream(
        bus,
        sender: 'org.freedesktop.DBus',
        interface: 'org.freedesktop.DBus',
        name: 'NameOwnerChanged',
        path: DBusObjectPath('/org/freedesktop/DBus'),
      ).listen((sig) {
        if (_disposed || sig.values.length < 3) return;
        final nameVal = sig.values[0];
        final newOwnerVal = sig.values[2];
        if (nameVal is! DBusString || nameVal.value != _fcitxService) return;
        final newOwner = newOwnerVal is DBusString ? newOwnerVal.value : '';
        if (newOwner.isNotEmpty) {
          _fcitxConnected = true;
          unawaited(_queryFcitxState());
        } else {
          _fcitxConnected = false;
          _fcitxOffset = 0;
          _lastFcitxState = const FcitxState();
          _onFcitxState?.call(_lastFcitxState);
        }
      }, onError: (_) {});

      try {
        await bus.requestName(
          _marialPanelService,
          flags: {
            DBusRequestNameFlag.allowReplacement,
            DBusRequestNameFlag.replaceExisting,
          },
        );
      } catch (_) {}

      final hasFcitx = await bus.nameHasOwner(_fcitxService);
      if (hasFcitx && !_disposed) {
        _fcitxConnected = true;
        await _queryFcitxState();
      }
    } catch (_) {
      _fcitxStartFuture = null;
    }
  }

  void _applyFcitxStateJson(String jsonStr) {
    if (_disposed || jsonStr.isEmpty) return;
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is! Map) return;
      _fcitxOffset = (decoded['offset'] as num?)?.toInt() ?? 0;
      _fcitxConnected = true;
      final map = Map<dynamic, dynamic>.from(decoded);
      map['connected'] ??= true;
      _lastFcitxState = FcitxState.fromJson(map);
      _onFcitxState?.call(_lastFcitxState);
    } catch (_) {}
  }

  Future<void> _queryFcitxState() async {
    final bus = _dbus;
    if (bus == null || _disposed) return;
    try {
      final obj = DBusRemoteObject(
        bus,
        name: _fcitxService,
        path: DBusObjectPath(_marialPanelPath),
      );
      final resp = await obj
          .callMethod(_marialPanelIface, 'GetState', const [])
          .timeout(const Duration(seconds: 1));
      if (resp.returnValues.isNotEmpty && resp.returnValues.first is DBusString) {
        _applyFcitxStateJson((resp.returnValues.first as DBusString).value);
      }
    } catch (_) {}
  }

  Future<bool> _callPanelMethod(
    String method, [
    List<DBusValue> values = const [],
  ]) async {
    await _ensureFcitxDbus();
    final bus = _dbus;
    if (bus == null || !_fcitxConnected || _disposed) return false;
    try {
      final obj = DBusRemoteObject(
        bus,
        name: _fcitxService,
        path: DBusObjectPath(_marialPanelPath),
      );
      await obj
          .callMethod(_marialPanelIface, method, values)
          .timeout(const Duration(seconds: 1));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _callControllerMethod(String method) async {
    await _ensureFcitxDbus();
    final bus = _dbus;
    if (bus == null || !_fcitxConnected || _disposed) return false;
    try {
      final obj = DBusRemoteObject(
        bus,
        name: _fcitxService,
        path: DBusObjectPath(_fcitxControllerPath),
      );
      await obj
          .callMethod(_fcitxControllerIface, method, const [])
          .timeout(const Duration(seconds: 1));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isVkbAvailable() async {
    try {
      final result = await _vkbChannel.invokeMethod<bool>('isAvailable');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> sendKey(
    int keycode, {
    bool shift = false,
    bool ctrl = false,
    bool alt = false,
    bool superKey = false,
    String state = 'tap',
  }) async {
    try {
      final result = await _vkbChannel.invokeMethod<bool>('sendKey', {
        'keycode': keycode,
        'shift': shift,
        'ctrl': ctrl,
        'alt': alt,
        'super': superKey,
        'state': state,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> sendUnicode(String text) async {
    if (text.isEmpty) return true;
    try {
      final result = await _vkbChannel.invokeMethod<bool>('sendUnicode', {
        'text': text,
      });
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<FcitxState> getFcitxState() async {
    await _ensureFcitxDbus();
    if (_fcitxConnected) {
      await _queryFcitxState();
    }
    return _lastFcitxState;
  }

  Future<bool> selectCandidate(int index) =>
      _callPanelMethod('SelectCandidate', [DBusInt32(_fcitxOffset + index)]);

  Future<bool> pageDown() => _callPanelMethod('PageDown');

  Future<bool> pageUp() => _callPanelMethod('PageUp');

  Future<bool> setIm(String name) =>
      _callPanelMethod('SetCurrentIM', [DBusString(name)]);

  Future<bool> toggleIm() => _callControllerMethod('Toggle');

  Future<bool> resetFcitx() => _callControllerMethod('Reset');

  Future<void> dispose() async {
    _disposed = true;
    stopPhysicalKeyboardMonitor();
    await _stateSignalSub?.cancel();
    _stateSignalSub = null;
    await _nameOwnerSub?.cancel();
    _nameOwnerSub = null;
    final bus = _dbus;
    _dbus = null;
    if (bus != null) {
      try {
        await bus.releaseName(_marialPanelService);
      } catch (_) {}
    }
  }

  // QWERTY alpha bits in lowest 64-bit word of Linux /proc/bus/input/devices
  // B: KEY= bitmask: Q..P (16..25), A..L (30..38), Z..M (44..50).
  static final BigInt _qwertyAlphaMask =
      BigInt.parse('0007f07fc3ff0000', radix: 16);

  static const List<String> _excludedKeyboardNameTokens = [
    'virtual',
    'uinput',
    'fcitx',
    'ydotool',
    'wtype',
    'marial',
    'avrcp',
    'headset',
    'consumer control',
  ];

  StreamSubscription<FileSystemEvent>? _inputWatchSub;
  Timer? _inputDebounceTimer;
  Timer? _inputFallbackTimer;
  bool? _lastPhysicalKeyboardState;

  /// Inspects `/proc/bus/input/devices` to detect whether at least one real
  /// physical keyboard (with full QWERTY alpha keys, excluding virtual devices,
  /// AVRCP media controllers, power/volume keys, and touchscreens) is attached.
  Future<bool> hasPhysicalKeyboard() async {
    try {
      final file = File('/proc/bus/input/devices');
      if (!await file.exists()) return false;
      final content = await file.readAsString();
      for (final block in content.split('\n\n')) {
        if (block.trim().isEmpty) continue;
        String name = '';
        String keyLine = '';
        for (final line in block.split('\n')) {
          if (line.startsWith('N: Name=')) {
            name = line.substring(8).trim().replaceAll('"', '').toLowerCase();
          } else if (line.startsWith('B: KEY=')) {
            keyLine = line.substring(7).trim();
          }
        }
        if (keyLine.isEmpty) continue;
        final excluded = _excludedKeyboardNameTokens.any(name.contains);
        if (excluded) continue;

        final words = keyLine.split(RegExp(r'\s+'));
        if (words.isEmpty) continue;
        // Linux prints capability bitmasks MSB-first; rightmost word is bits 0..63.
        final lowWord = BigInt.tryParse(words.last, radix: 16);
        if (lowWord == null) continue;
        if ((lowWord & _qwertyAlphaMask) == _qwertyAlphaMask) {
          return true;
        }
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Watches `/dev/input` hot-plug events (plus a lightweight fallback check)
  /// and invokes [onChanged] whenever physical keyboard presence changes.
  void startPhysicalKeyboardMonitor(void Function(bool hasKeyboard) onChanged) {
    stopPhysicalKeyboardMonitor();

    Future<void> poll() async {
      final present = await hasPhysicalKeyboard();
      if (_lastPhysicalKeyboardState != present) {
        _lastPhysicalKeyboardState = present;
        onChanged(present);
      }
    }

    unawaited(poll());

    try {
      final dir = Directory('/dev/input');
      if (dir.existsSync()) {
        _inputWatchSub = dir.watch().listen(
          (_) {
            _inputDebounceTimer?.cancel();
            _inputDebounceTimer = Timer(
              const Duration(milliseconds: 250),
              () => unawaited(poll()),
            );
          },
          onError: (_) {},
        );
      }
    } catch (_) {
      // Fallback timer below still handles hot-plug.
    }

    _inputFallbackTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => unawaited(poll()),
    );
  }

  void stopPhysicalKeyboardMonitor() {
    _inputDebounceTimer?.cancel();
    _inputDebounceTimer = null;
    _inputFallbackTimer?.cancel();
    _inputFallbackTimer = null;
    _inputWatchSub?.cancel();
    _inputWatchSub = null;
  }
}
