import 'dart:async';
import 'dart:io';
import 'package:dbus/dbus.dart';
import 'dbus_hub.dart';

enum ProxyMode { none, manual, auto }

class ProxyConfig {
  const ProxyConfig({
    this.mode = ProxyMode.none,
    this.useSameProxy = true,
    this.httpHost = '',
    this.httpPort = 0,
    this.httpsHost = '',
    this.httpsPort = 0,
    this.ftpHost = '',
    this.ftpPort = 0,
    this.socksHost = '',
    this.socksPort = 0,
    this.autoconfigUrl = '',
    this.ignoreHosts = const ['localhost', '127.0.0.0/8', '::1'],
    this.httpEnabled = false,
    this.gsettingsAvailable = false,
    this.kdeSynced = false,
    this.lastActiveMode = ProxyMode.manual,
  });

  final ProxyMode mode;
  final bool useSameProxy;
  final String httpHost;
  final int httpPort;
  final String httpsHost;
  final int httpsPort;
  final String ftpHost;
  final int ftpPort;
  final String socksHost;
  final int socksPort;
  final String autoconfigUrl;
  final List<String> ignoreHosts;
  final bool httpEnabled;
  final bool gsettingsAvailable;
  final bool kdeSynced;
  final ProxyMode lastActiveMode;

  bool get isEnabled => mode != ProxyMode.none;

  bool get hasManualEndpoint => httpHost.trim().isNotEmpty && httpPort > 0;
  bool get hasPacEndpoint => autoconfigUrl.trim().isNotEmpty;

  String get effectiveHttpsHost => useSameProxy ? httpHost : httpsHost;
  int get effectiveHttpsPort => useSameProxy ? httpPort : httpsPort;
  String get effectiveSocksHost => useSameProxy ? httpHost : socksHost;
  int get effectiveSocksPort => useSameProxy ? httpPort : socksPort;
  String get effectiveFtpHost => useSameProxy ? httpHost : ftpHost;
  int get effectiveFtpPort => useSameProxy ? httpPort : ftpPort;

  String get primaryEndpoint {
    if (hasManualEndpoint) return '$httpHost:$httpPort';
    if (socksHost.trim().isNotEmpty && socksPort > 0) {
      return '$socksHost:$socksPort';
    }
    if (httpsHost.trim().isNotEmpty && httpsPort > 0) {
      return '$httpsHost:$httpsPort';
    }
    return '';
  }

  bool sameSettingsAs(ProxyConfig other) {
    if (mode != other.mode ||
        useSameProxy != other.useSameProxy ||
        httpHost != other.httpHost ||
        httpPort != other.httpPort ||
        httpsHost != other.httpsHost ||
        httpsPort != other.httpsPort ||
        ftpHost != other.ftpHost ||
        ftpPort != other.ftpPort ||
        socksHost != other.socksHost ||
        socksPort != other.socksPort ||
        autoconfigUrl != other.autoconfigUrl ||
        ignoreHosts.length != other.ignoreHosts.length) {
      return false;
    }
    for (var i = 0; i < ignoreHosts.length; i++) {
      if (ignoreHosts[i] != other.ignoreHosts[i]) return false;
    }
    return true;
  }

  ProxyConfig copyWith({
    ProxyMode? mode,
    bool? useSameProxy,
    String? httpHost,
    int? httpPort,
    String? httpsHost,
    int? httpsPort,
    String? ftpHost,
    int? ftpPort,
    String? socksHost,
    int? socksPort,
    String? autoconfigUrl,
    List<String>? ignoreHosts,
    bool? httpEnabled,
    bool? gsettingsAvailable,
    bool? kdeSynced,
    ProxyMode? lastActiveMode,
  }) {
    return ProxyConfig(
      mode: mode ?? this.mode,
      useSameProxy: useSameProxy ?? this.useSameProxy,
      httpHost: httpHost ?? this.httpHost,
      httpPort: httpPort ?? this.httpPort,
      httpsHost: httpsHost ?? this.httpsHost,
      httpsPort: httpsPort ?? this.httpsPort,
      ftpHost: ftpHost ?? this.ftpHost,
      ftpPort: ftpPort ?? this.ftpPort,
      socksHost: socksHost ?? this.socksHost,
      socksPort: socksPort ?? this.socksPort,
      autoconfigUrl: autoconfigUrl ?? this.autoconfigUrl,
      ignoreHosts: ignoreHosts ?? this.ignoreHosts,
      httpEnabled: httpEnabled ?? this.httpEnabled,
      gsettingsAvailable: gsettingsAvailable ?? this.gsettingsAvailable,
      kdeSynced: kdeSynced ?? this.kdeSynced,
      lastActiveMode: lastActiveMode ?? this.lastActiveMode,
    );
  }
}

class ProxyService {
  ProxyService({this.syncDownstream = true});

  final bool syncDownstream;

  final StreamController<ProxyConfig> _controller =
      StreamController<ProxyConfig>.broadcast();

  ProxyConfig _current = const ProxyConfig();
  bool _started = false;
  bool _disposed = false;
  Future<void> _opChain = Future<void>.value();

  StreamSubscription<DBusSignal>? _dconfSignalSub;
  StreamSubscription<FileSystemEvent>? _kioWatchSub;
  Timer? _watchDebounce;
  DateTime _selfWriteUntil = DateTime.fromMillisecondsSinceEpoch(0);
  DBusClient? _dbus;

  Stream<ProxyConfig> get snapshots => _controller.stream;
  ProxyConfig get current => _current;

  static String get _configDir {
    final xdg = Platform.environment['XDG_CONFIG_HOME'];
    if (xdg != null && xdg.isNotEmpty) return xdg;
    final home = Platform.environment['HOME'] ?? '/tmp';
    return '$home/.config';
  }

  static String get _kioslavercPath => '$_configDir/kioslaverc';

  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    await _enqueue(() async {
      await _reloadFromPrimary(syncDownstream: syncDownstream);
    });
    _startWatchers();
  }

  /// Re-reads gsettings only when the on-disk state differs, emitting a new
  /// snapshot to listeners when something changed.
  Future<void> refresh() => _enqueue(() async {
        await _reloadFromPrimary(syncDownstream: syncDownstream);
      });

  Future<void> _enqueue(Future<void> Function() task) {
    final next = _opChain.then((_) async {
      if (_disposed) return;
      await task();
    }).catchError((Object _) {});
    _opChain = next;
    return next;
  }

  void _markSelfWrite([Duration duration = const Duration(milliseconds: 900)]) {
    final next = DateTime.now().add(duration);
    if (next.isAfter(_selfWriteUntil)) {
      _selfWriteUntil = next;
    }
  }

  bool get _inSelfWriteWindow => DateTime.now().isBefore(_selfWriteUntil);

  void _emit(ProxyConfig next) {
    _current = next;
    if (!_controller.isClosed && !_disposed) {
      _controller.add(next);
    }
  }

  Future<void> _reloadFromPrimary({required bool syncDownstream}) async {
    var cfg = await _readGSettings();
    if (cfg != null) {
      final preservedLastActive = cfg.mode != ProxyMode.none
          ? cfg.mode
          : (_current.lastActiveMode != ProxyMode.none
              ? _current.lastActiveMode
              : ProxyMode.manual);
      cfg = cfg.copyWith(lastActiveMode: preservedLastActive);

      if (syncDownstream) {
        // Ensure GTK/libsoup org.gnome.system.proxy.http.enabled stays consistent
        // when external tools (like sing-box) toggle manual mode without setting it.
        final wantHttpEnabled =
            cfg.mode == ProxyMode.manual && cfg.hasManualEndpoint;
        if (cfg.gsettingsAvailable && cfg.httpEnabled != wantHttpEnabled) {
          await _gsettingsSet(
            'org.gnome.system.proxy.http',
            'enabled',
            wantHttpEnabled ? 'true' : 'false',
          );
          cfg = cfg.copyWith(httpEnabled: wantHttpEnabled);
        }
        final kdeOk = await _syncKdeIfNeeded(cfg);
        cfg = cfg.copyWith(kdeSynced: kdeOk);
      }
      _emit(cfg);
      return;
    }

    // Fallback when gsettings schema is unavailable: read KDE kioslaverc.
    final kio = await _readKioslaverc();
    final preservedLastActive = kio.mode != ProxyMode.none
        ? kio.mode
        : (_current.lastActiveMode != ProxyMode.none
            ? _current.lastActiveMode
            : ProxyMode.manual);
    _emit(kio.copyWith(lastActiveMode: preservedLastActive));
  }

  Future<bool> toggleEnabled() async {
    if (_current.isEnabled) {
      await applyConfig(
        _current.copyWith(
          mode: ProxyMode.none,
          lastActiveMode: _current.mode,
        ),
      );
      return true;
    }
    var target = _current.lastActiveMode == ProxyMode.none
        ? ProxyMode.manual
        : _current.lastActiveMode;
    if (target == ProxyMode.manual && !_current.hasManualEndpoint) {
      if (_current.hasPacEndpoint) {
        target = ProxyMode.auto;
      } else {
        return false;
      }
    } else if (target == ProxyMode.auto && !_current.hasPacEndpoint) {
      if (_current.hasManualEndpoint) {
        target = ProxyMode.manual;
      } else {
        return false;
      }
    }
    await applyConfig(_current.copyWith(mode: target));
    return true;
  }

  Future<void> setMode(ProxyMode mode) async {
    final lastActive =
        mode != ProxyMode.none ? mode : _current.lastActiveMode;
    await applyConfig(
      _current.copyWith(
        mode: mode,
        lastActiveMode: lastActive,
      ),
    );
  }

  Future<void> applyConfig(ProxyConfig config) => _enqueue(() async {
        final cleanedHosts = [
          for (final h in config.ignoreHosts)
            if (h.trim().isNotEmpty) h.trim(),
        ];
        final wantHttpEnabled =
            config.mode == ProxyMode.manual && config.hasManualEndpoint;
        final next = config.copyWith(
          httpHost: config.httpHost.trim(),
          httpsHost: config.httpsHost.trim(),
          ftpHost: config.ftpHost.trim(),
          socksHost: config.socksHost.trim(),
          autoconfigUrl: config.autoconfigUrl.trim(),
          ignoreHosts: cleanedHosts,
          httpEnabled: wantHttpEnabled,
          lastActiveMode: config.mode != ProxyMode.none
              ? config.mode
              : _current.lastActiveMode,
        );

        _markSelfWrite(const Duration(milliseconds: 1100));
        final gsOk = await _writeGSettings(next);
        final kdeOk = await _writeKioslaverc(next);
        unawaited(_notifyKioReparse());

        _emit(next.copyWith(
          gsettingsAvailable: gsOk || _current.gsettingsAvailable,
          kdeSynced: kdeOk,
        ));
      });

  Future<ProxyConfig?> _readGSettings() async {
    try {
      final res = await Process.run(
        'gsettings',
        ['list-recursively', 'org.gnome.system.proxy'],
      ).timeout(const Duration(seconds: 2));
      if (res.exitCode != 0) return null;
      final out = (res.stdout as String?) ?? '';
      if (out.trim().isEmpty) return null;

      var mode = ProxyMode.none;
      var useSame = true;
      var autoconfigUrl = '';
      var ignoreHosts = const ['localhost', '127.0.0.0/8', '::1'];
      var httpEnabled = false;
      var httpHost = '';
      var httpPort = 0;
      var httpsHost = '';
      var httpsPort = 0;
      var ftpHost = '';
      var ftpPort = 0;
      var socksHost = '';
      var socksPort = 0;

      for (final rawLine in out.split('\n')) {
        final line = rawLine.trim();
        if (line.isEmpty) continue;
        final firstSpace = line.indexOf(' ');
        if (firstSpace <= 0) continue;
        final rest1 = line.substring(firstSpace + 1).trimLeft();
        final secondSpace = rest1.indexOf(' ');
        if (secondSpace <= 0) continue;
        final schema = line.substring(0, firstSpace);
        final key = rest1.substring(0, secondSpace);
        final val = rest1.substring(secondSpace + 1).trim();

        switch ('$schema/$key') {
          case 'org.gnome.system.proxy/mode':
            mode = switch (_unquoteGVariant(val)) {
              'manual' => ProxyMode.manual,
              'auto' => ProxyMode.auto,
              _ => ProxyMode.none,
            };
          case 'org.gnome.system.proxy/use-same-proxy':
            useSame = val == 'true';
          case 'org.gnome.system.proxy/autoconfig-url':
            autoconfigUrl = _unquoteGVariant(val);
          case 'org.gnome.system.proxy/ignore-hosts':
            ignoreHosts = _parseGVariantStringList(val);
          case 'org.gnome.system.proxy.http/enabled':
            httpEnabled = val == 'true';
          case 'org.gnome.system.proxy.http/host':
            httpHost = _unquoteGVariant(val);
          case 'org.gnome.system.proxy.http/port':
            httpPort = int.tryParse(val) ?? 0;
          case 'org.gnome.system.proxy.https/host':
            httpsHost = _unquoteGVariant(val);
          case 'org.gnome.system.proxy.https/port':
            httpsPort = int.tryParse(val) ?? 0;
          case 'org.gnome.system.proxy.ftp/host':
            ftpHost = _unquoteGVariant(val);
          case 'org.gnome.system.proxy.ftp/port':
            ftpPort = int.tryParse(val) ?? 0;
          case 'org.gnome.system.proxy.socks/host':
            socksHost = _unquoteGVariant(val);
          case 'org.gnome.system.proxy.socks/port':
            socksPort = int.tryParse(val) ?? 0;
        }
      }

      return ProxyConfig(
        mode: mode,
        useSameProxy: useSame,
        httpHost: httpHost,
        httpPort: httpPort,
        httpsHost: httpsHost,
        httpsPort: httpsPort,
        ftpHost: ftpHost,
        ftpPort: ftpPort,
        socksHost: socksHost,
        socksPort: socksPort,
        autoconfigUrl: autoconfigUrl,
        ignoreHosts: ignoreHosts,
        httpEnabled: httpEnabled,
        gsettingsAvailable: true,
        kdeSynced: _current.kdeSynced,
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> _writeGSettings(ProxyConfig c) async {
    final modeStr = switch (c.mode) {
      ProxyMode.manual => "'manual'",
      ProxyMode.auto => "'auto'",
      ProxyMode.none => "'none'",
    };
    final ignoreArg = c.ignoreHosts.isEmpty
        ? '@as []'
        : '[${c.ignoreHosts.map(_quoteGVariantStr).join(', ')}]';

    final effHttpsHost = c.effectiveHttpsHost;
    final effHttpsPort = c.effectiveHttpsPort;
    final effFtpHost = c.effectiveFtpHost;
    final effFtpPort = c.effectiveFtpPort;
    final effSocksHost = c.effectiveSocksHost;
    final effSocksPort = c.effectiveSocksPort;

    final calls = <(String, String, String)>[
      ('org.gnome.system.proxy', 'mode', modeStr),
      ('org.gnome.system.proxy', 'use-same-proxy', c.useSameProxy ? 'true' : 'false'),
      ('org.gnome.system.proxy', 'autoconfig-url', _quoteGVariantStr(c.autoconfigUrl)),
      ('org.gnome.system.proxy', 'ignore-hosts', ignoreArg),
      ('org.gnome.system.proxy.http', 'enabled', c.httpEnabled ? 'true' : 'false'),
      ('org.gnome.system.proxy.http', 'host', _quoteGVariantStr(c.httpHost)),
      ('org.gnome.system.proxy.http', 'port', '${c.httpPort.clamp(0, 65535)}'),
      ('org.gnome.system.proxy.https', 'host', _quoteGVariantStr(effHttpsHost)),
      ('org.gnome.system.proxy.https', 'port', '${effHttpsPort.clamp(0, 65535)}'),
      ('org.gnome.system.proxy.ftp', 'host', _quoteGVariantStr(effFtpHost)),
      ('org.gnome.system.proxy.ftp', 'port', '${effFtpPort.clamp(0, 65535)}'),
      ('org.gnome.system.proxy.socks', 'host', _quoteGVariantStr(effSocksHost)),
      ('org.gnome.system.proxy.socks', 'port', '${effSocksPort.clamp(0, 65535)}'),
    ];

    var anyOk = false;
    for (final (schema, key, val) in calls) {
      final ok = await _gsettingsSet(schema, key, val);
      if (ok) anyOk = true;
    }
    return anyOk;
  }

  Future<bool> _gsettingsSet(String schema, String key, String value) async {
    try {
      final res = await Process.run(
        'gsettings',
        ['set', schema, key, value],
      ).timeout(const Duration(seconds: 2));
      return res.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _syncKdeIfNeeded(ProxyConfig cfg) async {
    final existing = await _readKioslaverc();
    if (existing.kdeSynced && cfg.sameSettingsAs(existing)) {
      return true;
    }
    final ok = await _writeKioslaverc(cfg);
    if (ok) unawaited(_notifyKioReparse());
    return ok;
  }

  Future<ProxyConfig> _readKioslaverc() async {
    final f = File(_kioslavercPath);
    if (!await f.exists()) {
      return const ProxyConfig(kdeSynced: false);
    }
    try {
      final lines = await f.readAsLines();
      var inProxyGroup = false;
      final kv = <String, String>{};
      for (final raw in lines) {
        final line = raw.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        if (line.startsWith('[') && line.endsWith(']')) {
          inProxyGroup = line == '[Proxy Settings]';
          continue;
        }
        if (!inProxyGroup) continue;
        final eq = line.indexOf('=');
        if (eq <= 0) continue;
        kv[line.substring(0, eq).trim()] = line.substring(eq + 1).trim();
      }
      if (kv.isEmpty) return const ProxyConfig(kdeSynced: false);

      final proxyType = int.tryParse(kv['ProxyType'] ?? '0') ?? 0;
      final mode = switch (proxyType) {
        1 => ProxyMode.manual,
        2 => ProxyMode.auto,
        _ => ProxyMode.none,
      };
      final (httpHost, httpPort) = _parseKdeEndpoint(kv['httpProxy'] ?? '');
      final (httpsHost, httpsPort) = _parseKdeEndpoint(kv['httpsProxy'] ?? '');
      final (ftpHost, ftpPort) = _parseKdeEndpoint(kv['ftpProxy'] ?? '');
      final (socksHost, socksPort) = _parseKdeEndpoint(kv['socksProxy'] ?? '');
      final pac = kv['Proxy Config Script'] ?? '';
      final noProxy = (kv['NoProxyFor'] ?? '')
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);

      final useSame = httpHost.isNotEmpty &&
          httpHost == httpsHost &&
          httpPort == httpsPort &&
          httpHost == socksHost &&
          httpPort == socksPort;

      return ProxyConfig(
        mode: mode,
        useSameProxy: useSame,
        httpHost: httpHost,
        httpPort: httpPort,
        httpsHost: httpsHost,
        httpsPort: httpsPort,
        ftpHost: ftpHost,
        ftpPort: ftpPort,
        socksHost: socksHost,
        socksPort: socksPort,
        autoconfigUrl: pac,
        ignoreHosts: noProxy.isEmpty
            ? const ['localhost', '127.0.0.0/8', '::1']
            : noProxy,
        httpEnabled: mode == ProxyMode.manual && httpHost.isNotEmpty && httpPort > 0,
        kdeSynced: true,
      );
    } catch (_) {
      return const ProxyConfig(kdeSynced: false);
    }
  }

  Future<bool> _writeKioslaverc(ProxyConfig c) async {
    final proxyType = switch (c.mode) {
      ProxyMode.none => '0',
      ProxyMode.manual => '1',
      ProxyMode.auto => '2',
    };
    final httpVal = _formatKdeEndpoint('http', c.httpHost, c.httpPort);
    final httpsVal = _formatKdeEndpoint(
      'http',
      c.effectiveHttpsHost,
      c.effectiveHttpsPort,
    );
    final ftpVal = _formatKdeEndpoint(
      'http',
      c.effectiveFtpHost,
      c.effectiveFtpPort,
    );
    final socksVal = _formatKdeEndpoint(
      'socks',
      c.effectiveSocksHost,
      c.effectiveSocksPort,
    );
    final noProxyVal = c.ignoreHosts.join(',');

    final entries = <(String, String, String?)>[
      ('ProxyType', proxyType, null),
      ('httpProxy', httpVal, null),
      ('httpsProxy', httpsVal, null),
      ('ftpProxy', ftpVal, null),
      ('socksProxy', socksVal, null),
      ('Proxy Config Script', c.autoconfigUrl, null),
      ('NoProxyFor', noProxyVal, null),
      ('ReversedException', 'false', 'bool'),
    ];

    try {
      await Directory(_configDir).create(recursive: true);
    } catch (_) {}

    // Try KDE kwriteconfig6 first.
    var kwriteOk = true;
    for (final (key, value, type) in entries) {
      try {
        final args = <String>[
          '--file',
          'kioslaverc',
          '--group',
          'Proxy Settings',
          '--key',
          key,
          if (type != null) ...['--type', type],
          value,
        ];
        final res = await Process.run('kwriteconfig6', args)
            .timeout(const Duration(seconds: 2));
        if (res.exitCode != 0) {
          kwriteOk = false;
          break;
        }
      } catch (_) {
        kwriteOk = false;
        break;
      }
    }
    if (kwriteOk) return true;

    // Fallback pure-Dart INI writer for [Proxy Settings].
    try {
      final f = File(_kioslavercPath);
      final existingLines = await f.exists() ? await f.readAsLines() : <String>[];
      final outLines = <String>[];
      var skippedSection = false;
      var inSection = false;
      for (final raw in existingLines) {
        final trimmed = raw.trim();
        if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
          inSection = trimmed == '[Proxy Settings]';
          if (inSection) {
            skippedSection = true;
            continue;
          }
        }
        if (inSection) continue;
        outLines.add(raw);
      }
      if (outLines.isNotEmpty && outLines.last.trim().isNotEmpty) {
        outLines.add('');
      }
      outLines.add('[Proxy Settings]');
      for (final (key, value, _) in entries) {
        outLines.add('$key=$value');
      }
      if (!skippedSection && outLines.isEmpty) return false;
      final tmp = File('$_kioslavercPath.tmp');
      await tmp.writeAsString('${outLines.join('\n')}\n');
      await tmp.rename(_kioslavercPath);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _notifyKioReparse() async {
    try {
      _dbus ??= MarialDbusHub.session;
      await _dbus!.emitSignal(
        path: DBusObjectPath('/KIO/Scheduler'),
        interface: 'org.kde.KIO.Scheduler',
        name: 'reparseSlaveConfiguration',
        values: const [DBusString('')],
      );
    } catch (_) {}
  }

  void _startWatchers() {
    _startDconfDbusWatch();
    try {
      final dir = Directory(_configDir);
      if (dir.existsSync()) {
        _kioWatchSub = dir.watch().listen(
          (event) {
            if (_disposed || _inSelfWriteWindow) return;
            if (!event.path.endsWith('/kioslaverc')) return;
            _scheduleExternalReload(fromKio: true);
          },
          onError: (_) {},
        );
      }
    } catch (_) {}
  }

  void _startDconfDbusWatch() {
    try {
      _dbus ??= MarialDbusHub.session;
      _dconfSignalSub = DBusSignalStream(
        _dbus!,
        interface: 'ca.desrt.dconf.Writer',
        name: 'Notify',
        path: DBusObjectPath('/ca/desrt/dconf/Writer/user'),
      ).listen((sig) {
        if (_disposed) return;
        final prefix = sig.values.isNotEmpty && sig.values[0] is DBusString
            ? (sig.values[0] as DBusString).value
            : '';
        var matches = prefix.startsWith('/system/proxy');
        if (!matches &&
            prefix == '/' &&
            sig.values.length > 1 &&
            sig.values[1] is DBusArray) {
          for (final v in (sig.values[1] as DBusArray).children) {
            if (v is DBusString && v.value.startsWith('system/proxy')) {
              matches = true;
              break;
            }
          }
        }
        if (matches) _scheduleExternalReload(fromKio: false);
      }, onError: (_) {});
    } catch (_) {}
  }

  void _scheduleExternalReload({required bool fromKio}) {
    _watchDebounce?.cancel();
    _watchDebounce = Timer(const Duration(milliseconds: 280), () {
      if (_disposed || (fromKio && _inSelfWriteWindow)) return;
      unawaited(_enqueue(() async {
        if (fromKio && syncDownstream) {
          final kio = await _readKioslaverc();
          if (kio.kdeSynced && !kio.sameSettingsAs(_current)) {
            _markSelfWrite();
            await _writeGSettings(kio);
            _emit(kio.copyWith(
              gsettingsAvailable: _current.gsettingsAvailable,
            ));
            return;
          }
        }
        await _reloadFromPrimary(syncDownstream: syncDownstream);
      }));
    });
  }

  static String _unquoteGVariant(String s) {
    final trimmed = s.trim();
    if (trimmed.length >= 2 &&
        ((trimmed.startsWith("'") && trimmed.endsWith("'")) ||
            (trimmed.startsWith('"') && trimmed.endsWith('"')))) {
      return trimmed.substring(1, trimmed.length - 1);
    }
    return trimmed;
  }

  static List<String> _parseGVariantStringList(String raw) {
    final trimmed = raw.trim();
    if (trimmed == '@as []' || trimmed == '[]') return const [];
    final start = trimmed.indexOf('[');
    final end = trimmed.lastIndexOf(']');
    if (start < 0 || end <= start) return const [];
    final inner = trimmed.substring(start + 1, end).trim();
    if (inner.isEmpty) return const [];
    return [
      for (final part in inner.split(','))
        if (_unquoteGVariant(part).isNotEmpty) _unquoteGVariant(part),
    ];
  }

  static String _sanitizeGVariantStr(String s) =>
      s.replaceAll("'", '').replaceAll('\n', '').replaceAll('\r', '').trim();

  static String _quoteGVariantStr(String s) =>
      "'${_sanitizeGVariantStr(s).replaceAll(r'\', r'\\')}'";

  static String _formatKdeEndpoint(String scheme, String host, int port) {
    final h = host.trim();
    if (h.isEmpty || port <= 0) return '';
    // Official KDE kioslaverc format uses "<scheme>://<host> <port>" (verified
    // with libproxy on Void Linux).
    return '$scheme://$h $port';
  }

  static (String, int) _parseKdeEndpoint(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return ('', 0);
    var body = trimmed;
    final schemeIdx = body.indexOf('://');
    if (schemeIdx >= 0) {
      body = body.substring(schemeIdx + 3);
    }
    final spaceParts = body.split(RegExp(r'\s+'));
    if (spaceParts.length == 2) {
      final port = int.tryParse(spaceParts[1]) ?? 0;
      return (spaceParts[0].trim(), port);
    }
    final colonIdx = body.lastIndexOf(':');
    if (colonIdx > 0) {
      final port = int.tryParse(body.substring(colonIdx + 1).trim()) ?? 0;
      return (body.substring(0, colonIdx).trim(), port);
    }
    return (body.trim(), 0);
  }

  void dispose() {
    _disposed = true;
    _watchDebounce?.cancel();
    unawaited(_dconfSignalSub?.cancel());
    unawaited(_kioWatchSub?.cancel());
    _dbus = null;
    unawaited(_controller.close());
  }
}
