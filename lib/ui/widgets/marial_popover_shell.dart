import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui show Image, lerpDouble;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../state/bar_mode_controller.dart';
import '../../state/popover_controller.dart';
import '../theme/marial_theme.dart';

/// Reusable shell for all top-anchored popup panels in Marial.
///
/// Handles:
/// - Click-outside-to-dismiss via a full-screen transparent scrim.
/// - Keyboard focus capture (`Esc` to close, `Tab` / `Space` / `Enter` / arrows).
/// - Smooth vertical tracking when [BarModeController] transitions between
///   Floating, Flat, and Immersive modes.
/// - Non-clipping enter/exit slide + scale + opacity animation.
class MarialPopoverShell extends StatefulWidget {
  const MarialPopoverShell({
    super.key,
    required this.controller,
    required this.child,
    this.alignment = Alignment.topLeft,
    this.scaleAlignment = Alignment.topLeft,
    this.borderRadius = 22,
    this.padding = const EdgeInsets.all(10),
    this.clipContent = true,
    this.baseCardHeight,
    this.cardSize,
    this.backgroundColor,
    this.blurBackgroundColor,
    this.blurAlpha,
    this.onApplyBlur,
    this.onEscape,
    this.initialFocusNode,
  });

  final PopoverController controller;
  final Widget child;
  final Alignment alignment;
  final Alignment scaleAlignment;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final bool clipContent;
  final double? baseCardHeight;
  final Size? cardSize;
  final Color? backgroundColor;
  final Color? blurBackgroundColor;
  final double? blurAlpha;
  final Future<void> Function()? onApplyBlur;
  final bool Function()? onEscape;
  final FocusNode? initialFocusNode;

  @override
  State<MarialPopoverShell> createState() => _MarialPopoverShellState();
}

class _MarialPopoverShellState extends State<MarialPopoverShell>
    with SingleTickerProviderStateMixin {
  final FocusScopeNode _focusScopeNode = FocusScopeNode();
  final GlobalKey _cardBoundaryKey = GlobalKey();
  late final AnimationController _animController;
  late final CurvedAnimation _curve;
  late final Animation<Offset> _slideAnim;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _opacityAnim;
  bool _wasVisible = false;
  DateTime _lastBlurSyncAt = DateTime.fromMillisecondsSinceEpoch(0);
  ui.Image? _animSnapshot;

  bool get _usesBlur =>
      widget.blurBackgroundColor != null || widget.blurAlpha != null;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: widget.controller.animDuration,
    );
    _curve = CurvedAnimation(
      parent: _animController,
      curve: MarialTheme.motionCurve,
      reverseCurve: Curves.easeInCubic,
    );
    _animController.addListener(_syncAnimatedBlur);
    _animController.addStatusListener(_onAnimStatusChanged);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -0.03),
      end: Offset.zero,
    ).animate(_curve);
    _scaleAnim = Tween<double>(
      begin: 0.94,
      end: 1.0,
    ).animate(_curve);
    _opacityAnim = _PopoverOpacityAnimation(_curve, _animController);

    _wasVisible = widget.controller.isVisible;
    widget.controller.addListener(_onControllerChanged);
    if (_wasVisible) {
      _animController.forward(from: 0.01);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !widget.controller.isVisible) return;
        _syncAnimatedBlur(force: true);
        _requestInitialFocus();
        _captureAnimSnapshot();
      });
    }
  }

  void _captureAnimSnapshot() {
    if (!mounted || !_animController.isAnimating) return;
    if (_animSnapshot != null) return;
    final ro = _cardBoundaryKey.currentContext?.findRenderObject();
    if (ro is! RenderRepaintBoundary || !ro.hasSize || ro.size.isEmpty) return;
    try {
      final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
      final img = ro.toImageSync(pixelRatio: dpr);
      if (mounted && _animController.isAnimating) {
        setState(() => _animSnapshot = img);
      } else {
        img.dispose();
      }
    } catch (_) {
      // Fallback to live painting if boundary has not been rasterized yet.
    }
  }

  void _clearAnimSnapshot({bool notify = true}) {
    final img = _animSnapshot;
    if (img == null) return;
    _animSnapshot = null;
    if (notify && mounted) {
      setState(() {});
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => img.dispose());
  }

  void _requestInitialFocus() {
    final target = widget.initialFocusNode;
    if (target != null && target.canRequestFocus) {
      _focusScopeNode.requestFocus(target);
    } else {
      _focusScopeNode.requestFocus();
    }
  }

  @override
  void didUpdateWidget(MarialPopoverShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.cardSize != oldWidget.cardSize) {
      _clearAnimSnapshot(notify: false);
      _syncAnimatedBlur();
    }
  }

  @override
  void dispose() {
    _animSnapshot?.dispose();
    _animSnapshot = null;
    widget.controller.removeListener(_onControllerChanged);
    _animController.removeListener(_syncAnimatedBlur);
    _animController.removeStatusListener(_onAnimStatusChanged);
    _curve.dispose();
    _animController.dispose();
    _focusScopeNode.dispose();
    super.dispose();
  }

  void _syncAnimatedBlur({bool force = false}) {
    if (!_usesBlur ||
        !mounted ||
        !widget.controller.isMounted ||
        !widget.controller.isVisible ||
        _animController.status == AnimationStatus.reverse ||
        _animController.status == AnimationStatus.dismissed) {
      return;
    }
    final t = _curve.value;
    // Throttle per-frame Wayland blur-region scanline rebuilds during open
    // animation (~30Hz for the background mask) while keeping the foreground
    // card's GPU scale/slide/fade transform at full 120Hz. Keep throttling
    // active through the easeOutCubic tail so we don't spam rebuilds right
    // before settling; the final exact rect is applied on `completed`.
    final now = DateTime.now();
    if (!force &&
        t > 0.02 &&
        t < 1.0 &&
        now.difference(_lastBlurSyncAt).inMilliseconds < 32) {
      return;
    }
    _lastBlurSyncAt = now;
    final scale = ui.lerpDouble(0.94, 1.0, t)!;
    final slideFrac = ui.lerpDouble(-0.03, 0.0, t)!;
    final surfaceW = widget.controller.contentWidth.toDouble();
    final baseW = widget.cardSize?.width ?? surfaceW;
    final baseH = widget.cardSize?.height ??
        widget.baseCardHeight ??
        widget.controller.contentHeight.toDouble();
    final slideRefH =
        (widget.controller.extendToBottom && !widget.controller.fullScreen)
            ? MediaQuery.sizeOf(context).height
            : baseH;
    final scaledW = (baseW * scale).round();
    final scaledH = (baseH * scale).round();
    final slidePx = (slideFrac * slideRefH).round();

    var originX = 0;
    var originY = widget.controller.surfaceTopInset;
    if (widget.controller.fullScreen) {
      originY = widget.controller.topOffset;
      if (widget.alignment == Alignment.topRight) {
        final screenW = MediaQuery.sizeOf(context).width;
        originX = (screenW - widget.controller.marginRight - baseW)
            .round()
            .clamp(0, screenW.round());
      } else {
        originX = widget.controller.marginLeft;
      }
    } else if (widget.cardSize != null) {
      if (widget.alignment.x > 0) {
        originX = (surfaceW - baseW).round().clamp(0, surfaceW.round());
      } else if (widget.alignment.x == 0) {
        originX = ((surfaceW - baseW) / 2).round().clamp(0, surfaceW.round());
      }
    }

    final relX = widget.scaleAlignment.x > 0 ? (baseW - scaledW).round() : 0;
    final rawY = originY + slidePx;
    final clippedY = math.max(0, rawY);
    final clippedH = math.max(0, rawY + scaledH - clippedY);
    final r = (widget.borderRadius * scale).round();
    widget.controller.setBlurRegion(
      x: originX + relX,
      y: clippedY,
      width: scaledW,
      height: clippedH,
      radius: r,
      deferCommit: true,
    );
  }

  void _onAnimStatusChanged(AnimationStatus status) {
    if (!mounted) return;
    if (status == AnimationStatus.completed &&
        _usesBlur &&
        widget.controller.isVisible &&
        !widget.controller.isClosing) {
      _clearAnimSnapshot();
      if (widget.onApplyBlur != null) {
        unawaited(widget.onApplyBlur!.call());
      } else {
        _syncAnimatedBlur(force: true);
      }
    } else if (status == AnimationStatus.completed) {
      _clearAnimSnapshot();
    } else if (status == AnimationStatus.dismissed) {
      _clearAnimSnapshot(notify: false);
      if (_usesBlur) {
        widget.controller.clearBlurRegion(deferCommit: false, force: true);
      }
      widget.controller.completeClose();
    }
  }

  void _onControllerChanged() {
    final visible = widget.controller.isVisible;
    if (!widget.controller.isMounted) {
      _clearAnimSnapshot(notify: false);
      _animController.value = 0.0;
    } else if (visible && !_wasVisible) {
      _clearAnimSnapshot(notify: false);
      _animController.forward(from: math.max(0.01, _animController.value));
      _syncAnimatedBlur(force: true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !widget.controller.isVisible) return;
        _requestInitialFocus();
        _captureAnimSnapshot();
      });
    } else if (!visible && _wasVisible) {
      _focusScopeNode.unfocus();
      if (_usesBlur) {
        widget.controller.clearBlurRegion(deferCommit: false, force: true);
      }
      _animController.reverse();
      _captureAnimSnapshot();
    } else if (visible && _wasVisible && widget.cardSize != null) {
      _clearAnimSnapshot();
      _syncAnimatedBlur();
    }
    _wasVisible = visible;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (_animSnapshot != null) {
      _clearAnimSnapshot();
    }
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      if (widget.onEscape?.call() == true) {
        return KeyEventResult.handled;
      }
      widget.controller.close();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        if (!widget.controller.isMounted) {
          return const SizedBox.shrink();
        }
        final topOffset = widget.controller.topOffset.toDouble();
        final contentW = widget.controller.contentWidth.toDouble();
        final contentH = widget.controller.contentHeight.toDouble();

        final effectiveBaseH = widget.baseCardHeight ?? contentH;
        final isExtendBottom =
            (widget.controller.extendToBottom || widget.baseCardHeight != null) &&
                !widget.controller.fullScreen;
        final baseBg = widget.backgroundColor ?? scheme.surfaceContainerHigh;
        final targetBlurBg = widget.blurBackgroundColor ??
            (widget.blurAlpha != null
                ? baseBg.withValues(alpha: widget.blurAlpha!)
                : null);
        final cardBg = targetBlurBg ?? baseBg;
        final cachedContent = Padding(
          padding: widget.padding,
          child: Material(
            type: MaterialType.transparency,
            child: widget.child,
          ),
        );

        Widget buildBackground() {
          final radius = BorderRadius.circular(widget.borderRadius);
          return widget.clipContent
              ? ColoredBox(color: cardBg)
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: radius,
                    border: Border.all(
                      color: MarialShadeColors.panelBorder(scheme),
                      width: 1,
                    ),
                  ),
                );
        }

        final cachedCard = Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => _clearAnimSnapshot(),
          child: _SnapshotPaintProxy(
            snapshot: _animSnapshot,
            opacity: _opacityAnim,
            child: RepaintBoundary(
              key: _cardBoundaryKey,
              child: widget.clipContent
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(widget.borderRadius),
                      child: Stack(
                        children: [
                          Positioned.fill(child: buildBackground()),
                          cachedContent,
                          Positioned.fill(
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                      widget.borderRadius),
                                  border: Border.all(
                                    color: MarialShadeColors.panelBorder(scheme),
                                    width: 1,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Stack(
                      clipBehavior: Clip.none,
                      children: [
                        if (isExtendBottom)
                          AnimatedPositioned(
                            duration: MarialTheme.shortMotion,
                            curve: MarialTheme.motionCurve,
                            top: 0,
                            left: 0,
                            right: 0,
                            height: effectiveBaseH,
                            child: buildBackground(),
                          )
                        else
                          Positioned.fill(child: buildBackground()),
                        cachedContent,
                      ],
                    ),
            ),
          ),
        );

        final animatedCard = SlideTransition(
          position: _slideAnim,
          child: ScaleTransition(
            scale: _scaleAnim,
            alignment: widget.scaleAlignment,
            child: FadeTransition(
              opacity: _animSnapshot != null
                  ? kAlwaysCompleteAnimation
                  : _opacityAnim,
              child: cachedCard,
            ),
          ),
        );

        final panelCard = SizedBox(
          width: widget.cardSize?.width ?? contentW,
          height: isExtendBottom
              ? double.infinity
              : (widget.cardSize?.height ?? contentH),
          child: animatedCard,
        );

        return FocusScope(
          node: _focusScopeNode,
          autofocus: true,
          onKeyEvent: _handleKeyEvent,
          child: FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: widget.controller.fullScreen
                ? Stack(
                    children: [
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: widget.controller.close,
                          onSecondaryTap: widget.controller.close,
                          child: const SizedBox.expand(),
                        ),
                      ),
                      Align(
                        alignment: widget.alignment,
                        child: AnimatedPadding(
                          padding: EdgeInsets.only(
                            top: topOffset,
                            left: widget.controller.marginLeft.toDouble(),
                            right: widget.controller.marginRight.toDouble(),
                          ),
                          duration: BarModeController.transitionDuration,
                          curve: MarialTheme.motionCurve,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {},
                            child: panelCard,
                          ),
                        ),
                      ),
                    ],
                  )
                : Align(
                    alignment: widget.alignment,
                    child: isExtendBottom
                        ? AnimatedPadding(
                            padding: EdgeInsets.only(
                              top: widget.controller.surfaceTopInset.toDouble(),
                            ),
                            duration: BarModeController.transitionDuration,
                            curve: MarialTheme.motionCurve,
                            child: panelCard,
                          )
                        : panelCard,
                  ),
          ),
        );
      },
    );
  }
}

class _PopoverOpacityAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _PopoverOpacityAnimation(this.parent, this.controller);

  @override
  final Animation<double> parent;
  final AnimationController controller;

  @override
  double get value {
    final status = controller.status;
    if (status == AnimationStatus.reverse ||
        status == AnimationStatus.dismissed) {
      return parent.value;
    }
    return ui.lerpDouble(0.55, 1.0, parent.value)!;
  }
}

/// Paints a cached GPU [ui.Image] snapshot of the popover card during
/// [ScaleTransition] animations (where Skia's RasterCache misses every frame
/// due to changing CTM scale), while keeping the live child tree mounted,
/// laid out, hit-testable, and focused.
class _SnapshotPaintProxy extends SingleChildRenderObjectWidget {
  const _SnapshotPaintProxy({
    required this.snapshot,
    required this.opacity,
    required super.child,
  });

  final ui.Image? snapshot;
  final Animation<double> opacity;

  @override
  _RenderSnapshotPaintProxy createRenderObject(BuildContext context) {
    return _RenderSnapshotPaintProxy(snapshot: snapshot, opacity: opacity);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSnapshotPaintProxy renderObject,
  ) {
    renderObject
      ..snapshot = snapshot
      ..opacity = opacity;
  }
}

class _RenderSnapshotPaintProxy extends RenderProxyBox {
  _RenderSnapshotPaintProxy({
    ui.Image? snapshot,
    required Animation<double> opacity,
  })  : _snapshot = snapshot,
        _opacity = opacity;

  ui.Image? _snapshot;
  Animation<double> _opacity;
  final Paint _paint = Paint()..filterQuality = FilterQuality.medium;

  set snapshot(ui.Image? value) {
    if (_snapshot == value) return;
    final had = _snapshot != null;
    final has = value != null;
    _snapshot = value;
    if (attached) {
      if (!had && has) {
        _opacity.addListener(_onOpacityChanged);
      } else if (had && !has) {
        _opacity.removeListener(_onOpacityChanged);
      }
    }
    markNeedsPaint();
  }

  set opacity(Animation<double> value) {
    if (_opacity == value) return;
    if (attached && _snapshot != null) {
      _opacity.removeListener(_onOpacityChanged);
      value.addListener(_onOpacityChanged);
    }
    _opacity = value;
    if (_snapshot != null) markNeedsPaint();
  }

  void _onOpacityChanged() {
    if (_snapshot != null) markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    if (_snapshot != null) {
      _opacity.addListener(_onOpacityChanged);
    }
  }

  @override
  void detach() {
    if (_snapshot != null) {
      _opacity.removeListener(_onOpacityChanged);
    }
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final img = _snapshot;
    if (img != null && !size.isEmpty) {
      final alpha = (_opacity.value.clamp(0.0, 1.0) * 255).round();
      if (alpha <= 0) return;
      _paint.color = Color.fromARGB(alpha, 255, 255, 255);
      final src = Rect.fromLTWH(
        0,
        0,
        img.width.toDouble(),
        img.height.toDouble(),
      );
      final dst = offset & size;
      context.canvas.drawImageRect(img, src, dst, _paint);
      return;
    }
    super.paint(context, offset);
  }
}
