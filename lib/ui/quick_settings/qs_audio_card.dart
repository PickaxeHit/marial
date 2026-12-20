part of 'quick_settings_panel.dart';

class _ExpandedAudioCard extends StatefulWidget {
  const _ExpandedAudioCard({
    required this.controller,
    required this.targetHeight,
    required this.borderRadius,
    required this.expandProgress,
    required this.onCollapse,
  });

  final QuickSettingsController controller;
  final double targetHeight;
  final double borderRadius;
  final double expandProgress;
  final VoidCallback onCollapse;

  @override
  State<_ExpandedAudioCard> createState() => _ExpandedAudioCardState();
}

class _ExpandedAudioCardState extends State<_ExpandedAudioCard> {
  final AnimatedScrollController _scrollController = AnimatedScrollController(
    animationFactory: const ChromiumImpulse(),
  );

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = widget.controller;
    final t = widget.expandProgress;
    final bodyOpacity = ((t - 0.2) / 0.8).clamp(0.0, 1.0);
    final bg = Color.lerp(
      scheme.surfaceContainerHigh,
      scheme.surfaceContainerHighest,
      t,
    )!;

    final headerPadding = EdgeInsets.lerp(
      EdgeInsets.zero,
      const EdgeInsets.fromLTRB(8, 10, 8, 10),
      t,
    )!;

    return Material(
      color: bg,
      elevation: 10 * t,
      shadowColor: Colors.black.withValues(alpha: 0.7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.9 * t),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: widget.targetHeight,
        maxHeight: widget.targetHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: headerPadding,
              child: Row(
                children: [
                  _SliderSideButton(
                    icon: c.muted || c.volume <= 0.01
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    active: !c.muted && c.volume > 0.01,
                    onTap: c.toggleMute,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: MarialSlider(
                      value: c.volume,
                      onChanged: c.setVolume,
                      onChangeEnd: c.commitVolumeSound,
                      inactiveColor: Color.lerp(
                        scheme.surfaceContainerHighest,
                        scheme.surfaceContainer,
                        t,
                      ),
                    ),
                  ),
                  SizedBox(width: lerpDouble(10.0, 8.0, t)!),
                  SizedBox(
                    width: 34.0 * t,
                    height: 34.0,
                    child: ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.centerLeft,
                        minWidth: 34.0,
                        maxWidth: 34.0,
                        minHeight: 34.0,
                        maxHeight: 34.0,
                        child: Tooltip(
                          message: AppLocalizations.of(context).settingsTitle,
                          child: Opacity(
                            opacity: bodyOpacity,
                            child: IgnorePointer(
                              ignoring: bodyOpacity < 0.2,
                              child: Material(
                                color: scheme.surfaceContainerHigh,
                                shape: const CircleBorder(),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => c.openSettings('sound:master'),
                                  child: SizedBox(
                                    width: 34,
                                    height: 34,
                                    child: Icon(
                                      Icons.settings_outlined,
                                      size: 17,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 6.0 * t),
                  Material(
                    color: Color.lerp(
                      scheme.surfaceContainerHighest,
                      scheme.primaryContainer,
                      t,
                    ),
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: widget.onCollapse,
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: Transform.rotate(
                          angle: math.pi * t,
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: Color.lerp(
                              scheme.onSurfaceVariant,
                              scheme.onPrimaryContainer,
                              t,
                            ),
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
                        thickness: 1,
                        indent: 14,
                        endIndent: 14,
                        color: scheme.outlineVariant.withValues(alpha: 0.7),
                      ),
                      Expanded(
                        child: ListView(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                          children: [
                            _AudioSectionLabel(
                              label: AppLocalizations.of(context).qsAudioOutputs,
                            ),
                            const SizedBox(height: 6),
                            for (final dev in c.audioOutputs) ...[
                              _AudioDeviceRow(
                                device: dev,
                                onSelectDefault: () =>
                                    c.setDefaultAudioDevice(dev.id),
                                onToggleMute: () =>
                                    c.toggleAudioDeviceMute(dev.id),
                                onVolumeChanged: (v) =>
                                    c.setAudioDeviceVolume(dev.id, v),
                                onVolumeCommit: c.commitVolumeSound,
                              ),
                              const SizedBox(height: 8),
                            ],
                            const SizedBox(height: 4),
                            _AudioSectionLabel(
                              label: AppLocalizations.of(context).qsAudioInputs,
                            ),
                            const SizedBox(height: 6),
                            for (final dev in c.audioInputs) ...[
                              _AudioDeviceRow(
                                device: dev,
                                onSelectDefault: () =>
                                    c.setDefaultAudioDevice(dev.id),
                                onToggleMute: () =>
                                    c.toggleAudioDeviceMute(dev.id),
                                onVolumeChanged: (v) =>
                                    c.setAudioDeviceVolume(dev.id, v),
                                onVolumeCommit: c.commitVolumeSound,
                              ),
                              const SizedBox(height: 8),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AudioSectionLabel extends StatelessWidget {
  const _AudioSectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Text(
        label,
        style: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _AudioDeviceRow extends StatelessWidget {
  const _AudioDeviceRow({
    required this.device,
    required this.onSelectDefault,
    required this.onToggleMute,
    required this.onVolumeChanged,
    this.onVolumeCommit,
  });

  final AudioDeviceItem device;
  final VoidCallback onSelectDefault;
  final VoidCallback onToggleMute;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback? onVolumeCommit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pct = (device.effectiveVolume * 100).round();

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: device.isDefault
            ? scheme.primaryContainer.withValues(alpha: 0.45)
            : scheme.surfaceContainerHigh.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
        border: device.isDefault
            ? Border.all(
                color: scheme.primary.withValues(alpha: 0.55),
                width: 1,
              )
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onSelectDefault,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      device.name,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: device.isDefault
                            ? scheme.onPrimaryContainer
                            : scheme.onSurface,
                        fontSize: 12.5,
                        fontWeight:
                            device.isDefault ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$pct%',
                    style: TextStyle(
                      color: device.isDefault
                          ? scheme.onPrimaryContainer.withValues(alpha: 0.85)
                          : scheme.onSurfaceVariant,
                      fontSize: 11,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Material(
                color: device.muted
                    ? scheme.surfaceContainerHighest
                    : scheme.surfaceContainerHigh,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onToggleMute,
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: Icon(
                      device.isInput
                          ? (device.muted
                              ? Icons.mic_off_rounded
                              : Icons.mic_rounded)
                          : (device.muted || device.volume <= 0.01
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded),
                      size: 15,
                      color: device.muted
                          ? scheme.onSurfaceVariant
                          : scheme.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: MarialSlider(
                  value: device.effectiveVolume,
                  onChanged: onVolumeChanged,
                  onChangeEnd: device.isInput ? null : onVolumeCommit,
                  compact: true,
                  showValueIndicator: false,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
