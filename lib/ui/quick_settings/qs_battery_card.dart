part of 'quick_settings_panel.dart';

String _batteryTileSubtitle(
  AppLocalizations l10n,
  QuickSettingsController c,
) {
  final primary = c.primaryBattery;
  final prof = marialPowerProfileLabel(l10n, c.activePowerProfile);
  if (primary == null) return prof;
  return '${primary.statusSummary} · $prof';
}

class _ExpandedBatteryCard extends StatelessWidget {
  const _ExpandedBatteryCard({
    required this.controller,
    required this.targetWidth,
    required this.targetHeight,
    required this.sourceCompact,
    required this.sourceWidth,
    required this.borderRadius,
    required this.expandProgress,
    required this.onCollapse,
  });

  final QuickSettingsController controller;
  final double targetWidth;
  final double targetHeight;
  final bool sourceCompact;
  final double sourceWidth;
  final double borderRadius;
  final double expandProgress;
  final VoidCallback onCollapse;

  IconData _deviceIcon(BatteryDeviceData d) => switch (d.kind) {
        BatteryDeviceKind.systemBattery =>
          marialBatteryIcon(d.percentage, d.isCharging),
        BatteryDeviceKind.stylus => Icons.edit_rounded,
        BatteryDeviceKind.mouse => Icons.mouse_rounded,
        BatteryDeviceKind.keyboard => Icons.keyboard_rounded,
        BatteryDeviceKind.headset => Icons.headphones_rounded,
        BatteryDeviceKind.phone => Icons.smartphone_rounded,
        BatteryDeviceKind.linePower => Icons.power_rounded,
        BatteryDeviceKind.other => Icons.battery_std_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final t = expandProgress.clamp(0.0, 1.0);
    final bodyOpacity = ((t - 0.22) / 0.78).clamp(0.0, 1.0);
    final primary = controller.primaryBattery;
    final devices = controller.batteryDevices;
    final profiles = controller.availablePowerProfiles.isNotEmpty
        ? controller.availablePowerProfiles
        : const ['power-saver', 'balanced'];
    final tileActive = controller.batteryCharging ||
        controller.activePowerProfile == 'power-saver' ||
        controller.activePowerProfile == 'performance';

    final headerHeight = lerpDouble(60.0, 56.0, t)!;
    const endIconRect = Rect.fromLTWH(16.0, 11.0, 34.0, 34.0);
    final startCenteredX = ((sourceWidth - 44.0) / 2.0).clamp(8.0, 48.0);
    final startIconX = sourceCompact ? startCenteredX : 8.0;
    final startIconRect = Rect.fromLTWH(startIconX, 8.0, 44.0, 44.0);
    final curIconSlotRect = Rect.lerp(startIconRect, endIconRect, t)!;

    final cardColor = Color.lerp(
          MarialShadeColors.surfaceEffect1(scheme),
          scheme.surfaceContainer,
          t,
        ) ??
        scheme.surfaceContainer;
    final titleColor = Color.lerp(
          tileActive ? scheme.onPrimary : scheme.onSurface,
          scheme.onSurface,
          t,
        ) ??
        scheme.onSurface;
    final subColor = Color.lerp(
          tileActive
              ? scheme.onPrimary.withValues(alpha: 0.8)
              : scheme.onSurfaceVariant,
          scheme.onSurfaceVariant,
          t,
        ) ??
        scheme.onSurfaceVariant;
    final Rect curBlockRect;
    final double curBlockRadius;
    final Color blockBg;
    final Color iconFg;
    if (tileActive) {
      curBlockRect = Rect.lerp(
        Rect.fromLTWH(0.0, 0.0, sourceWidth, 60.0),
        endIconRect,
        t,
      )!;
      curBlockRadius = lerpDouble(16.0, 17.0, t)!;
      blockBg = scheme.primary;
      iconFg = scheme.onPrimary;
    } else {
      curBlockRect = curIconSlotRect;
      curBlockRadius = lerpDouble(22.0, 17.0, t)!;
      final dstBg = scheme.surfaceContainerHigh;
      blockBg = dstBg.withValues(alpha: dstBg.a * t);
      iconFg = Color.lerp(scheme.onSurface, scheme.onSurfaceVariant, t)!;
    }
    final headerIconSize =
        lerpDouble(sourceCompact ? 24.0 : 20.0, 18.0, t)!;
    final headerTitleSize = lerpDouble(13.0, 14.0, t)!;
    final headerSubSize = lerpDouble(11.0, 11.5, t)!;
    final headerTextOpacity =
        sourceCompact ? ((t - 0.15) / 0.65).clamp(0.0, 1.0) : 1.0;
    final textStartX = sourceCompact ? (startCenteredX + 44.0 + 10.0) : 62.0;
    final textLeft = lerpDouble(textStartX, 60.0, t)!;
    final startTextWidth = math.max(40.0, sourceWidth - textStartX - 12.0);
    final endTextWidth = math.max(80.0, targetWidth - 60.0 - 16.0 - 78.0);
    final textWidth = lerpDouble(startTextWidth, endTextWidth, t)!;

    return Material(
      color: cardColor,
      elevation: (isDark ? 12 : 6) * t,
      shadowColor: Colors.black.withValues(alpha: (isDark ? 0.55 : 0.18) * t),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.9 * t),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: targetWidth,
        maxWidth: targetWidth,
        minHeight: targetHeight,
        maxHeight: targetHeight,
        child: SizedBox(
          width: targetWidth,
          height: targetHeight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Unified morphing header matching Internet / Bluetooth expanded cards
              SizedBox(
                height: headerHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fromRect(
                      rect: curBlockRect,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: blockBg,
                            borderRadius: BorderRadius.circular(curBlockRadius),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fromRect(
                      rect: curIconSlotRect,
                      child: Center(
                        child: VerticalBatterySymbolIcon(
                          percent: primary?.percentage ?? 100,
                          charging: primary?.isCharging ?? false,
                          powerProfile: controller.activePowerProfile,
                          size: headerIconSize,
                          color: iconFg,
                        ),
                      ),
                    ),
                    Positioned(
                      left: textLeft,
                      width: textWidth,
                      top: 0,
                      bottom: 0,
                      child: Opacity(
                        opacity: headerTextOpacity,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              primary != null
                                  ? l10n.qsBatteryPercentTitle(
                                      primary.percentage,
                                    )
                                  : l10n.qsTileBattery,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: titleColor,
                                fontSize: headerTitleSize,
                                fontWeight: FontWeight.w600,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              primary?.statusSummary ??
                                  l10n.batteryNoneDetected,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: subColor,
                                fontSize: headerSubSize,
                                fontWeight: FontWeight.w500,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 16,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: IgnorePointer(
                          ignoring: bodyOpacity < 0.2,
                          child: Opacity(
                            opacity: bodyOpacity,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Tooltip(
                                  message: l10n.settingsTitle,
                                  child: Material(
                                    color: scheme.surfaceContainerHigh,
                                    shape: const CircleBorder(),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () =>
                                          controller.openSettings('battery'),
                                      child: SizedBox(
                                        width: 32,
                                        height: 32,
                                        child: Icon(
                                          Icons.settings_outlined,
                                          size: 16,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Material(
                                  color: scheme.surfaceContainerHigh,
                                  shape: const CircleBorder(),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: onCollapse,
                                    child: SizedBox(
                                      width: 32,
                                      height: 32,
                                      child: Icon(
                                        Icons.keyboard_arrow_up_rounded,
                                        size: 18,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (bodyOpacity > 0.01)
                Expanded(
                  child: Opacity(
                    opacity: bodyOpacity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Divider(
                          height: 1,
                          color: scheme.outlineVariant.withValues(alpha: 0.6),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                  // Telemetry metrics row
                  if (primary != null &&
                      (primary.energyRateW > 0.05 ||
                          primary.temperatureC > 0.5 ||
                          primary.healthPercent > 0.5)) ...[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (primary.energyRateW > 0.05)
                          _BatteryMetricChip(
                            label:
                                '${primary.energyRateW.toStringAsFixed(1)} W',
                          ),
                        if (primary.voltageV > 0.5)
                          _BatteryMetricChip(
                            label: '${primary.voltageV.toStringAsFixed(2)} V',
                          ),
                        if (primary.temperatureC > 0.5)
                          _BatteryMetricChip(
                            label:
                                '${primary.temperatureC.toStringAsFixed(1)}°C',
                          ),
                        if (primary.healthPercent > 0.5)
                          _BatteryMetricChip(
                            label: l10n.batteryHealth(
                              primary.healthPercent.round(),
                            ),
                          ),
                        if (primary.chargeCycles > 0)
                          _BatteryMetricChip(
                            label: l10n.batteryCycles(primary.chargeCycles),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                  // Power Mode switcher (PowerDevil / power-profiles-daemon)
                  const SizedBox(height: 12),
                  Text(
                    l10n.batteryPowerMode,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  MarialButtonGroup<String>(
                    height: 36,
                    fontSize: 12,
                    iconSize: 15,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    options: [
                      for (final p in profiles)
                        MarialButtonGroupOption(
                          value: p,
                          label: marialPowerProfileLabel(l10n, p),
                          icon: switch (p) {
                            'power-saver' => Symbols.battery_plus_rounded,
                            'performance' => Symbols.speed_rounded,
                            _ => Icons.balance_rounded,
                          },
                        ),
                    ],
                    selected: profiles.contains(controller.activePowerProfile)
                        ? controller.activePowerProfile
                        : profiles.first,
                    onChanged: (p) => controller.setPowerProfile(p),
                  ),
                  const SizedBox(height: 12),
                  Divider(
                    height: 1,
                    color: scheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                  const SizedBox(height: 8),
                  // Device list
                  Expanded(
                    child: devices.isEmpty
                        ? Center(
                            child: Text(
                              l10n.batteryNoDevices,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: EdgeInsets.zero,
                            itemCount: devices.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 4),
                            itemBuilder: (context, idx) {
                              final d = devices[idx];
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerHighest
                                      .withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    if (d.kind ==
                                        BatteryDeviceKind.systemBattery)
                                      VerticalBatterySymbolIcon(
                                        percent: d.percentage,
                                        charging: d.isCharging,
                                        powerProfile:
                                            controller.activePowerProfile,
                                        showModeOverride: false,
                                        size: 18,
                                        color: d.isCharging || d.online
                                            ? scheme.primary
                                            : scheme.onSurfaceVariant,
                                      )
                                    else
                                      Icon(
                                        _deviceIcon(d),
                                        size: 17,
                                        color: d.isCharging || d.online
                                            ? scheme.primary
                                            : scheme.onSurfaceVariant,
                                      ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            d.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: scheme.onSurface,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          Text(
                                            d.statusSummary,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: scheme.onSurfaceVariant,
                                              fontSize: 10.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (d.kind != BatteryDeviceKind.linePower)
                                      Text(
                                        '${d.percentage}%',
                                        style: TextStyle(
                                          color: scheme.onSurface,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BatteryMetricChip extends StatelessWidget {
  const _BatteryMetricChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 10.5,
          fontWeight: FontWeight.w500,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
