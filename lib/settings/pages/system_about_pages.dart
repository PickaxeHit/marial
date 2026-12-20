import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../l10n/l10n.dart';
import '../../services/interaction_preferences.dart';
import '../../ui/widgets/marial_button_group.dart';
import '../../ui/widgets/marial_slider.dart';
import '../settings_controller.dart';
import '../widgets/expressive_widgets.dart';

class SystemSettingsPage extends StatelessWidget {
  const SystemSettingsPage({
    super.key,
    required this.controller,
    this.onBack,
  });

  final SettingsController controller;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final c = controller;
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final langs = [
      ('system', l10n.settingsSystemLangSystem),
      ('zh', l10n.settingsSystemLangZh),
      ('en', l10n.settingsSystemLangEn),
    ];

    final powerActions = [
      ('toggleScreen', l10n.settingsSystemPowerScreen, Icons.screen_lock_portrait_rounded),
      ('suspend', l10n.settingsSystemPowerSuspend, Icons.bedtime_rounded),
      ('lock', l10n.settingsSystemPowerLock, Icons.lock_rounded),
      ('powerMenu', l10n.settingsSystemPowerMenu, Icons.power_settings_new_rounded),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpressivePageHeader(
          title: l10n.settingsCatSystem,
          onBack: onBack,
        ),
        ExpressiveSettingsGroup(
          children: [
            ExpressivePreferenceTile(
              leadingIcon: Icons.touch_app_rounded,
              title: l10n.settingsSystemInteraction,
              subtitle: l10n.settingsSystemInteractionSub,
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
              onTap: () => c.selectPage(SettingsPageId.interaction),
            ),
            ExpressivePreferenceTile(
              leadingIcon: Icons.keyboard_alt_rounded,
              title: l10n.settingsSystemIme,
              subtitle: l10n.settingsSystemImeSub,
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
              onTap: () => c.selectPage(SettingsPageId.ime),
            ),
            ExpressivePreferenceTile(
              leadingIcon: Icons.lock_person_rounded,
              title: l10n.settingsLockProfileTitle,
              subtitle: l10n.settingsLockProfileSub,
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
              onTap: () => c.selectPage(SettingsPageId.lockProfile),
            ),
          ],
        ),
        ExpressiveSectionLabel(label: l10n.settingsSystemLanguage),
        ExpressiveSettingsGroup(
          children: [
            for (final (pref, label) in langs)
              ExpressivePreferenceTile(
                leadingIcon: Icons.translate_rounded,
                title: label,
                trailing: Icon(
                  c.localePreference == pref
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: c.localePreference == pref
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
                onTap: () => unawaited(c.setLocalePreference(pref)),
              ),
          ],
        ),
        ExpressiveSectionLabel(label: l10n.settingsSystemPowerKey),
        ExpressiveSettingsGroup(
          children: [
            for (final (id, label, icon) in powerActions)
              ExpressivePreferenceTile(
                leadingIcon: icon,
                title: label,
                trailing: Icon(
                  c.powerKeyShortAction == id
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: c.powerKeyShortAction == id
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
                onTap: () => unawaited(c.setPowerKeyShortAction(id)),
              ),
          ],
        ),
        ExpressiveSectionLabel(label: l10n.settingsSystemDateTime),
        ExpressiveSettingsGroup(
          children: [
            ExpressivePreferenceTile(
              leadingIcon: Icons.schedule_rounded,
              title: l10n.settingsTimeTitle,
              subtitle: c.aboutInfo.timezone.isNotEmpty
                  ? '$dateStr · ${c.aboutInfo.timezone}'
                  : dateStr,
              trailing: const Icon(Icons.chevron_right_rounded, size: 20),
              onTap: () => c.selectPage(SettingsPageId.time),
            ),
          ],
        ),
      ],
    );
  }
}

class InteractionSettingsPage extends StatelessWidget {
  const InteractionSettingsPage({
    super.key,
    required this.controller,
    this.onBackToSystem,
  });

  final SettingsController controller;
  final VoidCallback? onBackToSystem;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final cfg = controller.interactionConfig;

    void apply(InteractionConfig next) =>
        unawaited(controller.setInteractionConfig(next));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpressivePageHeader(
          title: l10n.settingsSystemInteraction,
          subtitle: l10n.settingsCatSystem,
          onBack: onBackToSystem,
        ),
        ExpressiveSectionLabel(label: l10n.settingsInteractionSectionSecondary),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveSwitchTile(
              leadingIcon: Icons.mouse_rounded,
              title: l10n.settingsInteractionRightClick,
              subtitle: l10n.settingsInteractionRightClickSub,
              value: cfg.rightClickSecondary,
              onChanged: (v) => apply(cfg.copyWith(rightClickSecondary: v)),
            ),
            ExpressiveSwitchTile(
              leadingIcon: Icons.touch_app_rounded,
              title: l10n.settingsInteractionLongPress,
              subtitle: l10n.settingsInteractionLongPressSub,
              value: cfg.touchLongPressSecondary,
              onChanged: (v) =>
                  apply(cfg.copyWith(touchLongPressSecondary: v)),
            ),
            ExpressiveSegmentCard(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.settingsInteractionLongPressDelay,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          '${cfg.longPressDelayMs} ms',
                          style: TextStyle(
                            color: scheme.primary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    MarialSlider(
                      value: ((cfg.longPressDelayMs - 100) / 900.0)
                          .clamp(0.0, 1.0),
                      showValueIndicator: true,
                      bubbleWidth: 58.0,
                      inactiveColor: scheme.surfaceContainerHighest,
                      valueIndicatorFormatter: (v) {
                        final ms = (100.0 + v * 900.0).round().clamp(100, 1000);
                        return '$ms ms';
                      },
                      onChanged: (v) {
                        final ms = (100.0 + v * 900.0).round().clamp(100, 1000);
                        if (ms != cfg.longPressDelayMs) {
                          apply(cfg.copyWith(longPressDelayMs: ms));
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        ExpressiveSectionLabel(label: l10n.settingsInteractionSectionWheel),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveSwitchTile(
              leadingIcon: Icons.unfold_more_rounded,
              title: l10n.settingsInteractionWheelControls,
              subtitle: l10n.settingsInteractionWheelControlsSub,
              value: cfg.wheelAdjustsControls,
              onChanged: (v) => apply(cfg.copyWith(wheelAdjustsControls: v)),
            ),
            ExpressiveSwitchTile(
              leadingIcon: Icons.swap_vertical_circle_outlined,
              title: l10n.settingsInteractionWheelReverse,
              subtitle: l10n.settingsInteractionWheelReverseSub,
              value: cfg.reverseWheelDirection,
              enabled: cfg.wheelAdjustsControls,
              onChanged: (v) => apply(cfg.copyWith(reverseWheelDirection: v)),
            ),
            ExpressiveSegmentCard(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.settingsInteractionWheelSensitivity,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    MarialButtonGroup<double>(
                      options: const [
                        MarialButtonGroupOption(value: 0.5, label: '0.5×'),
                        MarialButtonGroupOption(value: 1.0, label: '1.0×'),
                        MarialButtonGroupOption(value: 1.5, label: '1.5×'),
                        MarialButtonGroupOption(value: 2.0, label: '2.0×'),
                      ],
                      selected: const [0.5, 1.0, 1.5, 2.0]
                              .contains(cfg.wheelStepScale)
                          ? cfg.wheelStepScale
                          : 1.0,
                      onChanged: cfg.wheelAdjustsControls
                          ? (v) => apply(cfg.copyWith(wheelStepScale: v))
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        ExpressiveSectionLabel(label: l10n.settingsInteractionSectionGestures),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveSwitchTile(
              leadingIcon: Icons.swipe_right_rounded,
              title: l10n.settingsInteractionEdgeBack,
              subtitle: l10n.settingsInteractionEdgeBackSub,
              value: cfg.edgeSwipeBack,
              onChanged: (v) => apply(cfg.copyWith(edgeSwipeBack: v)),
            ),
          ],
        ),
        ExpressiveSectionLabel(
            label: l10n.settingsInteractionSectionVirtualKeyboard),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveSwitchTile(
              leadingIcon: Icons.keyboard_rounded,
              title: l10n.settingsInteractionVirtualKeyboard,
              subtitle: l10n.settingsInteractionVirtualKeyboardSub,
              value: cfg.virtualKeyboardEnabled,
              onChanged: (v) =>
                  apply(cfg.copyWith(virtualKeyboardEnabled: v)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.tonalIcon(
            onPressed: () => apply(InteractionConfig()),
            icon: const Icon(Icons.restart_alt_rounded, size: 18),
            label: Text(l10n.settingsInteractionReset),
          ),
        ),
      ],
    );
  }
}

class AboutSettingsPage extends StatelessWidget {
  const AboutSettingsPage({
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
    final info = c.aboutInfo;
    final disp = c.primaryDisplay;
    final mode = disp?.currentMode;
    final dispSummary = disp != null && mode != null
        ? '${mode.width}×${mode.height} @ ${mode.refreshLabel} (${disp.scale}×)'
        : '${disp?.logicalWidth ?? 0}×${disp?.logicalHeight ?? 0}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpressivePageHeader(
          title: l10n.settingsCatAbout,
          subtitle: info.model.isNotEmpty ? info.model : info.hostname,
          onBack: onBack,
        ),
        ExpressiveSettingsGroup(
          children: [
            if (info.model.isNotEmpty)
              ExpressivePreferenceTile(
                leadingIcon: Icons.tablet_android_rounded,
                title: l10n.settingsAboutModel,
                subtitle: info.model,
              ),
            if (info.cpu.isNotEmpty)
              ExpressivePreferenceTile(
                leadingIcon: Icons.memory_rounded,
                title: l10n.settingsAboutCpu,
                subtitle: info.cpu,
              ),
            if (info.memoryTotalBytes > 0)
              ExpressivePreferenceTile(
                leadingIcon: Icons.sd_storage_outlined,
                title: l10n.settingsAboutMemory,
                subtitle: formatStorageBytes(info.memoryTotalBytes),
              ),
            if (disp != null)
              ExpressivePreferenceTile(
                leadingIcon: Icons.display_settings_rounded,
                title: l10n.settingsAboutDisplayInfo,
                subtitle: dispSummary,
              ),
          ],
        ),
        const SizedBox(height: 14),
        ExpressiveSettingsGroup(
          children: [
            ExpressivePreferenceTile(
              leadingIcon: Icons.verified_outlined,
              title: l10n.settingsAboutOs,
              subtitle: info.osName,
            ),
            if (info.kernel.isNotEmpty)
              ExpressivePreferenceTile(
                leadingIcon: Icons.terminal_rounded,
                title: l10n.settingsAboutKernel,
                subtitle: info.kernel,
              ),
            ExpressivePreferenceTile(
              leadingIcon: Icons.layers_rounded,
              title: l10n.settingsAboutDesktop,
              subtitle: 'Marial Shell · Niri',
            ),
            if (info.hostname.isNotEmpty)
              ExpressivePreferenceTile(
                leadingIcon: Icons.dns_outlined,
                title: l10n.settingsAboutHostname,
                subtitle: info.hostname,
              ),
            if (info.uptimeLabel.isNotEmpty)
              ExpressivePreferenceTile(
                leadingIcon: Icons.timelapse_rounded,
                title: l10n.settingsAboutUptime,
                subtitle: info.uptimeLabel,
              ),
          ],
        ),
      ],
    );
  }
}
