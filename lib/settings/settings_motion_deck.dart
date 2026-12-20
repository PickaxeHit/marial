part of 'settings_app.dart';

class _ExpressiveMotionDeck extends StatefulWidget {
  const _ExpressiveMotionDeck({
    super.key,
    required this.slotKey,
    required this.motion,
    required this.child,
  });

  final String slotKey;
  final _NavMotion motion;
  final Widget child;

  @override
  State<_ExpressiveMotionDeck> createState() => _ExpressiveMotionDeckState();
}

class _ExpressiveMotionDeckState extends State<_ExpressiveMotionDeck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late Widget _currentChild;
  late String _currentKey;
  Widget? _outgoingChild;
  String? _outgoingKey;
  _NavMotion _activeMotion = _NavMotion.none;

  CurvedAnimation? _curve;
  CurvedAnimation? _scrimCurve;
  CurvedAnimation? _lateralFadeIn;
  CurvedAnimation? _lateralFadeOut;
  Animation<Offset>? _inSlide;
  Animation<Offset>? _outSlide;
  Animation<double>? _scrimOpacity;
  Animation<double>? _inOpacity;
  Animation<double>? _outOpacity;

  static const Curve _pushCurve = Cubic(0.18, 0.90, 0.24, 1.0);
  static const Curve _popCurve = Cubic(0.20, 0.88, 0.28, 1.0);
  static const Curve _lateralCurve = Cubic(0.05, 0.7, 0.1, 1.0);

  Duration _durationFor(_NavMotion m) => switch (m) {
        _NavMotion.push => const Duration(milliseconds: 310),
        _NavMotion.pop => const Duration(milliseconds: 270),
        _NavMotion.lateralDown || _NavMotion.lateralUp =>
          const Duration(milliseconds: 220),
        _NavMotion.none => Duration.zero,
      };

  void _disposeTransitionAnimations() {
    _curve?.dispose();
    _curve = null;
    _scrimCurve?.dispose();
    _scrimCurve = null;
    _lateralFadeIn?.dispose();
    _lateralFadeIn = null;
    _lateralFadeOut?.dispose();
    _lateralFadeOut = null;
    _inSlide = null;
    _outSlide = null;
    _scrimOpacity = null;
    _inOpacity = null;
    _outOpacity = null;
  }

  void _setupTransitionAnimations(_NavMotion motion) {
    _disposeTransitionAnimations();
    switch (motion) {
      case _NavMotion.push:
        _curve = CurvedAnimation(parent: _anim, curve: _pushCurve);
        _scrimCurve = CurvedAnimation(parent: _anim, curve: Curves.easeOut);
        _inSlide = Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).animate(_curve!);
        _outSlide = Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(-0.24, 0.0),
        ).animate(_curve!);
        _scrimOpacity = _scrimCurve;
      case _NavMotion.pop:
        _curve = CurvedAnimation(parent: _anim, curve: _popCurve);
        _scrimCurve = CurvedAnimation(parent: _anim, curve: Curves.easeInOut);
        _inSlide = Tween<Offset>(
          begin: const Offset(-0.24, 0.0),
          end: Offset.zero,
        ).animate(_curve!);
        _outSlide = Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(1.0, 0.0),
        ).animate(_curve!);
        _scrimOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(_scrimCurve!);
      case _NavMotion.lateralDown:
        _curve = CurvedAnimation(parent: _anim, curve: _lateralCurve);
        _lateralFadeIn = CurvedAnimation(
          parent: _anim,
          curve: const Interval(0.15, 1.0, curve: Curves.easeOut),
        );
        _lateralFadeOut = CurvedAnimation(
          parent: _anim,
          curve: const Interval(0.0, 0.45, curve: Curves.easeIn),
        );
        _inSlide = Tween<Offset>(
          begin: const Offset(0.0, 0.035),
          end: Offset.zero,
        ).animate(_curve!);
        _outSlide = Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(0.0, -0.025),
        ).animate(_curve!);
        _inOpacity = _lateralFadeIn;
        _outOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(_lateralFadeOut!);
      case _NavMotion.lateralUp:
        _curve = CurvedAnimation(parent: _anim, curve: _lateralCurve);
        _lateralFadeIn = CurvedAnimation(
          parent: _anim,
          curve: const Interval(0.15, 1.0, curve: Curves.easeOut),
        );
        _lateralFadeOut = CurvedAnimation(
          parent: _anim,
          curve: const Interval(0.0, 0.45, curve: Curves.easeIn),
        );
        _inSlide = Tween<Offset>(
          begin: const Offset(0.0, -0.035),
          end: Offset.zero,
        ).animate(_curve!);
        _outSlide = Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(0.0, 0.025),
        ).animate(_curve!);
        _inOpacity = _lateralFadeIn;
        _outOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(_lateralFadeOut!);
      case _NavMotion.none:
        break;
    }
  }

  @override
  void initState() {
    super.initState();
    _currentChild = widget.child;
    _currentKey = widget.slotKey;
    _anim = AnimationController(vsync: this, value: 1.0)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed &&
            _outgoingChild != null &&
            mounted) {
          setState(() {
            _outgoingChild = null;
            _outgoingKey = null;
            _activeMotion = _NavMotion.none;
            _disposeTransitionAnimations();
          });
        }
      });
  }

  @override
  void didUpdateWidget(covariant _ExpressiveMotionDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.slotKey == _currentKey) {
      _currentChild = widget.child;
      return;
    }

    final duration = _durationFor(widget.motion);
    if (duration == Duration.zero) {
      _outgoingChild = null;
      _outgoingKey = null;
      _currentChild = widget.child;
      _currentKey = widget.slotKey;
      _activeMotion = _NavMotion.none;
      _disposeTransitionAnimations();
      _anim.value = 1.0;
      return;
    }

    // If user reversed back onto an element still exiting, drop the stale exit
    // before installing the fresh incoming widget so keys stay disjoint.
    _outgoingChild = (_currentKey == widget.slotKey) ? null : _currentChild;
    _outgoingKey = _outgoingChild == null ? null : _currentKey;
    _currentChild = widget.child;
    _currentKey = widget.slotKey;
    _activeMotion = widget.motion;
    if (_outgoingChild != null) {
      _setupTransitionAnimations(widget.motion);
      _anim.duration = duration;
      _anim.forward(from: 0.0);
    } else {
      _disposeTransitionAnimations();
      _anim.value = 1.0;
    }
  }

  @override
  void dispose() {
    _disposeTransitionAnimations();
    _anim.dispose();
    super.dispose();
  }

  Widget _wrapSolidPage(Color bg, Widget child, {bool withEdgeShadow = false}) {
    final surface = RepaintBoundary(
      child: ColoredBox(
        color: bg,
        child: child,
      ),
    );
    if (!withEdgeShadow) return surface;
    return DecoratedBox(
      decoration: BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 16,
            offset: const Offset(-4, 0),
          ),
        ],
      ),
      child: surface,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = ExpressivePalette.pageBackground(Theme.of(context).colorScheme);
    final cachedCurrent = KeyedSubtree(
      key: ValueKey(_currentKey),
      child: RepaintBoundary(
        child: ColoredBox(
          color: bg,
          child: _currentChild,
        ),
      ),
    );

    if (_outgoingChild == null ||
        _activeMotion == _NavMotion.none ||
        _inSlide == null ||
        _outSlide == null) {
      return SizedBox.expand(child: cachedCurrent);
    }

    final cachedOutgoing = RepaintBoundary(
      child: ColoredBox(
        color: bg,
        child: _outgoingChild!,
      ),
    );

    if (_activeMotion == _NavMotion.push || _activeMotion == _NavMotion.pop) {
      final isPush = _activeMotion == _NavMotion.push;
      final bottomChild = KeyedSubtree(
        key: ValueKey(isPush ? 'out_$_outgoingKey' : _currentKey),
        child: IgnorePointer(
          ignoring: isPush,
          child: SlideTransition(
            position: isPush ? _outSlide! : _inSlide!,
            child: Stack(
              fit: StackFit.expand,
              children: [
                isPush ? cachedOutgoing : cachedCurrent,
                if (_scrimOpacity != null)
                  IgnorePointer(
                    child: FadeTransition(
                      opacity: _scrimOpacity!,
                      child: const ColoredBox(color: Color(0x28000000)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      final topChild = KeyedSubtree(
        key: ValueKey(isPush ? _currentKey : 'out_$_outgoingKey'),
        child: IgnorePointer(
          ignoring: !isPush,
          child: SlideTransition(
            position: isPush ? _inSlide! : _outSlide!,
            child: _wrapSolidPage(
              bg,
              isPush ? _currentChild : _outgoingChild!,
              withEdgeShadow: true,
            ),
          ),
        ),
      );

      return ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [bottomChild, topChild],
        ),
      );
    }

    final outgoing = KeyedSubtree(
      key: ValueKey('out_$_outgoingKey'),
      child: IgnorePointer(
        child: SlideTransition(
          position: _outSlide!,
          child: _outOpacity != null
              ? FadeTransition(opacity: _outOpacity!, child: cachedOutgoing)
              : cachedOutgoing,
        ),
      ),
    );
    final incoming = KeyedSubtree(
      key: ValueKey(_currentKey),
      child: SlideTransition(
        position: _inSlide!,
        child: _inOpacity != null
            ? FadeTransition(opacity: _inOpacity!, child: cachedCurrent)
            : cachedCurrent,
      ),
    );

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [outgoing, incoming],
      ),
    );
  }
}

class _EdgeSwipeBackOverlay extends StatefulWidget {
  const _EdgeSwipeBackOverlay({
    required this.enabled,
    required this.onBack,
    required this.child,
  });

  final bool enabled;
  final VoidCallback onBack;
  final Widget child;

  @override
  State<_EdgeSwipeBackOverlay> createState() => _EdgeSwipeBackOverlayState();
}

class _EdgeSwipeBackOverlayState extends State<_EdgeSwipeBackOverlay> {
  double _dragDx = 0.0;
  bool _dragging = false;

  void _resetDrag() {
    if (_dragDx != 0.0 || _dragging) {
      setState(() {
        _dragDx = 0.0;
        _dragging = false;
      });
    }
  }

  @override
  void didUpdateWidget(covariant _EdgeSwipeBackOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && oldWidget.enabled) {
      _resetDrag();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress = (_dragDx / 96.0).clamp(0.0, 1.0);
    final shift = _dragDx > 0 ? (_dragDx * 0.42).clamp(0.0, 56.0) : 0.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedContainer(
          duration:
              _dragging ? Duration.zero : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(shift, 0, 0),
          child: widget.child,
        ),
        if (widget.enabled)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 24,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: (_) {
                setState(() {
                  _dragging = true;
                  _dragDx = 0.0;
                });
              },
              onHorizontalDragUpdate: (d) {
                setState(() {
                  _dragDx = (_dragDx + d.delta.dx).clamp(0.0, 160.0);
                });
              },
              onHorizontalDragEnd: (d) {
                final vx = d.velocity.pixelsPerSecond.dx;
                final triggered = _dragDx > 48.0 || vx > 320.0;
                _resetDrag();
                if (triggered) {
                  widget.onBack();
                }
              },
              onHorizontalDragCancel: _resetDrag,
            ),
          ),
        if (widget.enabled && progress > 0.04)
          Positioned(
            left: (progress * 18.0 - 16.0).clamp(-16.0, 12.0),
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Center(
                child: Opacity(
                  opacity: (progress * 1.4).clamp(0.0, 1.0),
                  child: Container(
                    width: 34,
                    height: 52,
                    decoration: BoxDecoration(
                      color: progress >= 0.5
                          ? scheme.primaryContainer
                          : ExpressivePalette.cardSurface(scheme),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.chevron_left_rounded,
                      color: progress >= 0.5
                          ? scheme.onPrimaryContainer
                          : scheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
