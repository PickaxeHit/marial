import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../services/lock_profile_service.dart';
import '../../services/polkit_agent_service.dart';
import '../../state/virtual_keyboard_controller.dart';
import '../keyboard/virtual_keyboard_panel.dart';
import '../theme/marial_theme.dart';
import '../widgets/marial_motion.dart';
import '../widgets/marial_user_avatar.dart';

/// Material 3 Expressive Polkit authentication overlay rendered by Marial Shell.
///
/// Reuses the real Marial virtual keyboard (`VirtualKeyboardCard`) for touch
/// password entry and follows the active user's avatar / display name.
class PolkitAuthPanel extends StatefulWidget {
  const PolkitAuthPanel({
    super.key,
    required this.service,
    required this.profile,
  });

  final PolkitAgentService service;
  final LockProfileConfig profile;

  @override
  State<PolkitAuthPanel> createState() => _PolkitAuthPanelState();
}

class _PolkitAuthPanelState extends State<PolkitAuthPanel>
    with TickerProviderStateMixin {
  final TextEditingController _pwCtrl = TextEditingController();
  final FocusNode _pwFocus = FocusNode();
  late final AnimationController _entryCtrl;
  late final CurvedAnimation _entryCurve;
  late final AnimationController _shakeCtrl;
  late final AnimationController _vkbAnimCtrl;
  late final CurvedAnimation _vkbCurve;
  late final VirtualKeyboardController _embeddedVkbCtrl;

  bool _obscure = true;
  bool _showDetails = false;
  bool _showVkb = false;

  @override
  void initState() {
    super.initState();
    _entryCtrl = AnimationController(
      vsync: this,
      duration: MarialTheme.mediumMotion,
      reverseDuration: MarialTheme.shortMotion,
    );
    _entryCurve = MarialTheme.curved(_entryCtrl);
    _entryCtrl.forward();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _vkbAnimCtrl = AnimationController(
      vsync: this,
      duration: MarialTheme.mediumMotion,
      reverseDuration: MarialTheme.shortMotion,
      value: 0.0,
    );
    _vkbCurve = MarialTheme.curved(_vkbAnimCtrl);
    _embeddedVkbCtrl = VirtualKeyboardController.embedded(
      DirectTextInputTarget(
        onInsertText: _insertText,
        onBackspace: _backspace,
        onDeleteForward: _deleteForward,
        onMoveCursor: _moveCursor,
        onSubmit: () => unawaited(_submit()),
        onEscape: () {
          if (_showVkb) {
            _setVkbVisible(false);
          } else {
            widget.service.cancel();
          }
        },
        onClose: () {
          if (mounted) _setVkbVisible(false);
        },
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pwFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _entryCurve.dispose();
    _entryCtrl.dispose();
    _shakeCtrl.dispose();
    _vkbCurve.dispose();
    _vkbAnimCtrl.dispose();
    _embeddedVkbCtrl.dispose();
    _pwCtrl.dispose();
    _pwFocus.dispose();
    super.dispose();
  }

  void _insertText(String text) {
    final val = _pwCtrl.value;
    final sel = val.selection;
    final start = sel.isValid ? sel.start : val.text.length;
    final end = sel.isValid ? sel.end : val.text.length;
    final nextText = val.text.replaceRange(start, end, text);
    _pwCtrl.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: start + text.length),
    );
  }

  void _backspace() {
    final val = _pwCtrl.value;
    if (val.text.isEmpty) return;
    final sel = val.selection;
    if (sel.isValid && !sel.isCollapsed) {
      _pwCtrl.value = TextEditingValue(
        text: val.text.replaceRange(sel.start, sel.end, ''),
        selection: TextSelection.collapsed(offset: sel.start),
      );
    } else {
      final cursor = sel.isValid ? sel.start : val.text.length;
      if (cursor <= 0) return;
      _pwCtrl.value = TextEditingValue(
        text: val.text.replaceRange(cursor - 1, cursor, ''),
        selection: TextSelection.collapsed(offset: cursor - 1),
      );
    }
  }

  void _deleteForward() {
    final val = _pwCtrl.value;
    if (val.text.isEmpty) return;
    final sel = val.selection;
    if (sel.isValid && !sel.isCollapsed) {
      _pwCtrl.value = TextEditingValue(
        text: val.text.replaceRange(sel.start, sel.end, ''),
        selection: TextSelection.collapsed(offset: sel.start),
      );
    } else {
      final cursor = sel.isValid ? sel.start : val.text.length;
      if (cursor >= val.text.length) return;
      _pwCtrl.value = TextEditingValue(
        text: val.text.replaceRange(cursor, cursor + 1, ''),
        selection: TextSelection.collapsed(offset: cursor),
      );
    }
  }

  void _moveCursor(int delta) {
    final val = _pwCtrl.value;
    final cur = val.selection.isValid ? val.selection.baseOffset : val.text.length;
    final next = (cur + delta).clamp(0, val.text.length);
    _pwCtrl.value = val.copyWith(selection: TextSelection.collapsed(offset: next));
  }

  void _setVkbVisible(bool visible) {
    if (_showVkb == visible) return;
    setState(() => _showVkb = visible);
    _vkbAnimCtrl.animateTo(visible ? 1.0 : 0.0);
  }

  Future<void> _submit() async {
    final pw = _pwCtrl.text;
    if (pw.isEmpty) {
      _shakeCtrl.forward(from: 0.0);
      return;
    }
    final ok = await widget.service.submitPassword(pw);
    if (!mounted) return;
    if (!ok) {
      _pwCtrl.clear();
      _shakeCtrl.forward(from: 0.0);
      _pwFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final screen = MediaQuery.sizeOf(context);

    return ListenableBuilder(
      listenable: widget.service,
      builder: (context, _) {
        final req = widget.service.activeRequest;
        if (req == null) return const SizedBox.shrink();

        final displayName = widget.profile.effectiveNameFor(req.username);
        final initial = widget.profile.placeholderInitialFor(req.username);
        final rawErr = widget.service.errorMessage;
        final errText = rawErr == null
            ? null
            : (rawErr == 'AUTH_FAILED' ? l10n.lockPwWrong : rawErr);

        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () {
              if (_showVkb) {
                _setVkbVisible(false);
              } else {
                widget.service.cancel();
              }
            },
          },
          child: Material(
            color: Colors.transparent,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Frosted scrim
                BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.42),
                  ),
                ),
                // Auth card
                AnimatedBuilder(
                  animation: Listenable.merge([
                    _entryCurve,
                    _shakeCtrl,
                    _vkbCurve,
                  ]),
                  builder: (context, child) {
                    final t = _entryCurve.value;
                    final k = _vkbCurve.value;
                    final shakeX = math.sin(_shakeCtrl.value * math.pi * 6) *
                        (1.0 - _shakeCtrl.value) *
                        10.0;
                    return Align(
                      alignment: Alignment(0, lerpDouble(0.0, -0.58, k)!),
                      child: Opacity(
                        opacity: t,
                        child: Transform.translate(
                          offset: Offset(shakeX, (1.0 - t) * 18.0),
                          child: Transform.scale(
                            scale: 0.94 + 0.06 * t,
                            child: child,
                          ),
                        ),
                      ),
                    );
                  },
                  child: Container(
                    width: math.min(screen.width - 36, 420),
                    padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.35),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.36),
                          blurRadius: 36,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: scheme.primaryContainer,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.admin_panel_settings_rounded,
                                color: scheme.onPrimaryContainer,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.polkitTitle,
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (req.message.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      req.message,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        // User identity row
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              MarialUserAvatar(
                                initial: initial,
                                avatarPath: widget.profile.avatarPath,
                                size: 36,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: scheme.onSurface,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      req.username,
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  _setVkbVisible(!_showVkb);
                                  _pwFocus.requestFocus();
                                },
                                icon: Icon(
                                  _showVkb
                                      ? Icons.keyboard_hide_rounded
                                      : Icons.keyboard_rounded,
                                  color: _showVkb
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                  size: 20,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        // Password field
                        TextField(
                          controller: _pwCtrl,
                          focusNode: _pwFocus,
                          obscureText: _obscure,
                          enabled: !widget.service.authenticating,
                          readOnly: _showVkb,
                          showCursor: true,
                          enableSuggestions: false,
                          autocorrect: false,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => unawaited(_submit()),
                          decoration: InputDecoration(
                            labelText: l10n.lockPasswordHint,
                            errorText: errText,
                            filled: true,
                            fillColor: scheme.surfaceContainerLowest,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_rounded
                                    : Icons.visibility_off_rounded,
                                size: 19,
                              ),
                            ),
                          ),
                        ),
                        // Expandable details
                        if (req.actionId.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () =>
                                  setState(() => _showDetails = !_showDetails),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                              ),
                              icon: AnimatedRotation(
                                turns: _showDetails ? 0.5 : 0.0,
                                duration: MarialTheme.mediumMotion,
                                curve: MarialTheme.motionCurve,
                                child: const Icon(
                                  Icons.expand_more_rounded,
                                  size: 16,
                                ),
                              ),
                              label: Text(
                                l10n.polkitDetails,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                          ),
                          MarialExpandable(
                            expanded: _showDetails,
                            child: Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(top: 4),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerLowest,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    req.actionId,
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  for (final e in req.details.entries.take(4))
                                    Text(
                                      '${e.key}: ${e.value}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: widget.service.authenticating
                                  ? null
                                  : widget.service.cancel,
                              child: Text(l10n.commonCancel),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: widget.service.authenticating
                                  ? null
                                  : () => unawaited(_submit()),
                              child: widget.service.authenticating
                                  ? SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: scheme.onPrimary,
                                      ),
                                    )
                                  : Text(l10n.polkitAuthenticate),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                // Reusable real Marial VKB with smooth slide/fade
                AnimatedBuilder(
                  animation: _vkbCurve,
                  builder: (context, child) {
                    final k = _vkbCurve.value;
                    if (k <= 0.001) return const SizedBox.shrink();
                    return Positioned(
                      left: 0,
                      right: 0,
                      bottom: 24,
                      child: IgnorePointer(
                        ignoring: k < 0.15,
                        child: Opacity(
                          opacity: k,
                          child: Transform.translate(
                            offset: Offset(0, (1.0 - k) * 56.0),
                            child: Transform.scale(
                              scale: lerpDouble(0.96, 1.0, k)!,
                              child: child,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  child: Center(
                    child: ListenableBuilder(
                      listenable: _embeddedVkbCtrl,
                      builder: (context, _) {
                        final isTkl =
                            _embeddedVkbCtrl.layout == KeyboardLayout.tkl87;
                        final targetW = math.min(
                          screen.width - 32,
                          isTkl
                              ? VirtualKeyboardController.defaultTklSize.width
                              : math.max(
                                  VirtualKeyboardController.defaultSize.width,
                                  620.0,
                                ),
                        );
                        return VirtualKeyboardCard(
                          controller: _embeddedVkbCtrl,
                          width: targetW,
                          height: 292,
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
