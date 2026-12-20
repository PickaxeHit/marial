import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets/marial_button_group.dart';
import '../../ui/widgets/marial_slider.dart';
import '../settings_controller.dart';
import '../widgets/expressive_widgets.dart';

class DisplaySettingsPage extends StatefulWidget {
  const DisplaySettingsPage({
    super.key,
    required this.controller,
    this.onBack,
  });

  final SettingsController controller;
  final VoidCallback? onBack;

  @override
  State<DisplaySettingsPage> createState() => _DisplaySettingsPageState();
}

class _DisplaySettingsPageState extends State<DisplaySettingsPage>
    with SingleTickerProviderStateMixin {
  static const List<double> _scaleStops = [
    0.5,
    0.75,
    1.0,
    1.25,
    1.5,
    1.75,
    2.0,
    2.25,
    2.5,
    2.75,
    3.0,
  ];
  static const double _minScale = 0.5;
  static const double _maxScale = 3.0;
  static const double _scaleSpan = _maxScale - _minScale;

  final OverlayPortalController _fabPortal = OverlayPortalController();
  late final AnimationController _fabAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    reverseDuration: const Duration(milliseconds: 160),
  );
  late final Animation<double> _fabScale = CurvedAnimation(
    parent: _fabAnim,
    curve: Curves.easeOutBack,
    reverseCurve: Curves.easeInCubic,
  );
  late final Animation<double> _fabOpacity = CurvedAnimation(
    parent: _fabAnim,
    curve: Curves.easeOut,
    reverseCurve: Curves.easeIn,
  );
  DisplayTopologyMode? _draftTopology;
  Map<String, ({int x, int y})>? _draftPositions;
  String? _draftPrimaryDisplay;
  bool? _draftShowShellOnSecondary;
  final Map<String, DisplayModeInfo> _draftModes = <String, DisplayModeInfo>{};
  final Map<String, double> _draftScales = <String, double>{};
  final Map<String, String> _draftTransforms = <String, String>{};
  bool _saving = false;
  bool _confirmDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _fabAnim.addStatusListener((status) {
      if (status == AnimationStatus.dismissed &&
          mounted &&
          _fabPortal.isShowing &&
          !_hasDraftChanges &&
          !_saving) {
        _fabPortal.hide();
      }
    });
  }

  bool get _hasDraftChanges {
    final c = widget.controller;
    if (_draftTopology != null && _draftTopology != c.displayTopology) {
      return true;
    }
    if (_draftPositions != null && _draftPositions!.isNotEmpty) {
      return true;
    }
    if (_draftPrimaryDisplay != null &&
        _draftPrimaryDisplay != c.effectivePrimaryDisplay) {
      return true;
    }
    if (_draftShowShellOnSecondary != null &&
        _draftShowShellOnSecondary != c.appearance.config.showShellOnSecondary) {
      return true;
    }
    if (_draftModes.isNotEmpty ||
        _draftScales.isNotEmpty ||
        _draftTransforms.isNotEmpty) {
      return true;
    }
    return false;
  }

  void _syncFabPortal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final shouldShow = _hasDraftChanges || _saving;
      if (shouldShow) {
        if (!_fabPortal.isShowing) {
          _fabPortal.show();
        }
        if (_fabAnim.status != AnimationStatus.forward &&
            _fabAnim.status != AnimationStatus.completed) {
          _fabAnim.forward();
        }
      } else {
        if (_fabPortal.isShowing &&
            _fabAnim.status != AnimationStatus.reverse &&
            _fabAnim.status != AnimationStatus.dismissed) {
          _fabAnim.reverse();
        }
      }
    });
  }

  @override
  void dispose() {
    _fabAnim.dispose();
    if (_fabPortal.isShowing) {
      _fabPortal.hide();
    }
    super.dispose();
  }

  double _scaleFromNorm(double norm) {
    final idx = (norm.clamp(0.0, 1.0) * (_scaleStops.length - 1)).round();
    return _scaleStops[idx.clamp(0, _scaleStops.length - 1)];
  }

  String _formatScale(double s) {
    if ((s - s.roundToDouble()).abs() < 0.005) return '${s.round()}×';
    final s2 = s.toStringAsFixed(2);
    return '${s2.endsWith('0') ? s.toStringAsFixed(1) : s2}×';
  }

  void _discardDrafts() {
    setState(() {
      _draftTopology = null;
      _draftPositions = null;
      _draftPrimaryDisplay = null;
      _draftShowShellOnSecondary = null;
      _draftModes.clear();
      _draftScales.clear();
      _draftTransforms.clear();
    });
    _syncFabPortal();
  }

  Future<void> _saveDrafts() async {
    if (_saving || !_hasDraftChanges) return;
    final c = widget.controller;

    // Snapshot pre-save state for auto-revert confirmation.
    final prevTopology = c.displayTopology;
    final prevOutputs = List<DisplayOutputInfo>.of(c.displayOutputs);
    final prevPrimary = c.effectivePrimaryDisplay;
    final prevShowSecondary = c.appearance.config.showShellOnSecondary;

    final targetTopology = _draftTopology;
    final targetPositions = _draftPositions != null
        ? Map<String, ({int x, int y})>.of(_draftPositions!)
        : null;
    final targetPrimary = _draftPrimaryDisplay;
    final targetShowSecondary = _draftShowShellOnSecondary;
    final targetModes = Map<String, DisplayModeInfo>.of(_draftModes);
    final targetScales = Map<String, double>.of(_draftScales);
    final targetTransforms = Map<String, String>.of(_draftTransforms);

    final hasHardwareChanges = (targetTopology != null &&
            targetTopology != prevTopology) ||
        (targetPositions != null && targetPositions.isNotEmpty) ||
        targetModes.isNotEmpty ||
        targetScales.isNotEmpty ||
        targetTransforms.isNotEmpty;

    setState(() => _saving = true);
    try {
      if (targetTopology != null && targetTopology != prevTopology) {
        await c.setDisplayTopology(targetTopology);
      }
      for (final entry in targetModes.entries) {
        await c.setOutputMode(entry.key, entry.value);
      }
      for (final entry in targetScales.entries) {
        await c.setOutputScale(entry.key, entry.value);
      }
      for (final entry in targetTransforms.entries) {
        await c.setOutputTransform(entry.key, entry.value);
      }
      if (targetPositions != null && targetPositions.isNotEmpty) {
        await c.setOutputPositionsNormalized(targetPositions);
      }
      if (targetPrimary != null && targetPrimary != prevPrimary) {
        await c.setPrimaryDisplay(targetPrimary);
      }
      if (targetShowSecondary != null &&
          targetShowSecondary != prevShowSecondary) {
        await c.setShowShellOnSecondary(targetShowSecondary);
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _draftTopology = null;
          _draftPositions = null;
          _draftPrimaryDisplay = null;
          _draftShowShellOnSecondary = null;
          _draftModes.clear();
          _draftScales.clear();
          _draftTransforms.clear();
        });
        _syncFabPortal();
      }
    }

    if (!hasHardwareChanges || !mounted || _confirmDialogOpen) return;
    _confirmDialogOpen = true;
    bool? kept;
    try {
      kept = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => const _DisplayConfirmDialog(),
      );
    } finally {
      _confirmDialogOpen = false;
    }

    if (kept == true) {
      await c.persistDisplayOutputs();
    } else {
      if (targetTopology != null && targetTopology != prevTopology) {
        await c.setDisplayTopology(prevTopology);
      }
      for (final prev in prevOutputs) {
        if (!prev.isEnabled) continue;
        if (targetModes.containsKey(prev.name) && prev.currentMode != null) {
          await c.setOutputMode(prev.name, prev.currentMode!);
        }
        if (targetScales.containsKey(prev.name)) {
          await c.setOutputScale(prev.name, prev.scale);
        }
        if (targetTransforms.containsKey(prev.name)) {
          await c.setOutputTransform(prev.name, prev.transform);
        }
      }
      if (targetPositions != null && targetPositions.isNotEmpty) {
        await c.setOutputPositionsNormalized({
          for (final prev in prevOutputs)
            if (prev.isEnabled) prev.name: (x: prev.logicalX, y: prev.logicalY),
        });
      }
    }
  }

  String _displayTitle(DisplayOutputInfo d, AppLocalizations l10n) {
    if (d.isInternal) return '${l10n.settingsDisplayInternal} (${d.name})';
    return d.friendlyName;
  }

  Future<void> _pickResolution(
    BuildContext context,
    SettingsController c,
    DisplayOutputInfo display,
    List<DisplayResolutionOption> resolutions,
    DisplayResolutionOption? currentRes,
  ) async {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final chosen = await showDialog<DisplayResolutionOption>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${_displayTitle(display, l10n)} · ${l10n.settingsDisplayResolution}'),
        contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        content: SizedBox(
          width: 300,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: resolutions.length,
              itemBuilder: (ctx, idx) {
                final res = resolutions[idx];
                final isSelected = res == currentRes;
                final modes = display.modesForResolution(res.width, res.height);
                final maxHz =
                    modes.isNotEmpty ? '${modes.first.refreshHz.round()} Hz' : '';
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  selected: isSelected,
                  selectedTileColor:
                      scheme.primaryContainer.withValues(alpha: 0.45),
                  title: Text(
                    res.label,
                    style: TextStyle(
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w400,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  trailing: Text(
                    maxHz,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  onTap: () => Navigator.of(ctx).pop(res),
                );
              },
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.commonCancel),
          ),
        ],
      ),
    );
    if (chosen == null) return;
    final candidates = display.modesForResolution(chosen.width, chosen.height);
    if (candidates.isEmpty) return;
    final activeMode = _draftModes[display.name] ?? display.currentMode;
    final targetHz = activeMode?.refreshMhz ?? 0;
    final pick = candidates.firstWhere(
      (m) => (m.refreshMhz - targetHz).abs() < 1500,
      orElse: () => candidates.first,
    );
    setState(() {
      if (display.currentMode != null &&
          display.currentMode!.index == pick.index) {
        _draftModes.remove(display.name);
      } else {
        _draftModes[display.name] = pick;
      }
    });
    _syncFabPortal();
  }

  Widget _buildFloatingSaveBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Positioned(
      right: 24,
      bottom: 24,
      child: Material(
        color: Colors.transparent,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_saving) ...[
              FadeTransition(
                opacity: _fabOpacity,
                child: ScaleTransition(
                  scale: _fabScale,
                  alignment: Alignment.center,
                  child: FloatingActionButton.small(
                    heroTag: 'display_discard_fab',
                    tooltip: l10n.settingsDisplayDiscardChanges,
                    backgroundColor: scheme.secondaryContainer,
                    foregroundColor: scheme.onSecondaryContainer,
                    elevation: 3,
                    onPressed: _discardDrafts,
                    child: const Icon(Icons.undo_rounded, size: 20),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            FadeTransition(
              opacity: _fabOpacity,
              child: ScaleTransition(
                scale: _fabScale,
                alignment: Alignment.center,
                child: FloatingActionButton(
                  heroTag: 'display_save_fab',
                  tooltip: l10n.settingsDisplaySaveChanges,
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  elevation: 4,
                  onPressed: _saving ? null : () => unawaited(_saveDrafts()),
                  child: _saving
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: scheme.onPrimary,
                          ),
                        )
                      : const Icon(Icons.save_rounded, size: 24),
                ),
              ),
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
    final outputs = c.displayOutputs;
    final hasMulti = outputs.length > 1;
    final topology = _draftTopology ?? c.displayTopology;
    final effectivePrimary = _draftPrimaryDisplay ?? c.effectivePrimaryDisplay;
    final showShellOnSecondary =
        _draftShowShellOnSecondary ?? c.appearance.config.showShellOnSecondary;
    final internal = c.internalDisplay;
    final external = c.externalDisplay;
    _syncFabPortal();

    return OverlayPortal(
      controller: _fabPortal,
      overlayChildBuilder: _buildFloatingSaveBar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExpressivePageHeader(
            title: l10n.settingsCatDisplay,
            onBack: widget.onBack,
          ),
          // Multi-display mode & drag arrangement
          if (hasMulti) ...[
            ExpressiveSectionLabel(label: l10n.settingsDisplayMultiMode),
            ExpressiveSettingsGroup(
              children: [
                ExpressiveSegmentCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        MarialButtonGroup<DisplayTopologyMode>(
                          options: [
                            MarialButtonGroupOption(
                              value: DisplayTopologyMode.extend,
                              label: l10n.settingsDisplayModeExtend,
                            ),
                            MarialButtonGroupOption(
                              value: DisplayTopologyMode.mirror,
                              label: l10n.settingsDisplayModeMirror,
                            ),
                            MarialButtonGroupOption(
                              value: DisplayTopologyMode.internalOnly,
                              label: l10n.settingsDisplayModeInternalOnly,
                            ),
                            MarialButtonGroupOption(
                              value: DisplayTopologyMode.externalOnly,
                              label: l10n.settingsDisplayModeExternalOnly,
                            ),
                          ],
                          selected: topology,
                          onChanged: (mode) {
                            setState(() {
                              _draftTopology =
                                  mode == c.displayTopology ? null : mode;
                            });
                            _syncFabPortal();
                          },
                        ),
                        if (topology == DisplayTopologyMode.mirror) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Icon(
                                Icons.cast_connected_rounded,
                                size: 16,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  l10n.settingsDisplayMirrorHint,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (topology == DisplayTopologyMode.extend &&
                    internal != null &&
                    external != null &&
                    internal.isEnabled &&
                    external.isEnabled)
                  ExpressiveSegmentCard(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.settingsDisplayArrangement,
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () =>
                                    unawaited(c.refreshDisplayOutputs()),
                                icon: Icon(
                                  Icons.refresh_rounded,
                                  size: 18,
                                  color: scheme.onSurfaceVariant,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.settingsDisplayArrangementHint,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _DisplayArrangementCanvas(
                            outputs:
                                outputs.where((o) => o.isEnabled).toList(),
                            overridePositions: _draftPositions,
                            onCommitPositions: (positions) {
                              setState(() => _draftPositions = positions);
                              _syncFabPortal();
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                if (outputs.where((o) => o.isEnabled).length > 1)
                  ExpressiveSegmentCard(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.settingsDisplayPrimary,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.settingsDisplayPrimarySub,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          MarialButtonGroup<String>(
                            iconSize: 16,
                            options: [
                              for (final o
                                  in outputs.where((e) => e.isEnabled))
                                MarialButtonGroupOption(
                                  value: o.name,
                                  label: o.isInternal
                                      ? '${l10n.settingsDisplayInternal} (${o.name})'
                                      : o.friendlyName,
                                  icon: o.name == effectivePrimary
                                      ? Icons.star_rounded
                                      : Icons.monitor_rounded,
                                ),
                            ],
                            selected: effectivePrimary,
                            onChanged: (name) {
                              setState(() {
                                _draftPrimaryDisplay =
                                    name == c.effectivePrimaryDisplay
                                        ? null
                                        : name;
                              });
                              _syncFabPortal();
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ExpressiveSwitchTile(
                  leadingIcon: Icons.web_asset_rounded,
                  title: l10n.settingsDisplayShellOnSecondary,
                  subtitle: l10n.settingsDisplayShellOnSecondarySub,
                  value: showShellOnSecondary,
                  onChanged: (v) {
                    setState(() {
                      _draftShowShellOnSecondary =
                          v == c.appearance.config.showShellOnSecondary
                              ? null
                              : v;
                    });
                    _syncFabPortal();
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],

        // Brightness & theme controls
        ExpressiveSettingsGroup(
          children: [
            ExpressiveSliderTile(
              leadingIcon: Icons.brightness_6_rounded,
              title: c.hasExternalBrightness
                  ? '${l10n.settingsDisplayInternal} · ${l10n.settingsDisplayBrightness}'
                  : l10n.settingsDisplayBrightness,
              value: c.brightness,
              onChanged: (v) => unawaited(c.setBrightness(v)),
            ),
            if (c.hasExternalBrightness)
              ExpressiveSliderTile(
                leadingIcon: Icons.desktop_windows_rounded,
                title: c.externalDisplayName.isNotEmpty
                    ? '${c.externalDisplayName} · ${l10n.settingsDisplayBrightness}'
                    : '${l10n.qsLightExternal} · ${l10n.settingsDisplayBrightness}',
                value: c.externalBrightness,
                onChanged: (v) => unawaited(c.setExternalBrightness(v)),
              ),
            if (c.hasAmbientLightSensor)
              ExpressiveSwitchTile(
                leadingIcon: Icons.brightness_auto_rounded,
                title: l10n.settingsDisplayAutoBrightness,
                subtitle: l10n.settingsDisplayAutoBrightnessSub,
                value: c.autoBrightness,
                onChanged: (v) => unawaited(c.setAutoBrightness(v)),
              ),
            if (c.hasAmbientLightSensor && c.autoBrightness)
              ExpressivePreferenceTile(
                leadingIcon: Icons.restart_alt_rounded,
                title: l10n.settingsDisplayResetCurve,
                subtitle: l10n.qsResetAutoCurveSub,
                onTap: () => unawaited(c.resetAutoBrightnessCurve()),
              ),
          ],
        ),
        const SizedBox(height: 14),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveHighlightPulse(
              targetId: 'dark_theme',
              isDefault: true,
              child: ExpressiveSwitchTile(
                leadingIcon: Icons.dark_mode_rounded,
                title: l10n.settingsDisplayDarkTheme,
                subtitle: l10n.settingsDisplayDarkThemeSub,
                value: c.darkTheme,
                onChanged: (v) => unawaited(c.setDarkTheme(v)),
              ),
            ),
            ExpressiveHighlightPulse(
              targetId: 'night_light',
              child: ExpressiveSwitchTile(
                leadingIcon: Icons.nightlight_round,
                title: l10n.settingsDisplayNightLight,
                subtitle: l10n.settingsDisplayNightLightSub,
                value: c.nightLight,
                onChanged: (v) => unawaited(c.setNightLight(v)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (c.hasAccelerometer) ...[
          ExpressiveSettingsGroup(
            children: [
              ExpressiveHighlightPulse(
                targetId: 'auto_rotate',
                child: ExpressiveSwitchTile(
                  leadingIcon: Icons.screen_rotation_rounded,
                  title: l10n.settingsDisplayAutoRotate,
                  subtitle: l10n.settingsDisplayAutoRotateSub,
                  value: c.autoRotate,
                  onChanged: (v) => unawaited(c.setAutoRotate(v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],

        // One stacked section per connected display
        if (outputs.isNotEmpty) ...[
          for (final display in outputs) ...[
            ExpressiveSectionLabel(
              label: display.isEnabled
                  ? '${_displayTitle(display, l10n)} · ${display.logicalWidth}×${display.logicalHeight} @ (${display.logicalX}, ${display.logicalY})'
                  : '${_displayTitle(display, l10n)} · ${l10n.settingsDisplayDisabled}',
            ),
            if (!display.isEnabled)
              ExpressiveSettingsGroup(
                children: [
                  ExpressivePreferenceTile(
                    leadingIcon: Icons.visibility_off_rounded,
                    title: _displayTitle(display, l10n),
                    subtitle: l10n.settingsDisplayDisabled,
                    onTap: () => unawaited(() async {
                      await c.setDisplayTopology(DisplayTopologyMode.extend);
                      await c.persistDisplayOutputs();
                    }()),
                  ),
                ],
              )
            else
              _buildPerDisplaySettings(context, scheme, l10n, c, display),
            const SizedBox(height: 10),
          ],
        ] else ...[
          const SizedBox(height: 14),
          ExpressiveSettingsGroup(
            children: [
              ExpressivePreferenceTile(
                leadingIcon: Icons.monitor_rounded,
                title: l10n.settingsDisplayUnavailable,
              ),
            ],
          ),
        ],
        if (_hasDraftChanges || _saving) const SizedBox(height: 84),
      ],
      ),
    );
  }

  Widget _buildPerDisplaySettings(
    BuildContext context,
    ColorScheme scheme,
    AppLocalizations l10n,
    SettingsController c,
    DisplayOutputInfo display,
  ) {
    final resolutions = display.uniqueResolutions;
    final curMode = _draftModes[display.name] ?? display.currentMode;
    final curRes = curMode != null
        ? DisplayResolutionOption(curMode.width, curMode.height)
        : resolutions.firstOrNull;
    final refreshModes = curRes != null
        ? display.modesForResolution(curRes.width, curRes.height)
        : display.modes;
    final shownScale =
        (_draftScales[display.name] ?? display.scale).clamp(_minScale, _maxScale);
    final shownTransform = _draftTransforms[display.name] ?? display.transform;

    return ExpressiveSettingsGroup(
      children: [
        // Compact resolution picker row (only when >1 resolution exists)
        if (resolutions.length > 1 && curRes != null)
          ExpressivePreferenceTile(
            leadingIcon: Icons.aspect_ratio_rounded,
            title: l10n.settingsDisplayResolution,
            subtitle:
                '${curRes.label} · ${curMode?.refreshLabel ?? ''}',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  curRes.label,
                  style: TextStyle(
                    color: scheme.primary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.unfold_more_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
            onTap: () => unawaited(
              _pickResolution(context, c, display, resolutions, curRes),
            ),
          ),

        // Refresh rate selector for active resolution
        if (refreshModes.length > 1)
          ExpressiveSegmentCard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.settingsDisplayRefreshRate,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (refreshModes.length <= 4)
                    MarialButtonGroup<int>(
                      options: [
                        for (final mode in refreshModes)
                          MarialButtonGroupOption(
                            value: mode.index,
                            label: mode.refreshLabel,
                          ),
                      ],
                      selected: curMode?.index ?? refreshModes.first.index,
                      onChanged: (idx) {
                        final target = refreshModes.firstWhere(
                          (m) => m.index == idx,
                          orElse: () => refreshModes.first,
                        );
                        setState(() {
                          if (display.currentMode != null &&
                              display.currentMode!.index == target.index) {
                            _draftModes.remove(display.name);
                          } else {
                            _draftModes[display.name] = target;
                          }
                        });
                        _syncFabPortal();
                      },
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final mode in refreshModes)
                          ChoiceChip(
                            label: Text(mode.refreshLabel),
                            showCheckmark: false,
                            selected: mode.index ==
                                (curMode?.index ?? display.currentModeIndex),
                            onSelected: (_) {
                              setState(() {
                                if (display.currentMode != null &&
                                    display.currentMode!.index == mode.index) {
                                  _draftModes.remove(display.name);
                                } else {
                                  _draftModes[display.name] = mode;
                                }
                              });
                              _syncFabPortal();
                            },
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),

        // Unified discrete-stop MarialSlider for Scale
        ExpressiveSegmentCard(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      l10n.settingsDisplayScale,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _formatScale(shownScale),
                        style: TextStyle(
                          color: scheme.onSecondaryContainer,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                MarialSlider(
                  value: ((shownScale - _minScale) / _scaleSpan)
                      .clamp(0.0, 1.0),
                  divisions: _scaleStops.length - 1,
                  showValueIndicator: true,
                  bubbleWidth: 54.0,
                  inactiveColor: scheme.surfaceContainerHighest,
                  valueIndicatorFormatter: (v) =>
                      _formatScale(_scaleFromNorm(v)),
                  onChanged: (v) {
                    final next = _scaleFromNorm(v);
                    setState(() {
                      if ((next - display.scale).abs() < 0.02) {
                        _draftScales.remove(display.name);
                      } else {
                        _draftScales[display.name] = next;
                      }
                    });
                    _syncFabPortal();
                  },
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final stop in const [0.5, 1.0, 1.5, 2.0, 2.5, 3.0])
                        Text(
                          _formatScale(stop),
                          style: TextStyle(
                            color: (shownScale - stop).abs() < 0.05
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                            fontSize: 11,
                            fontWeight: (shownScale - stop).abs() < 0.05
                                ? FontWeight.w700
                                : FontWeight.w400,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Per-display orientation
        ExpressiveSegmentCard(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.settingsDisplayOrientation,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),
                MarialButtonGroup<String>(
                  iconSize: 16,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  options: [
                    MarialButtonGroupOption(
                      value: 'Normal',
                      label: l10n.settingsDisplayOrientNormal,
                      icon: Icons.monitor_rounded,
                      iconQuarterTurns: 0,
                    ),
                    MarialButtonGroupOption(
                      value: '90',
                      label: l10n.settingsDisplayOrient90,
                      icon: Icons.monitor_rounded,
                      iconQuarterTurns: 3,
                    ),
                    MarialButtonGroupOption(
                      value: '180',
                      label: l10n.settingsDisplayOrient180,
                      icon: Icons.monitor_rounded,
                      iconQuarterTurns: 2,
                    ),
                    MarialButtonGroupOption(
                      value: '270',
                      label: l10n.settingsDisplayOrient270,
                      icon: Icons.monitor_rounded,
                      iconQuarterTurns: 1,
                    ),
                  ],
                  selected: const {'Normal', '90', '180', '270'}
                          .contains(shownTransform)
                      ? shownTransform
                      : 'Normal',
                  onChanged: (v) {
                    setState(() {
                      if (v == display.transform) {
                        _draftTransforms.remove(display.name);
                      } else {
                        _draftTransforms[display.name] = v;
                      }
                    });
                    _syncFabPortal();
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Immediately claims the gesture arena on pointer down so dragging a display
/// card inside a scrollable Settings page never fights the parent ScrollView.
class _ImmediatePanGestureRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _CanvasViewport {
  const _CanvasViewport({
    required this.minX,
    required this.minY,
    required this.originX,
    required this.originY,
    required this.scale,
  });

  final double minX;
  final double minY;
  final double originX;
  final double originY;
  final double scale;
}

class _SnapGuide {
  const _SnapGuide.horizontal(this.coord) : isHorizontal = true;
  const _SnapGuide.vertical(this.coord) : isHorizontal = false;

  final bool isHorizontal;
  final double coord;
}

class _SnapResult {
  const _SnapResult({
    required this.positions,
    this.guide,
  });

  final Map<String, ({int x, int y})> positions;
  final _SnapGuide? guide;
}

/// Interactive drag-and-snap display arrangement preview canvas with live
/// logical coordinate badges, magnetic start/center/end snapping, and
/// snap target preview.
class _DisplayArrangementCanvas extends StatefulWidget {
  const _DisplayArrangementCanvas({
    required this.outputs,
    required this.onCommitPositions,
    this.overridePositions,
  });

  final List<DisplayOutputInfo> outputs;
  final Map<String, ({int x, int y})>? overridePositions;
  final ValueChanged<Map<String, ({int x, int y})>> onCommitPositions;

  @override
  State<_DisplayArrangementCanvas> createState() =>
      _DisplayArrangementCanvasState();
}

class _DisplayArrangementCanvasState extends State<_DisplayArrangementCanvas> {
  static const int _magneticThresholdLogical = 56;

  String? _draggingName;
  Offset _dragLogicalDelta = Offset.zero;
  bool _didMove = false;
  _CanvasViewport? _lockedViewport;

  ({int x, int y}) _posOf(DisplayOutputInfo o) =>
      widget.overridePositions?[o.name] ?? (x: o.logicalX, y: o.logicalY);

  _CanvasViewport _computeViewport(
    List<DisplayOutputInfo> outputs,
    BoxConstraints constraints,
  ) {
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    for (final o in outputs) {
      final pos = _posOf(o);
      final ox = pos.x.toDouble();
      final oy = pos.y.toDouble();
      final ow = math.max(o.logicalWidth.toDouble(), 320.0);
      final oh = math.max(o.logicalHeight.toDouble(), 200.0);
      if (ox < minX) minX = ox;
      if (oy < minY) minY = oy;
      if (ox + ow > maxX) maxX = ox + ow;
      if (oy + oh > maxY) maxY = oy + oh;
    }
    final spanW = math.max(maxX - minX, 1.0);
    final spanH = math.max(maxY - minY, 1.0);
    const pad = 20.0;
    final availW = math.max(constraints.maxWidth - pad * 2, 40.0);
    final availH = math.max(constraints.maxHeight - pad * 2, 40.0);
    final scale = math.min(availW / (spanW * 1.35), availH / (spanH * 1.35));
    final drawW = spanW * scale;
    final drawH = spanH * scale;
    final originX = (constraints.maxWidth - drawW) / 2.0;
    final originY = (constraints.maxHeight - drawH) / 2.0;
    return _CanvasViewport(
      minX: minX,
      minY: minY,
      originX: originX,
      originY: originY,
      scale: scale,
    );
  }

  Rect _tileRect(DisplayOutputInfo o, _CanvasViewport vp, Offset logicalDelta) {
    final pos = _posOf(o);
    final left = vp.originX + (pos.x + logicalDelta.dx - vp.minX) * vp.scale;
    final top = vp.originY + (pos.y + logicalDelta.dy - vp.minY) * vp.scale;
    final width = math.max(o.logicalWidth * vp.scale, 64.0);
    final height = math.max(o.logicalHeight * vp.scale, 48.0);
    return Rect.fromLTWH(left, top, width, height);
  }

  DisplayOutputInfo? _hitTestOutput(
    Offset localPos,
    List<DisplayOutputInfo> outputs,
    _CanvasViewport vp,
  ) {
    // Check in reverse paint order so topmost tile wins.
    for (var i = outputs.length - 1; i >= 0; i--) {
      final o = outputs[i];
      if (_tileRect(o, vp, Offset.zero).inflate(6).contains(localPos)) {
        return o;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final outputs = widget.outputs;
    if (outputs.isEmpty) return const SizedBox.shrink();

    return Container(
      height: 216,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.65),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final vp = _lockedViewport ?? _computeViewport(outputs, constraints);

          // Compute live snap preview while dragging
          DisplayOutputInfo? draggedOutput;
          _SnapResult? snapResult;
          ({int x, int y})? snapPreview;
          Map<String, ({int x, int y})>? normalizedPreview;
          if (_draggingName != null) {
            draggedOutput =
                outputs.where((o) => o.name == _draggingName).firstOrNull;
            if (draggedOutput != null) {
              snapResult = _snapAndBuildPositions(
                moved: draggedOutput,
                delta: _dragLogicalDelta,
                outputs: outputs,
              );
              snapPreview = snapResult.positions[draggedOutput.name];
              normalizedPreview = _normalizePositions(snapResult.positions);
            }
          }

          // Paint non-dragged tiles first, dragged tile on top.
          final orderedOutputs = [
            for (final o in outputs)
              if (o.name != _draggingName) o,
            ?draggedOutput,
          ];

          return RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: <Type, GestureRecognizerFactory>{
              _ImmediatePanGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                      _ImmediatePanGestureRecognizer>(
                () => _ImmediatePanGestureRecognizer(),
                (instance) {
                  instance.onDown = (details) {
                    final hit = _hitTestOutput(
                      details.localPosition,
                      outputs,
                      vp,
                    );
                    if (hit == null) return;
                    setState(() {
                      _draggingName = hit.name;
                      _dragLogicalDelta = Offset.zero;
                      _didMove = false;
                      _lockedViewport = vp;
                    });
                  };
                  instance.onUpdate = (details) {
                    final activeVp = _lockedViewport ?? vp;
                    if (_draggingName == null || activeVp.scale <= 0) return;
                    setState(() {
                      _didMove = true;
                      _dragLogicalDelta += Offset(
                        details.delta.dx / activeVp.scale,
                        details.delta.dy / activeVp.scale,
                      );
                    });
                  };
                  instance.onEnd = (_) {
                    final name = _draggingName;
                    final moved = name != null
                        ? outputs.where((o) => o.name == name).firstOrNull
                        : null;
                    final shouldCommit = _didMove && moved != null;
                    final snapped = shouldCommit
                        ? _snapAndBuildPositions(
                            moved: moved,
                            delta: _dragLogicalDelta,
                            outputs: outputs,
                          ).positions
                        : null;
                    setState(() {
                      _draggingName = null;
                      _dragLogicalDelta = Offset.zero;
                      _didMove = false;
                      _lockedViewport = null;
                    });
                    if (snapped != null) {
                      widget.onCommitPositions(_normalizePositions(snapped));
                    }
                  };
                  instance.onCancel = () {
                    if (_draggingName == null) return;
                    setState(() {
                      _draggingName = null;
                      _dragLogicalDelta = Offset.zero;
                      _didMove = false;
                      _lockedViewport = null;
                    });
                  };
                },
              ),
            },
            child: Stack(
              children: [
                // Magnetic alignment guide line (start / center / end)
                if (snapResult?.guide != null)
                  if (snapResult!.guide!.isHorizontal)
                    Positioned(
                      key: const ValueKey('snap_guide'),
                      left: 0,
                      right: 0,
                      top: vp.originY +
                          (snapResult.guide!.coord - vp.minY) * vp.scale -
                          0.75,
                      height: 1.5,
                      child: IgnorePointer(
                        child: Container(
                          color: scheme.primary.withValues(alpha: 0.72),
                        ),
                      ),
                    )
                  else
                    Positioned(
                      key: const ValueKey('snap_guide'),
                      top: 0,
                      bottom: 0,
                      left: vp.originX +
                          (snapResult.guide!.coord - vp.minX) * vp.scale -
                          0.75,
                      width: 1.5,
                      child: IgnorePointer(
                        child: Container(
                          color: scheme.primary.withValues(alpha: 0.72),
                        ),
                      ),
                    ),
                // Snap target ghost preview
                if (draggedOutput != null && snapPreview != null && _didMove)
                  Positioned(
                    key: const ValueKey('snap_ghost'),
                    left: vp.originX + (snapPreview.x - vp.minX) * vp.scale,
                    top: vp.originY + (snapPreview.y - vp.minY) * vp.scale,
                    width:
                        math.max(draggedOutput.logicalWidth * vp.scale, 64.0),
                    height:
                        math.max(draggedOutput.logicalHeight * vp.scale, 48.0),
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: scheme.primary.withValues(alpha: 0.65),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                // Display tiles
                for (final o in orderedOutputs)
                  _buildOutputTile(
                    scheme: scheme,
                    output: o,
                    vp: vp,
                    normalizedPreview: normalizedPreview,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildOutputTile({
    required ColorScheme scheme,
    required DisplayOutputInfo output,
    required _CanvasViewport vp,
    required Map<String, ({int x, int y})>? normalizedPreview,
  }) {
    final isDragging = output.name == _draggingName;
    final delta = isDragging ? _dragLogicalDelta : Offset.zero;
    final rect = _tileRect(output, vp, delta);
    final shownPos = normalizedPreview?[output.name] ?? _posOf(output);

    return Positioned(
      key: ValueKey('tile_${output.name}'),
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: Container(
        decoration: BoxDecoration(
          color: isDragging
              ? scheme.primaryContainer
              : (output.isInternal
                  ? scheme.secondaryContainer
                  : scheme.surfaceContainerHigh),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDragging
                ? scheme.primary
                : scheme.outlineVariant.withValues(alpha: 0.9),
            width: isDragging ? 2.2 : 1.2,
          ),
          boxShadow: isDragging
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.24),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ]
              : null,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                output.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isDragging
                      ? scheme.onPrimaryContainer
                      : scheme.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '(${shownPos.x}, ${shownPos.y})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: (isDragging
                          ? scheme.onPrimaryContainer
                          : scheme.primary)
                      .withValues(alpha: 0.92),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (rect.height >= 64) ...[
                const SizedBox(height: 1),
                Text(
                  '${output.logicalWidth}×${output.logicalHeight}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: (isDragging
                            ? scheme.onPrimaryContainer
                            : scheme.onSurfaceVariant)
                        .withValues(alpha: 0.8),
                    fontSize: 9.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Snaps the dragged output cleanly flush against the nearest edge of the
  /// anchor output, with magnetic start / center / end alignment along the
  /// cross axis.
  _SnapResult _snapAndBuildPositions({
    required DisplayOutputInfo moved,
    required Offset delta,
    required List<DisplayOutputInfo> outputs,
  }) {
    final anchor = outputs.where((o) => o.name != moved.name).firstOrNull;
    if (anchor == null) {
      return _SnapResult(positions: {moved.name: (x: 0, y: 0)});
    }

    final movedW = moved.layoutWidth;
    final movedH = moved.layoutHeight;
    final anchorW = anchor.layoutWidth;
    final anchorH = anchor.layoutHeight;

    final movedPos = _posOf(moved);
    final anchorPos = _posOf(anchor);
    final targetX = (movedPos.x + delta.dx).round();
    final targetY = (movedPos.y + delta.dy).round();
    final mcx = targetX + movedW / 2.0;
    final mcy = targetY + movedH / 2.0;
    final acx = anchorPos.x + anchorW / 2.0;
    final acy = anchorPos.y + anchorH / 2.0;

    final dx = mcx - acx;
    final dy = mcy - acy;
    final normDx = dx / math.max((movedW + anchorW) / 2.0, 1.0);
    final normDy = dy / math.max((movedH + anchorH) / 2.0, 1.0);

    int snappedX;
    int snappedY;
    _SnapGuide? guide;

    if (normDx.abs() >= normDy.abs()) {
      snappedX = dx < 0 ? anchorPos.x - movedW : anchorPos.x + anchorW;

      final startY = anchorPos.y;
      final centerY = anchorPos.y + ((anchorH - movedH) / 2.0).round();
      final endY = anchorPos.y + anchorH - movedH;

      final candidates = [
        (y: startY, guide: anchorPos.y.toDouble()),
        (y: centerY, guide: anchorPos.y + anchorH / 2.0),
        (y: endY, guide: (anchorPos.y + anchorH).toDouble()),
      ];
      int? magneticY;
      double? guideCoord;
      var bestDist = _magneticThresholdLogical + 1;
      for (final c in candidates) {
        final dist = (targetY - c.y).abs();
        if (dist < bestDist) {
          bestDist = dist;
          magneticY = c.y;
          guideCoord = c.guide;
        }
      }
      if (magneticY != null && guideCoord != null) {
        snappedY = magneticY;
        guide = _SnapGuide.horizontal(guideCoord);
      } else {
        final minY = anchorPos.y - movedH + 120;
        final maxY = anchorPos.y + anchorH - 120;
        snappedY = targetY.clamp(math.min(minY, maxY), math.max(minY, maxY));
      }
    } else {
      snappedY = dy < 0 ? anchorPos.y - movedH : anchorPos.y + anchorH;

      final startX = anchorPos.x;
      final centerX = anchorPos.x + ((anchorW - movedW) / 2.0).round();
      final endX = anchorPos.x + anchorW - movedW;

      final candidates = [
        (x: startX, guide: anchorPos.x.toDouble()),
        (x: centerX, guide: anchorPos.x + anchorW / 2.0),
        (x: endX, guide: (anchorPos.x + anchorW).toDouble()),
      ];
      int? magneticX;
      double? guideCoord;
      var bestDist = _magneticThresholdLogical + 1;
      for (final c in candidates) {
        final dist = (targetX - c.x).abs();
        if (dist < bestDist) {
          bestDist = dist;
          magneticX = c.x;
          guideCoord = c.guide;
        }
      }
      if (magneticX != null && guideCoord != null) {
        snappedX = magneticX;
        guide = _SnapGuide.vertical(guideCoord);
      } else {
        final minX = anchorPos.x - movedW + 120;
        final maxX = anchorPos.x + anchorW - 120;
        snappedX = targetX.clamp(math.min(minX, maxX), math.max(minX, maxX));
      }
    }

    final result = <String, ({int x, int y})>{};
    for (final o in outputs) {
      if (o.name == moved.name) {
        result[o.name] = (x: snappedX, y: snappedY);
      } else {
        result[o.name] = _posOf(o);
      }
    }
    return _SnapResult(positions: result, guide: guide);
  }

  Map<String, ({int x, int y})> _normalizePositions(
    Map<String, ({int x, int y})> raw,
  ) {
    if (raw.isEmpty) return raw;
    final minX = raw.values.map((p) => p.x).reduce(math.min);
    final minY = raw.values.map((p) => p.y).reduce(math.min);
    return {
      for (final e in raw.entries) e.key: (x: e.value.x - minX, y: e.value.y - minY),
    };
  }
}

class _DisplayConfirmDialog extends StatefulWidget {
  const _DisplayConfirmDialog();

  @override
  State<_DisplayConfirmDialog> createState() => _DisplayConfirmDialogState();
}

class _DisplayConfirmDialogState extends State<_DisplayConfirmDialog> {
  int _secondsLeft = 15;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        t.cancel();
        Navigator.of(context).pop(false);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(
        Icons.display_settings_rounded,
        color: scheme.primary,
      ),
      title: Text(l10n.settingsDisplayConfirmTitle),
      content: Text(
        l10n.settingsDisplayConfirmBody(_secondsLeft),
        style: TextStyle(
          color: scheme.onSurfaceVariant,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.settingsDisplayRevert),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.settingsDisplayKeepChanges),
        ),
      ],
    );
  }
}
