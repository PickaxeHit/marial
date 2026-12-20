import 'package:material_ui/material_ui.dart';
import 'aosp_avd.dart' show PacedAnimationClock;

/// Indeterminate linear progress bar driven by [PacedAnimationClock] inside a
/// [RepaintBoundary] so scans and background tasks don't force 120 Hz
/// full-panel Vulkan blits.
class MarialPacedProgressBar extends StatelessWidget {
  const MarialPacedProgressBar({
    super.key,
    required this.height,
    required this.color,
    required this.backgroundColor,
  });

  static const _cycleMs = 1400;

  final double height;
  final Color color;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: height,
        child: ListenableBuilder(
          listenable: PacedAnimationClock.instance,
          builder: (context, _) {
            final t = (PacedAnimationClock.instance.elapsedMs % _cycleMs) /
                _cycleMs;
            return CustomPaint(
              painter: _MarialPacedBarPainter(
                progress: t,
                color: color,
                backgroundColor: backgroundColor,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MarialPacedBarPainter extends CustomPainter {
  const _MarialPacedBarPainter({
    required this.progress,
    required this.color,
    required this.backgroundColor,
  });

  final double progress;
  final Color color;
  final Color backgroundColor;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = backgroundColor,
    );
    final head =
        Curves.easeInOutCubic.transform((progress * 1.35).clamp(0.0, 1.0));
    final tail = Curves.easeInOutCubic
        .transform(((progress - 0.25) * 1.35).clamp(0.0, 1.0));
    final left = tail * size.width;
    final right = head * size.width;
    if (right > left + 0.5) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(left, 0, right, size.height),
          r,
        ),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MarialPacedBarPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.backgroundColor != backgroundColor;
}
