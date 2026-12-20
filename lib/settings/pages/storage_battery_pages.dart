import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../l10n/l10n.dart';
import '../../services/battery_service.dart';
import '../../ui/widgets/marial_button_group.dart';
import '../../ui/widgets/marial_slider.dart';
import '../../ui/widgets/marial_status_icons.dart';
import '../settings_controller.dart';
import '../widgets/expressive_widgets.dart';

class StorageSettingsPage extends StatefulWidget {
  const StorageSettingsPage({
    super.key,
    required this.controller,
    this.onBack,
  });

  final SettingsController controller;
  final VoidCallback? onBack;

  @override
  State<StorageSettingsPage> createState() => _StorageSettingsPageState();
}

class _StorageSettingsPageState extends State<StorageSettingsPage> {
  bool _clearedBanner = false;
  bool _clearArmed = false;
  Timer? _clearArmTimer;

  @override
  void dispose() {
    _clearArmTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final c = widget.controller;
    final root = c.rootStorage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpressivePageHeader(
          title: l10n.settingsCatStorage,
          onBack: widget.onBack,
        ),
        if (root != null)
          ExpressiveSettingsGroup(
            children: [
              ExpressiveSegmentCard(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${root.usedPercent}%',
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 30,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            l10n.settingsStorageFree(
                              formatStorageBytes(root.availableBytes),
                            ),
                            style: TextStyle(
                              color: scheme.primary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          minHeight: 10,
                          value: root.usedFraction,
                          backgroundColor: scheme.surfaceContainerHighest,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l10n.settingsStorageUsed(
                          formatStorageBytes(root.usedBytes),
                          formatStorageBytes(root.totalBytes),
                        ),
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        if (c.storageMounts.isNotEmpty) ...[
          ExpressiveSectionLabel(label: l10n.settingsStoragePartitions),
          ExpressiveSettingsGroup(
            children: [
              for (final m in c.storageMounts)
                ExpressivePreferenceTile(
                  leadingIcon: Icons.storage_rounded,
                  title: m.mountPoint,
                  subtitle: '${m.device} · ${m.fsType}',
                  trailing: Text(
                    '${formatStorageBytes(m.usedBytes)} / ${formatStorageBytes(m.totalBytes)}',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                    ),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        ExpressiveSettingsGroup(
          children: [
            ExpressivePreferenceTile(
              leadingIcon: Icons.content_paste_rounded,
              title: l10n.settingsStorageClipboard,
              subtitle: _clearedBanner
                  ? l10n.settingsStorageClipboardCleared
                  : l10n.settingsStorageClipboardSub(
                      formatStorageBytes(c.clipboardDbBytes),
                    ),
              trailing: FilledButton.tonal(
                style: _clearArmed
                    ? FilledButton.styleFrom(
                        backgroundColor: scheme.errorContainer,
                        foregroundColor: scheme.onErrorContainer,
                      )
                    : null,
                onPressed: () async {
                  if (!_clearArmed) {
                    setState(() => _clearArmed = true);
                    _clearArmTimer?.cancel();
                    _clearArmTimer = Timer(const Duration(seconds: 3), () {
                      if (mounted) setState(() => _clearArmed = false);
                    });
                    return;
                  }
                  _clearArmTimer?.cancel();
                  setState(() => _clearArmed = false);
                  await c.clearUnpinnedClipboardHistory();
                  if (mounted) {
                    setState(() => _clearedBanner = true);
                  }
                },
                child: Text(
                  _clearArmed
                      ? l10n.qsPowerConfirm
                      : l10n.settingsStorageClearClipboard,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class BatterySettingsPage extends StatefulWidget {
  const BatterySettingsPage({
    super.key,
    required this.controller,
    this.onBack,
  });

  final SettingsController controller;
  final VoidCallback? onBack;

  @override
  State<BatterySettingsPage> createState() => _BatterySettingsPageState();
}

class _BatterySettingsPageState extends State<BatterySettingsPage> {
  int? _draftStart;
  int? _draftEnd;
  bool _applyingThresholds = false;
  String? _thresholdFeedback;
  bool _thresholdFeedbackIsError = false;
  Timer? _feedbackTimer;

  @override
  void dispose() {
    _feedbackTimer?.cancel();
    super.dispose();
  }

  void _showFeedback(String message, {required bool isError}) {
    _feedbackTimer?.cancel();
    setState(() {
      _thresholdFeedback = message;
      _thresholdFeedbackIsError = isError;
    });
    _feedbackTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _thresholdFeedback = null);
    });
  }

  String _profileLabel(AppLocalizations l10n, String profile) =>
      marialPowerProfileLabel(l10n, profile);

  IconData _deviceIcon(BatteryDeviceData d) => marialBatteryDeviceIcon(d);

  Widget _buildChargeThresholdCard(
    BuildContext context,
    ChargeThresholdData data,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    const minThreshold = 50;
    const maxThreshold = 100;
    const thresholdSpan = maxThreshold - minThreshold; // 50
    final supportsStart = data.supportsStartThreshold;
    final curStart = (data.startThreshold ?? minThreshold).clamp(
      minThreshold,
      maxThreshold - 5,
    );
    final curEnd = data.endThreshold.clamp(minThreshold, maxThreshold);
    final shownStart = (_draftStart ?? curStart).clamp(
      minThreshold,
      maxThreshold - 5,
    );
    final shownEnd = (_draftEnd ?? curEnd).clamp(
      supportsStart ? (shownStart + 5).clamp(minThreshold + 5, maxThreshold) : minThreshold,
      maxThreshold,
    );
    final isDirty = (supportsStart && shownStart != curStart) ||
        shownEnd != curEnd;

    return ExpressiveSegmentCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.settingsBatteryChargeThresholds,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        supportsStart
                            ? l10n.settingsBatteryChargeRangeSub(
                                shownStart,
                                shownEnd,
                              )
                            : l10n.settingsBatteryChargeEndSub(shownEnd),
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  supportsStart ? '$shownStart% – $shownEnd%' : '$shownEnd%',
                  style: TextStyle(
                    color: isDirty ? scheme.primary : scheme.onSurface,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (supportsStart)
              MarialRangeSlider(
                values: RangeValues(
                  (shownStart - minThreshold) / thresholdSpan,
                  (shownEnd - minThreshold) / thresholdSpan,
                ),
                divisions: thresholdSpan ~/ 5,
                minSeparation: 5 / thresholdSpan,
                enabled: !_applyingThresholds,
                showValueIndicator: true,
                bubbleWidth: 48.0,
                inactiveColor: scheme.surfaceContainerHighest,
                valueIndicatorFormatter: (v) =>
                    '${(minThreshold + v * thresholdSpan).round().clamp(minThreshold, maxThreshold)}%',
                onChanged: (rv) {
                  var nextStart = (minThreshold + rv.start * thresholdSpan)
                      .round()
                      .clamp(minThreshold, maxThreshold - 5);
                  var nextEnd = (minThreshold + rv.end * thresholdSpan)
                      .round()
                      .clamp(minThreshold + 5, maxThreshold);
                  if (nextEnd - nextStart < 5) {
                    if (nextStart != shownStart) {
                      nextStart = (nextEnd - 5).clamp(
                        minThreshold,
                        maxThreshold - 5,
                      );
                    } else {
                      nextEnd = (nextStart + 5).clamp(
                        minThreshold + 5,
                        maxThreshold,
                      );
                    }
                  }
                  setState(() {
                    _draftStart = nextStart;
                    _draftEnd = nextEnd;
                    _thresholdFeedback = null;
                  });
                },
              )
            else
              MarialSlider(
                value: ((shownEnd - minThreshold) / thresholdSpan)
                    .clamp(0.0, 1.0),
                divisions: thresholdSpan ~/ 5,
                showValueIndicator: true,
                bubbleWidth: 48.0,
                inactiveColor: scheme.surfaceContainerHighest,
                valueIndicatorFormatter: (v) =>
                    '${(minThreshold + v * thresholdSpan).round().clamp(minThreshold, maxThreshold)}%',
                onChanged: (v) {
                  if (_applyingThresholds) return;
                  setState(() {
                    _draftEnd = (minThreshold + v * thresholdSpan)
                        .round()
                        .clamp(minThreshold, maxThreshold);
                    _thresholdFeedback = null;
                  });
                },
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (_thresholdFeedback != null)
                  Expanded(
                    child: Text(
                      _thresholdFeedback!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _thresholdFeedbackIsError
                            ? scheme.error
                            : scheme.primary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  )
                else
                  const Spacer(),
                if (isDirty && !_applyingThresholds) ...[
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _draftStart = null;
                        _draftEnd = null;
                        _thresholdFeedback = null;
                      });
                    },
                    child: Text(l10n.settingsBatteryChargeReset),
                  ),
                  const SizedBox(width: 8),
                ],
                FilledButton(
                  onPressed: (!isDirty || _applyingThresholds)
                      ? null
                      : () async {
                          setState(() {
                            _applyingThresholds = true;
                            _thresholdFeedback = null;
                          });
                          final (ok, err) = await widget
                              .controller
                              .batteryService
                              .setChargeThresholds(
                                start: supportsStart ? shownStart : null,
                                end: shownEnd,
                              );
                          if (!mounted) return;
                          setState(() {
                            _applyingThresholds = false;
                            if (ok) {
                              _draftStart = null;
                              _draftEnd = null;
                            }
                          });
                          if (ok) {
                            _showFeedback(
                              l10n.settingsBatteryChargeApplied,
                              isError: false,
                            );
                          } else if (err != null) {
                            _showFeedback(
                              '${l10n.settingsBatteryChargeFailed}: $err',
                              isError: true,
                            );
                          }
                        },
                  child: Text(
                    _applyingThresholds
                        ? l10n.settingsBatteryChargeApplying
                        : l10n.settingsBatteryChargeApply,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final c = widget.controller;
    final bat = c.battery;
    final primary = bat.primaryBattery;
    final threshold = bat.chargeThreshold;
    final profiles = bat.availableProfiles.isNotEmpty
        ? bat.availableProfiles
        : const ['power-saver', 'balanced'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpressivePageHeader(
          title: l10n.settingsCatBattery,
          onBack: widget.onBack,
        ),
        if (primary != null)
          ExpressiveHighlightPulse(
            targetId: 'profile',
            isDefault: true,
            child: ExpressiveSettingsGroup(
              children: [
                ExpressiveSegmentCard(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            primary.isCharging
                                ? Icons.battery_charging_full_rounded
                                : Icons.battery_std_rounded,
                            size: 28,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            l10n.settingsBatteryLevel(primary.percentage),
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 30,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            primary.statusSummary,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          minHeight: 10,
                          value: (primary.percentage / 100.0).clamp(0.0, 1.0),
                          backgroundColor: scheme.surfaceContainerHighest,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (primary.energyRateW > 0.05)
                ExpressivePreferenceTile(
                  leadingIcon: Icons.bolt_rounded,
                  title: l10n.settingsBatteryPowerRate,
                  trailing: Text(
                    '${primary.energyRateW.toStringAsFixed(1)} W',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (primary.temperatureC > 0.5)
                ExpressivePreferenceTile(
                  leadingIcon: Icons.thermostat_rounded,
                  title: l10n.settingsBatteryTemp,
                  trailing: Text(
                    '${primary.temperatureC.toStringAsFixed(1)} °C',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (primary.healthPercent > 0.5)
                ExpressivePreferenceTile(
                  leadingIcon: Icons.favorite_outline_rounded,
                  title: l10n.settingsBatteryHealth,
                  trailing: Text(
                    '${primary.healthPercent.round()}%',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ExpressiveSectionLabel(label: l10n.settingsBatteryProfile),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveSegmentCard(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: MarialButtonGroup<String>(
                  options: [
                    for (final p in profiles)
                      MarialButtonGroupOption(
                        value: p,
                        label: _profileLabel(l10n, p),
                      ),
                  ],
                  selected: profiles.contains(bat.activeProfile)
                      ? bat.activeProfile
                      : profiles.first,
                  onChanged: (v) =>
                      unawaited(c.batteryService.setPowerProfile(v)),
                ),
              ),
            ),
          ],
        ),
        if (threshold != null) ...[
          ExpressiveSectionLabel(label: l10n.settingsBatteryChargeLimit),
          ExpressiveSettingsGroup(
            children: [
              _buildChargeThresholdCard(context, threshold),
              ExpressiveSwitchTile(
                leadingIcon: Icons.percent_rounded,
                title: l10n.settingsBatteryScaleToLimit,
                subtitle: l10n.settingsBatteryScaleToLimitSub(
                  threshold.endThreshold,
                ),
                value: bat.scaleToChargeLimit,
                onChanged: (v) =>
                    unawaited(c.batteryService.setScaleToChargeLimit(v)),
              ),
            ],
          ),
        ],
        if (bat.devices.isNotEmpty) ...[
          ExpressiveSectionLabel(label: l10n.settingsBatteryDevices),
          ExpressiveSettingsGroup(
            children: [
              for (final d in bat.devices)
                ExpressivePreferenceTile(
                  leadingIcon: _deviceIcon(d),
                  title: d.name,
                  subtitle: d.statusSummary,
                  trailing: Text(
                    d.kind == BatteryDeviceKind.linePower
                        ? (d.online ? l10n.qsConnected : l10n.qsDisconnected)
                        : '${d.percentage}%',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
