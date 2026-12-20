import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import '../l10n/l10n.dart';

class AudioDeviceData {
  const AudioDeviceData({
    required this.id,
    required this.nodeName,
    required this.name,
    required this.subtitle,
    required this.isInput,
    required this.volume,
    required this.muted,
    required this.isDefault,
  });

  final String id; // PipeWire numeric node id as string
  final String nodeName;
  final String name;
  final String subtitle;
  final bool isInput;
  final double volume; // 0.0 .. 1.0 (cubic perceptual scale matching wpctl)
  final bool muted;
  final bool isDefault;
}

/// PipeWire audio control service using `pw-dump` + `wpctl` + `pw-mon`.
/// Strictly control-only (never plays audio streams or test sounds).
class AudioService {
  final StreamController<List<AudioDeviceData>> _controller =
      StreamController<List<AudioDeviceData>>.broadcast();

  Process? _monProc;
  Timer? _debounce;
  Timer? _pollTimer;
  bool _disposed = false;
  bool _refreshing = false;
  bool _refreshQueued = false;
  DateTime _suppressMonitorUntil = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastRefreshAt = DateTime.fromMillisecondsSinceEpoch(0);
  final Map<String, double> _pendingVolumes = {};
  final Set<String> _writingVolume = {};
  final Map<String, bool> _knownMuted = {};

  List<AudioDeviceData> _devices = const [];

  Stream<List<AudioDeviceData>> get devices => _controller.stream;
  List<AudioDeviceData> get currentDevices => _devices;

  Future<void> start() async {
    if (_disposed) return;
    await refresh();
    _startMonitor();
    // Lightweight fallback poll only if the event monitor isn't running.
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_monProc == null) {
        _startMonitor();
        unawaited(refresh());
      }
    });
  }

  void _startMonitor() {
    if (_disposed || _monProc != null) return;
    // Use `pactl subscribe` and filter strictly to sink/source/server/card
    // events so short-lived PipeWire clients (including `pw-dump` itself)
    // never trigger a self-sustaining refresh storm.
    Process.start('pactl', const ['subscribe']).then((proc) {
      if (_disposed) {
        proc.kill();
        return;
      }
      _monProc = proc;
      proc.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) {
          if (DateTime.now().isBefore(_suppressMonitorUntil)) return;
          if (line.contains(' on sink ') ||
              line.contains(' on source ') ||
              line.contains(' on server ') ||
              line.contains(' on card ')) {
            _scheduleRefresh();
          }
        },
        onDone: () {
          if (_monProc == proc) _monProc = null;
        },
        onError: (_) {
          if (_monProc == proc) _monProc = null;
        },
      );
      proc.stderr.drain<void>();
      proc.exitCode.then((_) {
        if (_monProc == proc) _monProc = null;
      });
    }).catchError((_) {});
  }

  void _scheduleRefresh() {
    if (_disposed) return;
    if (_refreshing) {
      _refreshQueued = true;
      return;
    }
    if (_debounce?.isActive == true) return;
    const minInterval = Duration(milliseconds: 45);
    final elapsed = DateTime.now().difference(_lastRefreshAt);
    final delay = elapsed >= minInterval ? Duration.zero : minInterval - elapsed;
    _debounce = Timer(delay, () {
      unawaited(refresh());
    });
  }

  Future<void> refresh() async {
    if (_disposed) return;
    if (_refreshing) {
      _refreshQueued = true;
      return;
    }
    _refreshing = true;
    _lastRefreshAt = DateTime.now();
    try {
      final res = await Process.run('pw-dump', const [])
          .timeout(const Duration(seconds: 2));
      if (res.exitCode != 0) return;
      final raw = res.stdout as String;
      final l10n = MarialL10n.current;
      final labels = (
        bt: l10n.audioTransportBluetooth,
        usb: l10n.audioTransportUsb,
        builtIn: l10n.audioTransportBuiltIn,
        input: l10n.audioDirInput,
        output: l10n.audioDirOutput,
      );
      final parsed = await Isolate.run(() => _parsePwDump(raw, labels));
      if (parsed == null || _disposed) return;

      for (final d in parsed) {
        _knownMuted[d.id] = d.muted;
      }
      if (_audioDeviceListEquals(_devices, parsed)) return;
      _devices = parsed;
      _emit();
    } catch (_) {
      // PipeWire unavailable.
    } finally {
      _refreshing = false;
      if (_refreshQueued) {
        _refreshQueued = false;
        unawaited(refresh());
      }
    }
  }

  Future<void> setVolume(String deviceId, double value) async {
    final clamped = value.clamp(0.0, 1.0);
    _pendingVolumes[deviceId] = clamped;
    _suppressMonitorUntil =
        DateTime.now().add(const Duration(milliseconds: 550));
    if (_writingVolume.contains(deviceId)) return;
    _writingVolume.add(deviceId);
    try {
      while (_pendingVolumes.containsKey(deviceId) && !_disposed) {
        final next = _pendingVolumes.remove(deviceId)!;
        _suppressMonitorUntil =
            DateTime.now().add(const Duration(milliseconds: 550));
        await Process.run(
          'wpctl',
          ['set-volume', deviceId, next.toStringAsFixed(3)],
        ).timeout(const Duration(seconds: 2));
        final shouldMute = next <= 0.005;
        if (_knownMuted[deviceId] != shouldMute) {
          _knownMuted[deviceId] = shouldMute;
          await Process.run(
            'wpctl',
            ['set-mute', deviceId, shouldMute ? '1' : '0'],
          ).timeout(const Duration(seconds: 2));
        }
        if (_pendingVolumes.containsKey(deviceId)) {
          await Future<void>.delayed(const Duration(milliseconds: 24));
        }
      }
      // Schedule a single post-drag sync after scrubbing settles.
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 450), () {
        if (!_disposed && _writingVolume.isEmpty) {
          unawaited(refresh());
        }
      });
    } catch (_) {
    } finally {
      _writingVolume.remove(deviceId);
    }
  }

  Future<void> setMute(String deviceId, bool mute) async {
    _knownMuted[deviceId] = mute;
    _suppressMonitorUntil =
        DateTime.now().add(const Duration(milliseconds: 350));
    try {
      await Process.run(
        'wpctl',
        ['set-mute', deviceId, mute ? '1' : '0'],
      ).timeout(const Duration(seconds: 2));
      _scheduleRefresh();
    } catch (_) {}
  }

  Future<void> setDefault(String deviceId) async {
    try {
      await Process.run('wpctl', ['set-default', deviceId])
          .timeout(const Duration(seconds: 2));
      _scheduleRefresh();
    } catch (_) {}
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(_devices);
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _debounce?.cancel();
    _pollTimer?.cancel();
    _monProc?.kill();
    _monProc = null;
    await _controller.close();
  }
}

bool _audioDeviceListEquals(List<AudioDeviceData> a, List<AudioDeviceData> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    final x = a[i];
    final y = b[i];
    if (x.id != y.id ||
        x.nodeName != y.nodeName ||
        x.name != y.name ||
        x.subtitle != y.subtitle ||
        x.isInput != y.isInput ||
        x.volume != y.volume ||
        x.muted != y.muted ||
        x.isDefault != y.isDefault) {
      return false;
    }
  }
  return true;
}

typedef _AudioLabels = ({
  String bt,
  String usb,
  String builtIn,
  String input,
  String output,
});

String _buildAudioSubtitle(
  String api,
  String bus,
  String mediaClass,
  _AudioLabels labels,
) {
  final parts = <String>[];
  if (api == 'bluez5' || bus == 'bluetooth') {
    parts.add(labels.bt);
  } else if (bus == 'usb') {
    parts.add(labels.usb);
  } else if (api == 'alsa') {
    parts.add(labels.builtIn);
  }
  parts.add(mediaClass == 'Audio/Source' ? labels.input : labels.output);
  return parts.join(' · ');
}

List<AudioDeviceData>? _parsePwDump(String raw, _AudioLabels labels) {
  final decoded = jsonDecode(raw);
  if (decoded is! List) return null;

  String? defaultSinkName;
  String? defaultSourceName;

  // Pass 1: find default sink/source names from PipeWire Metadata.
  for (final obj in decoded) {
    if (obj is! Map<String, dynamic>) continue;
    if (obj['type'] != 'PipeWire:Interface:Metadata') continue;
    final props = obj['props'] as Map<String, dynamic>?;
    if (props?['metadata.name'] != 'default') continue;
    final metadata = obj['metadata'] as List<dynamic>?;
    if (metadata == null) continue;
    for (final entry in metadata) {
      if (entry is! Map<String, dynamic>) continue;
      final key = entry['key'] as String?;
      final val = entry['value'];
      final name = val is Map<String, dynamic> ? val['name'] as String? : null;
      if (name == null || name.isEmpty) continue;
      if (key == 'default.audio.sink' ||
          (key == 'default.configured.audio.sink' && defaultSinkName == null)) {
        defaultSinkName = name;
      } else if (key == 'default.audio.source' ||
          (key == 'default.configured.audio.source' &&
              defaultSourceName == null)) {
        defaultSourceName = name;
      }
    }
  }

  // Pass 2: collect Audio/Sink and Audio/Source nodes.
  final parsed = <AudioDeviceData>[];
  for (final obj in decoded) {
    if (obj is! Map<String, dynamic>) continue;
    if (obj['type'] != 'PipeWire:Interface:Node') continue;
    final id = obj['id'];
    final info = obj['info'] as Map<String, dynamic>?;
    final props = info?['props'] as Map<String, dynamic>?;
    if (id == null || props == null) continue;

    final mediaClass = props['media.class'] as String? ?? '';
    final isSink = mediaClass == 'Audio/Sink';
    final isSource = mediaClass == 'Audio/Source';
    if (!isSink && !isSource) continue;

    final nodeName = props['node.name'] as String? ?? '';
    final nick = props['node.nick'] as String? ?? '';
    final desc = props['node.description'] as String? ?? '';
    final displayName =
        desc.isNotEmpty ? desc : (nick.isNotEmpty ? nick : nodeName);
    final api = props['device.api'] as String? ?? '';
    final bus = props['device.bus'] as String? ?? '';
    final subtitle = _buildAudioSubtitle(api, bus, mediaClass, labels);

    // Extract cubic volume & mute from info.params.Props if present.
    var volume = 1.0;
    var muted = false;
    final params = info?['params'] as Map<String, dynamic>?;
    final paramProps = params?['Props'] as List<dynamic>?;
    if (paramProps != null) {
      for (final p in paramProps) {
        if (p is! Map<String, dynamic>) continue;
        if (p['mute'] is bool) {
          muted = p['mute'] as bool;
        }
        final chVols = p['channelVolumes'] as List<dynamic>?;
        if (chVols != null && chVols.isNotEmpty) {
          final avgLinear = chVols
                  .whereType<num>()
                  .fold<double>(0.0, (a, b) => a + b.toDouble()) /
              chVols.length;
          // PipeWire stores linear gain; wpctl uses cubic perceptual scale.
          volume = math.pow(avgLinear.clamp(0.0, 1.0), 1.0 / 3.0).toDouble();
        } else if (p['volume'] is num) {
          final lin = (p['volume'] as num).toDouble().clamp(0.0, 1.0);
          volume = math.pow(lin, 1.0 / 3.0).toDouble();
        }
      }
    }

    final isDefault = isSink
        ? (defaultSinkName != null && nodeName == defaultSinkName)
        : (defaultSourceName != null && nodeName == defaultSourceName);

    parsed.add(
      AudioDeviceData(
        id: '$id',
        nodeName: nodeName,
        name: displayName,
        subtitle: subtitle,
        isInput: isSource,
        volume: volume.clamp(0.0, 1.0),
        muted: muted,
        isDefault: isDefault,
      ),
    );
  }

  // Ensure at least one sink/source is marked default if PipeWire has nodes.
  if (parsed.any((d) => !d.isInput) &&
      !parsed.any((d) => !d.isInput && d.isDefault)) {
    final idx = parsed.indexWhere((d) => !d.isInput);
    final d = parsed[idx];
    parsed[idx] = AudioDeviceData(
      id: d.id,
      nodeName: d.nodeName,
      name: d.name,
      subtitle: d.subtitle,
      isInput: d.isInput,
      volume: d.volume,
      muted: d.muted,
      isDefault: true,
    );
  }
  if (parsed.any((d) => d.isInput) &&
      !parsed.any((d) => d.isInput && d.isDefault)) {
    final idx = parsed.indexWhere((d) => d.isInput);
    final d = parsed[idx];
    parsed[idx] = AudioDeviceData(
      id: d.id,
      nodeName: d.nodeName,
      name: d.name,
      subtitle: d.subtitle,
      isInput: d.isInput,
      volume: d.volume,
      muted: d.muted,
      isDefault: true,
    );
  }

  return parsed;
}
