import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme/marial_theme.dart';
import 'marial_interaction.dart';

class MarialSlider extends StatefulWidget {
  const MarialSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.compact = false,
    this.inactiveColor,
    this.showValueIndicator = true,
    this.valueIndicatorFormatter,
    this.bubbleWidth = 44.0,
    this.divisions,
    this.onChangeEnd,
    this.onDragStateChanged,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final bool compact;
  final Color? inactiveColor;
  final bool showValueIndicator;
  final String Function(double value)? valueIndicatorFormatter;
  final double bubbleWidth;

  /// When non-null (> 0), snaps the slider to `divisions + 1` discrete stops
  /// and renders Material 3 Expressive stop dots along the track.
  final int? divisions;

  /// Fired once an adjustment is finished: pointer released, tapped, wheel
  /// notch applied or keyboard step applied.
  final VoidCallback? onChangeEnd;
  final ValueChanged<bool>? onDragStateChanged;

  @override
  State<MarialSlider> createState() => _MarialSliderState();
}

class _MarialSliderState extends State<MarialSlider> {
  final LayerLink _layerLink = LayerLink();
  final OverlayPortalController _portalController = OverlayPortalController();
  bool _pressed = false;
  bool _dragging = false;
  bool _focused = false;
  bool _transientIndicator = false;
  double? _dragValue;
  Timer? _hideIndicatorTimer;
  Timer? _portalDetachTimer;

  bool get _isPressed => _pressed || _dragging;
  bool get _indicatorShown =>
      widget.showValueIndicator && (_isPressed || _transientIndicator);

  void _setDraggingState(bool next) {
    if (_dragging == next) return;
    _dragging = next;
    widget.onDragStateChanged?.call(next);
  }

  @override
  void dispose() {
    if (_dragging) {
      widget.onDragStateChanged?.call(false);
    }
    _hideIndicatorTimer?.cancel();
    _portalDetachTimer?.cancel();
    super.dispose();
  }

  void _ensurePortalVisible() {
    _portalDetachTimer?.cancel();
    if (!_portalController.isShowing) {
      _portalController.show();
    }
  }

  void _schedulePortalDetachIfHidden() {
    _portalDetachTimer?.cancel();
    if (_indicatorShown) return;
    _portalDetachTimer = Timer(const Duration(milliseconds: 160), () {
      if (mounted && !_indicatorShown && _portalController.isShowing) {
        _portalController.hide();
      }
    });
  }

  void _flashIndicator() {
    if (!widget.showValueIndicator) return;
    _hideIndicatorTimer?.cancel();
    _ensurePortalVisible();
    if (!_transientIndicator) {
      setState(() => _transientIndicator = true);
    }
    _hideIndicatorTimer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      setState(() => _transientIndicator = false);
      _schedulePortalDetachIfHidden();
    });
  }

  double _quantize(double raw) {
    final clamped = raw.clamp(0.0, 1.0);
    final divs = widget.divisions;
    if (divs != null && divs > 0) {
      return (clamped * divs).round() / divs;
    }
    return clamped;
  }

  void _updateFromLocalX(
    double localX,
    double width,
    double handleW, {
    bool trackLocally = true,
  }) {
    final travel = width - handleW;
    if (travel <= 0) return;
    final next = _quantize((localX - handleW * 0.5) / travel);
    if (trackLocally && _dragValue != next) {
      setState(() => _dragValue = next);
    }
    widget.onChanged(next);
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final step = (widget.divisions != null && widget.divisions! > 0)
        ? 1.0 / widget.divisions!
        : 0.05;
    double? next;
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowDown) {
      next = _quantize(widget.value - step);
    } else if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowUp) {
      next = _quantize(widget.value + step);
    } else if (key == LogicalKeyboardKey.home) {
      next = 0.0;
    } else if (key == LogicalKeyboardKey.end) {
      next = 1.0;
    }
    if (next == null) return KeyEventResult.ignored;
    widget.onChanged(next);
    _flashIndicator();
    widget.onChangeEnd?.call();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final trackH = widget.compact ? 18.0 : 26.0;
    final hitH = widget.compact ? 28.0 : 36.0;
    const baseGap = 5.0;
    const ringPad = 4.0;
    const ringBorderW = 2.0;
    final handleW = widget.compact ? 3.5 : 4.0;
    const pressedHandleW = 2.0;
    final handleH = trackH + (widget.compact ? 6.0 : 8.0);
    final outerRadius = widget.compact ? 8.0 : 10.0;
    final bubbleW = widget.bubbleWidth;
    const bubbleH = 24.0;

    return MarialWheelStepRegion.continuous(
      baseStep: (widget.divisions != null && widget.divisions! > 0)
          ? 1.0 / widget.divisions!
          : 0.05,
      onDelta: (delta) {
        widget.onChanged(_quantize(widget.value + delta));
        _flashIndicator();
        widget.onChangeEnd?.call();
      },
      child: Focus(
        onFocusChange: (focused) {
          if (_focused != focused) setState(() => _focused = focused);
        },
        onKeyEvent: _onKeyEvent,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
          if (e.buttons & kPrimaryButton != 0) {
            if (widget.showValueIndicator) _ensurePortalVisible();
            if (!_pressed) setState(() => _pressed = true);
          }
        },
        onPointerUp: (_) {
          if (_pressed) setState(() => _pressed = false);
          _schedulePortalDetachIfHidden();
        },
        onPointerCancel: (_) {
          if (_pressed) setState(() => _pressed = false);
          _schedulePortalDetachIfHidden();
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final totalW = constraints.maxWidth;
            final travelW = math.max(0.0, totalW - handleW);

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragDown: (d) {
                if (widget.showValueIndicator) _ensurePortalVisible();
                setState(() {
                  _pressed = true;
                  _setDraggingState(true);
                });
                _updateFromLocalX(d.localPosition.dx, totalW, handleW);
              },
              onHorizontalDragStart: (d) {
                if (widget.showValueIndicator) _ensurePortalVisible();
                if (!_dragging) {
                  setState(() => _setDraggingState(true));
                }
                _updateFromLocalX(d.localPosition.dx, totalW, handleW);
              },
              onHorizontalDragUpdate: (d) =>
                  _updateFromLocalX(d.localPosition.dx, totalW, handleW),
              onHorizontalDragEnd: (_) {
                setState(() {
                  _setDraggingState(false);
                  _pressed = false;
                  _dragValue = null;
                });
                _schedulePortalDetachIfHidden();
                widget.onChangeEnd?.call();
              },
              onHorizontalDragCancel: () {
                setState(() {
                  _setDraggingState(false);
                  _pressed = false;
                  _dragValue = null;
                });
                _schedulePortalDetachIfHidden();
              },
              onTapUp: (d) {
                _updateFromLocalX(
                  d.localPosition.dx,
                  totalW,
                  handleW,
                  trackLocally: false,
                );
                setState(() {
                  _setDraggingState(false);
                  _pressed = false;
                  _dragValue = null;
                });
                _flashIndicator();
                widget.onChangeEnd?.call();
              },
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  end: (_dragValue ?? widget.value).clamp(0.0, 1.0),
                ),
                duration: _dragValue != null
                    ? Duration.zero
                    : const Duration(milliseconds: 110),
                curve: MarialTheme.motionCurve,
                builder: (context, tweenVal, _) {
                  final animatedVal = _dragValue ?? tweenVal;
                  final handleCenter = handleW * 0.5 + travelW * animatedVal;
                  final labelText = widget.valueIndicatorFormatter != null
                      ? widget.valueIndicatorFormatter!(animatedVal)
                      : '${(animatedVal * 100).round()}%';
                  final bubbleLeft = (handleCenter - bubbleW * 0.5)
                      .clamp(0.0, math.max(0.0, totalW - bubbleW))
                      .toDouble();

                  return OverlayPortal(
                    controller: _portalController,
                    overlayChildBuilder: (overlayContext) {
                      return Positioned(
                        left: 0,
                        top: 0,
                        child: CompositedTransformFollower(
                          link: _layerLink,
                          showWhenUnlinked: false,
                          targetAnchor: Alignment.topLeft,
                          followerAnchor: Alignment.bottomLeft,
                          offset: Offset(bubbleLeft, -4),
                          child: IgnorePointer(
                            child: AnimatedOpacity(
                              opacity: _indicatorShown ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 120),
                              curve: MarialTheme.motionCurve,
                              child: AnimatedScale(
                                scale: _indicatorShown ? 1.0 : 0.82,
                                alignment: Alignment.bottomCenter,
                                duration: const Duration(milliseconds: 120),
                                curve: MarialTheme.motionCurve,
                                child: Material(
                                  color: scheme.inverseSurface,
                                  elevation: 4,
                                  shadowColor:
                                      Colors.black.withValues(alpha: 0.45),
                                  borderRadius:
                                      BorderRadius.circular(bubbleH / 2),
                                  child: SizedBox(
                                    width: bubbleW,
                                    height: bubbleH,
                                    child: Center(
                                      child: Text(
                                        labelText,
                                        style: TextStyle(
                                          color: scheme.onInverseSurface,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          height: 1.0,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: CompositedTransformTarget(
                      link: _layerLink,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: _isPressed ? 1.0 : 0.0),
                        duration: const Duration(milliseconds: 110),
                        curve: MarialTheme.motionCurve,
                        builder: (context, pressT, _) {
                          return TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: _focused ? 1.0 : 0.0),
                            duration: const Duration(milliseconds: 130),
                            curve: MarialTheme.motionCurve,
                            builder: (context, focusT, _) {
                              final visualHandleW =
                                  lerpDouble(handleW, pressedHandleW, pressT)!;
                              final visualHandleLeft =
                                  handleCenter - visualHandleW * 0.5;
                              final ringExtra = ringPad * focusT;
                              final halfFootprint =
                                  visualHandleW * 0.5 + ringExtra;
                              final activeW = math.max(
                                0.0,
                                handleCenter - halfFootprint - baseGap,
                              );
                              final inactiveLeft =
                                  handleCenter + halfFootprint + baseGap;
                              final inactiveW =
                                  math.max(0.0, totalW - inactiveLeft);

                              final ringW = visualHandleW + ringPad * 2;
                              final ringH = handleH + ringPad * 2;
                              final ringLeft = handleCenter - ringW * 0.5;

                              return SizedBox(
                                width: totalW,
                                height: hitH,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  alignment: Alignment.centerLeft,
                                  children: [
                                    if (activeW > 0.5)
                                      Positioned(
                                        left: 0,
                                        width: activeW,
                                        height: trackH,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: scheme.primary,
                                            borderRadius:
                                                BorderRadius.horizontal(
                                              left: Radius.circular(outerRadius),
                                              right: const Radius.circular(4),
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (inactiveW > 0.5)
                                      Positioned(
                                        left: inactiveLeft,
                                        width: inactiveW,
                                        height: trackH,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: widget.inactiveColor ??
                                                (widget.compact
                                                    ? scheme.surfaceContainer
                                                    : MarialShadeColors
                                                        .surfaceEffect1(
                                                            scheme)),
                                            borderRadius:
                                                BorderRadius.horizontal(
                                              left: const Radius.circular(4),
                                              right:
                                                  Radius.circular(outerRadius),
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (widget.divisions != null &&
                                        widget.divisions! > 0)
                                      for (var i = 0;
                                          i <= widget.divisions!;
                                          i++) ...[
                                        Builder(
                                          builder: (context) {
                                            final frac = i / widget.divisions!;
                                            final stopX = (handleW * 0.5 +
                                                    travelW * frac)
                                                .clamp(
                                                  outerRadius * 0.6,
                                                  math.max(
                                                    outerRadius * 0.6,
                                                    totalW - outerRadius * 0.6,
                                                  ),
                                                );
                                            if ((stopX - handleCenter).abs() <
                                                halfFootprint + baseGap + 2.5) {
                                              return const SizedBox.shrink();
                                            }
                                            final inActive =
                                                stopX < handleCenter;
                                            return Positioned(
                                              left: stopX - 2.0,
                                              width: 4.0,
                                              height: 4.0,
                                              child: IgnorePointer(
                                                child: DecoratedBox(
                                                  decoration: BoxDecoration(
                                                    color: inActive
                                                        ? scheme.onPrimary
                                                            .withValues(
                                                              alpha: 0.78,
                                                            )
                                                        : scheme.primary
                                                            .withValues(
                                                              alpha: 0.65,
                                                            ),
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    if (focusT > 0.01)
                                      Positioned(
                                        left: ringLeft,
                                        width: ringW,
                                        height: ringH,
                                        child: IgnorePointer(
                                          child: Opacity(
                                            opacity: focusT,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: scheme.primary
                                                    .withValues(alpha: 0.14),
                                                borderRadius:
                                                    BorderRadius.circular(
                                                  ringW / 2,
                                                ),
                                                border: Border.all(
                                                  color: scheme.primary,
                                                  width: ringBorderW,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    Positioned(
                                      left: visualHandleLeft,
                                      width: visualHandleW,
                                      height: handleH,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: scheme.primary,
                                          borderRadius: BorderRadius.circular(
                                            visualHandleW / 2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
      ),
    );
  }
}

enum _RangeThumb { start, end }

/// Material 3 Expressive dual-thumb range slider matching [MarialSlider]'s
/// thick pill track, vertical bar handles with track gaps, end stop dots,
/// and floating value indicator bubble.
class MarialRangeSlider extends StatefulWidget {
  const MarialRangeSlider({
    super.key,
    required this.values,
    required this.onChanged,
    this.minSeparation = 0.0,
    this.compact = false,
    this.inactiveColor,
    this.showValueIndicator = true,
    this.valueIndicatorFormatter,
    this.bubbleWidth = 44.0,
    this.divisions,
    this.showEndStopDots = false,
    this.enabled = true,
    this.onChangeEnd,
    this.onDragStateChanged,
  });

  /// Normalized `[0.0, 1.0]` start and end values.
  final RangeValues values;
  final ValueChanged<RangeValues> onChanged;

  /// Minimum allowed gap `end - start` in normalized `[0.0, 1.0]` units.
  final double minSeparation;
  final bool compact;
  final Color? inactiveColor;
  final bool showValueIndicator;
  final String Function(double value)? valueIndicatorFormatter;
  final double bubbleWidth;

  /// When non-null (> 0), snaps both thumbs to `divisions + 1` discrete stops
  /// and renders stop dots along the track.
  final int? divisions;

  /// When `divisions` is null, optionally renders M3 Expressive stop dots at
  /// the outer left and right ends of the inactive track.
  final bool showEndStopDots;
  final bool enabled;
  final ValueChanged<RangeValues>? onChangeEnd;
  final ValueChanged<bool>? onDragStateChanged;

  @override
  State<MarialRangeSlider> createState() => _MarialRangeSliderState();
}

class _MarialRangeSliderState extends State<MarialRangeSlider> {
  final LayerLink _layerLink = LayerLink();
  final OverlayPortalController _portalController = OverlayPortalController();
  bool _pressed = false;
  bool _dragging = false;
  bool _focused = false;
  bool _transientIndicator = false;
  _RangeThumb _activeThumb = _RangeThumb.end;
  RangeValues? _dragValues;
  Timer? _hideIndicatorTimer;
  Timer? _portalDetachTimer;

  bool get _isPressed => _pressed || _dragging;
  bool get _indicatorShown =>
      widget.enabled &&
      widget.showValueIndicator &&
      (_isPressed || _transientIndicator);

  void _setDraggingState(bool next) {
    if (_dragging == next) return;
    _dragging = next;
    widget.onDragStateChanged?.call(next);
  }

  @override
  void dispose() {
    if (_dragging) {
      widget.onDragStateChanged?.call(false);
    }
    _hideIndicatorTimer?.cancel();
    _portalDetachTimer?.cancel();
    super.dispose();
  }

  void _ensurePortalVisible() {
    _portalDetachTimer?.cancel();
    if (!_portalController.isShowing) {
      _portalController.show();
    }
  }

  void _schedulePortalDetachIfHidden() {
    _portalDetachTimer?.cancel();
    if (_indicatorShown) return;
    _portalDetachTimer = Timer(const Duration(milliseconds: 160), () {
      if (mounted && !_indicatorShown && _portalController.isShowing) {
        _portalController.hide();
      }
    });
  }

  void _flashIndicator() {
    if (!widget.enabled || !widget.showValueIndicator) return;
    _hideIndicatorTimer?.cancel();
    _ensurePortalVisible();
    if (!_transientIndicator) {
      setState(() => _transientIndicator = true);
    }
    _hideIndicatorTimer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      setState(() => _transientIndicator = false);
      _schedulePortalDetachIfHidden();
    });
  }

  double _quantize(double raw) {
    final clamped = raw.clamp(0.0, 1.0);
    final divs = widget.divisions;
    if (divs != null && divs > 0) {
      return (clamped * divs).round() / divs;
    }
    return clamped;
  }

  RangeValues _sanitizedValues(RangeValues v) {
    final sep = widget.minSeparation.clamp(0.0, 1.0).toDouble();
    final s = v.start.clamp(0.0, math.max(0.0, 1.0 - sep)).toDouble();
    final e = v.end.clamp(math.min(1.0, s + sep), 1.0).toDouble();
    return RangeValues(s, e);
  }

  _RangeThumb _pickThumbForLocalX(
    double localX,
    double width,
    double handleW,
  ) {
    final travel = width - handleW;
    if (travel <= 0) return _activeThumb;
    final cur = _sanitizedValues(_dragValues ?? widget.values);
    final startCenter = handleW * 0.5 + travel * cur.start;
    final endCenter = handleW * 0.5 + travel * cur.end;
    final dStart = (localX - startCenter).abs();
    final dEnd = (localX - endCenter).abs();
    if ((dStart - dEnd).abs() < 0.5) {
      return localX < startCenter ? _RangeThumb.start : _RangeThumb.end;
    }
    return dStart < dEnd ? _RangeThumb.start : _RangeThumb.end;
  }

  RangeValues _applyThumbUpdate(_RangeThumb thumb, double rawTarget) {
    final cur = _sanitizedValues(_dragValues ?? widget.values);
    final sep = widget.minSeparation.clamp(0.0, 1.0);
    final q = _quantize(rawTarget);
    if (thumb == _RangeThumb.start) {
      final maxStart = math.max(0.0, cur.end - sep);
      final nextStart = q.clamp(0.0, maxStart);
      return RangeValues(nextStart, cur.end);
    } else {
      final minEnd = math.min(1.0, cur.start + sep);
      final nextEnd = q.clamp(minEnd, 1.0);
      return RangeValues(cur.start, nextEnd);
    }
  }

  void _updateFromLocalX(
    double localX,
    double width,
    double handleW, {
    bool trackLocally = true,
  }) {
    if (!widget.enabled) return;
    final travel = width - handleW;
    if (travel <= 0) return;
    final raw = ((localX - handleW * 0.5) / travel).clamp(0.0, 1.0);
    final next = _applyThumbUpdate(_activeThumb, raw);
    if (trackLocally && _dragValues != next) {
      setState(() => _dragValues = next);
    }
    widget.onChanged(next);
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (!widget.enabled) return KeyEventResult.ignored;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final step = (widget.divisions != null && widget.divisions! > 0)
        ? 1.0 / widget.divisions!
        : 0.02;
    final cur = _sanitizedValues(widget.values);
    final curVal = _activeThumb == _RangeThumb.start ? cur.start : cur.end;
    double? target;
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowDown) {
      target = curVal - step;
    } else if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowUp) {
      target = curVal + step;
    } else if (key == LogicalKeyboardKey.home) {
      target = 0.0;
    } else if (key == LogicalKeyboardKey.end) {
      target = 1.0;
    }
    if (target == null) return KeyEventResult.ignored;
    final next = _applyThumbUpdate(_activeThumb, target);
    widget.onChanged(next);
    _flashIndicator();
    widget.onChangeEnd?.call(next);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final trackH = widget.compact ? 18.0 : 26.0;
    final hitH = widget.compact ? 28.0 : 36.0;
    const baseGap = 5.0;
    const ringPad = 4.0;
    const ringBorderW = 2.0;
    final handleW = widget.compact ? 3.5 : 4.0;
    const pressedHandleW = 2.0;
    final handleH = trackH + (widget.compact ? 6.0 : 8.0);
    final outerRadius = widget.compact ? 8.0 : 10.0;
    final bubbleW = widget.bubbleWidth;
    const bubbleH = 24.0;

    final effectiveValues = _sanitizedValues(_dragValues ?? widget.values);
    final activeColor = widget.enabled
        ? scheme.primary
        : scheme.onSurface.withValues(alpha: 0.38);
    final inactiveColor = widget.inactiveColor ??
        (widget.compact
            ? scheme.surfaceContainer
            : MarialShadeColors.surfaceEffect1(scheme));

    return MarialWheelStepRegion.continuous(
      baseStep: (widget.divisions != null && widget.divisions! > 0)
          ? 1.0 / widget.divisions!
          : 0.02,
      onDelta: (delta) {
        if (!widget.enabled) return;
        final cur = _sanitizedValues(widget.values);
        final curVal = _activeThumb == _RangeThumb.start ? cur.start : cur.end;
        final next = _applyThumbUpdate(_activeThumb, curVal + delta);
        widget.onChanged(next);
        _flashIndicator();
        widget.onChangeEnd?.call(next);
      },
      child: Focus(
        onFocusChange: (focused) {
          if (_focused != focused) setState(() => _focused = focused);
        },
        onKeyEvent: _onKeyEvent,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            if (!widget.enabled) return;
            if (e.buttons & kPrimaryButton != 0) {
              if (widget.showValueIndicator) _ensurePortalVisible();
              if (!_pressed) setState(() => _pressed = true);
            }
          },
          onPointerUp: (_) {
            if (_pressed) setState(() => _pressed = false);
            _schedulePortalDetachIfHidden();
          },
          onPointerCancel: (_) {
            if (_pressed) setState(() => _pressed = false);
            _schedulePortalDetachIfHidden();
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final totalW = constraints.maxWidth;
              final travelW = math.max(0.0, totalW - handleW);

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragDown: (d) {
                  if (!widget.enabled) return;
                  final thumb = _pickThumbForLocalX(
                    d.localPosition.dx,
                    totalW,
                    handleW,
                  );
                  if (widget.showValueIndicator) _ensurePortalVisible();
                  setState(() {
                    _activeThumb = thumb;
                    _pressed = true;
                    _setDraggingState(true);
                  });
                  _updateFromLocalX(d.localPosition.dx, totalW, handleW);
                },
                onHorizontalDragStart: (d) {
                  if (!widget.enabled) return;
                  if (widget.showValueIndicator) _ensurePortalVisible();
                  if (!_dragging) {
                    setState(() => _setDraggingState(true));
                  }
                  _updateFromLocalX(d.localPosition.dx, totalW, handleW);
                },
                onHorizontalDragUpdate: (d) =>
                    _updateFromLocalX(d.localPosition.dx, totalW, handleW),
                onHorizontalDragEnd: (_) {
                  final committed = _sanitizedValues(
                    _dragValues ?? widget.values,
                  );
                  setState(() {
                    _setDraggingState(false);
                    _pressed = false;
                    _dragValues = null;
                  });
                  _schedulePortalDetachIfHidden();
                  widget.onChangeEnd?.call(committed);
                },
                onHorizontalDragCancel: () {
                  setState(() {
                    _setDraggingState(false);
                    _pressed = false;
                    _dragValues = null;
                  });
                  _schedulePortalDetachIfHidden();
                },
                onTapUp: (d) {
                  if (!widget.enabled) return;
                  final thumb = _pickThumbForLocalX(
                    d.localPosition.dx,
                    totalW,
                    handleW,
                  );
                  _activeThumb = thumb;
                  final travel = totalW - handleW;
                  final raw = travel > 0
                      ? ((d.localPosition.dx - handleW * 0.5) / travel)
                          .clamp(0.0, 1.0)
                      : 0.0;
                  final next = _applyThumbUpdate(thumb, raw);
                  widget.onChanged(next);
                  setState(() {
                    _setDraggingState(false);
                    _pressed = false;
                    _dragValues = null;
                  });
                  _flashIndicator();
                  widget.onChangeEnd?.call(next);
                },
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: effectiveValues.start),
                  duration: _dragValues != null
                      ? Duration.zero
                      : const Duration(milliseconds: 110),
                  curve: MarialTheme.motionCurve,
                  builder: (context, tweenStart, _) {
                    return TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: effectiveValues.end),
                      duration: _dragValues != null
                          ? Duration.zero
                          : const Duration(milliseconds: 110),
                      curve: MarialTheme.motionCurve,
                      builder: (context, tweenEnd, _) {
                        final animStart = _dragValues?.start ?? tweenStart;
                        final animEnd = _dragValues?.end ?? tweenEnd;
                        final startCenter = handleW * 0.5 + travelW * animStart;
                        final endCenter = handleW * 0.5 + travelW * animEnd;
                        final activeVal = _activeThumb == _RangeThumb.start
                            ? animStart
                            : animEnd;
                        final activeCenter = _activeThumb == _RangeThumb.start
                            ? startCenter
                            : endCenter;
                        final labelText = widget.valueIndicatorFormatter != null
                            ? widget.valueIndicatorFormatter!(activeVal)
                            : '${(activeVal * 100).round()}%';
                        final bubbleLeft = (activeCenter - bubbleW * 0.5)
                            .clamp(0.0, math.max(0.0, totalW - bubbleW))
                            .toDouble();

                        return OverlayPortal(
                          controller: _portalController,
                          overlayChildBuilder: (overlayContext) {
                            return Positioned(
                              left: 0,
                              top: 0,
                              child: CompositedTransformFollower(
                                link: _layerLink,
                                showWhenUnlinked: false,
                                targetAnchor: Alignment.topLeft,
                                followerAnchor: Alignment.bottomLeft,
                                offset: Offset(bubbleLeft, -4),
                                child: IgnorePointer(
                                  child: AnimatedOpacity(
                                    opacity: _indicatorShown ? 1.0 : 0.0,
                                    duration: const Duration(milliseconds: 120),
                                    curve: MarialTheme.motionCurve,
                                    child: AnimatedScale(
                                      scale: _indicatorShown ? 1.0 : 0.82,
                                      alignment: Alignment.bottomCenter,
                                      duration:
                                          const Duration(milliseconds: 120),
                                      curve: MarialTheme.motionCurve,
                                      child: Material(
                                        color: scheme.inverseSurface,
                                        elevation: 4,
                                        shadowColor: Colors.black
                                            .withValues(alpha: 0.45),
                                        borderRadius: BorderRadius.circular(
                                          bubbleH / 2,
                                        ),
                                        child: SizedBox(
                                          width: bubbleW,
                                          height: bubbleH,
                                          child: Center(
                                            child: Text(
                                              labelText,
                                              style: TextStyle(
                                                color: scheme.onInverseSurface,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                height: 1.0,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                          child: CompositedTransformTarget(
                            link: _layerLink,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween<double>(
                                end: _isPressed ? 1.0 : 0.0,
                              ),
                              duration: const Duration(milliseconds: 110),
                              curve: MarialTheme.motionCurve,
                              builder: (context, pressT, _) {
                                return TweenAnimationBuilder<double>(
                                  tween: Tween<double>(
                                    end: _focused ? 1.0 : 0.0,
                                  ),
                                  duration: const Duration(milliseconds: 130),
                                  curve: MarialTheme.motionCurve,
                                  builder: (context, focusT, _) {
                                    final startPressed = _activeThumb ==
                                            _RangeThumb.start
                                        ? pressT
                                        : 0.0;
                                    final endPressed =
                                        _activeThumb == _RangeThumb.end
                                            ? pressT
                                            : 0.0;
                                    final startHandleW = lerpDouble(
                                      handleW,
                                      pressedHandleW,
                                      startPressed,
                                    )!;
                                    final endHandleW = lerpDouble(
                                      handleW,
                                      pressedHandleW,
                                      endPressed,
                                    )!;
                                    final startFocus =
                                        _activeThumb == _RangeThumb.start
                                            ? focusT
                                            : 0.0;
                                    final endFocus =
                                        _activeThumb == _RangeThumb.end
                                            ? focusT
                                            : 0.0;
                                    final startHalf = startHandleW * 0.5 +
                                        ringPad * startFocus;
                                    final endHalf =
                                        endHandleW * 0.5 + ringPad * endFocus;

                                    final leftInactiveW = math.max(
                                      0.0,
                                      startCenter - startHalf - baseGap,
                                    );
                                    final activeLeft =
                                        startCenter + startHalf + baseGap;
                                    final activeRight =
                                        endCenter - endHalf - baseGap;
                                    final activeW = math.max(
                                      0.0,
                                      activeRight - activeLeft,
                                    );
                                    final rightInactiveLeft =
                                        endCenter + endHalf + baseGap;
                                    final rightInactiveW = math.max(
                                      0.0,
                                      totalW - rightInactiveLeft,
                                    );

                                    final endDotInset = outerRadius * 0.6;
                                    final showLeftEndDot =
                                        widget.showEndStopDots &&
                                        leftInactiveW > endDotInset + 4.0 &&
                                        (startCenter - endDotInset).abs() >=
                                            startHalf + baseGap + 2.5;
                                    final showRightEndDot =
                                        widget.showEndStopDots &&
                                        rightInactiveW > endDotInset + 4.0 &&
                                        (totalW - endDotInset - endCenter)
                                                .abs() >=
                                            endHalf + baseGap + 2.5;

                                    final ringHandleW =
                                        _activeThumb == _RangeThumb.start
                                            ? startHandleW
                                            : endHandleW;
                                    final ringW = ringHandleW + ringPad * 2;
                                    final ringH = handleH + ringPad * 2;
                                    final ringLeft = activeCenter - ringW * 0.5;

                                    return SizedBox(
                                      width: totalW,
                                      height: hitH,
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        alignment: Alignment.centerLeft,
                                        children: [
                                          // Left inactive track
                                          if (leftInactiveW > 0.5)
                                            Positioned(
                                              left: 0,
                                              width: leftInactiveW,
                                              height: trackH,
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: inactiveColor,
                                                  borderRadius:
                                                      BorderRadius.horizontal(
                                                    left: Radius.circular(
                                                      outerRadius,
                                                    ),
                                                    right:
                                                        const Radius.circular(
                                                      4,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          // Active middle track
                                          if (activeW > 0.5)
                                            Positioned(
                                              left: activeLeft,
                                              width: activeW,
                                              height: trackH,
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: activeColor,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                              ),
                                            ),
                                          // Right inactive track
                                          if (rightInactiveW > 0.5)
                                            Positioned(
                                              left: rightInactiveLeft,
                                              width: rightInactiveW,
                                              height: trackH,
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: inactiveColor,
                                                  borderRadius:
                                                      BorderRadius.horizontal(
                                                    left: const Radius.circular(
                                                      4,
                                                    ),
                                                    right: Radius.circular(
                                                      outerRadius,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          // Stop dots: discrete divisions OR M3 Expressive outer end dots
                                          if (widget.divisions != null &&
                                              widget.divisions! > 0)
                                            for (var i = 0;
                                                i <= widget.divisions!;
                                                i++)
                                              Builder(
                                                builder: (context) {
                                                  final frac =
                                                      i / widget.divisions!;
                                                  final stopX = (handleW * 0.5 +
                                                          travelW * frac)
                                                      .clamp(
                                                    endDotInset,
                                                    math.max(
                                                      endDotInset,
                                                      totalW - endDotInset,
                                                    ),
                                                  );
                                                  if ((stopX - startCenter)
                                                              .abs() <
                                                          startHalf +
                                                              baseGap +
                                                              2.5 ||
                                                      (stopX - endCenter)
                                                              .abs() <
                                                          endHalf +
                                                              baseGap +
                                                              2.5) {
                                                    return const SizedBox
                                                        .shrink();
                                                  }
                                                  final inActive =
                                                      stopX > startCenter &&
                                                          stopX < endCenter;
                                                  return Positioned(
                                                    left: stopX - 2.0,
                                                    width: 4.0,
                                                    height: 4.0,
                                                    child: IgnorePointer(
                                                      child: DecoratedBox(
                                                        decoration:
                                                            BoxDecoration(
                                                          color: inActive
                                                              ? scheme.onPrimary
                                                                  .withValues(
                                                                  alpha: 0.78,
                                                                )
                                                              : activeColor
                                                                  .withValues(
                                                                  alpha: 0.65,
                                                                ),
                                                          shape:
                                                              BoxShape.circle,
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                },
                                              )
                                          else ...[
                                            if (showLeftEndDot)
                                              Positioned(
                                                left: endDotInset - 2.0,
                                                width: 4.0,
                                                height: 4.0,
                                                child: IgnorePointer(
                                                  child: DecoratedBox(
                                                    decoration: BoxDecoration(
                                                      color: activeColor
                                                          .withValues(
                                                        alpha: 0.65,
                                                      ),
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            if (showRightEndDot)
                                              Positioned(
                                                left: totalW -
                                                    endDotInset -
                                                    2.0,
                                                width: 4.0,
                                                height: 4.0,
                                                child: IgnorePointer(
                                                  child: DecoratedBox(
                                                    decoration: BoxDecoration(
                                                      color: activeColor
                                                          .withValues(
                                                        alpha: 0.65,
                                                      ),
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                          // Focus ring around active thumb
                                          if (focusT > 0.01)
                                            Positioned(
                                              left: ringLeft,
                                              width: ringW,
                                              height: ringH,
                                              child: IgnorePointer(
                                                child: Opacity(
                                                  opacity: focusT,
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      color: activeColor
                                                          .withValues(
                                                        alpha: 0.14,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        ringW / 2,
                                                      ),
                                                      border: Border.all(
                                                        color: activeColor,
                                                        width: ringBorderW,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          // Start handle
                                          Positioned(
                                            left: startCenter -
                                                startHandleW * 0.5,
                                            width: startHandleW,
                                            height: handleH,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: activeColor,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                  startHandleW / 2,
                                                ),
                                              ),
                                            ),
                                          ),
                                          // End handle
                                          Positioned(
                                            left: endCenter - endHandleW * 0.5,
                                            width: endHandleW,
                                            height: handleH,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: activeColor,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                  endHandleW / 2,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
