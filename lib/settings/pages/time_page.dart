import 'dart:async';
import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../services/time_service.dart';
import '../settings_controller.dart';
import '../widgets/expressive_widgets.dart';
import '../../ui/widgets/smooth_scroll_builder.dart';
import 'world_map_data.dart';

class TimeSettingsPage extends StatefulWidget {
  const TimeSettingsPage({
    super.key,
    required this.controller,
    required this.onBack,
  });

  final SettingsController controller;
  final VoidCallback? onBack;

  @override
  State<TimeSettingsPage> createState() => _TimeSettingsPageState();
}

class _TimeSettingsPageState extends State<TimeSettingsPage> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    unawaited(widget.controller.timeService.refresh(loadZones: true));
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _pickTimezone() async {
    final snap = widget.controller.timeService.current;
    final selected = await showDialog<String>(
      context: context,
      builder: (ctx) => _TimezonePickerDialog(
        zones: snap.availableTimezones,
        locations: snap.timezoneLocations,
        current: snap.timezone,
      ),
    );
    if (selected != null && selected.isNotEmpty && selected != snap.timezone) {
      await widget.controller.timeService.setTimezone(selected);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    final next = DateTime(
      picked.year,
      picked.month,
      picked.day,
      _now.hour,
      _now.minute,
      _now.second,
    );
    await widget.controller.timeService.setManualDateTime(next);
    if (mounted) setState(() => _now = DateTime.now());
  }

  Future<void> _pickTime() async {
    final use24 = widget.controller.timeService.use24HourFormat;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_now),
      builder: (ctx, child) {
        final mq = MediaQuery(
          data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: use24),
          child: child!,
        );
        if (use24) return mq;
        return Localizations.override(
          context: ctx,
          delegates: [
            _Force12HourMaterialLocalizationsDelegate(
              MaterialLocalizations.of(ctx),
            ),
          ],
          child: mq,
        );
      },
    );
    if (picked == null) return;
    final next = DateTime(
      _now.year,
      _now.month,
      _now.day,
      picked.hour,
      picked.minute,
      0,
    );
    await widget.controller.timeService.setManualDateTime(next);
    if (mounted) setState(() => _now = DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final ts = widget.controller.timeService;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final isZh = locale.startsWith('zh');

    return ListenableBuilder(
      listenable: ts,
      builder: (context, _) {
        final snap = ts.current;
        final use24 = snap.use24HourFormat;
        final h12 = _now.hour % 12 == 0 ? 12 : _now.hour % 12;
        final isPm = _now.hour >= 12;
        final mm = _now.minute.toString().padLeft(2, '0');
        final ss = _now.second.toString().padLeft(2, '0');
        final timeStr = use24
            ? DateFormat('HH:mm:ss').format(_now)
            : (isZh
                ? '${isPm ? '下午' : '上午'} $h12:$mm:$ss'
                : '$h12:$mm:$ss ${isPm ? 'PM' : 'AM'}');
        final shortTimeStr = use24
            ? DateFormat('HH:mm').format(_now)
            : (isZh
                ? '${isPm ? '下午' : '上午'} $h12:$mm'
                : '$h12:$mm ${isPm ? 'PM' : 'AM'}');
        final dateStr = isZh
            ? DateFormat('yyyy年M月d日 EEEE', 'zh_CN').format(_now)
            : DateFormat('EEEE, MMM d, yyyy', 'en_US').format(_now);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExpressivePageHeader(
              title: l10n.settingsTimeTitle,
              subtitle: l10n.settingsTimeSub,
              onBack: widget.onBack,
            ),
            // Live clock card
            ExpressiveSegmentCard(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            timeStr,
                            style: TextStyle(
                              color: scheme.primary,
                              fontSize: 32,
                              fontWeight: FontWeight.w700,
                              height: 1.05,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            dateStr,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: snap.ntpEnabled && snap.ntpSynced
                            ? scheme.primaryContainer
                            : scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            snap.ntpEnabled
                                ? Icons.sync_rounded
                                : Icons.schedule_rounded,
                            size: 15,
                            color: snap.ntpEnabled && snap.ntpSynced
                                ? scheme.onPrimaryContainer
                                : scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            snap.ntpEnabled
                                ? (snap.ntpSynced
                                    ? l10n.settingsTimeNtpSynced
                                    : l10n.settingsTimeNtpSyncing)
                                : l10n.settingsTimeManual,
                            style: TextStyle(
                              color: snap.ntpEnabled && snap.ntpSynced
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurfaceVariant,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            ExpressiveSettingsGroup(
              children: [
                ExpressiveSwitchTile(
                  leadingIcon: Icons.cloud_sync_rounded,
                  title: l10n.settingsTimeAutoNtp,
                  subtitle: snap.ntpReference.isNotEmpty
                      ? snap.ntpReference
                      : l10n.settingsTimeAutoNtpSub,
                  value: snap.ntpEnabled,
                  onChanged: (v) => unawaited(ts.setNtpEnabled(v)),
                ),
                ExpressivePreferenceTile(
                  leadingIcon: Icons.public_rounded,
                  title: l10n.settingsTimeTimezone,
                  subtitle: snap.timezone,
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => unawaited(_pickTimezone()),
                ),
                ExpressiveSwitchTile(
                  leadingIcon: Icons.timelapse_rounded,
                  title: l10n.settingsTimeUse24Hour,
                  value: use24,
                  onChanged: (v) =>
                      unawaited(widget.controller.setUse24HourFormat(v)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Opacity(
              opacity: snap.ntpEnabled ? 0.5 : 1.0,
              child: ExpressiveSettingsGroup(
                children: [
                  ExpressivePreferenceTile(
                    leadingIcon: Icons.calendar_today_rounded,
                    title: l10n.settingsTimeSetDate,
                    subtitle: DateFormat('yyyy-MM-dd').format(_now),
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: snap.ntpEnabled ? null : () => unawaited(_pickDate()),
                  ),
                  ExpressivePreferenceTile(
                    leadingIcon: Icons.access_time_rounded,
                    title: l10n.settingsTimeSetTime,
                    subtitle: shortTimeStr,
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: snap.ntpEnabled ? null : () => unawaited(_pickTime()),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TimezonePickerDialog extends StatefulWidget {
  const _TimezonePickerDialog({
    required this.zones,
    required this.locations,
    required this.current,
  });

  final List<String> zones;
  final List<TimezoneLocation> locations;
  final String current;

  @override
  State<_TimezonePickerDialog> createState() => _TimezonePickerDialogState();
}

class _TimezonePickerDialogState extends State<_TimezonePickerDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  late String _selectedTz;
  late Map<String, List<String>> _byRegion;
  late List<String> _regions;
  String _query = '';

  static const List<String> _pinnedZones = [
    'Asia/Shanghai',
    'Asia/Tokyo',
    'Asia/Hong_Kong',
    'Asia/Taipei',
    'Asia/Singapore',
    'Europe/London',
    'Europe/Berlin',
    'America/New_York',
    'America/Los_Angeles',
    'UTC',
  ];

  static (String, String) _splitTz(String tz) {
    final slash = tz.indexOf('/');
    if (slash < 0) return (tz, tz);
    return (tz.substring(0, slash), tz.substring(slash + 1));
  }

  @override
  void initState() {
    super.initState();
    _selectedTz = widget.current;
    _byRegion = <String, List<String>>{};
    for (final z in widget.zones) {
      final (region, _) = _splitTz(z);
      _byRegion.putIfAbsent(region, () => <String>[]).add(z);
    }
    _regions = _byRegion.keys.toList()..sort();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  TimezoneLocation? _locationFor(String tz) {
    for (final l in widget.locations) {
      if (l.id == tz) return l;
    }
    return null;
  }

  static bool _pointInRing(
    double lon,
    double lat,
    List<(double, double)> ring,
  ) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final xi = ring[i].$1, yi = ring[i].$2;
      final xj = ring[j].$1, yj = ring[j].$2;
      final denom = (yj - yi) == 0 ? 1e-9 : (yj - yi);
      final intersect = ((yi > lat) != (yj > lat)) &&
          (lon < (xj - xi) * (lat - yi) / denom + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }

  void _selectNearestOnMap(Offset localPos, Size size) {
    if (widget.locations.isEmpty || size.width <= 0 || size.height <= 0) return;
    final lon = (localPos.dx / size.width) * 360.0 - 180.0;
    final lat = 85.0 - (localPos.dy / size.height) * 145.0; // 85N .. -60S

    // Prefer timezones inside the clicked country polygon for accurate selection.
    String? hitIso;
    for (final entry in kNaturalEarthCountries.entries) {
      for (final ring in entry.value) {
        if (_pointInRing(lon, lat, ring)) {
          hitIso = entry.key;
          break;
        }
      }
      if (hitIso != null) break;
    }

    final candidates = (hitIso != null)
        ? widget.locations
            .where((l) => l.countryCodes.contains(hitIso))
            .toList(growable: false)
        : const <TimezoneLocation>[];
    final pool = candidates.isNotEmpty ? candidates : widget.locations;

    TimezoneLocation? best;
    var bestDist = double.infinity;
    for (final loc in pool) {
      final dLat = loc.lat - lat;
      final dLon = loc.lon - lon;
      final dist = dLat * dLat + dLon * dLon;
      if (dist < bestDist) {
        bestDist = dist;
        best = loc;
      }
    }
    if (best != null && best.id != _selectedTz) {
      setState(() => _selectedTz = best!.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (curRegion, _) = _splitTz(_selectedTz);
    final activeRegion = _regions.contains(curRegion)
        ? curRegion
        : (_regions.firstOrNull ?? 'UTC');
    final regionZones = _byRegion[activeRegion] ?? [_selectedTz];

    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? [
            if (_selectedTz.isNotEmpty && widget.zones.contains(_selectedTz))
              _selectedTz,
            for (final p in _pinnedZones)
              if (p != _selectedTz && widget.zones.contains(p)) p,
            for (final z in regionZones)
              if (z != _selectedTz && !_pinnedZones.contains(z)) z,
          ]
        : widget.zones
            .where((z) => z.toLowerCase().contains(q))
            .toList(growable: false);

    final activeLoc = _locationFor(_selectedTz);

    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(l10n.settingsTimeTimezone)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _selectedTz,
              style: TextStyle(
                color: scheme.onPrimaryContainer,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        height: 490,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Interactive zoomable KDE-style World Map with exact country contours
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: 2.15,
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.5,
                  boundaryMargin: EdgeInsets.zero,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final mapSize = Size(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      return GestureDetector(
                        onTapUp: (d) =>
                            _selectNearestOnMap(d.localPosition, mapSize),
                        child: CustomPaint(
                          size: mapSize,
                          painter: _WorldMapTimezonePainter(
                            scheme: scheme,
                            locations: widget.locations,
                            selected: activeLoc,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Separate Region + Zone dropdown selectors (KDE-style)
            Row(
              children: [
                Expanded(
                  flex: 4,
                  child: DropdownButtonFormField<String>(
                    initialValue: activeRegion,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: l10n.settingsTimeRegion,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    items: [
                      for (final r in _regions)
                        DropdownMenuItem(
                          value: r,
                          child: Text(r, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (nextRegion) {
                      if (nextRegion == null) return;
                      final list = _byRegion[nextRegion];
                      if (list == null || list.isEmpty) return;
                      final preferred = list.firstWhere(
                        (z) => _pinnedZones.contains(z),
                        orElse: () => list.first,
                      );
                      setState(() => _selectedTz = preferred);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 6,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('zone-dd:$activeRegion:$_selectedTz'),
                    initialValue: regionZones.contains(_selectedTz)
                        ? _selectedTz
                        : regionZones.first,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: l10n.settingsTimeZoneCity,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    items: [
                      for (final z in regionZones)
                        DropdownMenuItem(
                          value: z,
                          child: Text(
                            _splitTz(z).$2.replaceAll('_', ' '),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (nextTz) {
                      if (nextTz != null) {
                        setState(() => _selectedTz = nextTz);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                hintText: l10n.settingsTimeMapHint,
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 6),
            // Clipped Material avoids ListTile selection Ink bleeding onto siblings while scrolling.
            Expanded(
              child: ClipRect(
                child: Material(
                  type: MaterialType.transparency,
                  child: SmoothScrollBuilder(
                    key: const ValueKey<String>('timezone_picker_scroll'),
                    builder: (context, scrollController) => ListView.builder(
                      controller: scrollController,
                      itemCount: filtered.length,
                    itemBuilder: (context, idx) {
                      final tz = filtered[idx];
                      final selected = tz == _selectedTz;
                      return ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        selected: selected,
                        selectedTileColor:
                            scheme.primaryContainer.withValues(alpha: 0.45),
                        title: Text(
                          tz,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                selected ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                        trailing: selected
                            ? Icon(
                                Icons.check_rounded,
                                size: 18,
                                color: scheme.primary,
                              )
                            : null,
                        onTap: () => setState(() => _selectedTz = tz),
                      );
                    },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.qsActionCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_selectedTz),
          child: Text(l10n.settingsShortcutConfirm),
        ),
      ],
    );
  }
}

class _WorldMapTimezonePainter extends CustomPainter {
  const _WorldMapTimezonePainter({
    required this.scheme,
    required this.locations,
    required this.selected,
  });

  final ColorScheme scheme;
  final List<TimezoneLocation> locations;
  final TimezoneLocation? selected;

  // Equirectangular projection: lon [-180..180], lat [85..-60]
  Offset _project(double lon, double lat, Size size) {
    final x = ((lon + 180.0) / 360.0) * size.width;
    final y = ((85.0 - lat) / 145.0) * size.height;
    return Offset(x, y);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Ocean background
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = scheme.surfaceContainerHighest.withValues(alpha: 0.72),
    );

    // Subtle longitude grid (every 30 deg = 2 hours)
    final gridPaint = Paint()
      ..color = scheme.outlineVariant.withValues(alpha: 0.18)
      ..strokeWidth = 0.6;
    for (var lon = -150.0; lon <= 150.0; lon += 30.0) {
      final x = _project(lon, 0, size).dx;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    final eqY = _project(0, 0, size).dy;
    canvas.drawLine(Offset(0, eqY), Offset(size.width, eqY), gridPaint);

    // Fallback UTC band highlight when selected zone has no matching country polygon.
    final activeCodes = selected?.countryCodes.toSet() ?? const <String>{};
    if (selected != null && activeCodes.isEmpty) {
      final bandCenter = (selected!.lon / 15.0).round() * 15.0;
      final left = _project(math.max(-180, bandCenter - 7.5), 0, size).dx;
      final right = _project(math.min(180, bandCenter + 7.5), 0, size).dx;
      canvas.drawRect(
        Rect.fromLTRB(left, 0, right, size.height),
        Paint()..color = scheme.primary.withValues(alpha: 0.16),
      );
    }

    // All country polygons (Natural Earth 110m Admin-0 — Public Domain)
    final landPaint = Paint()
      ..color = scheme.onSurfaceVariant.withValues(alpha: 0.22)
      ..style = PaintingStyle.fill;
    final coastPaint = Paint()
      ..color = scheme.onSurfaceVariant.withValues(alpha: 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.55;

    final activeLandPaint = Paint()
      ..color = scheme.primary.withValues(alpha: 0.72)
      ..style = PaintingStyle.fill;
    final activeBorderPaint = Paint()
      ..color = scheme.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final activePaths = <Path>[];

    for (final entry in kNaturalEarthCountries.entries) {
      final isHighlighted = activeCodes.contains(entry.key);
      for (final poly in entry.value) {
        final path = Path();
        for (var i = 0; i < poly.length; i++) {
          final pt = _project(poly[i].$1, poly[i].$2, size);
          if (i == 0) {
            path.moveTo(pt.dx, pt.dy);
          } else {
            path.lineTo(pt.dx, pt.dy);
          }
        }
        path.close();
        if (isHighlighted) {
          activePaths.add(path);
        } else {
          canvas.drawPath(path, landPaint);
          canvas.drawPath(path, coastPaint);
        }
      }
    }

    // Draw highlighted country contour(s) on top for crisp borders.
    for (final path in activePaths) {
      canvas.drawPath(path, activeLandPaint);
      canvas.drawPath(path, activeBorderPaint);
    }

    // Active timezone pin
    if (selected != null) {
      final pt = _project(selected!.lon, selected!.lat, size);
      canvas.drawCircle(
        pt,
        8,
        Paint()..color = scheme.onPrimary.withValues(alpha: 0.35),
      );
      canvas.drawCircle(pt, 4.2, Paint()..color = scheme.onPrimary);
      canvas.drawCircle(pt, 2.2, Paint()..color = scheme.primary);
    }
  }

  @override
  bool shouldRepaint(covariant _WorldMapTimezonePainter oldDelegate) =>
      oldDelegate.selected?.id != selected?.id ||
      oldDelegate.scheme != scheme ||
      oldDelegate.locations.length != locations.length;
}

class _Force12HourMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _Force12HourMaterialLocalizationsDelegate(this.inner);

  final MaterialLocalizations inner;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) async =>
      _Force12HourMaterialLocalizations(inner);

  @override
  bool shouldReload(covariant _Force12HourMaterialLocalizationsDelegate old) =>
      old.inner != inner;
}

class _Force12HourMaterialLocalizations extends DefaultMaterialLocalizations {
  _Force12HourMaterialLocalizations(this._inner);

  final MaterialLocalizations _inner;

  @override
  TimeOfDayFormat timeOfDayFormat({bool alwaysUse24HourFormat = false}) =>
      TimeOfDayFormat.a_space_h_colon_mm;

  @override
  String get anteMeridiemAbbreviation => _inner.anteMeridiemAbbreviation;

  @override
  String get postMeridiemAbbreviation => _inner.postMeridiemAbbreviation;

  @override
  String get okButtonLabel => _inner.okButtonLabel;

  @override
  String get cancelButtonLabel => _inner.cancelButtonLabel;

  @override
  String get timePickerDialHelpText => _inner.timePickerDialHelpText;

  @override
  String get timePickerInputHelpText => _inner.timePickerInputHelpText;

  @override
  String get timePickerHourLabel => _inner.timePickerHourLabel;

  @override
  String get timePickerMinuteLabel => _inner.timePickerMinuteLabel;
}
