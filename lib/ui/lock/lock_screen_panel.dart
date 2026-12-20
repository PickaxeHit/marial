import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../services/appearance_service.dart';
import '../../services/lock_profile_service.dart';
import '../../state/lock_screen_controller.dart';
import '../../state/virtual_keyboard_controller.dart';
import '../keyboard/virtual_keyboard_panel.dart';
import '../theme/marial_theme.dart';
import '../wallpaper/wallpaper_layer.dart';
import '../widgets/marial_user_avatar.dart';

/// Fullscreen Windows-10-inspired lock screen overlay surface.
///
/// - When `profile.requirePassword` is `false`, swiping up slides the curtain
///   away to unlock immediately.
/// - When `profile.requirePassword` is `true`, tapping/swiping up slides the
///   clock upward and fades in the user avatar, display name, password field,
///   in-overlay soft keyboard toggle, and Switch User (Display Manager) button.
class LockScreenPanel extends StatefulWidget {
  const LockScreenPanel({
    super.key,
    required this.controller,
    required this.appearance,
    required this.brightness,
    required this.batteryPercent,
    required this.batteryCharging,
    required this.wifiConnected,
    required this.unreadNotifications,
    required this.profile,
    required this.username,
    required this.onVerifyPassword,
    required this.onSwitchUser,
    this.use24HourFormat = true,
  });

  final LockScreenController controller;
  final AppearanceConfig appearance;
  final Brightness brightness;
  final int batteryPercent;
  final bool batteryCharging;
  final bool wifiConnected;
  final int unreadNotifications;
  final LockProfileConfig profile;
  final String username;
  final Future<bool> Function(String password) onVerifyPassword;
  final Future<bool> Function() onSwitchUser;
  final bool use24HourFormat;

  @override
  State<LockScreenPanel> createState() => _LockScreenPanelState();
}

class _LockScreenPanelState extends State<LockScreenPanel>
    with TickerProviderStateMixin {
  /// 0.0 = fully off-screen above top edge (`y = -height`),
  /// 1.0 = fully covering the screen (`y = 0`).
  late final AnimationController _curtainCtrl;

  /// 0.0 = clean clock view, 1.0 = clock shifted up & auth card revealed.
  late final AnimationController _authCtrl;
  late final CurvedAnimation _authCurve;

  /// Horizontal shake feedback on wrong password.
  late final AnimationController _shakeCtrl;

  /// Smooth slide-up & card-shift animation for the embedded VKB.
  late final AnimationController _vkbAnimCtrl;
  late final CurvedAnimation _vkbCurve;

  final FocusNode _rootFocusNode = FocusNode();
  final FocusNode _pwFocusNode = FocusNode();
  final TextEditingController _pwCtrl = TextEditingController();
  late final VirtualKeyboardController _embeddedVkbCtrl;

  Timer? _clockTimer;
  DateTime _now = DateTime.now();
  bool _unlocking = false;
  bool _authVisible = false;
  bool _verifying = false;
  bool _obscurePw = true;
  bool _showSoftKb = false;
  String? _errorText;
  bool _switchingUser = false;

  @override
  void initState() {
    super.initState();
    _curtainCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      reverseDuration: const Duration(milliseconds: 280),
      value: 0.0,
    );
    _authCtrl = AnimationController(
      vsync: this,
      duration: MarialTheme.standardMotion,
      reverseDuration: MarialTheme.mediumMotion,
      value: 0.0,
    );
    _authCurve = MarialTheme.curved(_authCtrl);
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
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
        onSubmit: () => unawaited(_submitPassword()),
        onEscape: () {
          if (_showSoftKb) {
            _setSoftKbVisible(false);
          } else {
            _hideAuth();
          }
        },
        onClose: () {
          if (mounted) _setSoftKbVisible(false);
        },
      ),
    );
    _curtainCtrl.animateTo(1.0, curve: Curves.easeOutCubic);
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _rootFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _curtainCtrl.dispose();
    _authCurve.dispose();
    _authCtrl.dispose();
    _shakeCtrl.dispose();
    _vkbCurve.dispose();
    _vkbAnimCtrl.dispose();
    _embeddedVkbCtrl.dispose();
    _rootFocusNode.dispose();
    _pwFocusNode.dispose();
    _pwCtrl.dispose();
    super.dispose();
  }

  void _showAuth({String? seedChar}) {
    if (!widget.profile.requirePassword || _unlocking) return;
    if (!_authVisible) {
      setState(() {
        _authVisible = true;
        _errorText = null;
      });
      _authCtrl.animateTo(1.0);
    }
    if (seedChar != null && seedChar.isNotEmpty) {
      _insertText(seedChar);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _authVisible) {
        _pwFocusNode.requestFocus();
      }
    });
  }

  void _setSoftKbVisible(bool visible) {
    if (_showSoftKb == visible) return;
    setState(() => _showSoftKb = visible);
    _vkbAnimCtrl.animateTo(visible ? 1.0 : 0.0);
  }

  void _hideAuth() {
    if (!_authVisible || _unlocking || _verifying) return;
    _pwFocusNode.unfocus();
    setState(() {
      _authVisible = false;
      _showSoftKb = false;
      _errorText = null;
    });
    _vkbAnimCtrl.animateTo(0.0);
    _authCtrl.animateTo(0.0);
    _rootFocusNode.requestFocus();
  }

  Future<void> _triggerUnlock() async {
    if (_unlocking) return;
    _unlocking = true;
    _pwFocusNode.unfocus();
    _setSoftKbVisible(false);
    await _curtainCtrl.animateTo(
      0.0,
      duration: MarialTheme.standardMotion,
      curve: MarialTheme.motionCurve,
    );
    await widget.controller.completeUnlock();
  }

  Future<void> _submitPassword() async {
    if (_verifying || _unlocking) return;
    final pw = _pwCtrl.text;
    if (pw.isEmpty) {
      _shakeCtrl.forward(from: 0.0);
      setState(() => _errorText = AppLocalizations.of(context).lockPwEmpty);
      return;
    }
    setState(() {
      _verifying = true;
      _errorText = null;
    });
    final ok = await widget.onVerifyPassword(pw);
    if (!mounted) return;
    if (ok) {
      _pwCtrl.clear();
      setState(() => _verifying = false);
      await _triggerUnlock();
    } else {
      _pwCtrl.clear();
      setState(() {
        _verifying = false;
        _errorText = AppLocalizations.of(context).lockPwWrong;
      });
      _shakeCtrl.forward(from: 0.0);
      _pwFocusNode.requestFocus();
    }
  }

  Future<void> _handleSwitchUser() async {
    if (_switchingUser) return;
    setState(() {
      _switchingUser = true;
      _errorText = null;
    });
    final ok = await widget.onSwitchUser();
    if (!mounted) return;
    setState(() {
      _switchingUser = false;
      if (!ok) {
        _errorText = AppLocalizations.of(context).lockSwitchUserFailed;
      }
    });
  }

  void _insertText(String text) {
    final val = _pwCtrl.value;
    final sel = val.selection;
    final start = sel.isValid ? sel.start : val.text.length;
    final end = sel.isValid ? sel.end : val.text.length;
    final nextText = val.text.replaceRange(start, end, text);
    final nextPos = start + text.length;
    _pwCtrl.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextPos),
    );
    if (_errorText != null) {
      setState(() => _errorText = null);
    }
  }

  void _backspace() {
    final val = _pwCtrl.value;
    if (val.text.isEmpty) return;
    final sel = val.selection;
    if (sel.isValid && !sel.isCollapsed) {
      final nextText = val.text.replaceRange(sel.start, sel.end, '');
      _pwCtrl.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: sel.start),
      );
    } else {
      final cursor = sel.isValid ? sel.start : val.text.length;
      if (cursor <= 0) return;
      final nextText = val.text.replaceRange(cursor - 1, cursor, '');
      _pwCtrl.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: cursor - 1),
      );
    }
  }

  void _deleteForward() {
    final val = _pwCtrl.value;
    if (val.text.isEmpty) return;
    final sel = val.selection;
    if (sel.isValid && !sel.isCollapsed) {
      final nextText = val.text.replaceRange(sel.start, sel.end, '');
      _pwCtrl.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: sel.start),
      );
    } else {
      final cursor = sel.isValid ? sel.start : val.text.length;
      if (cursor >= val.text.length) return;
      final nextText = val.text.replaceRange(cursor, cursor + 1, '');
      _pwCtrl.value = TextEditingValue(
        text: nextText,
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

  void _onVerticalDragUpdate(DragUpdateDetails details, double screenHeight) {
    if (_unlocking || screenHeight <= 0) return;
    if (widget.profile.requirePassword) {
      // Only handle drag-up on clock view to reveal password prompt.
      if (!_authVisible) {
        final next =
            (_authCtrl.value - details.delta.dy / (screenHeight * 0.45))
                .clamp(0.0, 1.0);
        _authCtrl.value = next;
      }
      return;
    }
    final next = (_curtainCtrl.value + details.delta.dy / screenHeight)
        .clamp(0.0, 1.0);
    _curtainCtrl.value = next;
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (_unlocking) return;
    final vy = details.velocity.pixelsPerSecond.dy;
    if (widget.profile.requirePassword) {
      if (!_authVisible) {
        if (vy < -500 || _authCtrl.value > 0.35) {
          _showAuth();
        } else {
          _authCtrl.animateTo(0.0, curve: Curves.easeOutCubic);
        }
      } else if (vy > 700 && !_showSoftKb) {
        _hideAuth();
      }
      return;
    }
    if (vy < -650 || _curtainCtrl.value < 0.76) {
      unawaited(_triggerUnlock());
    } else {
      _curtainCtrl.animateTo(
        1.0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  KeyEventResult _onRootKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.handled;

    if (!widget.profile.requirePassword) {
      if (event.logicalKey == LogicalKeyboardKey.space ||
          event.logicalKey == LogicalKeyboardKey.enter ||
          event.logicalKey == LogicalKeyboardKey.numpadEnter ||
          event.logicalKey == LogicalKeyboardKey.arrowUp) {
        unawaited(_triggerUnlock());
      }
      return KeyEventResult.handled;
    }

    if (!_authVisible) {
      final ch = event.character;
      if (event.logicalKey == LogicalKeyboardKey.space ||
          event.logicalKey == LogicalKeyboardKey.enter ||
          event.logicalKey == LogicalKeyboardKey.numpadEnter ||
          event.logicalKey == LogicalKeyboardKey.arrowUp) {
        _showAuth();
        return KeyEventResult.handled;
      }
      if (ch != null && ch.isNotEmpty && ch.codeUnitAt(0) >= 0x20) {
        _showAuth(seedChar: ch);
        return KeyEventResult.handled;
      }
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (_showSoftKb) {
        _setSoftKbVisible(false);
      } else {
        _hideAuth();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final isZh = locale.startsWith('zh');
    final timeStr = widget.use24HourFormat
        ? DateFormat('HH:mm').format(_now)
        : DateFormat('h:mm').format(_now);
    final dateStr = isZh
        ? DateFormat('M月d日 EEEE', 'zh_CN').format(_now)
        : DateFormat('EEEE, MMMM d', 'en_US').format(_now);
    final displayName = widget.profile.effectiveNameFor(widget.username);
    final initial = widget.profile.placeholderInitialFor(widget.username);
    final reqPw = widget.profile.requirePassword;

    return Focus(
      focusNode: _rootFocusNode,
      autofocus: true,
      onKeyEvent: _onRootKeyEvent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final h = constraints.maxHeight;
          final w = constraints.maxWidth;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: reqPw && !_authVisible ? () => _showAuth() : null,
            onVerticalDragUpdate: (d) => _onVerticalDragUpdate(d, h),
            onVerticalDragEnd: _onVerticalDragEnd,
            child: AnimatedBuilder(
              animation: _curtainCtrl,
              builder: (context, child) {
                final offsetY = -(1.0 - _curtainCtrl.value) * h;
                return Transform.translate(
                  offset: Offset(0, offsetY),
                  child: child,
                );
              },
              child: Material(
                type: MaterialType.transparency,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Wallpaper background
                    MarialWallpaperCanvas(
                      config: widget.appearance,
                      brightness: widget.brightness,
                      animate: false,
                    ),
                    // Animated blur + scrim when revealing password card
                    AnimatedBuilder(
                      animation: _authCurve,
                      builder: (context, _) {
                        final t = reqPw ? _authCurve.value : 0.0;
                        final sigma = 18.0 * t;
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            if (sigma > 0.2)
                              BackdropFilter(
                                filter: ImageFilter.blur(
                                  sigmaX: sigma,
                                  sigmaY: sigma,
                                ),
                                child: const SizedBox.expand(),
                              ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(
                                      alpha: lerpDouble(0.22, 0.42, t)!,
                                    ),
                                    Colors.black.withValues(
                                      alpha: lerpDouble(0.14, 0.36, t)!,
                                    ),
                                    Colors.black.withValues(
                                      alpha: lerpDouble(0.36, 0.56, t)!,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    // Top-left back-to-clock button in password mode
                    if (reqPw)
                      AnimatedBuilder(
                        animation: _authCurve,
                        builder: (context, child) {
                          final t = _authCurve.value;
                          return Positioned(
                            top: 22,
                            left: 24,
                            child: IgnorePointer(
                              ignoring: t < 0.2,
                              child: Opacity(opacity: t, child: child),
                            ),
                          );
                        },
                        child: _LockPillIconButton(
                          icon: Icons.arrow_downward_rounded,
                          tooltip: l10n.qsActionCancel,
                          onTap: _hideAuth,
                        ),
                      ),
                    // Top-right compact status capsule
                    Positioned(
                      top: 24,
                      right: 28,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.32),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.unreadNotifications > 0) ...[
                              const Icon(
                                Icons.notifications_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${widget.unreadNotifications}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Icon(
                              widget.wifiConnected
                                  ? Icons.wifi_rounded
                                  : Icons.wifi_off_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 10),
                            Icon(
                              widget.batteryCharging
                                  ? Icons.battery_charging_full_rounded
                                  : Icons.battery_std_rounded,
                              size: 17,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${widget.batteryPercent}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Expressive clock & date: slides smoothly upward in password mode
                    AnimatedBuilder(
                      animation: _authCurve,
                      builder: (context, child) {
                        final t = reqPw ? _authCurve.value : 0.0;
                        final kbShift = (_showSoftKb && reqPw) ? 0.10 : 0.0;
                        final alignY = lerpDouble(-0.30, -0.78 - kbShift, t)!;
                        final scale = lerpDouble(1.0, 0.56, t)!;
                        final opacity =
                            (_showSoftKb && reqPw) ? (1.0 - t * 0.72) : 1.0;
                        return Align(
                          alignment: Alignment(0, alignY),
                          child: Opacity(
                            opacity: opacity.clamp(0.0, 1.0),
                            child: Transform.scale(
                              scale: scale,
                              child: child,
                            ),
                          ),
                        );
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            timeStr,
                            style: TextStyle(
                              color: Colors.white,
                              fontFamily: 'NotoSans',
                              fontFamilyFallback: const ['NotoSansCJK'],
                              fontSize: 92,
                              fontWeight: FontWeight.w300,
                              letterSpacing: -2,
                              height: 1.0,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              shadows: [
                                Shadow(
                                  color: Colors.black.withValues(alpha: 0.32),
                                  blurRadius: 24,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            dateStr,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontFamily: 'NotoSans',
                              fontFamilyFallback: const ['NotoSansCJK'],
                              fontSize: 20,
                              fontWeight: FontWeight.w500,
                              shadows: [
                                Shadow(
                                  color: Colors.black.withValues(alpha: 0.28),
                                  blurRadius: 12,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Auth overlay: Avatar + Display Name + Password box
                    if (reqPw)
                      AnimatedBuilder(
                        animation: Listenable.merge([
                          _authCurve,
                          _shakeCtrl,
                          _vkbCurve,
                        ]),
                        builder: (context, child) {
                          final t = _authCurve.value;
                          final k = _vkbCurve.value;
                          final shakeX = math.sin(_shakeCtrl.value * math.pi * 6) *
                              (1.0 - _shakeCtrl.value) *
                              12.0;
                          final slideY = (1.0 - t) * 44.0;
                          final targetAlignY = lerpDouble(0.08, -0.46, k)!;
                          return Align(
                            alignment: Alignment(0, targetAlignY),
                            child: IgnorePointer(
                              ignoring: t < 0.2,
                              child: Opacity(
                                opacity: t,
                                child: Transform.translate(
                                  offset: Offset(shakeX, slideY),
                                  child: Transform.scale(
                                    scale: lerpDouble(0.94, 1.0, t)!,
                                    child: child,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                        child: _buildAuthCard(
                          scheme: scheme,
                          l10n: l10n,
                          displayName: displayName,
                          initial: initial,
                        ),
                      ),
                    // Reuse the real Marial VKB card with smooth slide/fade
                    if (reqPw)
                      AnimatedBuilder(
                        animation: _vkbCurve,
                        builder: (context, child) {
                          final k = _vkbCurve.value;
                          if (k <= 0.001) return const SizedBox.shrink();
                          return Positioned(
                            left: 0,
                            right: 0,
                            bottom: 72,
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
                              final isTkl = _embeddedVkbCtrl.layout ==
                                  KeyboardLayout.tkl87;
                              final targetW = math.min(
                                w - 32,
                                isTkl
                                    ? VirtualKeyboardController
                                        .defaultTklSize.width
                                    : math.max(
                                        VirtualKeyboardController
                                            .defaultSize.width,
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
                    // Bottom center hint (clean clock view only)
                    AnimatedBuilder(
                      animation: _authCurve,
                      builder: (context, child) {
                        final vis = reqPw ? (1.0 - _authCurve.value) : 1.0;
                        return Positioned(
                          left: 0,
                          right: 0,
                          bottom: 32,
                          child: IgnorePointer(
                            ignoring: vis < 0.2,
                            child: Opacity(opacity: vis, child: child),
                          ),
                        );
                      },
                      child: Center(
                        child: Material(
                          color: Colors.black.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(24),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: reqPw
                                ? () => _showAuth()
                                : () => unawaited(_triggerUnlock()),
                            borderRadius: BorderRadius.circular(24),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    reqPw
                                        ? Icons.lock_outline_rounded
                                        : Icons.keyboard_arrow_up_rounded,
                                    size: 19,
                                    color:
                                        Colors.white.withValues(alpha: 0.92),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    reqPw
                                        ? l10n.lockTapToUnlock
                                        : l10n.lockSwipeUpHint,
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.92),
                                      fontFamily: 'NotoSans',
                                      fontFamilyFallback: const ['NotoSansCJK'],
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Bottom-right controls: Soft Keyboard (in pw mode) + Switch User
                    Positioned(
                      right: 24,
                      bottom: 22,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (reqPw) ...[
                            AnimatedBuilder(
                              animation: _authCurve,
                              builder: (context, child) {
                                final t = _authCurve.value;
                                return IgnorePointer(
                                  ignoring: t < 0.2,
                                  child: Opacity(opacity: t, child: child),
                                );
                              },
                              child: _LockPillIconButton(
                                icon: _showSoftKb
                                    ? Icons.keyboard_hide_rounded
                                    : Icons.keyboard_rounded,
                                tooltip: l10n.lockSoftKeyboard,
                                active: _showSoftKb,
                                onTap: () {
                                  _setSoftKbVisible(!_showSoftKb);
                                  _pwFocusNode.requestFocus();
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          _LockPillButton(
                            icon: _switchingUser
                                ? null
                                : Icons.switch_account_rounded,
                            loading: _switchingUser,
                            label: l10n.lockSwitchUser,
                            onTap: _switchingUser
                                ? null
                                : () => unawaited(_handleSwitchUser()),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAuthCard({
    required ColorScheme scheme,
    required AppLocalizations l10n,
    required String displayName,
    required String initial,
  }) {
    final avatarSize = _showSoftKb ? 78.0 : 104.0;
    return SizedBox(
      width: 340,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.30),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: MarialUserAvatar(
              initial: initial,
              avatarPath: widget.profile.avatarPath,
              size: avatarSize,
              borderColor: Colors.white.withValues(alpha: 0.55),
              borderWidth: 2.5,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontFamily: 'NotoSans',
              fontFamilyFallback: const ['NotoSansCJK'],
              fontSize: _showSoftKb ? 20 : 24,
              fontWeight: FontWeight.w600,
              shadows: [
                Shadow(
                  color: Colors.black.withValues(alpha: 0.32),
                  blurRadius: 12,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.40),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: _errorText != null
                    ? scheme.error.withValues(alpha: 0.85)
                    : Colors.white.withValues(alpha: 0.28),
                width: 1.2,
              ),
            ),
            padding: const EdgeInsets.fromLTRB(18, 4, 6, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _pwCtrl,
                    focusNode: _pwFocusNode,
                    obscureText: _obscurePw,
                    enabled: !_verifying,
                    readOnly: _showSoftKb,
                    showCursor: true,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => unawaited(_submitPassword()),
                    onChanged: (_) {
                      if (_errorText != null) {
                        setState(() => _errorText = null);
                      }
                    },
                    cursorColor: Colors.white,
                    style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'NotoSans',
                      fontFamilyFallback: ['NotoSansCJK'],
                      fontSize: 15,
                    ),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: l10n.lockPasswordHint,
                      hintStyle: TextStyle(
                        color: Colors.white.withValues(alpha: 0.60),
                        fontFamily: 'NotoSans',
                        fontFamilyFallback: const ['NotoSansCJK'],
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() => _obscurePw = !_obscurePw),
                  icon: Icon(
                    _obscurePw
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    size: 19,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 2),
                Material(
                  color: scheme.primary,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _verifying ? null : () => unawaited(_submitPassword()),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: Center(
                        child: _verifying
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: scheme.onPrimary,
                                ),
                              )
                            : Icon(
                                Icons.arrow_forward_rounded,
                                size: 20,
                                color: scheme.onPrimary,
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 22,
            child: _errorText != null
                ? Text(
                    _errorText!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFFFB4AB),
                      fontFamily: 'NotoSans',
                      fontFamilyFallback: ['NotoSansCJK'],
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _LockPillButton extends StatelessWidget {
  const _LockPillButton({
    this.icon,
    this.loading = false,
    required this.label,
    this.onTap,
  });

  final IconData? icon;
  final bool loading;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.34),
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              else if (icon != null)
                Icon(icon, size: 17, color: Colors.white),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'NotoSans',
                  fontFamilyFallback: ['NotoSansCJK'],
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LockPillIconButton extends StatelessWidget {
  const _LockPillIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? scheme.primary : Colors.black.withValues(alpha: 0.34),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: active ? 0.35 : 0.18),
              ),
            ),
            child: Icon(
              icon,
              size: 19,
              color: active ? scheme.onPrimary : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
