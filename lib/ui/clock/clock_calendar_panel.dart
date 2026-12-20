import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind, lerpDouble;

import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import 'package:scroll_animator/scroll_animator.dart';

import '../../l10n/l10n.dart';
import '../../services/notification_service.dart';
import '../../state/clock_panel_controller.dart';
import '../notifications/notification_icon.dart';
import '../theme/marial_theme.dart';
import '../widgets/marial_popover_shell.dart';

class ClockCalendarPanel extends StatefulWidget {
  const ClockCalendarPanel({
    super.key,
    required this.controller,
    required this.dndEnabled,
    required this.onToggleDnd,
    this.use24HourFormat = true,
  });

  final ClockPanelController controller;
  final bool dndEnabled;
  final VoidCallback onToggleDnd;
  final bool use24HourFormat;

  @override
  State<ClockCalendarPanel> createState() => _ClockCalendarPanelState();
}

class _ClockCalendarPanelState extends State<ClockCalendarPanel> {
  final AnimatedScrollController _notifScrollController =
      AnimatedScrollController(animationFactory: const ChromiumImpulse());
  late DateTime _displayMonth;
  late DateTime _selectedDate;
  late DateTime _now;
  Timer? _clockTimer;
  bool _clearArmed = false;
  Timer? _clearTimer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _displayMonth = DateTime(_now.year, _now.month, 1);
    _selectedDate = DateTime(_now.year, _now.month, _now.day);
    _clockTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      final cur = DateTime.now();
      if (mounted &&
          (cur.minute != _now.minute ||
              cur.hour != _now.hour ||
              cur.day != _now.day)) {
        setState(() => _now = cur);
      }
    });
  }

  @override
  void dispose() {
    _notifScrollController.dispose();
    _clockTimer?.cancel();
    _clearTimer?.cancel();
    super.dispose();
  }

  void _handleClearAll() {
    if (_clearArmed) {
      _clearTimer?.cancel();
      setState(() => _clearArmed = false);
      widget.controller.notificationService.clearHistory();
      return;
    }
    setState(() => _clearArmed = true);
    _clearTimer?.cancel();
    _clearTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _clearArmed = false);
    });
  }

  void _shiftMonth(int delta) {
    setState(() {
      _displayMonth = DateTime(
        _displayMonth.year,
        _displayMonth.month + delta,
        1,
      );
    });
  }

  void _jumpToday() {
    final now = DateTime.now();
    setState(() {
      _displayMonth = DateTime(now.year, now.month, 1);
      _selectedDate = DateTime(now.year, now.month, now.day);
    });
  }

  String _formatRelativeTime(BuildContext context, DateTime dt) {
    final l10n = AppLocalizations.of(context);
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 45) return l10n.notifJustNow;
    if (diff.inMinutes < 60) return l10n.notifMinutesAgo(diff.inMinutes);
    if (diff.inHours < 24) return l10n.notifHoursAgo(diff.inHours);
    return DateFormat('MM-dd HH:mm').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();

    return MarialPopoverShell(
      controller: widget.controller.popover,
      alignment: Alignment.topCenter,
      scaleAlignment: Alignment.topCenter,
      borderRadius: 26,
      padding: EdgeInsets.zero,
      blurBackgroundColor: MarialShadeColors.shadePanel(scheme),
      cardSize: const Size(
        ClockPanelController.panelWidth,
        ClockPanelController.panelHeight,
      ),
      onApplyBlur: widget.controller.applyBlur,
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          width: ClockPanelController.panelWidth,
          height: ClockPanelController.panelHeight,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Left: Interactive Month Calendar
                Expanded(
                  flex: 9,
                  child: _buildCalendarPane(context, scheme, l10n, locale),
                ),
                const SizedBox(width: 10),
                // Right: Notification Center
                Expanded(
                  flex: 11,
                  child: _buildNotificationPane(context, scheme, l10n),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoundActionIcon({
    required ColorScheme scheme,
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Color? bgColor,
    Color? fgColor,
    double size = 36,
    double iconSize = 18,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: bgColor ?? MarialShadeColors.surfaceEffect1(scheme),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              size: iconSize,
              color: fgColor ?? scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationPane(
    BuildContext context,
    ColorScheme scheme,
    AppLocalizations l10n,
  ) {
    final svc = widget.controller.notificationService;
    return ListenableBuilder(
      listenable: svc,
      builder: (context, _) {
        final items = svc.history;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 2, 10),
              child: SizedBox(
                height: 46,
                child: Row(
                  children: [
                  Text(
                    l10n.notifCenterTitle,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (items.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${items.length}',
                        style: TextStyle(
                          color: scheme.onPrimaryContainer,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  _buildRoundActionIcon(
                    scheme: scheme,
                    icon: widget.dndEnabled
                        ? Icons.do_not_disturb_on_rounded
                        : Icons.notifications_active_outlined,
                    tooltip: l10n.qsTileDnd,
                    bgColor: widget.dndEnabled
                        ? scheme.primaryContainer
                        : MarialShadeColors.notificationScrim(scheme),
                    fgColor: widget.dndEnabled
                        ? scheme.onPrimaryContainer
                        : null,
                    onTap: widget.onToggleDnd,
                  ),
                  if (items.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    _buildRoundActionIcon(
                      scheme: scheme,
                      icon: _clearArmed
                          ? Icons.delete_forever_rounded
                          : Icons.delete_sweep_rounded,
                      tooltip: _clearArmed
                          ? l10n.qsPowerConfirm
                          : l10n.notifClearAll,
                      bgColor: _clearArmed
                          ? scheme.errorContainer
                          : MarialShadeColors.notificationScrim(scheme),
                      fgColor: _clearArmed ? scheme.onErrorContainer : null,
                      onTap: _handleClearAll,
                    ),
                  ],
                  ],
                ),
              ),
            ),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: MarialShadeColors.notificationScrim(scheme),
                  borderRadius: BorderRadius.circular(16),
                ),
                clipBehavior: Clip.antiAlias,
                child: items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.notifications_none_rounded,
                              size: 36,
                              color: scheme.onSurfaceVariant
                                  .withValues(alpha: 0.45),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n.notifEmpty,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        controller: _notifScrollController,
                        padding: const EdgeInsets.all(8),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final n = items[idx];
                          return _NotificationHistoryCard(
                            key: ValueKey('hist_card:${n.id}'),
                            notification: n,
                            timeLabel: _formatRelativeTime(
                              context,
                              n.createdAt,
                            ),
                            deleteLabel: l10n.clipboardDeleteTooltip,
                            onTap: () {
                              unawaited(widget.controller.closePanel());
                              unawaited(svc.activate(n));
                            },
                            onAction: (key) {
                              unawaited(widget.controller.closePanel());
                              unawaited(svc.activate(n, actionKey: key));
                            },
                            onRemove: () => svc.removeFromHistory(n.id),
                          );
                        },
                      ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCalendarPane(
    BuildContext context,
    ColorScheme scheme,
    AppLocalizations l10n,
    String locale,
  ) {
    final now = _now;
    final today = DateTime(now.year, now.month, now.day);
    final isCurrentMonth =
        _displayMonth.year == today.year && _displayMonth.month == today.month;

    final firstWeekday = _displayMonth.weekday; // 1=Mon .. 7=Sun
    final daysInMonth =
        DateUtils.getDaysInMonth(_displayMonth.year, _displayMonth.month);
    final leadingBlanks = firstWeekday - 1;
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;

    final isZh = locale.startsWith('zh');
    final weekdayLabels = isZh
        ? const ['一', '二', '三', '四', '五', '六', '日']
        : const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final headerDateText = isZh
        ? DateFormat('M月d日 EEEE', 'zh_CN').format(today)
        : DateFormat('EEE, MMM d', 'en_US').format(today);
    final monthTitle = isZh
        ? '${_displayMonth.year}年${_displayMonth.month}月'
        : DateFormat('MMMM yyyy', 'en_US').format(_displayMonth);

    final dayDiff = _selectedDate.difference(today).inDays;
    final selectedSub = dayDiff == 0
        ? l10n.calendarToday
        : (dayDiff > 0
            ? l10n.calendarDaysFromNow(dayDiff)
            : l10n.calendarDaysAgo(-dayDiff));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Today banner
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 2, 2, 10),
          child: SizedBox(
            height: 46,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    Text(
                      widget.use24HourFormat
                          ? DateFormat('HH:mm').format(now)
                          : (isZh
                              ? '${now.hour >= 12 ? '下午' : '上午'} ${now.hour % 12 == 0 ? 12 : now.hour % 12}:${now.minute.toString().padLeft(2, '0')}'
                              : DateFormat('h:mm a', 'en_US').format(now)),
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        height: 1.05,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      headerDateText,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isCurrentMonth)
                _buildRoundActionIcon(
                  scheme: scheme,
                  icon: Icons.today_rounded,
                  tooltip: l10n.calendarToday,
                  bgColor: scheme.primaryContainer,
                  fgColor: scheme.onPrimaryContainer,
                  onTap: _jumpToday,
                ),
              ],
            ),
          ),
        ),
        // Calendar tonal card container (2nd tier, matching notification scrim)
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: MarialShadeColors.notificationScrim(scheme),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Month switcher
                Row(
                  children: [
                    _buildRoundActionIcon(
                      scheme: scheme,
                      icon: Icons.chevron_left_rounded,
                      tooltip: '<',
                      bgColor:
                          MarialShadeColors.notificationCardSurface(scheme),
                      size: 32,
                      iconSize: 18,
                      onTap: () => _shiftMonth(-1),
                    ),
                    Expanded(
                      child: Text(
                        monthTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    _buildRoundActionIcon(
                      scheme: scheme,
                      icon: Icons.chevron_right_rounded,
                      tooltip: '>',
                      bgColor:
                          MarialShadeColors.notificationCardSurface(scheme),
                      size: 32,
                      iconSize: 18,
                      onTap: () => _shiftMonth(1),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Weekday row
                Row(
                  children: [
                    for (final w in weekdayLabels)
                      Expanded(
                        child: Center(
                          child: Text(
                            w,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant
                                  .withValues(alpha: 0.78),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                // Days grid
                Expanded(
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    itemCount: totalCells,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 3,
                      crossAxisSpacing: 3,
                    ),
                    itemBuilder: (context, idx) {
                      final dayNum = idx - leadingBlanks + 1;
                      if (dayNum < 1 || dayNum > daysInMonth) {
                        return const SizedBox.shrink();
                      }
                      final date = DateTime(
                        _displayMonth.year,
                        _displayMonth.month,
                        dayNum,
                      );
                      final isToday = date == today;
                      final isSelected = date == _selectedDate;
                      final isWeekend = date.weekday == DateTime.saturday ||
                          date.weekday == DateTime.sunday;
                      final bg = isToday
                          ? scheme.primary
                          : (isSelected
                              ? scheme.primaryContainer
                              : Colors.transparent);
                      final fg = isToday
                          ? scheme.onPrimary
                          : (isSelected
                              ? scheme.onPrimaryContainer
                              : (isWeekend
                                  ? scheme.primary.withValues(alpha: 0.88)
                                  : scheme.onSurface));
                      return Material(
                        color: bg,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => setState(() => _selectedDate = date),
                          child: Center(
                            child: Text(
                              '$dayNum',
                              style: TextStyle(
                                color: fg,
                                fontSize: 12,
                                fontWeight: (isToday || isSelected)
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 6),
                // Selected day summary footer (3rd tier)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: MarialShadeColors.notificationCardSurface(scheme),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.event_rounded,
                        size: 15,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          DateFormat('yyyy-MM-dd').format(_selectedDate),
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Text(
                        selectedSub,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

enum _NotifSwipePhase { idle, settling, slidingOutToDelete }

class _NotificationHistoryCard extends StatefulWidget {
  const _NotificationHistoryCard({
    super.key,
    required this.notification,
    required this.timeLabel,
    required this.deleteLabel,
    required this.onTap,
    required this.onAction,
    required this.onRemove,
  });

  final MarialNotification notification;
  final String timeLabel;
  final String deleteLabel;
  final VoidCallback onTap;
  final ValueChanged<String> onAction;
  final VoidCallback onRemove;

  @override
  State<_NotificationHistoryCard> createState() =>
      _NotificationHistoryCardState();
}

class _NotificationHistoryCardState extends State<_NotificationHistoryCard>
    with TickerProviderStateMixin {
  static const double _gutter = 8.0;
  static const double _deleteThreshold = 104.0;
  static const TextStyle _labelStyle = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
  );

  late final AnimationController _settleController;
  late final AnimationController _collapseController;
  late final CurvedAnimation _collapseCurve;
  late final AnimationController _popController;
  late final Animation<double> _popAnim;

  _NotifSwipePhase _phase = _NotifSwipePhase.idle;
  double _rawDrag = 0.0;
  double _dragOffset = 0.0;
  double _settleStart = 0.0;
  double _settleEnd = 0.0;
  bool _dragging = false;
  bool _hovered = false;
  bool _crossedThreshold = false;
  double _lastCardWidth = 340.0;

  void _updateHover(PointerEvent event) {
    final isPointer = event.kind == PointerDeviceKind.mouse ||
        event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;
    if (_hovered != isPointer && mounted) {
      setState(() => _hovered = isPointer);
    }
  }

  void _clearHover() {
    if (_hovered && mounted) {
      setState(() => _hovered = false);
    }
  }

  String? _cachedLabelText;
  TextScaler? _cachedLabelScaler;
  double _cachedLabelWidth = 0.0;

  bool get _deleting => _phase == _NotifSwipePhase.slidingOutToDelete;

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
    if (_phase == _NotifSwipePhase.settling) {
      setState(() {
        _phase = _NotifSwipePhase.idle;
        _rawDrag = 0.0;
        _dragOffset = 0.0;
        _crossedThreshold = false;
      });
    } else if (_phase == _NotifSwipePhase.slidingOutToDelete) {
      _collapseController.reverse(from: 1.0);
    }
  }

  void _onCollapseStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && mounted) {
      widget.onRemove();
    }
  }

  double _applyDragDamping(double raw) {
    final sign = raw < 0 ? -1.0 : 1.0;
    final abs = raw.abs();
    final maxDist = _lastCardWidth * 0.72;
    if (abs <= 130.0) return sign * math.min(abs, maxDist);
    final damped = 130.0 + (abs - 130.0) * 0.45;
    return sign * math.min(damped, maxDist);
  }

  void _handleDragStart(DragStartDetails details) {
    if (_deleting) return;
    _settleController.stop();
    _phase = _NotifSwipePhase.idle;
    _dragging = true;
    _rawDrag = _dragOffset;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!_dragging || _deleting) return;
    _rawDrag += details.primaryDelta ?? 0.0;
    final nextOffset = _applyDragDamping(_rawDrag);
    final nowCrossed = nextOffset.abs() >= _deleteThreshold;
    if (nowCrossed && !_crossedThreshold) {
      _popController.forward(from: 0.0);
    }
    setState(() {
      _dragOffset = nextOffset;
      _crossedThreshold = nowCrossed;
    });
  }

  void _springBack() {
    _phase = _NotifSwipePhase.settling;
    _settleStart = _dragOffset;
    _settleEnd = 0.0;
    _crossedThreshold = false;
    _settleController.duration = const Duration(milliseconds: 220);
    _settleController.forward(from: 0.0);
  }

  void _slideOutAndDelete({bool toRight = false}) {
    if (_deleting) return;
    _phase = _NotifSwipePhase.slidingOutToDelete;
    _settleStart = _dragOffset;
    _settleEnd = toRight ? (_lastCardWidth + 16.0) : -(_lastCardWidth + 16.0);
    _settleController.duration = const Duration(milliseconds: 170);
    _settleController.forward(from: 0.0);
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_dragging || _deleting) return;
    _dragging = false;
    final velocity = details.primaryVelocity ?? 0.0;
    if (_dragOffset <= -_deleteThreshold ||
        (_dragOffset < -52.0 && velocity < -700.0)) {
      _slideOutAndDelete(toRight: false);
    } else if (_dragOffset >= _deleteThreshold ||
        (_dragOffset > 52.0 && velocity > 700.0)) {
      _slideOutAndDelete(toRight: true);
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
    final notification = widget.notification;
    final isUrgent = notification.urgency == 2;

    final swipeRight = _dragOffset > 0;
    final absDrag = _dragOffset.abs();
    final pillW = math.max(0.0, absDrag - _gutter);

    final labelWidth = _measureLabelWidth(widget.deleteLabel, textScaler);
    final neededWidthForLabel = 18.0 + 6.0 + labelWidth + 16.0;

    final emergeT = Curves.easeOutCubic
        .transform(((absDrag - 6.0) / 36.0).clamp(0.0, 1.0));
    final deleteFade =
        _deleting ? (1.0 - _settleController.value).clamp(0.0, 1.0) : 1.0;
    final pillOpacity = emergeT * deleteFade;
    final pillScale = lerpDouble(0.84, 1.0, emergeT)!;
    final pillRadius = math.min(16.0, pillW / 2.0);

    final confirmed = absDrag >= _deleteThreshold;
    final pillBg = confirmed
        ? scheme.error
        : scheme.errorContainer.withValues(alpha: 0.78);
    final pillFg = confirmed ? scheme.onError : scheme.onErrorContainer;

    final iconOpacity = ((pillW - 20.0) / 22.0).clamp(0.0, 1.0);
    final labelT = pillW < neededWidthForLabel
        ? 0.0
        : Curves.easeOutCubic.transform(
            ((pillW - neededWidthForLabel) / 24.0).clamp(0.0, 1.0),
          );

    final cardContent = Material(
      color: MarialShadeColors.notificationCardSurface(scheme),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _deleting ? null : widget.onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NotificationIconAvatar(
                notification: notification,
                size: 36,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.appName.isNotEmpty
                                ? notification.appName
                                : 'System',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isUrgent ? scheme.error : scheme.primary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          widget.timeLabel,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    if (notification.summary.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          notification.summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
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
                            height: 1.35,
                          ),
                        ),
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
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                minimumSize: const Size(0, 32),
                              ),
                              child: Text(
                                a.label,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
            onHorizontalDragStart: _handleDragStart,
            onHorizontalDragUpdate: _handleDragUpdate,
            onHorizontalDragEnd: _handleDragEnd,
            onHorizontalDragCancel: _handleDragCancel,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (pillW > 1.0)
                  Positioned(
                    left: swipeRight ? 0 : null,
                    right: swipeRight ? null : 0,
                    top: 0,
                    bottom: 0,
                    width: pillW,
                    child: Opacity(
                      opacity: pillOpacity,
                      child: Transform.scale(
                        scale: pillScale,
                        alignment: swipeRight
                            ? Alignment.centerLeft
                            : Alignment.centerRight,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(pillRadius),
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
                                              Icons.delete_outline_rounded,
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
                                              widget.deleteLabel,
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
                Transform.translate(
                  offset: Offset(_dragOffset, 0),
                  child: Opacity(
                    opacity: _deleting
                        ? (1.0 - _settleController.value).clamp(0.0, 1.0)
                        : 1.0,
                    child: MouseRegion(
                      onEnter: _updateHover,
                      onHover: _updateHover,
                      onExit: (_) => _clearHover(),
                      child: Stack(
                        children: [
                          cardContent,
                          Positioned(
                            top: 6,
                            right: 6,
                            child: IgnorePointer(
                              ignoring:
                                  !(_hovered && !_dragging && !_deleting && _dragOffset == 0.0),
                              child: AnimatedOpacity(
                                opacity: (_hovered &&
                                        !_dragging &&
                                        !_deleting &&
                                        _dragOffset == 0.0)
                                    ? 1.0
                                    : 0.0,
                                duration: const Duration(milliseconds: 140),
                                curve: Curves.easeOutCubic,
                                child: AnimatedScale(
                                  scale: (_hovered &&
                                          !_dragging &&
                                          !_deleting &&
                                          _dragOffset == 0.0)
                                      ? 1.0
                                      : 0.85,
                                  duration: const Duration(milliseconds: 140),
                                  curve: Curves.easeOutCubic,
                                  child: Material(
                                    color: scheme.errorContainer,
                                    elevation: 2,
                                    shadowColor:
                                        Colors.black.withValues(alpha: 0.28),
                                    borderRadius: BorderRadius.circular(11),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () =>
                                          _slideOutAndDelete(toRight: false),
                                      child: SizedBox(
                                        width: 30,
                                        height: 30,
                                        child: Icon(
                                          Icons.delete_outline_rounded,
                                          size: 16,
                                          color: scheme.onErrorContainer,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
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
