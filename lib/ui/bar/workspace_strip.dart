import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import '../../services/dnd_hover_service.dart';
import '../../services/interaction_preferences.dart';
import '../../services/niri_ipc_service.dart';
import '../../state/workspace_controller.dart';
import '../theme/marial_theme.dart';

class WorkspaceStrip extends StatefulWidget {
  const WorkspaceStrip({
    super.key,
    required this.controller,
    required this.dndService,
    required this.compact,
    required this.onTogglePager,
    this.outputName,
    this.onPreparePager,
  });

  final WorkspaceController controller;
  final DndHoverService dndService;
  final bool compact;
  final VoidCallback onTogglePager;
  final String? outputName;
  final VoidCallback? onPreparePager;

  @override
  State<WorkspaceStrip> createState() => _WorkspaceStripState();
}

class _WorkspaceStripState extends State<WorkspaceStrip> {
  static const int _expandedWindowSize = 5;

  final Map<int, GlobalKey> _pillKeys = {};
  final ScrollController _scrollController = ScrollController();
  int? _hoveredWorkspaceId;
  int? _lastActiveId;
  Timer? _hoverSwitchTimer;

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final dy = event.scrollDelta.dy;
    final dx = event.scrollDelta.dx;
    final primary = dy.abs() >= dx.abs() ? dy : dx;
    final dir =
        MarialInteractionPreferences.instance.config.wheelStepSign(primary);
    if (dir == 0) return;
    widget.controller.stepWorkspace(dir);
  }

  @override
  void initState() {
    super.initState();
    widget.dndService.hover.addListener(_onDndHover);
    widget.controller.addListener(_onWorkspacesChanged);
  }

  @override
  void dispose() {
    widget.dndService.hover.removeListener(_onDndHover);
    widget.controller.removeListener(_onWorkspacesChanged);
    _hoverSwitchTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _onWorkspacesChanged() {
    final items = widget.controller.workspacesForOutput(widget.outputName);
    final active = items.where((w) => w.isFocused || w.isActive).firstOrNull;
    if (active == null || active.id == _lastActiveId) return;
    _lastActiveId = active.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _pillKeys[active.id]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.5,
          duration: MarialTheme.shortMotion,
          curve: MarialTheme.motionCurve,
        );
      }
    });
  }

  void _onDndHover() {
    final event = widget.dndService.hover.value;
    if (event == null || event.viewId != 0) {
      _clearHover();
      return;
    }

    int? hitId;
    final pos = Offset(event.x, event.y);
    for (final ws in widget.controller.workspacesForOutput(widget.outputName)) {
      final key = _pillKeys[ws.id];
      final box = key?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final topLeft = box.localToGlobal(Offset.zero);
      final rect = topLeft & box.size;
      if (rect.contains(pos)) {
        hitId = ws.id;
        break;
      }
    }

    if (hitId == _hoveredWorkspaceId) return;
    _hoverSwitchTimer?.cancel();
    setState(() => _hoveredWorkspaceId = hitId);

    if (hitId != null) {
      final target = widget.controller
          .workspacesForOutput(widget.outputName)
          .where((w) => w.id == hitId)
          .firstOrNull;
      if (target != null && !(target.isFocused || target.isActive)) {
        _hoverSwitchTimer = Timer(const Duration(milliseconds: 350), () {
          if (_hoveredWorkspaceId == target.id) {
            widget.controller.focus(target);
          }
        });
      }
    }
  }

  void _clearHover() {
    _hoverSwitchTimer?.cancel();
    if (_hoveredWorkspaceId != null && mounted) {
      setState(() => _hoveredWorkspaceId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final items = widget.controller.workspacesForOutput(widget.outputName);
        final activeIds = items.map((w) => w.id).toSet();
        _pillKeys.removeWhere((id, _) => !activeIds.contains(id));

        final activeIndex = items.indexWhere((w) => w.isFocused || w.isActive);
        final focusIdx = activeIndex >= 0 ? activeIndex : 0;
        final (winStart, winEnd) = _expandedWindow(items.length, focusIdx);
        final outW = widget.controller.outputSize.width;
        final maxPillsWidth = (outW * 0.42).clamp(220.0, 520.0);

        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerSignal: _onPointerSignal,
          child: SizedBox(
            height: double.infinity,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxPillsWidth),
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    scrollDirection: Axis.horizontal,
                    physics: const ClampingScrollPhysics(),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        for (var i = 0; i < items.length; i++) ...[
                          if (i > 0)
                            SizedBox(
                              width: _gapBetween(
                                winStart,
                                winEnd,
                                i - 1,
                                i,
                              ),
                            ),
                          _WorkspacePill(
                            key: _pillKeys.putIfAbsent(
                              items[i].id,
                              GlobalKey.new,
                            ),
                            workspace: items[i],
                            compact: widget.compact,
                            collapsed: i < winStart || i > winEnd,
                            dndHovered: _hoveredWorkspaceId == items[i].id,
                            onTap: () => widget.controller.focus(items[i]),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.compact ? 4.0 : 4.5,
                  ),
                  child: Container(
                    width: 1,
                    height: widget.compact ? 14 : 16,
                    color: MarialShadeColors.panelBorder(scheme),
                  ),
                ),
                _PagerToggleButton(
                  isOpen: widget.controller.isPagerOpenOn(widget.outputName),
                  compact: widget.compact,
                  scheme: scheme,
                  onTap: widget.onTogglePager,
                  onPrepare: widget.onPreparePager,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  (int, int) _expandedWindow(int total, int focusIdx) {
    if (total <= _expandedWindowSize) return (0, total - 1);
    final half = _expandedWindowSize ~/ 2;
    final start = (focusIdx - half).clamp(0, total - _expandedWindowSize);
    return (start, start + _expandedWindowSize - 1);
  }

  double _gapBetween(int winStart, int winEnd, int prevIdx, int nextIdx) {
    final prevCollapsed = prevIdx < winStart || prevIdx > winEnd;
    final nextCollapsed = nextIdx < winStart || nextIdx > winEnd;
    if (prevCollapsed && nextCollapsed) {
      return 3.0;
    }
    return widget.compact ? 4.0 : 5.0;
  }
}

class _PagerToggleButton extends StatelessWidget {
  const _PagerToggleButton({
    required this.isOpen,
    required this.compact,
    required this.scheme,
    required this.onTap,
    this.onPrepare,
  });

  final bool isOpen;
  final bool compact;
  final ColorScheme scheme;
  final VoidCallback onTap;
  final VoidCallback? onPrepare;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 28.0 : 32.0;
    final hitHeight = compact ? 36.0 : 42.0;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => onPrepare?.call(),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: compact ? 32.0 : size,
            height: hitHeight,
            child: Center(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(size / 2),
                  child: AnimatedContainer(
                    duration: MarialTheme.shortMotion,
                    curve: MarialTheme.motionCurve,
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color:
                          isOpen ? scheme.primaryContainer : Colors.transparent,
                      borderRadius: BorderRadius.circular(size / 2),
                    ),
                    child: AnimatedRotation(
                      turns: isOpen ? 0.5 : 0.0,
                      duration: MarialTheme.shortMotion,
                      curve: MarialTheme.motionCurve,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: compact ? 18 : 19,
                        color: isOpen
                            ? scheme.onPrimaryContainer
                            : scheme.onSurfaceVariant,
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
  }
}

class _WorkspacePill extends StatelessWidget {
  const _WorkspacePill({
    super.key,
    required this.workspace,
    required this.compact,
    required this.collapsed,
    required this.dndHovered,
    required this.onTap,
  });

  final WorkspaceInfo workspace;
  final bool compact;
  final bool collapsed;
  final bool dndHovered;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = workspace.isFocused || workspace.isActive;

    final Color bgColor;
    final Color fgColor;
    if (workspace.isUrgent) {
      bgColor = scheme.errorContainer;
      fgColor = scheme.onErrorContainer;
    } else if (active) {
      bgColor = scheme.primaryContainer;
      fgColor = scheme.onPrimaryContainer;
    } else if (dndHovered) {
      bgColor = scheme.primaryContainer.withValues(alpha: 0.8);
      fgColor = scheme.onPrimaryContainer;
    } else if (workspace.hasWindow) {
      bgColor = collapsed
          ? scheme.onSurfaceVariant.withValues(alpha: 0.55)
          : MarialShadeColors.surfaceEffect2(scheme);
      fgColor = scheme.onSurface;
    } else {
      bgColor = collapsed
          ? scheme.onSurfaceVariant.withValues(alpha: 0.25)
          : MarialShadeColors.surfaceEffect3(scheme);
      fgColor = scheme.onSurfaceVariant.withValues(alpha: 0.72);
    }

    final textStyle = TextStyle(
      color: fgColor,
      fontSize: compact ? 12 : 12.5,
      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
      height: 1.0,
    );

    final double height;
    final double width;
    final double hPad = compact ? 7.0 : 8.0;
    if (collapsed && !active) {
      height = compact ? 16.0 : 20.0;
      width = compact ? 6.0 : 7.0;
    } else {
      height = compact ? 28.0 : 32.0;
      final minW = active ? (compact ? 40.0 : 48.0) : (compact ? 28.0 : 32.0);
      final maxW = active ? (compact ? 104.0 : 120.0) : (compact ? 68.0 : 84.0);
      final painter = TextPainter(
        text: TextSpan(text: workspace.label, style: textStyle),
        maxLines: 1,
        textDirection: TextDirection.ltr,
      )..layout();
      width = (painter.width.ceilToDouble() + hPad * 2).clamp(minW, maxW);
    }

    final hitHeight = compact ? 36.0 : 42.0;
    final visualPill = AnimatedContainer(
      duration: MarialTheme.mediumMotion,
      curve: MarialTheme.motionCurve,
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(height / 2),
        border: dndHovered
            ? Border.all(color: scheme.primary, width: 2)
            : null,
      ),
      child: collapsed && !active
          ? const SizedBox.expand()
          : Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad - 2),
              child: Center(
                child: Text(
                  workspace.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: textStyle,
                ),
              ),
            ),
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: hitHeight,
          child: Center(
            widthFactor: 1.0,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(height / 2),
                child: visualPill,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
