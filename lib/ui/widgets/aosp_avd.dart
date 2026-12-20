import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathFillType, PathMetric, lerpDouble;
import 'package:material_ui/material_ui.dart';

/// Parsed SVG path command for fast rendering and same-topology path morphing.
class SvgCmd {
  const SvgCmd(this.type, this.args);
  final String type;
  final List<double> args;
}

/// Complete, zero-dependency SVG path data parser supporting M/m, L/l, H/h,
/// V/v, C/c, S/s, Q/q, T/t, A/a, Z/z.
List<SvgCmd> parseSvgCommands(String d) {
  final cmds = <SvgCmd>[];
  final tokenRe = RegExp(
    r'([MmLlHhVvCcSsQqTtAaZz])|([+-]?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)',
  );
  final matches = tokenRe.allMatches(d).toList();
  int i = 0;
  String? currentCmd;

  int argCount(String c) => switch (c.toUpperCase()) {
        'Z' => 0,
        'H' || 'V' => 1,
        'M' || 'L' || 'T' => 2,
        'S' || 'Q' => 4,
        'C' => 6,
        'A' => 7,
        _ => 0,
      };

  while (i < matches.length) {
    final m = matches[i];
    final cmdTok = m.group(1);
    if (cmdTok != null) {
      currentCmd = cmdTok;
      i++;
      if (currentCmd.toUpperCase() == 'Z') {
        cmds.add(SvgCmd(currentCmd, const []));
        continue;
      }
    } else if (currentCmd == null) {
      i++;
      continue;
    } else if (currentCmd == 'M') {
      currentCmd = 'L';
    } else if (currentCmd == 'm') {
      currentCmd = 'l';
    }

    final need = argCount(currentCmd);
    if (need == 0) continue;
    final args = <double>[];
    for (int k = 0; k < need && i < matches.length; k++) {
      final numTok = matches[i].group(2);
      if (numTok == null) break;
      args.add(double.parse(numTok));
      i++;
    }
    if (args.length == need) {
      cmds.add(SvgCmd(currentCmd, args));
    }
  }
  return cmds;
}

/// Builds a Flutter [Path] from parsed [SvgCmd]s.
Path buildPathFromCommands(List<SvgCmd> cmds, {PathFillType? fillType}) {
  final path = Path();
  if (fillType != null) path.fillType = fillType;

  double cx = 0, cy = 0;
  double sx = 0, sy = 0;
  double lastCtrlX = 0, lastCtrlY = 0;
  String prevType = '';

  for (final cmd in cmds) {
    final t = cmd.type;
    final a = cmd.args;
    switch (t) {
      case 'M':
        cx = a[0];
        cy = a[1];
        sx = cx;
        sy = cy;
        path.moveTo(cx, cy);
      case 'm':
        cx += a[0];
        cy += a[1];
        sx = cx;
        sy = cy;
        path.moveTo(cx, cy);
      case 'L':
        cx = a[0];
        cy = a[1];
        path.lineTo(cx, cy);
      case 'l':
        cx += a[0];
        cy += a[1];
        path.lineTo(cx, cy);
      case 'H':
        cx = a[0];
        path.lineTo(cx, cy);
      case 'h':
        cx += a[0];
        path.lineTo(cx, cy);
      case 'V':
        cy = a[0];
        path.lineTo(cx, cy);
      case 'v':
        cy += a[0];
        path.lineTo(cx, cy);
      case 'C':
        path.cubicTo(a[0], a[1], a[2], a[3], a[4], a[5]);
        lastCtrlX = a[2];
        lastCtrlY = a[3];
        cx = a[4];
        cy = a[5];
      case 'c':
        final c1x = cx + a[0], c1y = cy + a[1];
        final c2x = cx + a[2], c2y = cy + a[3];
        final ex = cx + a[4], ey = cy + a[5];
        path.cubicTo(c1x, c1y, c2x, c2y, ex, ey);
        lastCtrlX = c2x;
        lastCtrlY = c2y;
        cx = ex;
        cy = ey;
      case 'S':
        final reflect = prevType == 'C' || prevType == 'c' || prevType == 'S' || prevType == 's';
        final c1x = reflect ? 2 * cx - lastCtrlX : cx;
        final c1y = reflect ? 2 * cy - lastCtrlY : cy;
        path.cubicTo(c1x, c1y, a[0], a[1], a[2], a[3]);
        lastCtrlX = a[0];
        lastCtrlY = a[1];
        cx = a[2];
        cy = a[3];
      case 's':
        final reflect = prevType == 'C' || prevType == 'c' || prevType == 'S' || prevType == 's';
        final c1x = reflect ? 2 * cx - lastCtrlX : cx;
        final c1y = reflect ? 2 * cy - lastCtrlY : cy;
        final c2x = cx + a[0], c2y = cy + a[1];
        final ex = cx + a[2], ey = cy + a[3];
        path.cubicTo(c1x, c1y, c2x, c2y, ex, ey);
        lastCtrlX = c2x;
        lastCtrlY = c2y;
        cx = ex;
        cy = ey;
      case 'Q':
        path.quadraticBezierTo(a[0], a[1], a[2], a[3]);
        lastCtrlX = a[0];
        lastCtrlY = a[1];
        cx = a[2];
        cy = a[3];
      case 'q':
        final c1x = cx + a[0], c1y = cy + a[1];
        final ex = cx + a[2], ey = cy + a[3];
        path.quadraticBezierTo(c1x, c1y, ex, ey);
        lastCtrlX = c1x;
        lastCtrlY = c1y;
        cx = ex;
        cy = ey;
      case 'T':
        final reflect = prevType == 'Q' || prevType == 'q' || prevType == 'T' || prevType == 't';
        final c1x = reflect ? 2 * cx - lastCtrlX : cx;
        final c1y = reflect ? 2 * cy - lastCtrlY : cy;
        path.quadraticBezierTo(c1x, c1y, a[0], a[1]);
        lastCtrlX = c1x;
        lastCtrlY = c1y;
        cx = a[0];
        cy = a[1];
      case 't':
        final reflect = prevType == 'Q' || prevType == 'q' || prevType == 'T' || prevType == 't';
        final c1x = reflect ? 2 * cx - lastCtrlX : cx;
        final c1y = reflect ? 2 * cy - lastCtrlY : cy;
        final ex = cx + a[0], ey = cy + a[1];
        path.quadraticBezierTo(c1x, c1y, ex, ey);
        lastCtrlX = c1x;
        lastCtrlY = c1y;
        cx = ex;
        cy = ey;
      case 'A':
      case 'a':
        final rx = a[0].abs();
        final ry = a[1].abs();
        final rot = a[2];
        final largeArc = a[3] != 0;
        final sweep = a[4] != 0;
        final ex = t == 'A' ? a[5] : cx + a[5];
        final ey = t == 'A' ? a[6] : cy + a[6];
        path.arcToPoint(
          Offset(ex, ey),
          radius: Radius.elliptical(rx, ry),
          rotation: rot,
          largeArc: largeArc,
          clockwise: sweep,
        );
        cx = ex;
        cy = ey;
      case 'Z':
      case 'z':
        path.close();
        cx = sx;
        cy = sy;
    }
    prevType = t;
  }
  return path;
}

final Map<String, Path> _svgPathCache = {};
final Map<String, List<SvgCmd>> _svgCmdCache = {};

Path parseSvgPath(String d, {PathFillType? fillType}) {
  final key = fillType == null ? d : '${fillType.index}:$d';
  return _svgPathCache.putIfAbsent(
    key,
    () => buildPathFromCommands(parseSvgCommandsCached(d), fillType: fillType),
  );
}

List<SvgCmd> parseSvgCommandsCached(String d) {
  return _svgCmdCache.putIfAbsent(d, () => parseSvgCommands(d));
}

/// Morphs between two same-topology SVG path command sequences at [t] in [0, 1].
Path morphSvgPaths(
  String fromD,
  String toD,
  double t, {
  PathFillType? fillType,
}) {
  if (t <= 0.0) return parseSvgPath(fromD, fillType: fillType);
  if (t >= 1.0) return parseSvgPath(toD, fillType: fillType);
  final a = parseSvgCommandsCached(fromD);
  final b = parseSvgCommandsCached(toD);
  if (a.length != b.length) {
    return parseSvgPath(t < 0.5 ? fromD : toD, fillType: fillType);
  }
  final out = <SvgCmd>[];
  for (int i = 0; i < a.length; i++) {
    if (a[i].type != b[i].type || a[i].args.length != b[i].args.length) {
      return parseSvgPath(t < 0.5 ? fromD : toD, fillType: fillType);
    }
    final args = List<double>.generate(
      a[i].args.length,
      (j) => lerpDouble(a[i].args[j], b[i].args[j], t)!,
    );
    out.add(SvgCmd(a[i].type, args));
  }
  return buildPathFromCommands(out, fillType: fillType);
}

// ---------------------------------------------------------------------------
// AOSP AnimatedVectorDrawable Data Model
// ---------------------------------------------------------------------------

sealed class AvdNode {
  const AvdNode({this.name});
  final String? name;
}

class AvdGroup extends AvdNode {
  const AvdGroup({
    super.name,
    this.pivotX = 0.0,
    this.pivotY = 0.0,
    this.rotation = 0.0,
    this.scaleX = 1.0,
    this.scaleY = 1.0,
    this.translateX = 0.0,
    this.translateY = 0.0,
    this.children = const [],
  });

  final double pivotX;
  final double pivotY;
  final double rotation;
  final double scaleX;
  final double scaleY;
  final double translateX;
  final double translateY;
  final List<AvdNode> children;
}

class AvdPath extends AvdNode {
  const AvdPath({
    super.name,
    required this.pathData,
    this.hasFill = false,
    this.fillAlpha = 1.0,
    this.hasStroke = false,
    this.strokeAlpha = 1.0,
    this.strokeWidth = 0.0,
    this.strokeCap = StrokeCap.butt,
    this.strokeJoin = StrokeJoin.miter,
    this.trimStart = 0.0,
    this.trimEnd = 1.0,
    this.trimOffset = 0.0,
    this.evenOdd = false,
  });

  final String pathData;
  final bool hasFill;
  final double fillAlpha;
  final bool hasStroke;
  final double strokeAlpha;
  final double strokeWidth;
  final StrokeCap strokeCap;
  final StrokeJoin strokeJoin;
  final double trimStart;
  final double trimEnd;
  final double trimOffset;
  final bool evenOdd;
}

class AvdClipPath extends AvdNode {
  const AvdClipPath({super.name, required this.pathData});
  final String pathData;
}

class AvdCubic {
  const AvdCubic(this.x1, this.y1, this.x2, this.y2);
  final double x1;
  final double y1;
  final double x2;
  final double y2;

  static const linear = AvdCubic(0.0, 0.0, 1.0, 1.0);
  static const ease = AvdCubic(0.5, 0.0, 0.5, 1.0);
  static const easeOut = AvdCubic(0.5, 0.0, 1.0, 1.0);
  static const overshoot = AvdCubic(0.26, 1.5, 0.27, 1.0);

  double transform(double t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    if (x1 == 0.0 && y1 == 0.0 && x2 == 1.0 && y2 == 1.0) return t;
    return Cubic(x1, y1, x2, y2).transform(t);
  }
}

class AvdAnimator {
  const AvdAnimator({
    required this.target,
    required this.property,
    this.startOffsetMs = 0,
    required this.durationMs,
    this.fromFloat,
    this.toFloat,
    this.fromPath,
    this.toPath,
    this.motionPath,
    this.curve = AvdCubic.linear,
    this.repeatInfinite = false,
    this.repeatReverse = false,
  });

  final String target;
  final String property;
  final int startOffsetMs;
  final int durationMs;
  final double? fromFloat;
  final double? toFloat;
  final String? fromPath;
  final String? toPath;
  final String? motionPath;
  final AvdCubic curve;
  final bool repeatInfinite;
  final bool repeatReverse;
}

class AvdSpec {
  const AvdSpec({
    required this.viewportWidth,
    required this.viewportHeight,
    required this.nodes,
    required this.animators,
    required this.totalDurationMs,
  });

  final double viewportWidth;
  final double viewportHeight;
  final List<AvdNode> nodes;
  final List<AvdAnimator> animators;
  final int totalDurationMs;

  bool get hasInfiniteRepeat => animators.any((a) => a.repeatInfinite);
}

// ---------------------------------------------------------------------------
// AVD Renderer & Flutter Widget
// ---------------------------------------------------------------------------

class AospAvdPainter extends CustomPainter {
  AospAvdPainter({
    required this.spec,
    required this.elapsedMs,
    required this.color,
    this.pathOpacities,
  });

  final AvdSpec spec;
  final double elapsedMs;
  final Color color;
  final List<double>? pathOpacities;

  Map<String, dynamic> _evalPropsFor(String? target) {
    if (target == null) return const {};
    final out = <String, dynamic>{};
    for (final a in spec.animators) {
      if (a.target != target) continue;
      final localMs = elapsedMs - a.startOffsetMs;
      // Only apply an animator once its startOffset is reached, or if it's the
      // earliest animator for that property (sets initial value).
      if (localMs < 0 && out.containsKey(a.property)) continue;

      double rawT;
      if (a.durationMs <= 0) {
        rawT = localMs >= 0 ? 1.0 : 0.0;
      } else if (localMs <= 0) {
        rawT = 0.0;
      } else if (a.repeatInfinite) {
        final cycle = localMs / a.durationMs;
        final cycleIdx = cycle.floor();
        final frac = cycle - cycleIdx;
        rawT = (a.repeatReverse && cycleIdx.isOdd) ? (1.0 - frac) : frac;
      } else {
        rawT = (localMs / a.durationMs).clamp(0.0, 1.0);
      }
      final t = a.curve.transform(rawT);

      if (a.property == 'pathData' && a.fromPath != null && a.toPath != null) {
        out['pathData'] = (a.fromPath!, a.toPath!, t.clamp(0.0, 1.0));
      } else if (a.property == 'translateXY' && a.motionPath != null) {
        final mp = parseSvgPath(a.motionPath!);
        final metrics = mp.computeMetrics().toList();
        if (metrics.isNotEmpty) {
          final totalLen = metrics.fold<double>(0, (s, m) => s + m.length);
          final rawDist = totalLen * t;
          Offset? pos;
          if (rawDist < 0.0) {
            final tan = metrics.first.getTangentForOffset(0.0);
            if (tan != null) {
              pos = tan.position + tan.vector * rawDist;
            }
          } else if (rawDist > totalLen) {
            final last = metrics.last;
            final tan = last.getTangentForOffset(last.length);
            if (tan != null) {
              pos = tan.position + tan.vector * (rawDist - totalLen);
            }
          } else {
            var dist = rawDist;
            for (final m in metrics) {
              if (dist <= m.length) {
                pos = m.getTangentForOffset(dist)?.position;
                break;
              }
              dist -= m.length;
            }
            pos ??=
                metrics.last.getTangentForOffset(metrics.last.length)?.position;
          }
          if (pos != null) {
            out['translateX'] = pos.dx;
            out['translateY'] = pos.dy;
          }
        }
      } else if (a.fromFloat != null && a.toFloat != null) {
        // Allow overshoot (t > 1 or t < 0) on trimPath* as well as rotation/
        // translate; _trimPath wraps [start, end, offset] modulo 1.0 cleanly.
        out[a.property] = lerpDouble(a.fromFloat!, a.toFloat!, t)!;
      }
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / spec.viewportWidth;
    final sy = size.height / spec.viewportHeight;
    final s = math.min(sx, sy);
    final dx = (size.width - spec.viewportWidth * s) / 2;
    final dy = (size.height - spec.viewportHeight * s) / 2;

    final rootProps = _evalPropsFor('vector');
    final rootAlpha = (rootProps['alpha'] as double? ?? 1.0).clamp(0.0, 1.0);
    if (rootAlpha <= 0.001) return;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(s, s);
    if (rootAlpha < 0.999) {
      canvas.saveLayer(
        Rect.fromLTWH(0, 0, spec.viewportWidth, spec.viewportHeight),
        Paint()..color = Color.fromRGBO(255, 255, 255, rootAlpha),
      );
    }

    int pathIdx = 0;
    for (final node in spec.nodes) {
      pathIdx = _drawNode(canvas, node, pathIdx);
    }

    if (rootAlpha < 0.999) {
      canvas.restore();
    }
    canvas.restore();
  }

  int _drawNode(Canvas canvas, AvdNode node, int pathIdx) {
    if (node is AvdGroup) {
      final p = _evalPropsFor(node.name);
      final tx = (p['translateX'] as double?) ?? node.translateX;
      final ty = (p['translateY'] as double?) ?? node.translateY;
      final rot = (p['rotation'] as double?) ?? node.rotation;
      final sx = (p['scaleX'] as double?) ?? node.scaleX;
      final sy = (p['scaleY'] as double?) ?? node.scaleY;
      final px = (p['pivotX'] as double?) ?? node.pivotX;
      final py = (p['pivotY'] as double?) ?? node.pivotY;

      canvas.save();
      // Android VectorDrawable group matrix:
      // T(translateX, translateY) * T(pivotX, pivotY) * R(rot) * S(sx, sy) * T(-pivotX, -pivotY)
      canvas.translate(tx + px, ty + py);
      if (rot != 0.0) canvas.rotate(rot * math.pi / 180.0);
      if (sx != 1.0 || sy != 1.0) canvas.scale(sx, sy);
      canvas.translate(-px, -py);
      for (final child in node.children) {
        pathIdx = _drawNode(canvas, child, pathIdx);
      }
      canvas.restore();
    } else if (node is AvdClipPath) {
      final p = _evalPropsFor(node.name);
      final morph = p['pathData'] as (String, String, double)?;
      final clipPath = morph != null
          ? morphSvgPaths(morph.$1, morph.$2, morph.$3)
          : parseSvgPath(node.pathData);
      canvas.clipPath(clipPath);
    } else if (node is AvdPath) {
      final extraOpacity =
          (pathOpacities != null && pathIdx < pathOpacities!.length)
              ? pathOpacities![pathIdx].clamp(0.0, 1.0)
              : 1.0;
      pathIdx++;
      if (extraOpacity <= 0.005) return pathIdx;

      final p = _evalPropsFor(node.name);
      final morph = p['pathData'] as (String, String, double)?;
      final fillType =
          node.evenOdd ? PathFillType.evenOdd : PathFillType.nonZero;
      Path path = morph != null
          ? morphSvgPaths(morph.$1, morph.$2, morph.$3, fillType: fillType)
          : parseSvgPath(node.pathData, fillType: fillType);

      final trimStart = (p['trimPathStart'] as double?) ?? node.trimStart;
      final trimEnd = (p['trimPathEnd'] as double?) ?? node.trimEnd;
      final trimOffset = (p['trimPathOffset'] as double?) ?? node.trimOffset;

      if (trimStart != 0.0 || trimEnd != 1.0 || trimOffset != 0.0) {
        path = _trimPath(path, trimStart, trimEnd, trimOffset);
      }

      if (node.hasFill) {
        final alpha = (((p['fillAlpha'] as double?) ?? node.fillAlpha) *
                extraOpacity)
            .clamp(0.0, 1.0);
        if (alpha > 0.005) {
          canvas.drawPath(
            path,
            Paint()
              ..color = color.withValues(alpha: color.a * alpha)
              ..style = PaintingStyle.fill,
          );
        }
      }

      if (node.hasStroke) {
        final alpha = (((p['strokeAlpha'] as double?) ?? node.strokeAlpha) *
                extraOpacity)
            .clamp(0.0, 1.0);
        final sw = (p['strokeWidth'] as double?) ?? node.strokeWidth;
        if (alpha > 0.005 && sw > 0.001) {
          canvas.drawPath(
            path,
            Paint()
              ..color = color.withValues(alpha: color.a * alpha)
              ..style = PaintingStyle.stroke
              ..strokeWidth = sw
              ..strokeCap = node.strokeCap
              ..strokeJoin = node.strokeJoin,
          );
        }
      }
    }
    return pathIdx;
  }

  Path _trimPath(Path src, double start, double end, double offset) {
    final span = (end - start).abs();
    if (span < 1e-4) return Path();
    if (span >= 1.0 - 1e-4) return src;
    var s = (start + offset) % 1.0;
    var e = (end + offset) % 1.0;
    if (s < 0) s += 1.0;
    if (e < 0) e += 1.0;

    final metrics = src.computeMetrics().toList();
    if (metrics.isEmpty) return Path();
    final totalLen = metrics.fold<double>(0.0, (sum, m) => sum + m.length);
    if (totalLen <= 0.0) return Path();

    final out = Path();
    void addRange(double f0, double f1) {
      final d0 = f0 * totalLen;
      final d1 = f1 * totalLen;
      double acc = 0.0;
      for (final PathMetric m in metrics) {
        final next = acc + m.length;
        if (d1 > acc && d0 < next) {
          final ls = math.max(0.0, d0 - acc);
          final le = math.min(m.length, d1 - acc);
          if (le > ls) {
            out.addPath(m.extractPath(ls, le), Offset.zero);
          }
        }
        acc = next;
      }
    }

    if (s < e) {
      addRange(s, e);
    } else {
      addRange(s, 1.0);
      addRange(0.0, e);
    }
    return out;
  }

  @override
  bool shouldRepaint(covariant AospAvdPainter oldDelegate) {
    if (oldDelegate.spec != spec ||
        oldDelegate.elapsedMs != elapsedMs ||
        oldDelegate.color != color) {
      return true;
    }
    final a = oldDelegate.pathOpacities;
    final b = pathOpacities;
    if (identical(a, b)) return false;
    if (a == null || b == null || a.length != b.length) return true;
    for (int i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).abs() > 1e-4) return true;
    }
    return false;
  }
}

/// Shared ~60 FPS clock so all paced animations (Wi-Fi pulse, Bluetooth search,
/// progress bars) align to the exact same frame tick instead of waking Flutter
/// on staggered timers.
class PacedAnimationClock extends ChangeNotifier {
  PacedAnimationClock._();
  static final PacedAnimationClock instance = PacedAnimationClock._();
  static const int stepMs = 16;

  Timer? _timer;
  int _elapsedMs = 0;

  int get elapsedMs => _elapsedMs;

  @override
  void addListener(VoidCallback listener) {
    final wasEmpty = !hasListeners;
    super.addListener(listener);
    if (wasEmpty && _timer == null) {
      _timer = Timer.periodic(
        const Duration(milliseconds: stepMs),
        (_) {
          _elapsedMs += stepMs;
          notifyListeners();
        },
      );
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) {
      _timer?.cancel();
      _timer = null;
    }
  }
}

/// Plays AOSP [AvdSpec] transitions cleanly on state changes (or continuously
/// loops [loopSpec] when [loop] is true).
class AospAvdIcon extends StatefulWidget {
  const AospAvdIcon({
    super.key,
    required this.active,
    required this.onSpec,
    required this.offSpec,
    this.loopSpec,
    this.loop = false,
    required this.size,
    required this.color,
  });

  final bool active;
  final AvdSpec onSpec;
  final AvdSpec offSpec;
  final AvdSpec? loopSpec;
  final bool loop;
  final double size;
  final Color color;

  @override
  State<AospAvdIcon> createState() => _AospAvdIconState();
}

class _AospAvdIconState extends State<AospAvdIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  int _infiniteStartMs = 0;
  late AvdSpec _currentSpec;

  bool get _usesInfiniteTicker =>
      widget.loop && widget.loopSpec != null && _currentSpec.hasInfiniteRepeat;

  void _startInfiniteTicker() {
    _ctrl.stop();
    _infiniteStartMs = PacedAnimationClock.instance.elapsedMs;
  }

  void _stopInfiniteTicker() {
    _infiniteStartMs = 0;
  }

  @override
  void initState() {
    super.initState();
    _currentSpec = widget.loop && widget.loopSpec != null
        ? widget.loopSpec!
        : (widget.active ? widget.onSpec : widget.offSpec);
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: math.max(1, _currentSpec.totalDurationMs)),
      value: widget.loop ? 0.0 : 1.0,
    );
    if (widget.loop && widget.loopSpec != null) {
      if (_currentSpec.hasInfiniteRepeat) {
        _startInfiniteTicker();
      } else {
        _ctrl.repeat();
      }
    }
  }

  @override
  void didUpdateWidget(covariant AospAvdIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loop && widget.loopSpec != null) {
      if (!oldWidget.loop || _currentSpec != widget.loopSpec) {
        _currentSpec = widget.loopSpec!;
        if (_currentSpec.hasInfiniteRepeat) {
          _startInfiniteTicker();
        } else {
          _stopInfiniteTicker();
          _ctrl.duration =
              Duration(milliseconds: math.max(1, _currentSpec.totalDurationMs));
          _ctrl.repeat();
        }
      }
      return;
    }

    if (oldWidget.loop && !widget.loop) {
      _stopInfiniteTicker();
      _currentSpec = widget.active ? widget.onSpec : widget.offSpec;
      _ctrl.stop();
      _ctrl.duration =
          Duration(milliseconds: math.max(1, _currentSpec.totalDurationMs));
      _ctrl.value = 1.0;
      return;
    }

    if (oldWidget.active != widget.active) {
      _stopInfiniteTicker();
      _currentSpec = widget.active ? widget.onSpec : widget.offSpec;
      _ctrl.duration =
          Duration(milliseconds: math.max(1, _currentSpec.totalDurationMs));
      _ctrl.forward(from: 0.0);
    } else {
      final targetSpec = widget.active ? widget.onSpec : widget.offSpec;
      if (_currentSpec != targetSpec) {
        _stopInfiniteTicker();
        _currentSpec = targetSpec;
        _ctrl.duration =
            Duration(milliseconds: math.max(1, _currentSpec.totalDurationMs));
        if (_currentSpec.totalDurationMs > 1) {
          _ctrl.forward(from: 0.0);
        } else {
          _ctrl.value = 1.0;
        }
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_usesInfiniteTicker) {
      return RepaintBoundary(
        child: ListenableBuilder(
          listenable: PacedAnimationClock.instance,
          builder: (context, _) {
            final elapsed =
                (PacedAnimationClock.instance.elapsedMs - _infiniteStartMs)
                    .toDouble();
            return CustomPaint(
              size: Size.square(widget.size),
              painter: AospAvdPainter(
                spec: _currentSpec,
                elapsedMs: elapsed < 0 ? 0.0 : elapsed,
                color: widget.color,
              ),
            );
          },
        ),
      );
    }
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return CustomPaint(
            size: Size.square(widget.size),
            painter: AospAvdPainter(
              spec: _currentSpec,
              elapsedMs: _ctrl.value * _currentSpec.totalDurationMs,
              color: widget.color,
            ),
          );
        },
      ),
    );
  }
}
