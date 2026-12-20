import 'dart:async';
import 'dart:io';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../services/appearance_service.dart';
import '../../ui/wallpaper/marial_wallpapers.dart';
import '../../ui/wallpaper/wallpaper_layer.dart';
import '../../ui/widgets/marial_button_group.dart';
import '../../ui/widgets/marial_file_picker.dart';
import '../settings_controller.dart';
import '../widgets/expressive_widgets.dart';

class WallpaperSettingsPage extends StatefulWidget {
  const WallpaperSettingsPage({
    super.key,
    required this.controller,
    required this.showHeader,
  });

  final SettingsController controller;
  final bool showHeader;

  @override
  State<WallpaperSettingsPage> createState() => _WallpaperSettingsPageState();
}

class _WallpaperSettingsPageState extends State<WallpaperSettingsPage> {
  List<LocalWallpaperEntry> _localWallpapers = const [];
  bool _loadingLocal = true;

  @override
  void initState() {
    super.initState();
    unawaited(_scanLocalWallpapers());
  }

  Future<void> _scanLocalWallpapers() async {
    setState(() => _loadingLocal = true);
    final items = await AppearanceService.discoverLocalWallpapers();
    if (!mounted) return;
    setState(() {
      _localWallpapers = items;
      _loadingLocal = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final brightness = c.darkTheme ? Brightness.dark : Brightness.light;
    final cfg = c.appearance.config;
    final lang = Localizations.localeOf(context).languageCode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showHeader)
          ExpressivePageHeader(
            title: l10n.settingsCatWallpaper,
            subtitle: l10n.settingsCatWallpaperSub,
          ),
        // Live 16:10 Desktop Preview Card
        ExpressiveSegmentCard(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MarialWallpaperCanvas(
                      config: cfg,
                      brightness: brightness,
                    ),
                    // Miniature mock top bar
                    Positioned(
                      top: 10,
                      left: 14,
                      right: 14,
                      child: Row(
                        children: [
                          Container(
                            height: 18,
                            width: 68,
                            decoration: BoxDecoration(
                              color: scheme.surface.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            height: 18,
                            width: 52,
                            decoration: BoxDecoration(
                              color: scheme.surface.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            height: 18,
                            width: 80,
                            decoration: BoxDecoration(
                              color: scheme.surface.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Miniature mock M3 Expressive card previewing active scheme
                    Positioned(
                      right: 16,
                      bottom: 16,
                      child: Container(
                        width: 144,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHigh
                              .withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: scheme.outlineVariant.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    height: 26,
                                    decoration: BoxDecoration(
                                      color: scheme.primary,
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Container(
                                    height: 26,
                                    decoration: BoxDecoration(
                                      color: scheme.secondaryContainer,
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Container(
                              height: 8,
                              decoration: BoxDecoration(
                                color: scheme.primaryContainer,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: 0.65,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: scheme.primary,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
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
          ),
        ),
        const SizedBox(height: 16),

        // Theme color source (swatches only shown in Fixed Color mode)
        ExpressiveSectionLabel(label: l10n.settingsWallpaperColorSection),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveSegmentCard(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MarialButtonGroup<ThemeColorSource>(
                      options: [
                        MarialButtonGroupOption(
                          value: ThemeColorSource.wallpaper,
                          label: l10n.settingsWallpaperColorDynamic,
                          icon: Icons.auto_awesome_rounded,
                        ),
                        MarialButtonGroupOption(
                          value: ThemeColorSource.fixed,
                          label: l10n.settingsWallpaperColorFixed,
                          icon: Icons.palette_rounded,
                        ),
                      ],
                      selected: cfg.colorSource,
                      onChanged: (source) =>
                          unawaited(c.setThemeColorSource(source)),
                    ),
                    if (cfg.colorSource == ThemeColorSource.fixed) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final preset in MarialWallpapers.presets)
                            _SeedSwatchButton(
                              preset: preset,
                              label: preset.labelForLocale(lang),
                              selected: cfg.fixedSeedColorValue ==
                                  preset.seedColor.toARGB32(),
                              onTap: () => unawaited(
                                c.setFixedSeedColor(preset.seedColor),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            ExpressiveSwitchTile(
              leadingIcon: Icons.blur_on_rounded,
              title: l10n.settingsWallpaperBarBlur,
              subtitle: l10n.settingsWallpaperBarBlurSub,
              value: cfg.barBlurEnabled,
              onChanged: (v) => unawaited(c.setBarBlurEnabled(v)),
            ),
            ExpressiveSwitchTile(
              leadingIcon: Icons.blur_circular_rounded,
              title: l10n.settingsWallpaperPanelBlur,
              subtitle: l10n.settingsWallpaperPanelBlurSub,
              value: cfg.panelBlurEnabled,
              onChanged: (v) => unawaited(c.setPanelBlurEnabled(v)),
            ),
            ExpressiveSwitchTile(
              leadingIcon: Icons.monitor_rounded,
              title: l10n.settingsWallpaperSyncSecondary,
              subtitle: l10n.settingsWallpaperSyncSecondarySub,
              value: cfg.syncWallpaperToSecondary,
              onChanged: (v) => unawaited(c.setSyncWallpaperToSecondary(v)),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Preset SVG Wallpapers
        ExpressiveSectionLabel(label: l10n.settingsWallpaperPresetsSection),
        ExpressiveSegmentCard(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 560 ? 4 : 2;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: MarialWallpapers.presets.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 16 / 10.5,
                  ),
                  itemBuilder: (context, idx) {
                    final preset = MarialWallpapers.presets[idx];
                    final isSelected = !cfg.hasCustomWallpaper &&
                        cfg.wallpaperId == preset.id;
                    return _WallpaperTileFrame(
                      label: preset.labelForLocale(lang),
                      selected: isSelected,
                      onTap: () => unawaited(c.selectWallpaperPreset(preset.id)),
                      preview: SvgPicture.string(
                        preset.svgForBrightness(brightness),
                        fit: BoxFit.cover,
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Auto-discovered Local & System Wallpapers
        Row(
          children: [
            Expanded(
              child: ExpressiveSectionLabel(
                label: l10n.settingsWallpaperCustomSection,
              ),
            ),
            TextButton.icon(
              onPressed: () async {
                final picked = await showMarialFilePicker(
                  context,
                  title: l10n.settingsWallpaperCustomSection,
                  allowedExtensions: kMarialImageExtensions,
                  imagePreview: true,
                  cancelLabel: l10n.commonCancel,
                  confirmLabel: l10n.settingsWallpaperApply,
                );
                if (picked != null) {
                  await c.setCustomWallpaper(picked);
                }
              },
              icon: const Icon(Icons.folder_open_rounded, size: 17),
              label: Text(l10n.settingsAccountPickFile),
            ),
            IconButton(
              onPressed: _loadingLocal
                  ? null
                  : () => unawaited(_scanLocalWallpapers()),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        ExpressiveSegmentCard(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: _loadingLocal
                ? const SizedBox(
                    height: 72,
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                    ),
                  )
                : _localWallpapers.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          '~/.local/share/wallpapers',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = constraints.maxWidth >= 560 ? 4 : 2;
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _localWallpapers.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: cols,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                              childAspectRatio: 16 / 10.5,
                            ),
                            itemBuilder: (context, idx) {
                              final item = _localWallpapers[idx];
                              final isSelected = cfg.hasCustomWallpaper &&
                                  cfg.customWallpaperPath == item.path;
                              return _WallpaperTileFrame(
                                label: item.label,
                                selected: isSelected,
                                onTap: () => unawaited(
                                  c.setCustomWallpaper(item.path),
                                ),
                                preview: Image.file(
                                  File(item.path),
                                  fit: BoxFit.cover,
                                  cacheWidth: 320,
                                  filterQuality: FilterQuality.low,
                                ),
                              );
                            },
                          );
                        },
                      ),
          ),
        ),
      ],
    );
  }
}

class _SeedSwatchButton extends StatelessWidget {
  const _SeedSwatchButton({
    required this.preset,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final MarialWallpaperPreset preset;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: label,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 44,
            height: 44,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? scheme.primary : Colors.transparent,
                width: 2.5,
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [preset.seedColor, preset.accentColor],
                ),
              ),
              child: selected
                  ? const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: Colors.white,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _WallpaperTileFrame extends StatelessWidget {
  const _WallpaperTileFrame({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.preview,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget preview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? scheme.primary
                  : scheme.outlineVariant.withValues(alpha: 0.35),
              width: selected ? 2.5 : 1,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              fit: StackFit.expand,
              children: [
                preview,
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.52),
                        ],
                      ),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                if (selected)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: scheme.onPrimary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
