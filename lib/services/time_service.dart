import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

class TimezoneLocation {
  const TimezoneLocation({
    required this.id,
    required this.lat,
    required this.lon,
    this.countryCodes = const [],
  });

  final String id;
  final double lat; // -90 .. +90
  final double lon; // -180 .. +180
  final List<String> countryCodes;
}

class TimeStatusSnapshot {
  const TimeStatusSnapshot({
    this.timezone = 'UTC',
    this.ntpEnabled = true,
    this.ntpSynced = false,
    this.ntpReference = '',
    this.use24HourFormat = true,
    this.availableTimezones = const [],
    this.timezoneLocations = const [],
  });

  final String timezone;
  final bool ntpEnabled;
  final bool ntpSynced;
  final String ntpReference;
  final bool use24HourFormat;
  final List<String> availableTimezones;
  final List<TimezoneLocation> timezoneLocations;

  TimezoneLocation? locationFor(String tzId) {
    for (final loc in timezoneLocations) {
      if (loc.id == tzId) return loc;
    }
    return null;
  }
}

/// Manages system timezone, manual date/time, 12h/24h preference, world-map
/// coordinates (`zone1970.tab`), and NTP (`chronyd` / `timedatectl`).
class TimeService extends ChangeNotifier {
  TimeStatusSnapshot _current = const TimeStatusSnapshot();
  bool _loading = false;
  bool _disposed = false;

  TimeStatusSnapshot get current => _current;
  bool get loading => _loading;
  bool get use24HourFormat => _current.use24HourFormat;

  String get _prefsPath {
    final home = Platform.environment['HOME'] ?? '/tmp';
    return '$home/.config/marial/time.json';
  }

  Future<void> loadPreferences() async {
    final use24 = await _readUse24HourPref();
    if (_disposed) return;
    if (use24 != _current.use24HourFormat) {
      _current = TimeStatusSnapshot(
        timezone: _current.timezone,
        ntpEnabled: _current.ntpEnabled,
        ntpSynced: _current.ntpSynced,
        ntpReference: _current.ntpReference,
        use24HourFormat: use24,
        availableTimezones: _current.availableTimezones,
        timezoneLocations: _current.timezoneLocations,
      );
      notifyListeners();
    }
  }

  Future<bool> _readUse24HourPref() async {
    try {
      final f = File(_prefsPath);
      if (await f.exists()) {
        final decoded = jsonDecode(await f.readAsString());
        if (decoded is Map && decoded['use24HourFormat'] is bool) {
          return decoded['use24HourFormat'] as bool;
        }
      }
    } catch (_) {}
    return true;
  }

  Future<void> _saveUse24HourPref(bool value) async {
    try {
      final f = File(_prefsPath);
      await f.parent.create(recursive: true);
      await f.writeAsString(jsonEncode({'use24HourFormat': value}));
    } catch (_) {}
  }

  Future<void> setUse24HourFormat(bool value, {bool persist = true}) async {
    if (_current.use24HourFormat == value) return;
    _current = TimeStatusSnapshot(
      timezone: _current.timezone,
      ntpEnabled: _current.ntpEnabled,
      ntpSynced: _current.ntpSynced,
      ntpReference: _current.ntpReference,
      use24HourFormat: value,
      availableTimezones: _current.availableTimezones,
      timezoneLocations: _current.timezoneLocations,
    );
    if (persist) {
      await _saveUse24HourPref(value);
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> refresh({bool loadZones = false}) async {
    if (_disposed) return;
    _loading = true;
    notifyListeners();

    final tz = await _readTimezone();
    final (ntpEnabled, ntpSynced, ntpRef) = await _readNtpStatus();
    final use24 = await _readUse24HourPref();
    var zones = _current.availableTimezones;
    var locs = _current.timezoneLocations;
    if (loadZones || zones.isEmpty) {
      zones = await _listTimezones();
      locs = await _loadZoneCoordinates();
    }

    if (_disposed) return;
    _current = TimeStatusSnapshot(
      timezone: tz,
      ntpEnabled: ntpEnabled,
      ntpSynced: ntpSynced,
      ntpReference: ntpRef,
      use24HourFormat: use24,
      availableTimezones: zones,
      timezoneLocations: locs,
    );
    _loading = false;
    notifyListeners();
  }

  Future<String> _readTimezone() async {
    try {
      final link = Link('/etc/localtime');
      if (await link.exists()) {
        final target = await link.resolveSymbolicLinks();
        const marker = '/zoneinfo/';
        final idx = target.indexOf(marker);
        if (idx >= 0) {
          return target.substring(idx + marker.length);
        }
      }
    } catch (_) {}
    try {
      final f = File('/etc/timezone');
      if (await f.exists()) {
        final s = (await f.readAsString()).trim();
        if (s.isNotEmpty) return s;
      }
    } catch (_) {}
    return DateTime.now().timeZoneName;
  }

  Future<(bool, bool, String)> _readNtpStatus() async {
    if (await Directory('/var/service/chronyd').exists()) {
      final hasDownFile = await File('/var/service/chronyd/down').exists();
      var running = !hasDownFile;
      var synced = false;
      var ref = '';
      try {
        final res = await Process.run('chronyc', const ['tracking'])
            .timeout(const Duration(seconds: 2));
        if (res.exitCode == 0) {
          running = true;
          final lines = '${res.stdout}'.split('\n');
          for (final line in lines) {
            if (line.startsWith('Reference ID')) {
              final parts = line.split(':');
              if (parts.length >= 2) ref = parts.sublist(1).join(':').trim();
            } else if (line.startsWith('Leap status')) {
              synced = line.contains('Normal');
            }
          }
        } else if (!hasDownFile) {
          running = false;
        }
      } catch (_) {
        if (!hasDownFile) running = false;
      }
      return (running, synced, ref);
    }

    try {
      final res = await Process.run(
        'timedatectl',
        const ['show', '-p', 'NTP', '-p', 'NTPSynchronized', '--value'],
      ).timeout(const Duration(seconds: 2));
      if (res.exitCode == 0) {
        final lines = '${res.stdout}'.trim().split('\n');
        final enabled = lines.isNotEmpty && lines[0].trim() == 'yes';
        final synced = lines.length > 1 && lines[1].trim() == 'yes';
        return (enabled, synced, '');
      }
    } catch (_) {}

    return (false, false, '');
  }

  Future<List<String>> _listTimezones() async {
    const commonRegions = {
      'Africa',
      'America',
      'Antarctica',
      'Arctic',
      'Asia',
      'Atlantic',
      'Australia',
      'Europe',
      'Indian',
      'Pacific',
    };
    final result = <String>['UTC'];
    final root = Directory('/usr/share/zoneinfo');
    if (!await root.exists()) return result;

    try {
      for (final region in commonRegions) {
        final dir = Directory('/usr/share/zoneinfo/$region');
        if (!await dir.exists()) continue;
        await for (final entity
            in dir.list(recursive: true, followLinks: false)) {
          if (entity is File) {
            final rel = entity.path.replaceFirst('/usr/share/zoneinfo/', '');
            result.add(rel);
          }
        }
      }
      result.sort();
    } catch (_) {}
    return result;
  }

  static (double, double)? _parseIso6709(String raw) {
    // Format: ±DDMM±DDDMM or ±DDMMSS±DDDMMSS
    final m = RegExp(
      r'^([+-])(\d{2})(\d{2})(\d{2})?([+-])(\d{3})(\d{2})(\d{2})?$',
    ).firstMatch(raw.trim());
    if (m == null) return null;
    final latSign = m.group(1) == '-' ? -1.0 : 1.0;
    final latD = int.parse(m.group(2)!);
    final latM = int.parse(m.group(3)!);
    final latS = m.group(4) != null ? int.parse(m.group(4)!) : 0;
    final lonSign = m.group(5) == '-' ? -1.0 : 1.0;
    final lonD = int.parse(m.group(6)!);
    final lonM = int.parse(m.group(7)!);
    final lonS = m.group(8) != null ? int.parse(m.group(8)!) : 0;
    final lat = latSign * (latD + latM / 60.0 + latS / 3600.0);
    final lon = lonSign * (lonD + lonM / 60.0 + lonS / 3600.0);
    return (lat, lon);
  }

  Future<List<TimezoneLocation>> _loadZoneCoordinates() async {
    final out = <TimezoneLocation>[];
    for (final path in const [
      '/usr/share/zoneinfo/zone1970.tab',
      '/usr/share/zoneinfo/zone.tab',
    ]) {
      final f = File(path);
      if (!await f.exists()) continue;
      try {
        final lines = await f.readAsLines();
        for (final line in lines) {
          if (line.isEmpty || line.startsWith('#')) continue;
          final parts = line.split('\t');
          if (parts.length < 3) continue;
          final coords = _parseIso6709(parts[1]);
          if (coords == null) continue;
          final codes = parts[0]
              .split(',')
              .map((c) => c.trim().toUpperCase())
              .where((c) => c.length == 2)
              .toList(growable: false);
          out.add(
            TimezoneLocation(
              id: parts[2].trim(),
              lat: coords.$1,
              lon: coords.$2,
              countryCodes: codes,
            ),
          );
        }
        if (out.isNotEmpty) break;
      } catch (_) {}
    }
    return out;
  }

  Future<bool> setNtpEnabled(bool enabled) async {
    var ok = false;
    if (await Directory('/var/service/chronyd').exists()) {
      try {
        final script = enabled
            ? 'rm -f /var/service/chronyd/down && sv up chronyd'
            : 'touch /var/service/chronyd/down && sv down chronyd';
        final res = await Process.run(
          'pkexec',
          ['sh', '-c', script],
        ).timeout(const Duration(seconds: 60));
        ok = res.exitCode == 0;
      } catch (_) {}
    } else {
      try {
        final res = await Process.run(
          'timedatectl',
          ['set-ntp', enabled ? 'true' : 'false'],
        ).timeout(const Duration(seconds: 60));
        ok = res.exitCode == 0;
      } catch (_) {}
    }
    await refresh();
    return ok;
  }

  Future<bool> setTimezone(String tz) async {
    final zonePath = '/usr/share/zoneinfo/$tz';
    if (!await File(zonePath).exists()) return false;
    var ok = false;
    try {
      final res = await Process.run(
        'pkexec',
        ['ln', '-sfn', zonePath, '/etc/localtime'],
      ).timeout(const Duration(seconds: 60));
      ok = res.exitCode == 0;
    } catch (_) {}
    await refresh();
    return ok;
  }

  Future<bool> setManualDateTime(DateTime dt) async {
    String two(int n) => n.toString().padLeft(2, '0');
    final formatted =
        '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
    try {
      final res = await Process.run(
        'pkexec',
        ['sh', '-c', 'date -s "$formatted" && (hwclock -w || true)'],
      ).timeout(const Duration(seconds: 60));
      if (res.exitCode == 0) {
        await refresh();
        return true;
      }
    } catch (_) {}
    return false;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
