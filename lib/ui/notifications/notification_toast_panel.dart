import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../services/host_window_service.dart';
import '../../services/notification_service.dart';
import '../../state/bar_mode_controller.dart';
import '../theme/marial_theme.dart';
import 'notification_icon.dart';

/// Manages the floating Dynamic-Island-style notification toast layer surface
/// anchored top-center just beneath the top bar.
class NotificationToastController extends ChangeNotifier {
  NotificationToastController({
    required HostWindowService windowService,
    required NotificationService notificationService,
    required BarModeController barModeController,
  })  : _windowService = windowService,
        _service = notificationService,
        _barModeController = barModeController;

  static const double toastWidth = 420;
  static const double toastMaxHeight = 320;
  static const int panelGap = 8;

  final HostWindowService _windowService;
  final NotificationService _service;
  final BarModeController _barModeController;

  int get _marginTop => _barModeController.visualBottomOffset + panelGap;

  int? _viewId;
  bool _opening = false;
  bool _disposed = false;
  List<({int x, int y, int width, int height, int radius})>? _lastSentRects;

  int? get viewId => _viewId;
  NotificationService get service => _service;

  static bool _rectsEqual(
    List<({int x, int y, int width, int height, int radius})>? a,
    List<({int x, int y, int width, int height, int radius})> b,
  ) {
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Applies exact per-card blur rectangles measured from the live widget tree
  /// (including horizontal swipe offsets), deduplicating unchanged frames.
  void syncMeasuredBlur(
    List<({int x, int y, int width, int height, int radius})> rects,
  ) {
    final id = _viewId;
    if (id == null) return;
    if (_rectsEqual(_lastSentRects, rects)) return;
    _lastSentRects = rects;
    unawaited(_windowService.setBlurRegions(viewId: id, rects: rects));
  }

  void start() {
    _service.addListener(_onServiceChanged);
    _barModeController.addListener(_onBarModeChanged);
  }

  void _onBarModeChanged() {
    final id = _viewId;
    if (_disposed || id == null) return;
    unawaited(
      _windowService.configureLayer(
        viewId: id,
        width: toastWidth.round(),
        height: toastMaxHeight.round(),
        exclusiveZone: -1,
        marginTop: _marginTop,
      ),
    );
  }

  void _onServiceChanged() {
    if (_disposed) return;
    if (_service.hasActiveToasts) {
      if (_viewId == null && !_opening) {
        unawaited(_openLayer());
      }
    } else if (_viewId != null) {
      unawaited(_closeLayer());
    }
    notifyListeners();
  }

  Future<void> _openLayer() async {
    _opening = true;
    try {
      final id = await _windowService.createLayerWindow(
        appId: 'marial-notification-toast',
        layer: 'overlay',
        anchors: const ['top'],
        width: toastWidth.round(),
        height: toastMaxHeight.round(),
        exclusiveZone: -1,
        marginTop: _marginTop,
        marginRight: 0,
        marginBottom: 0,
        marginLeft: 0,
        keyboardInteractivity: 'none',
      );
      if (_disposed) {
        if (id != null) await _windowService.closeWindow(id);
        return;
      }
      _viewId = id;
      _lastSentRects = null;
      if (!_service.hasActiveToasts && id != null) {
        await _closeLayer();
        return;
      }
      notifyListeners();
    } finally {
      _opening = false;
    }
  }

  Future<void> _closeLayer() async {
    final id = _viewId;
    if (id == null) return;
    _viewId = null;
    _lastSentRects = null;
    notifyListeners();
    await _windowService.setBlurRegions(viewId: id, rects: const []);
    await _windowService.closeWindow(id);
  }

  @override
  void dispose() {
    _disposed = true;
    _service.removeListener(_onServiceChanged);
    _barModeController.removeListener(_onBarModeChanged);
    final id = _viewId;
    if (id != null) {
      unawaited(_windowService.closeWindow(id));
    }
    super.dispose();
  }
}

/// Top-center Dynamic-Island-inspired floating notification stack.
class NotificationToastOverlay extends StatefulWidget {
  const NotificationToastOverlay({super.key, required this.controller});

  final NotificationToastController controller;

  @override
  State<NotificationToastOverlay> createState() =>
      _NotificationToastOverlayState();
}

class _NotificationToastOverlayState extends State<NotificationToastOverlay> {
  final Map<int, GlobalKey> _cardKeys = {};
  bool _blurSyncScheduled = false;

  GlobalKey _keyFor(int id) => _cardKeys.putIfAbsent(id, GlobalKey.new);

  void _scheduleBlurSync() {
    if (_blurSyncScheduled) return;
    _blurSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _blurSyncScheduled = false;
      if (!mounted) return;
      _measureAndSyncBlur();
    });
  }

  void _measureAndSyncBlur() {
    final toasts = widget.controller.service.activeToasts;
    final activeIds = {for (final t in toasts) t.id};
    _cardKeys.removeWhere((id, _) => !activeIds.contains(id));

    if (toasts.isEmpty) {
      widget.controller.syncMeasuredBlur(const []);
      return;
    }

    const maxW = NotificationToastController.toastWidth;
    const maxH = NotificationToastController.toastMaxHeight;
    final rects = <({int x, int y, int width, int height, int radius})>[];

    for (final toast in toasts) {
      final box =
          _cardKeys[toast.id]?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final topLeft = box.localToGlobal(Offset.zero);
      final left = topLeft.dx.clamp(0.0, maxW);
      final right = (topLeft.dx + box.size.width).clamp(0.0, maxW);
      final top = topLeft.dy.clamp(0.0, maxH);
      final bottom = (topLeft.dy + box.size.height).clamp(0.0, maxH);
      final w = (right - left).round();
      final h = (bottom - top).round();
      if (w <= 4 || h <= 4) continue;
      rects.add((
        x: left.round(),
        y: top.round(),
        width: w,
        height: h,
        radius: math.min(24, math.min(w ~/ 2, h ~/ 2)),
      ));
    }

    widget.controller.syncMeasuredBlur(rects);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.controller,
        widget.controller.service,
      ]),
      builder: (context, _) {
        final toasts = widget.controller.service.activeToasts;
        _scheduleBlurSync();
        if (toasts.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < toasts.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _NotificationToastCard(
                  key: ValueKey('toast_card:${toasts[i].id}'),
                  cardKey: _keyFor(toasts[i].id),
                  notification: toasts[i],
                  onTap: () => unawaited(
                    widget.controller.service.activate(toasts[i]),
                  ),
                  onAction: (key) => unawaited(
                    widget.controller.service.activate(
                      toasts[i],
                      actionKey: key,
                    ),
                  ),
                  onDismiss: () {
                    widget.controller.service.dismissToast(toasts[i].id);
                    _scheduleBlurSync();
                  },
                  onPauseTimer: () =>
                      widget.controller.service.pauseToastTimer(toasts[i].id),
                  onResumeTimer: () =>
                      widget.controller.service.resumeToastTimer(toasts[i].id),
                  onGeometryChanged: _scheduleBlurSync,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _NotificationToastCard extends StatefulWidget {
  const _NotificationToastCard({
    super.key,
    required this.cardKey,
    required this.notification,
    required this.onTap,
    required this.onAction,
    required this.onDismiss,
    required this.onPauseTimer,
    required this.onResumeTimer,
    required this.onGeometryChanged,
  });

  final GlobalKey cardKey;
  final MarialNotification notification;
  final VoidCallback onTap;
  final ValueChanged<String> onAction;
  final VoidCallback onDismiss;
  final VoidCallback onPauseTimer;
  final VoidCallback onResumeTimer;
  final VoidCallback onGeometryChanged;

  @override
  State<_NotificationToastCard> createState() => _NotificationToastCardState();
}

class _NotificationToastCardState extends State<_NotificationToastCard>
    with SingleTickerProviderStateMixin {
  bool _hovered = false;
  int _activePointers = 0;
  AnimationController? _countdownCtrl;

  bool get _isHeld => _hovered || _activePointers > 0;
  bool get _hasCountdown => widget.notification.expireTimeoutMs > 0;

  @override
  void initState() {
    super.initState();
    _initCountdown();
  }

  @override
  void didUpdateWidget(covariant _NotificationToastCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.notification.expireTimeoutMs !=
            widget.notification.expireTimeoutMs ||
        oldWidget.notification.createdAt != widget.notification.createdAt) {
      _countdownCtrl?.dispose();
      _countdownCtrl = null;
      _initCountdown();
    }
  }

  void _initCountdown() {
    final ms = widget.notification.expireTimeoutMs;
    if (ms <= 0) return;
    final ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: ms),
      value: 1.0,
    );
    _countdownCtrl = ctrl;
    if (!_isHeld) {
      ctrl.reverse(from: 1.0);
    }
  }

  @override
  void dispose() {
    _countdownCtrl?.dispose();
    super.dispose();
  }

  void _updateHold({bool? hovered, int? pointerDelta}) {
    final wasHeld = _isHeld;
    if (hovered != null) _hovered = hovered;
    if (pointerDelta != null) {
      _activePointers = (_activePointers + pointerDelta).clamp(0, 16);
    }
    final nowHeld = _isHeld;
    if (wasHeld == nowHeld) return;
    if (nowHeld) {
      widget.onPauseTimer();
      _countdownCtrl?.stop();
      _countdownCtrl?.value = 1.0;
    } else {
      widget.onResumeTimer();
      _countdownCtrl?.reverse(from: 1.0);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final notification = widget.notification;
    final bg = MarialShadeColors.shadePanel(scheme);
    final isUrgent = notification.urgency == 2;

    return MouseRegion(
      onEnter: (_) => _updateHold(hovered: true),
      onExit: (_) => _updateHold(hovered: false),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _updateHold(pointerDelta: 1),
        onPointerUp: (_) => _updateHold(pointerDelta: -1),
        onPointerCancel: (_) => _updateHold(pointerDelta: -1),
        child: Dismissible(
          key: ValueKey('toast:${notification.id}'),
          direction: DismissDirection.horizontal,
          onUpdate: (_) => widget.onGeometryChanged(),
          onDismissed: (_) => widget.onDismiss(),
          child: Material(
            key: widget.cardKey,
            color: bg,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isUrgent
                      ? scheme.error.withValues(alpha: 0.65)
                      : MarialShadeColors.panelBorder(scheme),
                ),
              ),
              child: InkWell(
                onTap: widget.onTap,
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          NotificationIconAvatar(
                            notification: notification,
                            size: 36,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    if (notification.appName.isNotEmpty)
                                      Flexible(
                                        child: Text(
                                          notification.appName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: scheme.primary,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (notification.summary.isNotEmpty)
                                  Text(
                                    notification.summary,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                if (notification.body.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      notification.body,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                        fontSize: 12,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          _ToastCountdownCloseButton(
                            countdown: _countdownCtrl,
                            showCloseButton: _isHeld || !_hasCountdown,
                            isUrgent: isUrgent,
                            onDismiss: widget.onDismiss,
                          ),
                        ],
                      ),
                      if (notification.visibleActions.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final a in notification.visibleActions.take(3))
                              FilledButton.tonal(
                                onPressed: () => widget.onAction(a.key),
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  minimumSize: const Size(0, 32),
                                ),
                                child: Text(
                                  a.label,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToastCountdownCloseButton extends StatelessWidget {
  const _ToastCountdownCloseButton({
    required this.countdown,
    required this.showCloseButton,
    required this.isUrgent,
    required this.onDismiss,
  });

  final Animation<double>? countdown;
  final bool showCloseButton;
  final bool isUrgent;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final arcColor = isUrgent ? scheme.error : scheme.primary;
    final trackColor = MarialShadeColors.surfaceEffect2(scheme);

    return Material(
      color: showCloseButton
          ? MarialShadeColors.surfaceEffect2(scheme)
          : Colors.transparent,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onDismiss,
        child: SizedBox(
          width: 28,
          height: 28,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 150),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: showCloseButton || countdown == null
                ? Icon(
                    Icons.close_rounded,
                    key: const ValueKey('close'),
                    size: 16,
                    color: scheme.onSurface,
                  )
                : AnimatedBuilder(
                    key: const ValueKey('ring'),
                    animation: countdown!,
                    builder: (context, _) {
                      return CustomPaint(
                        size: const Size(22, 22),
                        painter: _CountdownRingPainter(
                          progress: countdown!.value,
                          color: arcColor,
                          trackColor: trackColor,
                        ),
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

class _CountdownRingPainter extends CustomPainter {
  const _CountdownRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 2.4;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final clamped = progress.clamp(0.0, 1.0);
    if (clamped <= 0) return;

    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * clamped,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CountdownRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor;
  }
}
