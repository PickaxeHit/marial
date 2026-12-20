import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../services/appearance_service.dart';
import '../../services/greetd_service.dart';
import '../../services/greeter_discovery_service.dart';
import '../../state/virtual_keyboard_controller.dart';
import '../keyboard/virtual_keyboard_panel.dart';
import '../theme/marial_theme.dart';
import '../wallpaper/wallpaper_layer.dart';
import '../widgets/marial_user_avatar.dart';

/// Fullscreen Material 3 `greetd` login screen sharing the visual language,
/// clock/wallpaper transitions, and embedded soft keyboard of [LockScreenPanel].
class GreeterPanel extends StatefulWidget {
  const GreeterPanel({
    super.key,
    required this.users,
    required this.selectedUser,
    required this.customUsernameMode,
    required this.sessions,
    required this.selectedSession,
    required this.appearance,
    required this.brightness,
    required this.status,
    required this.isPreview,
    required this.onSelectUser,
    required this.onEnterCustomUserMode,
    required this.onSelectSession,
    required this.onSubmitLogin,
    required this.onLoginSuccessExit,
    required this.onPowerAction,
    this.onExitPreview,
    this.use24HourFormat = true,
  });

  final List<GreeterUser> users;
  final GreeterUser? selectedUser;
  final bool customUsernameMode;
  final List<GreeterSession> sessions;
  final GreeterSession? selectedSession;
  final AppearanceConfig appearance;
  final Brightness brightness;
  final GreeterSystemStatus status;
  final bool isPreview;
  final ValueChanged<GreeterUser> onSelectUser;
  final VoidCallback onEnterCustomUserMode;
  final ValueChanged<GreeterSession> onSelectSession;
  final Future<GreetdAuthResult> Function(String username, String password)
      onSubmitLogin;
  final Future<void> Function() onLoginSuccessExit;
  final Future<bool> Function(String action) onPowerAction;
  final VoidCallback? onExitPreview;
  final bool use24HourFormat;

  @override
  State<GreeterPanel> createState() => _GreeterPanelState();
}

enum _GreeterOverlayMenu { none, users, sessions, power }

class _GreeterPanelState extends State<GreeterPanel>
    with TickerProviderStateMixin {
  /// 0.0 = off-screen above top edge, 1.0 = covering screen.
  late final AnimationController _curtainCtrl;

  /// 0.0 = clean clock view, 1.0 = clock shifted up & auth card revealed.
  late final AnimationController _authCtrl;
  late final CurvedAnimation _authCurve;

  /// Horizontal shake feedback on wrong password / auth failure.
  late final AnimationController _shakeCtrl;

  /// Smooth slide-up & card-shift animation for the embedded VKB.
  late final AnimationController _vkbAnimCtrl;
  late final CurvedAnimation _vkbCurve;

  final FocusNode _rootFocusNode = FocusNode();
  final FocusNode _userFocusNode = FocusNode();
  final FocusNode _pwFocusNode = FocusNode();
  final TextEditingController _userCtrl = TextEditingController();
  final TextEditingController _pwCtrl = TextEditingController();
  late final VirtualKeyboardController _embeddedVkbCtrl;

  Timer? _clockTimer;
  Timer? _confirmResetTimer;
  DateTime _now = DateTime.now();
  bool _signingIn = false;
  bool _exiting = false;
  bool _authVisible = true;
  bool _obscurePw = true;
  bool _showSoftKb = false;
  String? _errorText;
  String? _infoText;
  _GreeterOverlayMenu _openMenu = _GreeterOverlayMenu.none;
  String? _pendingPowerConfirm;

  @override
  void initState() {
    super.initState();
    _curtainCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      reverseDuration: const Duration(milliseconds: 260),
      value: 1.0,
    );
    _authCtrl = AnimationController(
      vsync: this,
      duration: MarialTheme.standardMotion,
      reverseDuration: MarialTheme.mediumMotion,
      value: 1.0,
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
        onSubmit: () {
          if (_activeController == _userCtrl) {
            _pwFocusNode.requestFocus();
          } else {
            unawaited(_submitLogin());
          }
        },
        onEscape: () {
          if (_openMenu != _GreeterOverlayMenu.none) {
            setState(() => _openMenu = _GreeterOverlayMenu.none);
          } else if (_showSoftKb) {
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

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.customUsernameMode) {
        _userFocusNode.requestFocus();
      } else {
        _pwFocusNode.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(covariant GreeterPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.customUsernameMode != oldWidget.customUsernameMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_authVisible) return;
        if (widget.customUsernameMode) {
          _userFocusNode.requestFocus();
        } else {
          _pwFocusNode.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _confirmResetTimer?.cancel();
    _curtainCtrl.dispose();
    _authCurve.dispose();
    _authCtrl.dispose();
    _shakeCtrl.dispose();
    _vkbCurve.dispose();
    _vkbAnimCtrl.dispose();
    _embeddedVkbCtrl.dispose();
    _rootFocusNode.dispose();
    _userFocusNode.dispose();
    _pwFocusNode.dispose();
    _userCtrl.dispose();
    _pwCtrl.dispose();
    super.dispose();
  }

  TextEditingController get _activeController {
    if (widget.customUsernameMode && _userFocusNode.hasFocus) {
      return _userCtrl;
    }
    return _pwCtrl;
  }

  void _showAuth({String? seedChar}) {
    if (_exiting) return;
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
      if (!mounted || !_authVisible) return;
      if (widget.customUsernameMode && _userCtrl.text.trim().isEmpty) {
        _userFocusNode.requestFocus();
      } else {
        _pwFocusNode.requestFocus();
      }
    });
  }

  void _hideAuth() {
    if (!_authVisible || _exiting || _signingIn) return;
    _pwFocusNode.unfocus();
    _userFocusNode.unfocus();
    setState(() {
      _authVisible = false;
      _showSoftKb = false;
      _openMenu = _GreeterOverlayMenu.none;
      _pendingPowerConfirm = null;
      _errorText = null;
    });
    _vkbAnimCtrl.animateTo(0.0);
    _authCtrl.animateTo(0.0);
    _rootFocusNode.requestFocus();
  }

  void _setSoftKbVisible(bool visible) {
    if (_showSoftKb == visible) return;
    setState(() {
      _showSoftKb = visible;
      if (visible) _openMenu = _GreeterOverlayMenu.none;
    });
    _vkbAnimCtrl.animateTo(visible ? 1.0 : 0.0);
  }

  void _toggleMenu(_GreeterOverlayMenu menu) {
    setState(() {
      _pendingPowerConfirm = null;
      _openMenu = _openMenu == menu ? _GreeterOverlayMenu.none : menu;
      if (_openMenu != _GreeterOverlayMenu.none && _showSoftKb) {
        _showSoftKb = false;
        _vkbAnimCtrl.animateTo(0.0);
      }
    });
  }

  Future<void> _submitLogin() async {
    if (_signingIn || _exiting) return;
    final l10n = AppLocalizations.of(context);
    final username = widget.customUsernameMode
        ? _userCtrl.text.trim()
        : (widget.selectedUser?.username ?? '');
    if (username.isEmpty) {
      _shakeCtrl.forward(from: 0.0);
      setState(() => _errorText = l10n.greeterUsernameHint);
      _userFocusNode.requestFocus();
      return;
    }
    final pw = _pwCtrl.text;
    if (pw.isEmpty) {
      _shakeCtrl.forward(from: 0.0);
      setState(() => _errorText = l10n.lockPwEmpty);
      _pwFocusNode.requestFocus();
      return;
    }

    setState(() {
      _signingIn = true;
      _errorText = null;
      _infoText = null;
      _openMenu = _GreeterOverlayMenu.none;
    });

    final result = await widget.onSubmitLogin(username, pw);
    if (!mounted) return;

    if (result.success) {
      _pwCtrl.clear();
      setState(() {
        _signingIn = false;
        _exiting = true;
      });
      _pwFocusNode.unfocus();
      _userFocusNode.unfocus();
      _setSoftKbVisible(false);
      await _curtainCtrl.animateTo(
        0.0,
        duration: MarialTheme.standardMotion,
        curve: MarialTheme.motionCurve,
      );
      await widget.onLoginSuccessExit();
    } else {
      _pwCtrl.clear();
      setState(() {
        _signingIn = false;
        _errorText = (result.errorMessage != null &&
                result.errorMessage!.trim().isNotEmpty)
            ? result.errorMessage!.trim()
            : l10n.greeterAuthFailed;
        _infoText = result.infoMessage;
      });
      _shakeCtrl.forward(from: 0.0);
      _pwFocusNode.requestFocus();
    }
  }

  void _handlePowerTap(String action) {
    if (widget.isPreview) {
      setState(() {
        _openMenu = _GreeterOverlayMenu.none;
        _pendingPowerConfirm = null;
        _infoText = '${AppLocalizations.of(context).greeterPreviewBadge}: $action';
      });
      return;
    }
    if (action == 'suspend') {
      setState(() {
        _openMenu = _GreeterOverlayMenu.none;
        _pendingPowerConfirm = null;
      });
      unawaited(widget.onPowerAction('suspend'));
      return;
    }
    if (_pendingPowerConfirm == action) {
      _confirmResetTimer?.cancel();
      setState(() {
        _openMenu = _GreeterOverlayMenu.none;
        _pendingPowerConfirm = null;
      });
      unawaited(widget.onPowerAction(action));
      return;
    }
    _confirmResetTimer?.cancel();
    setState(() => _pendingPowerConfirm = action);
    _confirmResetTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _pendingPowerConfirm = null);
    });
  }

  void _insertText(String text) {
    final ctrl = _activeController;
    final val = ctrl.value;
    final sel = val.selection;
    final start = sel.isValid ? sel.start : val.text.length;
    final end = sel.isValid ? sel.end : val.text.length;
    final nextText = val.text.replaceRange(start, end, text);
    final nextPos = start + text.length;
    ctrl.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextPos),
    );
    if (_errorText != null) {
      setState(() => _errorText = null);
    }
  }

  void _backspace() {
    final ctrl = _activeController;
    final val = ctrl.value;
    if (val.text.isEmpty) return;
    final sel = val.selection;
    if (sel.isValid && !sel.isCollapsed) {
      final nextText = val.text.replaceRange(sel.start, sel.end, '');
      ctrl.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: sel.start),
      );
    } else {
      final cursor = sel.isValid ? sel.start : val.text.length;
      if (cursor <= 0) return;
      final nextText = val.text.replaceRange(cursor - 1, cursor, '');
      ctrl.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: cursor - 1),
      );
    }
  }

  void _deleteForward() {
    final ctrl = _activeController;
    final val = ctrl.value;
    if (val.text.isEmpty) return;
    final sel = val.selection;
    if (sel.isValid && !sel.isCollapsed) {
      final nextText = val.text.replaceRange(sel.start, sel.end, '');
      ctrl.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: sel.start),
      );
    } else {
      final cursor = sel.isValid ? sel.start : val.text.length;
      if (cursor >= val.text.length) return;
      final nextText = val.text.replaceRange(cursor, cursor + 1, '');
      ctrl.value = TextEditingValue(
        text: nextText,
        selection: TextSelection.collapsed(offset: cursor),
      );
    }
  }

  void _moveCursor(int delta) {
    final ctrl = _activeController;
    final val = ctrl.value;
    final cur =
        val.selection.isValid ? val.selection.baseOffset : val.text.length;
    final next = (cur + delta).clamp(0, val.text.length);
    ctrl.value = val.copyWith(selection: TextSelection.collapsed(offset: next));
  }

  void _onVerticalDragUpdate(DragUpdateDetails details, double screenHeight) {
    if (_exiting || screenHeight <= 0) return;
    if (!_authVisible) {
      final next =
          (_authCtrl.value - details.delta.dy / (screenHeight * 0.45))
              .clamp(0.0, 1.0);
      _authCtrl.value = next;
    }
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (_exiting) return;
    final vy = details.velocity.pixelsPerSecond.dy;
    if (!_authVisible) {
      if (vy < -500 || _authCtrl.value > 0.35) {
        _showAuth();
      } else {
        _authCtrl.animateTo(0.0, curve: Curves.easeOutCubic);
      }
    } else if (vy > 700 && !_showSoftKb && _openMenu == _GreeterOverlayMenu.none) {
      _hideAuth();
    }
  }

  KeyEventResult _onRootKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.handled;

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
      if (_openMenu != _GreeterOverlayMenu.none) {
        setState(() {
          _openMenu = _GreeterOverlayMenu.none;
          _pendingPowerConfirm = null;
        });
      } else if (_showSoftKb) {
        _setSoftKbVisible(false);
      } else if (widget.isPreview && widget.onExitPreview != null) {
        widget.onExitPreview!();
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

    final user = widget.selectedUser;
    final displayName = widget.customUsernameMode
        ? l10n.greeterOtherUser
        : (user?.effectiveName ?? l10n.greeterOtherUser);
    final initial = widget.customUsernameMode
        ? (_userCtrl.text.trim().isNotEmpty
            ? String.fromCharCode(_userCtrl.text.trim().runes.first)
                .toUpperCase()
            : '?')
        : (user?.initial ?? '?');
    final avatarPath = widget.customUsernameMode ? '' : (user?.avatarPath ?? '');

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
            onTap: () {
              if (_openMenu != _GreeterOverlayMenu.none) {
                setState(() {
                  _openMenu = _GreeterOverlayMenu.none;
                  _pendingPowerConfirm = null;
                });
              } else if (!_authVisible) {
                _showAuth();
              }
            },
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
                      animate: true,
                    ),
                    // Animated blur + scrim when auth card is visible
                    AnimatedBuilder(
                      animation: _authCurve,
                      builder: (context, _) {
                        final t = _authCurve.value;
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
                    // Top-left: collapse-to-clock button + preview close pill
                    Positioned(
                      top: 22,
                      left: 24,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedBuilder(
                            animation: _authCurve,
                            builder: (context, child) {
                              final t = _authCurve.value;
                              return IgnorePointer(
                                ignoring: t < 0.2,
                                child: Opacity(opacity: t, child: child),
                              );
                            },
                            child: _GreeterPillIconButton(
                              icon: Icons.arrow_downward_rounded,
                              tooltip: l10n.commonCancel,
                              onTap: _hideAuth,
                            ),
                          ),
                          if (widget.isPreview) ...[
                            const SizedBox(width: 10),
                            _GreeterPillButton(
                              icon: Icons.close_rounded,
                              label: l10n.greeterPreviewBadge,
                              onTap: widget.onExitPreview,
                            ),
                          ],
                        ],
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
                            Icon(
                              widget.status.networkConnected
                                  ? Icons.wifi_rounded
                                  : Icons.wifi_off_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                            if (widget.status.hasBattery) ...[
                              const SizedBox(width: 10),
                              Icon(
                                widget.status.batteryCharging
                                    ? Icons.battery_charging_full_rounded
                                    : Icons.battery_std_rounded,
                                size: 17,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '${widget.status.batteryPercent}%',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    // Expressive clock & date
                    AnimatedBuilder(
                      animation: _authCurve,
                      builder: (context, child) {
                        final t = _authCurve.value;
                        final kbShift = _showSoftKb ? 0.10 : 0.0;
                        final alignY = lerpDouble(-0.30, -0.78 - kbShift, t)!;
                        final scale = lerpDouble(1.0, 0.56, t)!;
                        final opacity = _showSoftKb ? (1.0 - t * 0.72) : 1.0;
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
                    // Auth overlay: Avatar + Display Name + (optional Username) + Password box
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
                        avatarPath: avatarPath,
                      ),
                    ),
                    // Embedded Marial Virtual Keyboard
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
                        final vis = 1.0 - _authCurve.value;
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
                            onTap: () => _showAuth(),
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
                                    Icons.lock_outline_rounded,
                                    size: 19,
                                    color:
                                        Colors.white.withValues(alpha: 0.92),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    l10n.greeterSignIn,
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
                    // Bottom-left: Session picker + User switcher
                    Positioned(
                      left: 24,
                      bottom: 22,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _GreeterPillButton(
                            icon: Icons.layers_rounded,
                            label: widget.selectedSession?.name ??
                                l10n.greeterNoSessions,
                            active: _openMenu == _GreeterOverlayMenu.sessions,
                            onTap: widget.sessions.isEmpty
                                ? null
                                : () => _toggleMenu(_GreeterOverlayMenu.sessions),
                          ),
                          if (widget.users.length > 1 ||
                              widget.customUsernameMode) ...[
                            const SizedBox(width: 10),
                            _GreeterPillButton(
                              icon: Icons.switch_account_rounded,
                              label: l10n.greeterSwitchUser,
                              active: _openMenu == _GreeterOverlayMenu.users,
                              onTap: () =>
                                  _toggleMenu(_GreeterOverlayMenu.users),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Bottom-right: Soft Keyboard toggle + Power menu
                    Positioned(
                      right: 24,
                      bottom: 22,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedBuilder(
                            animation: _authCurve,
                            builder: (context, child) {
                              final t = _authCurve.value;
                              return IgnorePointer(
                                ignoring: t < 0.2,
                                child: Opacity(opacity: t, child: child),
                              );
                            },
                            child: _GreeterPillIconButton(
                              icon: _showSoftKb
                                  ? Icons.keyboard_hide_rounded
                                  : Icons.keyboard_rounded,
                              tooltip: l10n.lockSoftKeyboard,
                              active: _showSoftKb,
                              onTap: () {
                                _setSoftKbVisible(!_showSoftKb);
                                if (widget.customUsernameMode &&
                                    _userCtrl.text.trim().isEmpty) {
                                  _userFocusNode.requestFocus();
                                } else {
                                  _pwFocusNode.requestFocus();
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          _GreeterPillButton(
                            icon: Icons.power_settings_new_rounded,
                            label: l10n.greeterPower,
                            active: _openMenu == _GreeterOverlayMenu.power,
                            onTap: () => _toggleMenu(_GreeterOverlayMenu.power),
                          ),
                        ],
                      ),
                    ),
                    // Floating frosted menus (Session / User / Power)
                    if (_openMenu == _GreeterOverlayMenu.sessions)
                      Positioned(
                        left: 24,
                        bottom: 72,
                        child: _buildSessionsMenu(scheme, l10n),
                      ),
                    if (_openMenu == _GreeterOverlayMenu.users)
                      Positioned(
                        left: 24,
                        bottom: 72,
                        child: _buildUsersMenu(scheme, l10n),
                      ),
                    if (_openMenu == _GreeterOverlayMenu.power)
                      Positioned(
                        right: 24,
                        bottom: 72,
                        child: _buildPowerMenu(scheme, l10n),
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
    required String avatarPath,
  }) {
    final avatarSize = _showSoftKb ? 78.0 : 104.0;
    return SizedBox(
      width: 340,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: widget.users.isNotEmpty
                ? () => _toggleMenu(_GreeterOverlayMenu.users)
                : null,
            child: AnimatedContainer(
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
                avatarPath: avatarPath,
                size: avatarSize,
                borderColor: Colors.white.withValues(alpha: 0.55),
                borderWidth: 2.5,
              ),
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
          if (widget.customUsernameMode) ...[
            Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.40),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.28),
                  width: 1.2,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: TextField(
                controller: _userCtrl,
                focusNode: _userFocusNode,
                enabled: !_signingIn,
                readOnly: _showSoftKb,
                showCursor: true,
                enableSuggestions: false,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                onSubmitted: (_) => _pwFocusNode.requestFocus(),
                onChanged: (_) => setState(() {
                  if (_errorText != null) _errorText = null;
                }),
                cursorColor: Colors.white,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'NotoSans',
                  fontFamilyFallback: ['NotoSansCJK'],
                  fontSize: 15,
                ),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: l10n.greeterUsernameHint,
                  hintStyle: TextStyle(
                    color: Colors.white.withValues(alpha: 0.60),
                    fontFamily: 'NotoSans',
                    fontFamilyFallback: const ['NotoSansCJK'],
                    fontSize: 14.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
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
                    enabled: !_signingIn,
                    readOnly: _showSoftKb,
                    showCursor: true,
                    enableSuggestions: false,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => unawaited(_submitLogin()),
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
                    onTap: _signingIn ? null : () => unawaited(_submitLogin()),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: Center(
                        child: _signingIn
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFFFB4AB),
                      fontFamily: 'NotoSans',
                      fontFamilyFallback: ['NotoSansCJK'],
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  )
                : (_infoText != null
                    ? Text(
                        _infoText!,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontFamily: 'NotoSans',
                          fontFamilyFallback: const ['NotoSansCJK'],
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      )
                    : const SizedBox.shrink()),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionsMenu(ColorScheme scheme, AppLocalizations l10n) {
    return _GreeterFrostedMenu(
      width: 248,
      children: [
        for (final s in widget.sessions)
          _GreeterMenuRow(
            icon: s.isWayland ? Icons.layers_rounded : Icons.desktop_windows_rounded,
            label: s.name,
            trailing: s.isWayland ? 'Wayland' : 'X11',
            selected: widget.selectedSession?.id == s.id,
            scheme: scheme,
            onTap: () {
              widget.onSelectSession(s);
              setState(() => _openMenu = _GreeterOverlayMenu.none);
            },
          ),
      ],
    );
  }

  Widget _buildUsersMenu(ColorScheme scheme, AppLocalizations l10n) {
    return _GreeterFrostedMenu(
      width: 248,
      children: [
        for (final u in widget.users)
          _GreeterMenuRow(
            icon: Icons.person_rounded,
            label: u.effectiveName,
            trailing: u.effectiveName != u.username ? u.username : null,
            selected: !widget.customUsernameMode &&
                widget.selectedUser?.username == u.username,
            scheme: scheme,
            onTap: () {
              widget.onSelectUser(u);
              setState(() => _openMenu = _GreeterOverlayMenu.none);
              _pwFocusNode.requestFocus();
            },
          ),
        _GreeterMenuRow(
          icon: Icons.person_add_alt_1_rounded,
          label: l10n.greeterOtherUser,
          selected: widget.customUsernameMode,
          scheme: scheme,
          onTap: () {
            widget.onEnterCustomUserMode();
            setState(() => _openMenu = _GreeterOverlayMenu.none);
          },
        ),
      ],
    );
  }

  Widget _buildPowerMenu(ColorScheme scheme, AppLocalizations l10n) {
    return _GreeterFrostedMenu(
      width: 224,
      children: [
        _GreeterMenuRow(
          icon: Icons.bedtime_rounded,
          label: l10n.greeterSuspend,
          scheme: scheme,
          onTap: () => _handlePowerTap('suspend'),
        ),
        _GreeterMenuRow(
          icon: Icons.restart_alt_rounded,
          label: _pendingPowerConfirm == 'reboot'
              ? l10n.greeterConfirmPrompt(l10n.greeterReboot)
              : l10n.greeterReboot,
          destructive: _pendingPowerConfirm == 'reboot',
          scheme: scheme,
          onTap: () => _handlePowerTap('reboot'),
        ),
        _GreeterMenuRow(
          icon: Icons.power_settings_new_rounded,
          label: _pendingPowerConfirm == 'poweroff'
              ? l10n.greeterConfirmPrompt(l10n.greeterPowerOff)
              : l10n.greeterPowerOff,
          destructive: _pendingPowerConfirm == 'poweroff',
          scheme: scheme,
          onTap: () => _handlePowerTap('poweroff'),
        ),
      ],
    );
  }
}

class _GreeterFrostedMenu extends StatelessWidget {
  const _GreeterFrostedMenu({
    required this.width,
    required this.children,
  });

  final double width;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          width: width,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.56),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

class _GreeterMenuRow extends StatelessWidget {
  const _GreeterMenuRow({
    required this.icon,
    required this.label,
    required this.scheme,
    required this.onTap,
    this.trailing,
    this.selected = false,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final String? trailing;
  final bool selected;
  final bool destructive;
  final ColorScheme scheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = destructive
        ? scheme.error.withValues(alpha: 0.30)
        : (selected ? scheme.primary.withValues(alpha: 0.30) : Colors.transparent);
    final fg = destructive ? const Color(0xFFFFB4AB) : Colors.white;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontFamily: 'NotoSans',
                    fontFamilyFallback: const ['NotoSansCJK'],
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                Text(
                  trailing!,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.58),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              if (selected) ...[
                const SizedBox(width: 6),
                Icon(Icons.check_rounded, size: 16, color: scheme.primary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GreeterPillButton extends StatelessWidget {
  const _GreeterPillButton({
    this.icon,
    required this.label,
    this.active = false,
    this.onTap,
  });

  final IconData? icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: active ? scheme.primary : Colors.black.withValues(alpha: 0.34),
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
              color: Colors.white.withValues(alpha: active ? 0.35 : 0.18),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 17,
                  color: active ? scheme.onPrimary : Colors.white,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: active ? scheme.onPrimary : Colors.white,
                  fontFamily: 'NotoSans',
                  fontFamilyFallback: const ['NotoSansCJK'],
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

class _GreeterPillIconButton extends StatelessWidget {
  const _GreeterPillIconButton({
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
