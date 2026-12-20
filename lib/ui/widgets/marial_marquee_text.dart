import 'dart:async';
import 'package:material_ui/material_ui.dart';

/// Single-line text that softly fades at the trailing edge and scrolls once
/// across its width when [enabled] is true and the text overflows.
class MarialMarqueeText extends StatefulWidget {
  const MarialMarqueeText({
    super.key,
    required this.text,
    required this.style,
    this.enabled = true,
  });

  final String text;
  final TextStyle style;
  final bool enabled;

  @override
  State<MarialMarqueeText> createState() => _MarialMarqueeTextState();
}

class _MarialMarqueeTextState extends State<MarialMarqueeText>
    with SingleTickerProviderStateMixin {
  AnimationController? _ctrl;
  ScrollController? _scrollCtrl;
  Timer? _pauseTimer;
  double _scrollDistance = 0.0;
  bool _overflows = false;
  bool _hasScrolledOnce = false;
  bool _isScrolling = false;

  static const _gap = 28.0;
  static const _initialDelay = Duration(milliseconds: 2000);
  static const _pxPerSec = 32.0;

  @override
  void dispose() {
    _pauseTimer?.cancel();
    _ctrl?.dispose();
    _scrollCtrl?.dispose();
    super.dispose();
  }

  void _syncScrollOffset() {
    final sc = _scrollCtrl;
    final ctrl = _ctrl;
    if (sc == null || ctrl == null || !sc.hasClients) return;
    final maxExtent = sc.position.maxScrollExtent;
    final target = (ctrl.value * _scrollDistance).clamp(0.0, maxExtent);
    sc.jumpTo(target);
  }

  void _scheduleSingleScroll() {
    if (_isScrolling || (_pauseTimer?.isActive ?? false)) return;
    _ctrl?.stop();
    _ctrl?.value = 0.0;
    if (_scrollCtrl?.hasClients == true) {
      _scrollCtrl!.jumpTo(0.0);
    }
    if (!mounted ||
        !_overflows ||
        !widget.enabled ||
        _hasScrolledOnce ||
        _scrollDistance <= 0) {
      return;
    }
    _pauseTimer = Timer(_initialDelay, () {
      if (!mounted || !_overflows || !widget.enabled || _hasScrolledOnce) {
        return;
      }
      setState(() => _isScrolling = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_isScrolling) return;
        _ctrl?.forward(from: 0.0);
      });
    });
  }

  void _syncMetrics(
    double maxWidth,
    TextDirection dir,
    TextStyle effectiveStyle,
    TextScaler textScaler,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: effectiveStyle),
      maxLines: 1,
      textDirection: dir,
      textScaler: textScaler,
    )..layout();

    final textW = painter.width;
    final overflows = widget.enabled && textW > maxWidth + 0.5;
    final dist = overflows ? textW + _gap : 0.0;

    if (overflows == _overflows && (dist - _scrollDistance).abs() < 0.5) {
      if (!overflows ||
          _isScrolling ||
          _hasScrolledOnce ||
          (_pauseTimer?.isActive ?? false)) {
        return;
      }
    }

    final prevDist = _scrollDistance;
    _overflows = overflows;
    _scrollDistance = dist;

    if (!overflows) {
      _pauseTimer?.cancel();
      _ctrl?.stop();
      _ctrl?.value = 0.0;
      _isScrolling = false;
      if (_scrollCtrl?.hasClients == true) {
        _scrollCtrl!.jumpTo(0.0);
      }
      return;
    }

    _scrollCtrl ??= ScrollController();
    final durationMs = ((dist / _pxPerSec) * 1000).round().clamp(1200, 12000);
    if (_ctrl == null) {
      _ctrl = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: durationMs),
      )
        ..addListener(_syncScrollOffset)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            _ctrl?.value = 0.0;
            if (_scrollCtrl?.hasClients == true) {
              _scrollCtrl!.jumpTo(0.0);
            }
            setState(() {
              _hasScrolledOnce = true;
              _isScrolling = false;
            });
          }
        });
    } else {
      _ctrl!.duration = Duration(milliseconds: durationMs);
    }

    if (_isScrolling && prevDist > 0) {
      final curPx = (_scrollCtrl != null && _scrollCtrl!.hasClients)
          ? _scrollCtrl!.offset
          : (_ctrl!.value * prevDist);
      final resumedVal = (curPx / dist).clamp(0.0, 0.995);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_isScrolling || !_overflows) return;
        _ctrl?.forward(from: resumedVal);
        _syncScrollOffset();
      });
      return;
    }

    if (!_hasScrolledOnce && !(_pauseTimer?.isActive ?? false)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scheduleSingleScroll();
      });
    }
  }

  @override
  void didUpdateWidget(covariant MarialMarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _overflows = false;
      _scrollDistance = 0.0;
      _isScrolling = false;
      _pauseTimer?.cancel();
      _ctrl?.stop();
      _ctrl?.value = 0.0;
      if (_scrollCtrl?.hasClients == true) {
        _scrollCtrl!.jumpTo(0.0);
      }
      return;
    }
    if (!oldWidget.enabled) {
      _hasScrolledOnce = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle =
        DefaultTextStyle.of(context).style.merge(widget.style);
    final textScaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final dir = Directionality.of(context);
        _syncMetrics(constraints.maxWidth, dir, effectiveStyle, textScaler);

        if (!_overflows ||
            !_isScrolling ||
            _ctrl == null ||
            _scrollCtrl == null) {
          return Text(
            widget.text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
            style: widget.style,
          );
        }

        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) {
            final fadeStop = bounds.width > 0
                ? (12.0 / bounds.width).clamp(0.0, 0.25)
                : 0.1;
            return LinearGradient(
              colors: const [
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: [0.0, 1.0 - fadeStop, 1.0],
            ).createShader(bounds);
          },
          child: SingleChildScrollView(
            controller: _scrollCtrl,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.text,
                  maxLines: 1,
                  softWrap: false,
                  style: widget.style,
                ),
                const SizedBox(width: _gap),
                Text(
                  widget.text,
                  maxLines: 1,
                  softWrap: false,
                  style: widget.style,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
