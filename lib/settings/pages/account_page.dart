import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../ui/theme/marial_theme.dart';
import '../../ui/widgets/marial_file_picker.dart';
import '../../ui/widgets/marial_user_avatar.dart';
import '../settings_controller.dart';
import '../widgets/expressive_widgets.dart';

/// Dedicated Account Settings page featuring the centered avatar hero,
/// strictly centered inline display name editing, username subtitle,
/// external portal file-picker avatar selection, and Polkit-first password change.
class AccountSettingsPage extends StatefulWidget {
  const AccountSettingsPage({
    super.key,
    required this.controller,
    this.onBack,
  });

  final SettingsController controller;
  final VoidCallback? onBack;

  @override
  State<AccountSettingsPage> createState() => _AccountSettingsPageState();
}

class _AccountSettingsPageState extends State<AccountSettingsPage> {
  final TextEditingController _nameCtrl = TextEditingController();
  final FocusNode _nameFocus = FocusNode();
  bool _editingName = false;
  bool _changingPw = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _beginEditName() {
    final cfg = widget.controller.lockProfileService.config;
    _nameCtrl.text = cfg.displayName;
    setState(() => _editingName = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nameFocus.requestFocus();
    });
  }

  Future<void> _saveName() async {
    await widget.controller.setLockDisplayName(_nameCtrl.text);
    if (!mounted) return;
    setState(() => _editingName = false);
  }

  Future<void> _pickAvatar() async {
    final l10n = AppLocalizations.of(context);
    final picked = await showMarialFilePicker(
      context,
      title: l10n.settingsAccountPickAvatar,
      allowedExtensions: kMarialImageExtensions,
      imagePreview: true,
      cancelLabel: l10n.commonCancel,
      confirmLabel: l10n.settingsWallpaperApply,
    );
    if (picked == null || !mounted) return;
    final ok = await widget.controller.setLockAvatarPath(picked);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsWallpaperFileMissing)),
      );
    }
  }

  /// Authenticates with Polkit FIRST, and only upon authorization opens the
  /// new-password dialog to commit via the already-authorized session.
  Future<void> _startChangePasswordFlow() async {
    if (_changingPw) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _changingPw = true);

    final session = await widget.controller.lockProfileService
        .beginPasswordChangeWithPolkit();
    if (!mounted) {
      await session?.cancel();
      return;
    }
    if (session == null) {
      setState(() => _changingPw = false);
      return;
    }

    final newPwCtrl = TextEditingController();
    final confirmPwCtrl = TextEditingController();
    var obscure1 = true;
    var obscure2 = true;
    String? error;

    final newPassword = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(l10n.settingsAccountChangePassword),
          content: SizedBox(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: newPwCtrl,
                  obscureText: obscure1,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.settingsAccountNewPassword,
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setDlgState(() => obscure1 = !obscure1),
                      icon: Icon(
                        obscure1
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                        size: 19,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmPwCtrl,
                  obscureText: obscure2,
                  decoration: InputDecoration(
                    labelText: l10n.settingsAccountConfirmPassword,
                    errorText: error,
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setDlgState(() => obscure2 = !obscure2),
                      icon: Icon(
                        obscure2
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                        size: 19,
                      ),
                    ),
                  ),
                  onSubmitted: (_) {
                    final a = newPwCtrl.text;
                    final b = confirmPwCtrl.text;
                    if (a.isEmpty) {
                      setDlgState(() => error = l10n.lockPwEmpty);
                      return;
                    }
                    if (a != b) {
                      setDlgState(
                        () => error = l10n.settingsAccountPasswordMismatch,
                      );
                      return;
                    }
                    Navigator.of(ctx).pop(a);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () {
                final a = newPwCtrl.text;
                final b = confirmPwCtrl.text;
                if (a.isEmpty) {
                  setDlgState(() => error = l10n.lockPwEmpty);
                  return;
                }
                if (a != b) {
                  setDlgState(
                    () => error = l10n.settingsAccountPasswordMismatch,
                  );
                  return;
                }
                Navigator.of(ctx).pop(a);
              },
              child: Text(l10n.settingsWallpaperApply),
            ),
          ],
        ),
      ),
    );
    newPwCtrl.dispose();
    confirmPwCtrl.dispose();

    if (newPassword == null) {
      await session.cancel();
      if (mounted) setState(() => _changingPw = false);
      return;
    }

    final ok = await session.commit(newPassword);
    if (!mounted) return;
    setState(() => _changingPw = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? l10n.settingsAccountPasswordChanged
              : l10n.settingsAccountPasswordChangeFailed,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final svc = widget.controller.lockProfileService;

    return ListenableBuilder(
      listenable: svc,
      builder: (context, _) {
        final cfg = svc.config;
        final displayName = cfg.effectiveNameFor(svc.username);
        final initial = cfg.placeholderInitialFor(svc.username);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExpressivePageHeader(
              title: l10n.settingsCatAccount,
              onBack: widget.onBack,
            ),
            // Centered hero
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: () => unawaited(_pickAvatar()),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        MarialUserAvatar(
                          initial: initial,
                          avatarPath: cfg.avatarPath,
                          size: 108,
                          borderColor:
                              scheme.outlineVariant.withValues(alpha: 0.35),
                          borderWidth: 1.5,
                        ),
                        Positioned(
                          right: 0,
                          bottom: 2,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: ExpressivePalette.pageBackground(scheme),
                                width: 2.5,
                              ),
                            ),
                            child: Icon(
                              Icons.photo_camera_outlined,
                              size: 16,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  AnimatedSize(
                    duration: MarialTheme.mediumMotion,
                    curve: MarialTheme.motionCurve,
                    child: _editingName
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // Symmetric left balance so the TextField stays
                              // strictly centered under the avatar & username.
                              const SizedBox(width: 80),
                              SizedBox(
                                width: 220,
                                child: TextField(
                                  controller: _nameCtrl,
                                  focusNode: _nameFocus,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: svc.username,
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  onSubmitted: (_) => unawaited(_saveName()),
                                ),
                              ),
                              SizedBox(
                                width: 80,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      onPressed: () => unawaited(_saveName()),
                                      icon: Icon(
                                        Icons.check_rounded,
                                        color: scheme.primary,
                                        size: 20,
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    IconButton(
                                      onPressed: () =>
                                          setState(() => _editingName = false),
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 20,
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(width: 36),
                              Flexible(
                                child: Text(
                                  displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontSize: 23,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 36,
                                child: IconButton(
                                  onPressed: _beginEditName,
                                  icon: Icon(
                                    Icons.edit_rounded,
                                    size: 18,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    svc.username,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 14,
                    ),
                  ),
                  if (cfg.avatarPath.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () =>
                          unawaited(widget.controller.setLockAvatarPath('')),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16),
                      label: Text(l10n.settingsLockAvatarClear),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ExpressiveSettingsGroup(
              children: [
                ExpressivePreferenceTile(
                  leadingIcon: Icons.password_rounded,
                  title: l10n.settingsAccountChangePassword,
                  subtitle: l10n.settingsAccountChangePasswordSub,
                  trailing: _changingPw
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          Icons.chevron_right_rounded,
                          color: scheme.onSurfaceVariant,
                        ),
                  onTap: _changingPw
                      ? null
                      : () => unawaited(_startChangePasswordFlow()),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
