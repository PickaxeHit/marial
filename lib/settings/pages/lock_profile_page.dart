import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../settings_controller.dart';
import '../widgets/expressive_widgets.dart';

/// Lock screen security settings page under System.
class LockProfileSettingsPage extends StatelessWidget {
  const LockProfileSettingsPage({
    super.key,
    required this.controller,
    this.onBack,
  });

  final SettingsController controller;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final svc = controller.lockProfileService;

    return ListenableBuilder(
      listenable: svc,
      builder: (context, _) {
        final cfg = svc.config;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExpressivePageHeader(
              title: l10n.settingsLockProfileTitle,
              subtitle: l10n.settingsCatSystem,
              onBack: onBack,
            ),
            ExpressiveSectionLabel(label: l10n.settingsLockSecuritySection),
            ExpressiveSettingsGroup(
              children: [
                ExpressiveSwitchTile(
                  leadingIcon: Icons.lock_rounded,
                  title: l10n.settingsLockRequirePassword,
                  subtitle: cfg.requirePassword
                      ? l10n.settingsLockRequirePasswordOnSub
                      : l10n.settingsLockRequirePasswordOffSub,
                  value: cfg.requirePassword,
                  onChanged: (v) =>
                      unawaited(controller.setLockRequirePassword(v)),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
