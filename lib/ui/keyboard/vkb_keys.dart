part of 'virtual_keyboard_panel.dart';

// ---------------------------------------------------------------------------
// Key Primitives
// ---------------------------------------------------------------------------

class _LetterKey extends StatelessWidget {
  const _LetterKey({
    required this.label,
    required this.hint,
    required this.onTap,
    required this.onLongPress,
  });

  final String label;
  final String hint;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _KeyTouch(
      onTap: onTap,
      onLongPress: onLongPress,
      popupLabel: label,
      longPressPopupLabel: hint,
      borderRadius: BorderRadius.circular(10),
      baseColor: scheme.surfaceContainerHigh,
      pressedColor: scheme.secondaryContainer,
      child: Stack(
        children: [
          Positioned(
            top: 2,
            right: 5,
            child: Text(
              hint,
              style: TextStyle(
                fontFamily: 'NotoSans',
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.78),
                decoration: TextDecoration.none,
              ),
            ),
          ),
          Center(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'NotoSans',
                fontSize: 20,
                fontWeight: FontWeight.w400,
                color: scheme.onSurface,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SymbolKey extends StatelessWidget {
  const _SymbolKey({
    required this.label,
    required this.onTap,
    this.fontSize = 19,
    this.showPopup = true,
  });

  final String label;
  final VoidCallback onTap;
  final double fontSize;
  final bool showPopup;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _KeyTouch(
      onTap: onTap,
      popupLabel: showPopup ? label : null,
      borderRadius: BorderRadius.circular(10),
      baseColor: scheme.surfaceContainerHigh,
      pressedColor: scheme.secondaryContainer,
      child: Center(
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'NotoSans',
            fontFamilyFallback: const ['NotoSansCJK'],
            fontSize: fontSize,
            fontWeight: FontWeight.w400,
            color: scheme.onSurface,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

class _ActionKey extends StatelessWidget {
  const _ActionKey({
    this.label,
    this.icon,
    required this.onTap,
    this.pill = false,
    this.primary = false,
  });

  final String? label;
  final IconData? icon;
  final VoidCallback onTap;
  final bool pill;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = primary
        ? scheme.primaryContainer
        : Color.alphaBlend(
            scheme.primary.withValues(alpha: 0.14),
            scheme.surfaceContainerHighest,
          );
    final fg = primary ? scheme.onPrimaryContainer : scheme.onSecondaryContainer;

    return _KeyTouch(
      onTap: onTap,
      borderRadius: BorderRadius.circular(pill ? 99 : 10),
      baseColor: bg,
      pressedColor: scheme.primary.withValues(alpha: 0.35),
      child: Center(
        child: icon != null
            ? Icon(icon, size: 20, color: fg)
            : Text(
                label ?? '',
                style: TextStyle(
                  fontFamily: 'NotoSans',
                  fontFamilyFallback: const ['NotoSansCJK'],
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: fg,
                  decoration: TextDecoration.none,
                ),
              ),
      ),
    );
  }
}

class _ShiftKey extends StatelessWidget {
  const _ShiftKey({required this.state, required this.onTap});

  final ShiftState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = state != ShiftState.off;
    final bg = active
        ? scheme.primaryContainer
        : Color.alphaBlend(
            scheme.primary.withValues(alpha: 0.14),
            scheme.surfaceContainerHighest,
          );
    final fg = active ? scheme.onPrimaryContainer : scheme.onSecondaryContainer;

    return _KeyTouch(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      baseColor: bg,
      pressedColor: scheme.primary.withValues(alpha: 0.35),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              active ? Icons.arrow_upward_rounded : Icons.north_rounded,
              size: 20,
              color: fg,
            ),
            if (state == ShiftState.locked)
              Container(
                margin: const EdgeInsets.only(top: 1),
                width: 10,
                height: 2,
                decoration: BoxDecoration(
                  color: fg,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CommaKey extends StatelessWidget {
  const _CommaKey({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = Color.alphaBlend(
      scheme.primary.withValues(alpha: 0.14),
      scheme.surfaceContainerHighest,
    );
    final fg = scheme.onSecondaryContainer;
    return _KeyTouch(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      baseColor: bg,
      pressedColor: scheme.primary.withValues(alpha: 0.35),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.sentiment_satisfied_alt_rounded,
            size: 12,
            color: fg.withValues(alpha: 0.8),
          ),
          Text(
            ',',
            style: TextStyle(
              fontFamily: 'NotoSans',
              fontSize: 16,
              height: 1.0,
              color: fg,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}

class _NumpadSwitchKey extends StatelessWidget {
  const _NumpadSwitchKey({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _KeyTouch(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      baseColor: scheme.surfaceContainerHigh,
      pressedColor: scheme.secondaryContainer,
      child: Center(
        child: Text(
          '1 2\n3 4',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'NotoSans',
            fontSize: 10.5,
            height: 1.15,
            fontWeight: FontWeight.w600,
            color: scheme.onSurface,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

class _SpacebarKey extends StatefulWidget {
  const _SpacebarKey({
    required this.label,
    required this.onTap,
    required this.onCursorStep,
  });

  final String label;
  final VoidCallback onTap;
  final ValueChanged<int> onCursorStep;

  @override
  State<_SpacebarKey> createState() => _SpacebarKeyState();
}

class _SpacebarKeyState extends State<_SpacebarKey> {
  bool _pressed = false;
  double _startX = 0;
  double _accumDx = 0;
  bool _dragged = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        setState(() => _pressed = true);
        _startX = e.position.dx;
        _accumDx = 0;
        _dragged = false;
      },
      onPointerMove: (e) {
        if (!_pressed) return;
        if (!_dragged && (e.position.dx - _startX).abs() > 14) {
          _dragged = true;
          _accumDx = 0;
        }
        if (_dragged) {
          _accumDx += e.delta.dx;
          while (_accumDx >= 16) {
            _accumDx -= 16;
            widget.onCursorStep(1);
          }
          while (_accumDx <= -16) {
            _accumDx += 16;
            widget.onCursorStep(-1);
          }
        }
      },
      onPointerUp: (_) {
        final shouldTap = _pressed && !_dragged;
        if (mounted) setState(() => _pressed = false);
        if (shouldTap) widget.onTap();
      },
      onPointerCancel: (_) {
        if (mounted) setState(() => _pressed = false);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 50),
        decoration: BoxDecoration(
          color: _pressed
              ? scheme.secondaryContainer
              : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(
          widget.label,
          style: TextStyle(
            fontFamily: 'NotoSans',
            fontFamilyFallback: const ['NotoSansCJK'],
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: _pressed
                ? scheme.onSecondaryContainer
                : scheme.onSurfaceVariant,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

class _RepeatableActionKey extends StatefulWidget {
  const _RepeatableActionKey({
    required this.icon,
    required this.onFire,
    this.iconSize = 20,
    this.baseColor,
    this.iconColor,
  });

  final IconData icon;
  final VoidCallback onFire;
  final double iconSize;
  final Color? baseColor;
  final Color? iconColor;

  @override
  State<_RepeatableActionKey> createState() => _RepeatableActionKeyState();
}

class _RepeatableActionKeyState extends State<_RepeatableActionKey> {
  bool _pressed = false;
  Timer? _delayTimer;
  Timer? _repeatTimer;

  void _start() {
    setState(() => _pressed = true);
    widget.onFire();
    _delayTimer?.cancel();
    _repeatTimer?.cancel();
    _delayTimer = Timer(const Duration(milliseconds: 360), () {
      _repeatTimer = Timer.periodic(const Duration(milliseconds: 55), (_) {
        widget.onFire();
      });
    });
  }

  void _stop() {
    _delayTimer?.cancel();
    _repeatTimer?.cancel();
    _delayTimer = null;
    _repeatTimer = null;
    if (mounted && _pressed) setState(() => _pressed = false);
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = widget.baseColor ??
        Color.alphaBlend(
          scheme.primary.withValues(alpha: 0.14),
          scheme.surfaceContainerHighest,
        );
    final fg = widget.iconColor ?? scheme.onSecondaryContainer;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => _start(),
      onPointerMove: (e) {
        if (!_pressed) return;
        final box = context.findRenderObject() as RenderBox?;
        if (box == null || !box.hasSize) return;
        if (!(Offset.zero & box.size).inflate(10.0).contains(e.localPosition)) {
          _stop();
        }
      },
      onPointerUp: (_) => _stop(),
      onPointerCancel: (_) => _stop(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 50),
        decoration: BoxDecoration(
          color: _pressed ? scheme.primary.withValues(alpha: 0.35) : bg,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Icon(
          widget.icon,
          size: widget.iconSize,
          color: fg,
        ),
      ),
    );
  }
}

class _KeyTouch extends StatefulWidget {
  const _KeyTouch({
    required this.child,
    required this.onTap,
    required this.borderRadius,
    required this.baseColor,
    required this.pressedColor,
    this.onLongPress,
    this.popupLabel,
    this.longPressPopupLabel,
  });

  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? popupLabel;
  final String? longPressPopupLabel;
  final BorderRadius borderRadius;
  final Color baseColor;
  final Color pressedColor;

  @override
  State<_KeyTouch> createState() => _KeyTouchState();
}

class _KeyTouchState extends State<_KeyTouch> {
  bool _pressed = false;
  bool _longReady = false;
  Timer? _longTimer;

  Rect? _computeLocalRect() {
    final scope = _KeyPopupScope.of(context);
    final keyBox = context.findRenderObject() as RenderBox?;
    final cardBox =
        scope?.cardKey.currentContext?.findRenderObject() as RenderBox?;
    if (keyBox == null || !keyBox.hasSize || cardBox == null || !cardBox.hasSize) {
      return null;
    }
    final topLeft = keyBox.localToGlobal(Offset.zero, ancestor: cardBox);
    return topLeft & keyBox.size;
  }

  void _showBubble(String label, {bool accent = false}) {
    final scope = _KeyPopupScope.of(context);
    final rect = _computeLocalRect();
    if (scope != null && rect != null) {
      scope.showPopup(rect, label, accent: accent);
    }
  }

  void _hideBubble() {
    _KeyPopupScope.of(context)?.hidePopup();
  }

  void _handleDown() {
    setState(() => _pressed = true);
    _longReady = false;
    _longTimer?.cancel();
    if (widget.popupLabel != null) {
      _showBubble(widget.popupLabel!);
    }
    if (widget.onLongPress != null) {
      _longTimer = Timer(
        MarialInteractionPreferences.instance.config.longPressDuration,
        () {
          if (!mounted || !_pressed) return;
          _longReady = true;
          if (widget.longPressPopupLabel != null) {
            _showBubble(widget.longPressPopupLabel!, accent: true);
          }
        },
      );
    }
  }

  void _handleUp() {
    _longTimer?.cancel();
    _longTimer = null;
    final wasPressed = _pressed;
    final fireLong = _longReady;
    _longReady = false;
    if (mounted) setState(() => _pressed = false);
    _hideBubble();
    if (!wasPressed) return;
    if (fireLong) {
      widget.onLongPress?.call();
    } else {
      widget.onTap();
    }
  }

  void _handleMove(PointerMoveEvent e) {
    if (!_pressed) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final rect = (Offset.zero & box.size).inflate(8.0);
    if (!rect.contains(e.localPosition)) {
      _handleCancel();
    }
  }

  void _handleCancel() {
    _longTimer?.cancel();
    _longTimer = null;
    _longReady = false;
    if (mounted) setState(() => _pressed = false);
    _hideBubble();
  }

  @override
  void dispose() {
    _longTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => _handleDown(),
      onPointerMove: _handleMove,
      onPointerUp: (_) => _handleUp(),
      onPointerCancel: (_) => _handleCancel(),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 50),
        decoration: BoxDecoration(
          color: _pressed ? widget.pressedColor : widget.baseColor,
          borderRadius: widget.borderRadius,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Floating Material 3 candidate bar displayed automatically when typing with a
/// physical keyboard (VKB closed) using any fcitx5 input method.
class _PhysicalImeCandidateBar extends StatelessWidget {
  const _PhysicalImeCandidateBar({
    super.key,
    required this.controller,
  });

  final VirtualKeyboardController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fcitx = controller.fcitx;

    return Material(
      color: scheme.surfaceContainerHigh.withValues(alpha: isDark ? 0.96 : 0.98),
      elevation: 10,
      shadowColor: Colors.black.withValues(alpha: isDark ? 0.55 : 0.22),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.75),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (fcitx.showPreedit && fcitx.preedit.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          controller.imBadgeLabel,
                          style: TextStyle(
                            color: scheme.onPrimaryContainer,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          fcitx.preedit,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.primary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (fcitx.showCandidates && fcitx.candidates.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < fcitx.candidates.length; i++) ...[
                              if (i > 0) const SizedBox(width: 4),
                              Material(
                                color: i == 0
                                    ? scheme.primaryContainer
                                        .withValues(alpha: 0.75)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () =>
                                      unawaited(controller.selectCandidate(i)),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 5,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          i < fcitx.labels.length &&
                                                  fcitx.labels[i].isNotEmpty
                                              ? fcitx.labels[i]
                                              : '${i + 1}.',
                                          style: TextStyle(
                                            color: i == 0
                                                ? scheme.onPrimaryContainer
                                                    .withValues(alpha: 0.8)
                                                : scheme.onSurfaceVariant,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          fcitx.candidates[i],
                                          style: TextStyle(
                                            color: i == 0
                                                ? scheme.onPrimaryContainer
                                                : scheme.onSurface,
                                            fontSize: 14,
                                            fontWeight: i == 0
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (fcitx.hasPrev || fcitx.hasNext) ...[
                      const SizedBox(width: 6),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: fcitx.hasPrev
                            ? () => unawaited(controller.candidatesPageUp())
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.chevron_left_rounded,
                            size: 18,
                            color: fcitx.hasPrev
                                ? scheme.onSurface
                                : scheme.onSurfaceVariant
                                    .withValues(alpha: 0.3),
                          ),
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: fcitx.hasNext
                            ? () => unawaited(controller.candidatesPageDown())
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: fcitx.hasNext
                                ? scheme.onSurface
                                : scheme.onSurfaceVariant
                                    .withValues(alpha: 0.3),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
