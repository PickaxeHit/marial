import 'dart:async';
import 'dart:io';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import '../../ui/widgets/marial_slider.dart';
import '../../l10n/l10n.dart';
import '../../services/app_launcher_service.dart';
import '../../services/audio_service.dart';
import '../settings_controller.dart';
import '../widgets/expressive_widgets.dart';

class AppsSettingsPage extends StatefulWidget {
  const AppsSettingsPage({
    super.key,
    required this.controller,
    this.onBack,
  });

  final SettingsController controller;
  final VoidCallback? onBack;

  @override
  State<AppsSettingsPage> createState() => _AppsSettingsPageState();
}

class _AppsSettingsPageState extends State<AppsSettingsPage> {
  final TextEditingController _filterCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filterCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  String _desktopId(DesktopAppEntry app) =>
      app.id.endsWith('.desktop') ? app.id : '${app.id}.desktop';

  Future<void> _pickDefaultBrowser() async {
    final l10n = AppLocalizations.of(context);
    final c = widget.controller;
    final candidates = c.browserCandidates;
    if (candidates.isEmpty) return;

    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.settingsAppsDefaultBrowser),
        children: [
          for (final app in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(_desktopId(app)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    _SettingsAppIcon(app: app, size: 28),
                    const SizedBox(width: 12),
                    Expanded(child: Text(app.name)),
                    if (c.defaultBrowserDesktop == _desktopId(app))
                      const Icon(Icons.check_rounded, size: 18),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (chosen != null) {
      await c.setDefaultBrowser(chosen);
    }
  }

  Future<void> _pickDefaultFileManager() async {
    final l10n = AppLocalizations.of(context);
    final c = widget.controller;
    final candidates = c.fileManagerCandidates;
    if (candidates.isEmpty) return;

    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.settingsAppsDefaultFileManager),
        children: [
          for (final app in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(_desktopId(app)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    _SettingsAppIcon(app: app, size: 28),
                    const SizedBox(width: 12),
                    Expanded(child: Text(app.name)),
                    if (c.defaultFileManagerDesktop == _desktopId(app))
                      const Icon(Icons.check_rounded, size: 18),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (chosen != null) {
      await c.setDefaultFileManager(chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final c = widget.controller;
    final q = _filterCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? c.apps
        : c.apps.where((a) {
            return a.name.toLowerCase().contains(q) ||
                a.englishName.toLowerCase().contains(q) ||
                a.id.toLowerCase().contains(q);
          }).toList(growable: false);

    final currentBrowser = c.apps.where((a) {
      return _desktopId(a) == c.defaultBrowserDesktop ||
          a.id == c.defaultBrowserDesktop;
    }).firstOrNull;
    final currentFileManager = c.apps.where((a) {
      return _desktopId(a) == c.defaultFileManagerDesktop ||
          a.id == c.defaultFileManagerDesktop;
    }).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpressivePageHeader(
          title: l10n.settingsCatApps,
          subtitle: l10n.settingsAppsCount(c.apps.length),
          onBack: widget.onBack,
        ),
        ExpressiveSettingsGroup(
          children: [
            ExpressivePreferenceTile(
              leadingIcon: Icons.language_rounded,
              title: l10n.settingsAppsDefaultBrowser,
              subtitle: currentBrowser?.name ??
                  (c.defaultBrowserDesktop.isNotEmpty
                      ? c.defaultBrowserDesktop
                      : l10n.settingsAppsDefaultBrowserNone),
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
              onTap: c.browserCandidates.isNotEmpty
                  ? () => unawaited(_pickDefaultBrowser())
                  : null,
            ),
            ExpressivePreferenceTile(
              leadingIcon: Icons.folder_rounded,
              title: l10n.settingsAppsDefaultFileManager,
              subtitle: currentFileManager?.name ??
                  (c.defaultFileManagerDesktop.isNotEmpty
                      ? c.defaultFileManagerDesktop
                      : l10n.settingsAppsDefaultBrowserNone),
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
              onTap: c.fileManagerCandidates.isNotEmpty
                  ? () => unawaited(_pickDefaultFileManager())
                  : null,
            ),
          ],
        ),
        ExpressiveSectionLabel(label: l10n.settingsAppsInstalled),
        ExpressiveSearchBar(
          controller: _filterCtrl,
          hintText: l10n.settingsAppsFilterHint,
        ),
        const SizedBox(height: 12),
        if (c.loadingApps)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          )
        else
          ExpressiveSettingsGroup(
            children: [
              for (final app in filtered)
                ExpressivePreferenceTile(
                  leadingWidget: _SettingsAppIcon(app: app, size: 36),
                  title: app.name,
                  subtitle: app.genericName.isNotEmpty
                      ? app.genericName
                      : app.id,
                  trailing: FilledButton.tonal(
                    onPressed: () => unawaited(c.appLauncherService.launch(app)),
                    child: Text(l10n.settingsAppsLaunch),
                  ),
                  onTap: () => unawaited(c.appLauncherService.launch(app)),
                ),
            ],
          ),
      ],
    );
  }
}

class _SettingsAppIcon extends StatelessWidget {
  const _SettingsAppIcon({required this.app, required this.size});

  final DesktopAppEntry app;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (app.svgPicture != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: CustomPaint(
          size: Size.square(size),
          painter: _SvgPicturePainter(app.svgPicture!),
        ),
      );
    }
    if (app.svgBytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: SvgPicture.memory(
          app.svgBytes!,
          width: size,
          height: size,
          fit: BoxFit.contain,
        ),
      );
    }
    final path = app.iconPath;
    if (path != null && path.isNotEmpty) {
      if (app.isSvgIcon) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: SvgPicture.file(
            File(path),
            width: size,
            height: size,
            fit: BoxFit.contain,
          ),
        );
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback(scheme),
        ),
      );
    }
    return _fallback(scheme);
  }

  Widget _fallback(ColorScheme scheme) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(9),
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.apps_rounded,
          size: size * 0.56,
          color: scheme.onSecondaryContainer,
        ),
      );
}

class _SvgPicturePainter extends CustomPainter {
  const _SvgPicturePainter(this.info);

  final PictureInfo info;

  @override
  void paint(Canvas canvas, Size size) {
    if (info.size.isEmpty) {
      canvas.drawPicture(info.picture);
      return;
    }
    final fitted = applyBoxFit(BoxFit.contain, info.size, size);
    final dst = Alignment.center.inscribe(fitted.destination, Offset.zero & size);
    canvas.save();
    canvas.translate(dst.left, dst.top);
    canvas.scale(dst.width / info.size.width, dst.height / info.size.height);
    canvas.drawPicture(info.picture);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SvgPicturePainter oldDelegate) =>
      oldDelegate.info != info;
}

class SoundSettingsPage extends StatelessWidget {
  const SoundSettingsPage({
    super.key,
    required this.controller,
    this.onBack,
  });

  final SettingsController controller;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = controller;
    final primary = c.primaryAudioOutput;
    final masterVol = primary == null || primary.muted ? 0.0 : primary.volume;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpressivePageHeader(
          title: l10n.settingsCatSound,
          onBack: onBack,
        ),
        if (primary != null)
          ExpressiveSettingsGroup(
            children: [
              ExpressiveHighlightPulse(
                targetId: 'master',
                isDefault: true,
                child: ExpressiveSliderTile(
                  leadingIcon: primary.muted || masterVol <= 0.01
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  title: '${l10n.settingsSoundMaster} · ${primary.name}',
                  value: masterVol,
                  onChanged: (v) {
                    c.setDeviceVolume(primary.id, v);
                  },
                  onChangeEnd: () => c.commitVolumeSound(primary.id),
                  onDragStateChanged: c.setVolumeDragActive,
                ),
              ),
            ],
          ),
        ExpressiveSectionLabel(label: l10n.settingsSoundFeedback),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveSwitchTile(
              leadingIcon: Icons.notifications_active_outlined,
              title: l10n.settingsSoundEventSounds,
              value: c.eventSoundsEnabled,
              onChanged: (v) => unawaited(c.setEventSoundsEnabled(v)),
            ),
            ExpressivePreferenceTile(
              leadingIcon: Icons.music_note_rounded,
              title: l10n.settingsSoundTheme,
              subtitle: c.soundThemeName,
              trailing: FilledButton.tonal(
                onPressed: c.eventSoundsEnabled
                    ? () => unawaited(c.testSystemSound())
                    : null,
                child: Text(l10n.settingsSoundTest),
              ),
            ),
          ],
        ),
        if (c.audioOutputs.isNotEmpty) ...[
          ExpressiveSectionLabel(label: l10n.qsAudioOutputs),
          ExpressiveSettingsGroup(
            children: [
              for (final dev in c.audioOutputs)
                _AudioDeviceCardRow(controller: c, device: dev),
            ],
          ),
        ],
        if (c.audioInputs.isNotEmpty) ...[
          ExpressiveSectionLabel(label: l10n.qsAudioInputs),
          ExpressiveSettingsGroup(
            children: [
              for (final dev in c.audioInputs)
                _AudioDeviceCardRow(controller: c, device: dev),
            ],
          ),
        ],
      ],
    );
  }
}

class _AudioDeviceCardRow extends StatelessWidget {
  const _AudioDeviceCardRow({
    required this.controller,
    required this.device,
  });

  final SettingsController controller;
  final AudioDeviceData device;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pct = ((device.muted ? 0.0 : device.volume) * 100).round();

    return ExpressiveSegmentCard(
      color: device.isDefault
          ? scheme.primaryContainer.withValues(alpha: 0.35)
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () => unawaited(controller.audioService.setDefault(device.id)),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      device.isDefault
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 18,
                      color: device.isDefault
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            device.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 14.5,
                              fontWeight: device.isDefault
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                          if (device.subtitle.isNotEmpty)
                            Text(
                              device.subtitle,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      '$pct%',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                IconButton(
                  onPressed: () => unawaited(
                    controller.audioService.setMute(device.id, !device.muted),
                  ),
                  icon: Icon(
                    device.isInput
                        ? (device.muted
                            ? Icons.mic_off_rounded
                            : Icons.mic_rounded)
                        : (device.muted || device.volume <= 0.01
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded),
                    size: 19,
                  ),
                ),
                Expanded(
                  child: MarialSlider(
                    compact: true,
                    showValueIndicator: false,
                    value: (device.muted ? 0.0 : device.volume).clamp(0.0, 1.0),
                    onChanged: (v) => controller.setDeviceVolume(device.id, v),
                    onChangeEnd: device.isInput
                        ? null
                        : () => controller.commitVolumeSound(device.id),
                    onDragStateChanged:
                        device.isInput ? null : controller.setVolumeDragActive,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ModesSettingsPage extends StatelessWidget {
  const ModesSettingsPage({
    super.key,
    required this.controller,
    this.onBack,
  });

  final SettingsController controller;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final c = controller;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpressivePageHeader(
          title: l10n.settingsCatModes,
          onBack: onBack,
        ),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveHighlightPulse(
              targetId: 'dnd',
              isDefault: true,
              child: ExpressiveSwitchTile(
                leadingIcon: Icons.do_not_disturb_on_rounded,
                title: l10n.qsTileDnd,
                subtitle: l10n.settingsModesDndDesc,
                value: c.dnd,
                onChanged: (v) => unawaited(c.setDnd(v)),
              ),
            ),
            ExpressivePreferenceTile(
              leadingIcon: Icons.notifications_active_outlined,
              title: isZh ? '测试通知' : 'Test notification',
              subtitle: isZh
                  ? '发送一条带操作按钮的示例通知'
                  : 'Send a sample notification with action buttons',
              trailing: FilledButton.tonal(
                onPressed: () => unawaited(c.sendTestNotification()),
                child: Text(isZh ? '发送' : 'Send'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
