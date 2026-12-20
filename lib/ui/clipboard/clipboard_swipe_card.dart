part of 'clipboard_panel.dart';

enum _SwipePhase { idle, settling, slidingOutToDelete }

class _SwipeableClipboardCard extends StatefulWidget {
  const _SwipeableClipboardCard({
    super.key,
    required this.enabled,
    required this.isPinned,
    required this.pinLabel,
    required this.deleteLabel,
    required this.onTogglePin,
    required this.onDelete,
    required this.child,
  });

  final bool enabled;
  final bool isPinned;
  final String pinLabel;
  final String deleteLabel;
  final VoidCallback onTogglePin;
  final VoidCallback onDelete;
  final Widget child;

  @override
  State<_SwipeableClipboardCard> createState() =>
      _SwipeableClipboardCardState();
}

class _SwipeableClipboardCardState extends State<_SwipeableClipboardCard>
    with TickerProviderStateMixin {
  static const double _gutter = 8.0;
  static const double _pinThreshold = 78.0;
  static const double _deleteThreshold = 112.0;
  static const TextStyle _labelStyle = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
  );

  late final AnimationController _settleController;
  late final AnimationController _collapseController;
  late final CurvedAnimation _collapseCurve;
  late final AnimationController _popController;
  late final Animation<double> _popAnim;

  _SwipePhase _phase = _SwipePhase.idle;
  double _rawDrag = 0.0;
  double _dragOffset = 0.0;
  double _settleStart = 0.0;
  double _settleEnd = 0.0;
  bool _dragging = false;
  bool _crossedThreshold = false;
  double _lastCardWidth = 356.0;

  String? _cachedLabelText;
  TextScaler? _cachedLabelScaler;
  double _cachedLabelWidth = 0.0;

  bool get _deleting => _phase == _SwipePhase.slidingOutToDelete;

  @override
  void initState() {
    super.initState();
    _settleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )
      ..addListener(_onSettleTick)
      ..addStatusListener(_onSettleStatus);

    _collapseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      value: 1.0,
    )..addStatusListener(_onCollapseStatus);
    _collapseCurve = CurvedAnimation(
      parent: _collapseController,
      curve: MarialTheme.motionCurve,
    );

    _popController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _popAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.18)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.18, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 55,
      ),
    ]).animate(_popController);
  }

  @override
  void didUpdateWidget(_SwipeableClipboardCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && !_deleting && _dragOffset != 0.0) {
      _settleController.stop();
      _phase = _SwipePhase.idle;
      _rawDrag = 0.0;
      _dragOffset = 0.0;
      _dragging = false;
      _crossedThreshold = false;
    }
  }

  @override
  void dispose() {
    _settleController.removeListener(_onSettleTick);
    _settleController.removeStatusListener(_onSettleStatus);
    _settleController.dispose();
    _collapseController.removeStatusListener(_onCollapseStatus);
    _collapseCurve.dispose();
    _collapseController.dispose();
    _popController.dispose();
    super.dispose();
  }

  void _onSettleTick() {
    if (!mounted) return;
    final curve = _deleting ? Curves.easeInCubic : MarialTheme.motionCurve;
    final t = curve.transform(_settleController.value);
    setState(() {
      _dragOffset = lerpDouble(_settleStart, _settleEnd, t)!;
    });
  }

  void _onSettleStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    if (_phase == _SwipePhase.settling) {
      setState(() {
        _phase = _SwipePhase.idle;
        _rawDrag = 0.0;
        _dragOffset = 0.0;
        _crossedThreshold = false;
      });
    } else if (_phase == _SwipePhase.slidingOutToDelete) {
      _collapseController.reverse(from: 1.0);
    }
  }

  void _onCollapseStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && mounted) {
      widget.onDelete();
    }
  }

  double _applyDragDamping(double raw) {
    if (raw > 0) {
      if (raw <= 84.0) return raw;
      final extra = raw - 84.0;
      return 84.0 + 34.0 * (1.0 - math.exp(-extra / 56.0));
    }
    final abs = -raw;
    final maxLeft = _lastCardWidth * 0.72;
    if (abs <= 136.0) return -math.min(abs, maxLeft);
    final damped = 136.0 + (abs - 136.0) * 0.45;
    return -math.min(damped, maxLeft);
  }

  void _handleDragStart(DragStartDetails details) {
    if (!widget.enabled || _deleting) return;
    _settleController.stop();
    _phase = _SwipePhase.idle;
    _dragging = true;
    _rawDrag = _dragOffset;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!_dragging || _deleting) return;
    _rawDrag += details.primaryDelta ?? 0.0;
    final nextOffset = _applyDragDamping(_rawDrag);
    final nowCrossed =
        nextOffset >= _pinThreshold || nextOffset <= -_deleteThreshold;
    if (nowCrossed && !_crossedThreshold) {
      _popController.forward(from: 0.0);
    }
    setState(() {
      _dragOffset = nextOffset;
      _crossedThreshold = nowCrossed;
    });
  }

  void _springBack() {
    _phase = _SwipePhase.settling;
    _settleStart = _dragOffset;
    _settleEnd = 0.0;
    _crossedThreshold = false;
    _settleController.duration = const Duration(milliseconds: 220);
    _settleController.forward(from: 0.0);
  }

  void _slideOutAndDelete() {
    _phase = _SwipePhase.slidingOutToDelete;
    _settleStart = _dragOffset;
    _settleEnd = -(_lastCardWidth + 12.0);
    _settleController.duration = const Duration(milliseconds: 170);
    _settleController.forward(from: 0.0);
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_dragging || _deleting) return;
    _dragging = false;
    final velocity = details.primaryVelocity ?? 0.0;
    if (_dragOffset >= _pinThreshold ||
        (_dragOffset > 38.0 && velocity > 650.0)) {
      widget.onTogglePin();
      _springBack();
    } else if (_dragOffset <= -_deleteThreshold ||
        (_dragOffset < -56.0 && velocity < -750.0)) {
      _slideOutAndDelete();
    } else {
      _springBack();
    }
  }

  void _handleDragCancel() {
    if (!_dragging || _deleting) return;
    _dragging = false;
    _springBack();
  }

  double _measureLabelWidth(String label, TextScaler scaler) {
    if (_cachedLabelText == label && _cachedLabelScaler == scaler) {
      return _cachedLabelWidth;
    }
    final tp = TextPainter(
      text: TextSpan(text: label, style: _labelStyle),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    _cachedLabelText = label;
    _cachedLabelScaler = scaler;
    _cachedLabelWidth = tp.width;
    return tp.width;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textScaler = MediaQuery.textScalerOf(context);

    final isPinSwipe = _dragOffset > 0;
    final absDrag = _dragOffset.abs();
    final pillW = math.max(0.0, absDrag - _gutter);

    final label = isPinSwipe ? widget.pinLabel : widget.deleteLabel;
    final labelWidth = _measureLabelWidth(label, textScaler);
    final neededWidthForLabel = 18.0 + 6.0 + labelWidth + 16.0;

    final emergeT = Curves.easeOutCubic
        .transform(((absDrag - 6.0) / 36.0).clamp(0.0, 1.0));
    final deleteFade =
        _deleting ? (1.0 - _settleController.value).clamp(0.0, 1.0) : 1.0;
    final pillOpacity = emergeT * deleteFade;
    final pillScale = lerpDouble(0.84, 1.0, emergeT)!;
    final radius = math.min(14.0, pillW / 2.0);

    final confirmed = isPinSwipe
        ? (_dragOffset >= _pinThreshold)
        : (_dragOffset <= -_deleteThreshold);
    final Color pillBg;
    final Color pillFg;
    if (isPinSwipe) {
      pillBg = confirmed
          ? scheme.primary
          : scheme.primaryContainer.withValues(alpha: 0.78);
      pillFg = confirmed ? scheme.onPrimary : scheme.onPrimaryContainer;
    } else {
      pillBg = confirmed
          ? scheme.error
          : scheme.errorContainer.withValues(alpha: 0.78);
      pillFg = confirmed ? scheme.onError : scheme.onErrorContainer;
    }

    final icon = isPinSwipe
        ? (widget.isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded)
        : Icons.delete_outline_rounded;
    final iconOpacity = ((pillW - 20.0) / 22.0).clamp(0.0, 1.0);
    final labelT = pillW < neededWidthForLabel
        ? 0.0
        : Curves.easeOutCubic.transform(
            ((pillW - neededWidthForLabel) / 24.0).clamp(0.0, 1.0),
          );

    return SizeTransition(
      sizeFactor: _collapseCurve,
      alignment: Alignment.topCenter,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.hasBoundedWidth && constraints.maxWidth > 0) {
            _lastCardWidth = constraints.maxWidth;
          }
          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: widget.enabled ? _handleDragStart : null,
            onHorizontalDragUpdate: widget.enabled ? _handleDragUpdate : null,
            onHorizontalDragEnd: widget.enabled ? _handleDragEnd : null,
            onHorizontalDragCancel: widget.enabled ? _handleDragCancel : null,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (pillW > 1.0)
                  Positioned(
                    left: isPinSwipe ? 0 : null,
                    right: isPinSwipe ? null : 0,
                    top: 0,
                    bottom: 0,
                    width: pillW,
                    child: Opacity(
                      opacity: pillOpacity,
                      child: Transform.scale(
                        scale: pillScale,
                        alignment: isPinSwipe
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(radius),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            curve: Curves.easeOutCubic,
                            color: pillBg,
                            alignment: Alignment.center,
                            child: TweenAnimationBuilder<Color?>(
                              tween: ColorTween(end: pillFg),
                              duration: const Duration(milliseconds: 140),
                              curve: Curves.easeOutCubic,
                              builder: (context, fgColor, _) {
                                final fg = fgColor ?? pillFg;
                                return Stack(
                                  alignment: Alignment.center,
                                  clipBehavior: Clip.none,
                                  children: [
                                    if (iconOpacity > 0.01)
                                      Opacity(
                                        opacity: iconOpacity,
                                        child: Transform.translate(
                                          offset: Offset(
                                            lerpDouble(
                                              0.0,
                                              -(3.0 + labelWidth / 2.0),
                                              labelT,
                                            )!,
                                            0,
                                          ),
                                          child: ScaleTransition(
                                            scale: _popAnim,
                                            child: Icon(
                                              icon,
                                              size: 18,
                                              color: fg,
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (labelT > 0.01)
                                      Opacity(
                                        opacity: labelT,
                                        child: Transform.translate(
                                          offset: Offset(
                                            lerpDouble(20.0, 12.0, labelT)!,
                                            0,
                                          ),
                                          child: OverflowBox(
                                            maxWidth: double.infinity,
                                            child: Text(
                                              label,
                                              maxLines: 1,
                                              softWrap: false,
                                              style: _labelStyle.copyWith(
                                                color: fg,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                IgnorePointer(
                  ignoring: _dragging || _deleting,
                  child: Opacity(
                    opacity: _deleting ? deleteFade : 1.0,
                    child: Transform.translate(
                      offset: Offset(_dragOffset, 0),
                      child: widget.child,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
