import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scroll_animator/scroll_animator.dart';
import '../../l10n/l10n.dart';
import '../../services/interaction_preferences.dart';
import '../../services/niri_ipc_service.dart';
import '../../state/workspace_controller.dart';
import '../theme/marial_theme.dart';
import '../widgets/horizontal_scroll_frame.dart';
import '../widgets/marial_interaction.dart';
import '../widgets/marial_popover_shell.dart';

class WorkspacePagerPanel extends StatefulWidget {
  const WorkspacePagerPanel({
    super.key,
    required this.controller,
  });

  final WorkspaceController controller;

  @override
  State<WorkspacePagerPanel> createState() => _WorkspacePagerPanelState();
}

class _WorkspacePagerPanelState extends State<WorkspacePagerPanel> {
  final AnimatedScrollController _wsScrollController = AnimatedScrollController(
    animationFactory: const ChromiumImpulse(),
  );
  final GlobalKey _wsStackKey = GlobalKey();
  PointerEvent? _lastInnerConsumedWheel;
  Duration? _lastInnerConsumedWheelStamp;
  double? _targetWsOffset;
  int? _lastFocusedWsId;
  int? _draggingWsId;
  List<int>? _dragOrderIds;

  static const double _wsCardGap = 10.0;

  void _beginWorkspaceDrag(int wsId) {
    setState(() {
      _draggingWsId = wsId;
      _dragOrderIds = widget.controller.pagerWorkspaces.map((w) => w.id).toList();
    });
  }

  void _updateWorkspaceDrag(
    int draggedId,
    Offset globalPos,
    double cardW,
    double stride,
  ) {
    final stackBox =
        _wsStackKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null || !stackBox.hasSize) return;
    final order = _dragOrderIds != null
        ? List<int>.from(_dragOrderIds!)
        : widget.controller.pagerWorkspaces.map((w) => w.id).toList();
    final curIdx = order.indexOf(draggedId);
    if (curIdx < 0) return;

    final localX = stackBox.globalToLocal(globalPos).dx;
    int newIdx = curIdx;
    if (localX >= (curIdx + 1) * stride + cardW / 2) {
      newIdx =
          ((localX - cardW / 2) / stride).floor().clamp(0, order.length - 1);
    } else if (localX <= (curIdx - 1) * stride + cardW / 2) {
      newIdx =
          ((localX - cardW / 2) / stride).ceil().clamp(0, order.length - 1);
    }
    if (newIdx == curIdx) return;

    order.removeAt(curIdx);
    order.insert(newIdx, draggedId);
    setState(() {
      _dragOrderIds = order;
    });
  }

  void _endWorkspaceDrag(int draggedId) {
    final order = _dragOrderIds;
    final workspaces = widget.controller.pagerWorkspaces;
    int? targetNiriIdx;
    if (order != null) {
      final origPos = workspaces.indexWhere((w) => w.id == draggedId);
      final newPos = order.indexOf(draggedId);
      if (origPos >= 0 &&
          newPos >= 0 &&
          origPos != newPos &&
          newPos < workspaces.length) {
        targetNiriIdx = workspaces[newPos].idx;
      }
    }
    setState(() {
      _draggingWsId = null;
      _dragOrderIds = null;
    });
    if (targetNiriIdx != null) {
      widget.controller.moveWorkspaceToIndex(draggedId, targetNiriIdx);
    }
  }

  List<WorkspaceInfo> _displayWorkspaces(List<WorkspaceInfo> source) {
    final order = _dragOrderIds;
    if (order == null || _draggingWsId == null) return source;
    final byId = {for (final w in source) w.id: w};
    final result = <WorkspaceInfo>[];
    for (final id in order) {
      final ws = byId.remove(id);
      if (ws != null) result.add(ws);
    }
    result.addAll(byId.values);
    return result;
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _scrollFocusedWorkspaceIntoView(false));
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _wsScrollController.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _scrollFocusedWorkspaceIntoView(true));
  }

  double _estimatedCardStride() {
    final out = widget.controller.outputSize;
    const innerH = 110.0;
    return innerH * out.aspectRatio + 16.0 + _wsCardGap;
  }

  void _scrollFocusedWorkspaceIntoView(bool animate) {
    if (!mounted || !_wsScrollController.hasClients) return;
    final workspaces = widget.controller.pagerWorkspaces;
    final idx = workspaces.indexWhere((w) => w.isFocused || w.isActive);
    if (idx < 0) return;
    final wsId = workspaces[idx].id;
    if (animate && wsId == _lastFocusedWsId) return;
    _lastFocusedWsId = wsId;

    final stride = _estimatedCardStride();
    final cardStart = idx * stride;
    final cardEnd = cardStart + stride - _wsCardGap;
    final current = _wsScrollController.offset;
    final viewportW = _wsScrollController.position.viewportDimension;
    final maxExtent = _wsScrollController.position.maxScrollExtent;

    double desired = current;
    if (cardEnd > current + viewportW) {
      desired = cardEnd - viewportW;
    } else if (cardStart < current) {
      desired = cardStart;
    }
    final clamped = desired.clamp(0.0, maxExtent);
    if ((clamped - current).abs() < 1) return;

    _targetWsOffset = clamped;
    if (animate) {
      _wsScrollController.animateTo(
        clamped,
        duration: MarialTheme.shortMotion,
        curve: MarialTheme.motionCurve,
      );
    } else {
      _wsScrollController.jumpTo(clamped);
    }
  }

  void _onPanelWheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_wsScrollController.hasClients) return;
    final rootEvent = event.original ?? event;
    if (identical(rootEvent, _lastInnerConsumedWheel) ||
        event.timeStamp == _lastInnerConsumedWheelStamp) {
      return;
    }
    final maxExtent = _wsScrollController.position.maxScrollExtent;
    if (maxExtent <= 0) return;

    final delta = event.scrollDelta.dy.abs() >= event.scrollDelta.dx.abs()
        ? event.scrollDelta.dy
        : event.scrollDelta.dx;
    final dir =
        MarialInteractionPreferences.instance.config.wheelStepSign(delta);
    if (dir == 0) return;

    final stride = _estimatedCardStride();
    final base = _targetWsOffset ?? _wsScrollController.offset;
    final currentIdx = (base / stride).round();
    final nextIdx = (currentIdx + dir)
        .clamp(0, math.max(0, widget.controller.pagerWorkspaces.length - 1));
    final target = (nextIdx * stride).clamp(0.0, maxExtent);
    if ((target - base).abs() < 1) return;

    _targetWsOffset = target;
    _wsScrollController.animateTo(target);
  }

  KeyEventResult _onPanelKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowUp) {
      widget.controller.stepWorkspace(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowDown) {
      widget.controller.stepWorkspace(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      widget.controller.closePager();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MarialPopoverShell(
      controller: widget.controller.pagerPopover,
      borderRadius: 20,
      blurBackgroundColor: MarialShadeColors.shadePanel(theme.colorScheme),
      onApplyBlur: () => widget.controller.pagerPopover.setBlurRegionAsync(
        width: widget.controller.pagerPopover.contentWidth,
        height: widget.controller.pagerPopover.contentHeight,
        radius: 20,
      ),
      child: Focus(
        autofocus: true,
        onKeyEvent: _onPanelKeyEvent,
        child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerSignal: _onPanelWheel,
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final workspaces = _displayWorkspaces(widget.controller.pagerWorkspaces);

            return HorizontalScrollFrame(
              controller: _wsScrollController,
              borderRadius: 12,
              trackHeight: 3,
              trackBottomOffset: -6.5,
              trackHorizontalInset: 2,
              child: NotificationListener<ScrollEndNotification>(
                onNotification: (_) {
                  if (_wsScrollController.hasClients) {
                    _targetWsOffset = _wsScrollController.offset;
                  }
                  return false;
                },
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final cardH = constraints.maxHeight;
                    const headerReserve = 22.0;
                    const cardPadding = 6.0;
                    final previewH = math.max(
                      40.0,
                      cardH - cardPadding * 2 - headerReserve,
                    );
                    final previewW =
                        previewH * widget.controller.outputSize.aspectRatio;
                    final cardW = previewW + cardPadding * 2 + 4;
                    final stride = cardW + _wsCardGap;
                    final totalW = workspaces.isEmpty
                        ? 0.0
                        : workspaces.length * cardW +
                            (workspaces.length - 1) * _wsCardGap;

                    return SingleChildScrollView(
                      controller: _wsScrollController,
                      scrollDirection: Axis.horizontal,
                      physics: const ClampingScrollPhysics(),
                      child: SizedBox(
                        width: math.max(totalW, constraints.maxWidth),
                        height: cardH,
                        child: Stack(
                          key: _wsStackKey,
                          clipBehavior: Clip.none,
                          children: [
                            for (var index = 0;
                                index < workspaces.length;
                                index++)
                              AnimatedPositioned(
                                key: ValueKey('ws-pos-${workspaces[index].id}'),
                                duration: const Duration(milliseconds: 200),
                                curve: MarialTheme.motionCurve,
                                left: index * stride,
                                top: 0,
                                width: cardW,
                                height: cardH,
                                child: RepaintBoundary(
                                  child: _WorkspaceMiniCard(
                                    key: ValueKey(
                                      'ws-card-${workspaces[index].id}',
                                    ),
                                    workspace: workspaces[index],
                                    windows: widget.controller
                                        .windowsForWorkspace(workspaces[index].id),
                                    viewStartX: widget.controller
                                        .workspaceViewStartX(workspaces[index].id),
                                    outputSize: widget.controller.outputSize,
                                    cardWidth: cardW,
                                    cardHeight: cardH,
                                    isBeingDragged:
                                        _draggingWsId == workspaces[index].id,
                                    onDragStarted: () => _beginWorkspaceDrag(
                                      workspaces[index].id,
                                    ),
                                    onDragUpdate: (pos) => _updateWorkspaceDrag(
                                      workspaces[index].id,
                                      pos,
                                      cardW,
                                      stride,
                                    ),
                                    onDragEnded: () => _endWorkspaceDrag(
                                      workspaces[index].id,
                                    ),
                                    onSelectWorkspace: () => widget.controller
                                        .focus(workspaces[index]),
                                    onSelectWindow: (win) =>
                                        widget.controller.focusWindow(win.id),
                                    onDropWindow: (win) => widget.controller
                                        .moveWindowToWorkspace(
                                      win.id,
                                      workspaces[index].id,
                                    ),
                                    onInnerWheelConsumed: (e) {
                                      _lastInnerConsumedWheel = e.original ?? e;
                                      _lastInnerConsumedWheelStamp = e.timeStamp;
                                    },
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
        ),
      ),
    );
  }
}

class _WorkspaceMiniCard extends StatefulWidget {
  const _WorkspaceMiniCard({
    super.key,
    required this.workspace,
    required this.windows,
    required this.viewStartX,
    required this.outputSize,
    required this.cardWidth,
    required this.cardHeight,
    required this.isBeingDragged,
    required this.onDragStarted,
    required this.onDragUpdate,
    required this.onDragEnded,
    required this.onSelectWorkspace,
    required this.onSelectWindow,
    required this.onDropWindow,
    required this.onInnerWheelConsumed,
  });

  final WorkspaceInfo workspace;
  final List<NiriWindowInfo> windows;
  final double viewStartX;
  final OutputLogicalSize outputSize;
  final double cardWidth;
  final double cardHeight;
  final bool isBeingDragged;
  final VoidCallback onDragStarted;
  final ValueChanged<Offset> onDragUpdate;
  final VoidCallback onDragEnded;
  final VoidCallback onSelectWorkspace;
  final ValueChanged<NiriWindowInfo> onSelectWindow;
  final ValueChanged<NiriWindowInfo> onDropWindow;
  final ValueChanged<PointerSignalEvent> onInnerWheelConsumed;

  @override
  State<_WorkspaceMiniCard> createState() => _WorkspaceMiniCardState();
}

class _WorkspaceMiniCardState extends State<_WorkspaceMiniCard> {
  // The entire workspace header bar is the drag region for reordering
  // workspaces, so dragging a window tile inside the preview never conflicts.
  bool _touchOrStylusMode = true;

  void _setTouchOrStylusMode(bool value) {
    if (_touchOrStylusMode != value && mounted) {
      setState(() => _touchOrStylusMode = value);
    }
  }

  Widget _buildHeaderContent(ColorScheme scheme, bool active) {
    return Container(
      width: double.infinity,
      color: Colors.transparent,
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Flexible(
            child: Text(
              widget.workspace.label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: active ? scheme.primary : scheme.onSurfaceVariant,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (widget.windows.isEmpty) ...[
            const SizedBox(width: 6),
            Text(
              AppLocalizations.of(context).pagerEmptyWorkspace,
              style: TextStyle(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.65),
                fontSize: 10,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPreviewContent(
    List<NiriWindowInfo> tiled,
    List<NiriWindowInfo> floating,
    double previewW,
    double previewH,
    double outW,
    double outH,
    double scale,
  ) {
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        _ProportionalTiledStrip(
          windows: tiled,
          viewStartX: widget.viewStartX,
          outW: outW,
          outH: outH,
          scale: scale,
          onSelectWindow: widget.onSelectWindow,
          onWheelConsumed: widget.onInnerWheelConsumed,
        ),
        for (final win in floating)
          _FloatingMiniWindow(
            window: win,
            outW: outW,
            outH: outH,
            scale: scale,
            boxSize: Size(previewW, previewH),
            onSelect: () => widget.onSelectWindow(win),
          ),
      ],
    );
  }

  Widget _buildWorkspaceDragFeedback(
    ColorScheme scheme,
    bool active,
    List<NiriWindowInfo> tiled,
    List<NiriWindowInfo> floating,
  ) {
    const headerReserve = 22.0;
    const cardPadding = 6.0;
    final previewH = math.max(
      40.0,
      widget.cardHeight - cardPadding * 2 - headerReserve,
    );
    final previewW = previewH * widget.outputSize.aspectRatio;
    final outW = widget.outputSize.width > 0 ? widget.outputSize.width : 1920.0;
    final outH =
        widget.outputSize.height > 0 ? widget.outputSize.height : 1200.0;
    final scale = previewH / outH;

    return IgnorePointer(
      child: Material(
        color: Colors.transparent,
        child: Transform.scale(
          scale: 1.03,
          child: Container(
            width: widget.cardWidth,
            height: widget.cardHeight,
            decoration: BoxDecoration(
              color: active
                  ? Color.alphaBlend(
                      MarialShadeColors.surfaceEffect0(scheme),
                      scheme.surfaceContainerHigh,
                    )
                  : scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: scheme.primary.withValues(alpha: 0.85),
                width: 1.5,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(cardPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeaderContent(scheme, active),
                  Expanded(
                    child: _buildPreviewContent(
                      tiled,
                      floating,
                      previewW,
                      previewH,
                      outW,
                      outH,
                      scale,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = widget.workspace.isFocused || widget.workspace.isActive;
    final tiled = widget.windows.where((w) => !w.isFloating).toList();
    final floating = widget.windows.where((w) => w.isFloating).toList();

    return DragTarget<NiriWindowInfo>(
      onWillAcceptWithDetails: (details) =>
          details.data.workspaceId != widget.workspace.id,
      onAcceptWithDetails: (details) => widget.onDropWindow(details.data),
      builder: (context, winCandidates, _) {
        final isWindowDropHover = winCandidates.isNotEmpty;
        final headerContent = _buildHeaderContent(scheme, active);
        final feedback =
            _buildWorkspaceDragFeedback(scheme, active, tiled, floating);

        Offset cardAnchorStrategy(
          Draggable<Object> draggable,
          BuildContext context,
          Offset position,
        ) {
          return childDragAnchorStrategy(draggable, context, position) +
              const Offset(6, 6);
        }

        final headerDraggable = MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: Listener(
            onPointerHover: (e) =>
                _setTouchOrStylusMode(isMarialTouchOrStylus(e.kind)),
            onPointerDown: (e) {
              if (isMarialTouchOrStylus(e.kind)) {
                _setTouchOrStylusMode(true);
              }
            },
            child: _touchOrStylusMode
                ? LongPressDraggable<WorkspaceInfo>(
                    data: widget.workspace,
                    delay: const Duration(milliseconds: 280),
                    dragAnchorStrategy: cardAnchorStrategy,
                    onDragStarted: widget.onDragStarted,
                    onDragUpdate: (d) => widget.onDragUpdate(d.globalPosition),
                    onDragEnd: (_) => widget.onDragEnded(),
                    feedback: feedback,
                    childWhenDragging:
                        Opacity(opacity: 0.0, child: headerContent),
                    child: headerContent,
                  )
                : Draggable<WorkspaceInfo>(
                    data: widget.workspace,
                    dragAnchorStrategy: cardAnchorStrategy,
                    onDragStarted: widget.onDragStarted,
                    onDragUpdate: (d) => widget.onDragUpdate(d.globalPosition),
                    onDragEnd: (_) => widget.onDragEnded(),
                    feedback: feedback,
                    childWhenDragging:
                        Opacity(opacity: 0.0, child: headerContent),
                    child: headerContent,
                  ),
          ),
        );

        return Opacity(
          opacity: widget.isBeingDragged ? 0.0 : 1.0,
          child: AnimatedContainer(
            duration: MarialTheme.shortMotion,
            curve: MarialTheme.motionCurve,
            decoration: BoxDecoration(
              color: isWindowDropHover
                  ? scheme.primaryContainer.withValues(alpha: 0.75)
                  : (active
                      ? MarialShadeColors.surfaceEffect0(scheme)
                      : MarialShadeColors.surfaceEffect1(scheme)),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isWindowDropHover
                    ? scheme.primary
                    : (active
                        ? scheme.primary.withValues(alpha: 0.8)
                        : MarialShadeColors.panelBorder(scheme)),
                width: isWindowDropHover ? 2 : (active ? 1.5 : 1),
              ),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: widget.onSelectWorkspace,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: LayoutBuilder(
                    builder: (context, cardConstraints) {
                      const headerReserve = 22.0;
                      final previewW = math.max(40.0, cardConstraints.maxWidth);
                      final previewH = math.max(
                        40.0,
                        cardConstraints.maxHeight - headerReserve,
                      );
                      final outW = widget.outputSize.width > 0
                          ? widget.outputSize.width
                          : 1920.0;
                      final outH = widget.outputSize.height > 0
                          ? widget.outputSize.height
                          : 1200.0;
                      final scale = previewW / outW;

                      return SizedBox(
                        width: previewW,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            headerDraggable,
                            Expanded(
                              child: _buildPreviewContent(
                                tiled,
                                floating,
                                previewW,
                                previewH,
                                outW,
                                outH,
                                scale,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ProportionalTiledStrip extends StatefulWidget {
  const _ProportionalTiledStrip({
    required this.windows,
    required this.viewStartX,
    required this.outW,
    required this.outH,
    required this.scale,
    required this.onSelectWindow,
    required this.onWheelConsumed,
  });

  final List<NiriWindowInfo> windows;
  final double viewStartX;
  final double outW;
  final double outH;
  final double scale;
  final ValueChanged<NiriWindowInfo> onSelectWindow;
  final ValueChanged<PointerSignalEvent> onWheelConsumed;

  @override
  State<_ProportionalTiledStrip> createState() =>
      _ProportionalTiledStripState();
}

class _ColMetric {
  const _ColMetric(this.colKey, this.windows, this.startX, this.width);
  final int colKey;
  final List<NiriWindowInfo> windows;
  final double startX;
  final double width;
}

class _ProportionalTiledStripState extends State<_ProportionalTiledStrip> {
  final AnimatedScrollController _scrollController = AnimatedScrollController(
    animationFactory: const ChromiumImpulse(),
  );
  double? _lastSyncedViewStartX;
  double? _targetScrollOffset;

  double get _colGap => 16.0 * widget.scale;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncToViewport(false));
  }

  @override
  void didUpdateWidget(covariant _ProportionalTiledStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncToViewport(true));
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<_ColMetric> _computeColMetrics() {
    if (widget.windows.isEmpty) return const [];
    final byCol = <int, List<NiriWindowInfo>>{};
    for (final w in widget.windows) {
      byCol.putIfAbsent(w.col, () => []).add(w);
    }
    final sortedCols = byCol.keys.toList()..sort();

    final colLogicalW = <int, double>{};
    for (final colKey in sortedCols) {
      colLogicalW[colKey] = byCol[colKey]!.fold<double>(
        0,
        (prev, w) =>
            math.max(prev, w.tileWidth > 0 ? w.tileWidth : widget.outW * 0.5),
      );
    }
    final firstFull = colLogicalW[sortedCols.first]! >= widget.outW - 4;

    final metrics = <_ColMetric>[];
    var x = firstFull ? 0.0 : _colGap;
    for (var c = 0; c < sortedCols.length; c++) {
      final colKey = sortedCols[c];
      final colWindows = byCol[colKey]!;
      final w = (colLogicalW[colKey]! * widget.scale).clamp(16.0, double.infinity);
      metrics.add(_ColMetric(colKey, colWindows, x, w));
      x += w + _colGap;
    }
    return metrics;
  }

  void _syncToViewport(bool animate) {
    if (!mounted || !_scrollController.hasClients) return;
    if (animate &&
        _lastSyncedViewStartX != null &&
        (widget.viewStartX - _lastSyncedViewStartX!).abs() < 1) {
      return;
    }
    _lastSyncedViewStartX = widget.viewStartX;

    final maxExtent = _scrollController.position.maxScrollExtent;
    final clamped = (widget.viewStartX * widget.scale).clamp(0.0, maxExtent);
    if ((_scrollController.offset - clamped).abs() < 1) return;

    _targetScrollOffset = clamped;
    if (animate) {
      _scrollController.animateTo(
        clamped,
        duration: MarialTheme.shortMotion,
        curve: MarialTheme.motionCurve,
      );
    } else {
      _scrollController.jumpTo(clamped);
    }
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    // Always own wheel events inside a workspace preview area so hovering
    // inside any workspace never accidentally scrolls the outer workspace list.
    widget.onWheelConsumed(event);
    if (!_scrollController.hasClients) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    if (maxExtent <= 0) return;

    final delta = event.scrollDelta.dy.abs() >= event.scrollDelta.dx.abs()
        ? event.scrollDelta.dy
        : event.scrollDelta.dx;
    final dir =
        MarialInteractionPreferences.instance.config.wheelStepSign(delta);
    if (dir == 0) return;

    final cols = _computeColMetrics();
    if (cols.length <= 1) return;

    final baseOffset = _targetScrollOffset ?? _scrollController.offset;

    var currentIdx = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < cols.length; i++) {
      final d = (cols[i].startX - baseOffset).abs();
      if (d < bestDist) {
        bestDist = d;
        currentIdx = i;
      }
    }

    final nextIdx = (currentIdx + dir).clamp(0, cols.length - 1);
    final target = cols[nextIdx].startX.clamp(0.0, maxExtent);
    if ((target - baseOffset).abs() < 1) return;

    _targetScrollOffset = target;
    _scrollController.animateTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final cols = _computeColMetrics();
    final firstFull = cols.isNotEmpty &&
        cols.first.windows.any((w) => w.tileWidth >= widget.outW - 4);
    final lastFull = cols.isNotEmpty &&
        cols.last.windows.any((w) => w.tileWidth >= widget.outW - 4);

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerSignal: _onPointerSignal,
      child: cols.isEmpty
          ? const SizedBox.expand()
          : HorizontalScrollFrame(
              controller: _scrollController,
              borderRadius: 0,
              trackHeight: 2,
              trackBottomOffset: 2,
              trackHorizontalInset: 2,
              child: NotificationListener<ScrollEndNotification>(
                onNotification: (_) {
                  if (_scrollController.hasClients) {
                    _targetScrollOffset = _scrollController.offset;
                  }
                  return false;
                },
                child: SingleChildScrollView(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const ClampingScrollPhysics(),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!firstFull) SizedBox(width: _colGap),
                      for (var c = 0; c < cols.length; c++) ...[
                        if (c > 0) SizedBox(width: _colGap),
                        _buildColumn(cols[c].windows, cols[c].width),
                      ],
                      if (!lastFull) SizedBox(width: _colGap),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildColumn(List<NiriWindowInfo> colWindows, double colWidth) {
    final sorted = [...colWindows]..sort((a, b) => a.row.compareTo(b.row));

    return SizedBox(
      width: colWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sorted.length; i++) ...[
            if (i > 0) SizedBox(height: _colGap),
            Expanded(
              flex: ((sorted[i].tileHeight > 0
                          ? sorted[i].tileHeight
                          : widget.outH / sorted.length) *
                      100 /
                      widget.outH)
                  .round()
                  .clamp(20, 100),
              child: _DraggableMiniTile(
                window: sorted[i],
                floating: false,
                onTap: () => widget.onSelectWindow(sorted[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FloatingMiniWindow extends StatelessWidget {
  const _FloatingMiniWindow({
    required this.window,
    required this.outW,
    required this.outH,
    required this.scale,
    required this.boxSize,
    required this.onSelect,
  });

  final NiriWindowInfo window;
  final double outW;
  final double outH;
  final double scale;
  final Size boxSize;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final w = ((window.tileWidth > 0 ? window.tileWidth : outW * 0.45) * scale)
        .clamp(38.0, boxSize.width)
        .toDouble();
    final h = ((window.tileHeight > 0 ? window.tileHeight : outH * 0.45) * scale)
        .clamp(24.0, boxSize.height)
        .toDouble();
    final left = ((window.posX ?? (outW - window.tileWidth) / 2) * scale)
        .clamp(0.0, math.max(0.0, boxSize.width - w))
        .toDouble();
    final top = ((window.posY ?? (outH - window.tileHeight) / 2) * scale)
        .clamp(0.0, math.max(0.0, boxSize.height - h))
        .toDouble();

    return Positioned(
      left: left,
      top: top,
      width: w,
      height: h,
      child: _DraggableMiniTile(
        window: window,
        floating: true,
        onTap: onSelect,
      ),
    );
  }
}

class _DraggableMiniTile extends StatefulWidget {
  const _DraggableMiniTile({
    required this.window,
    required this.floating,
    required this.onTap,
  });

  final NiriWindowInfo window;
  final bool floating;
  final VoidCallback onTap;

  @override
  State<_DraggableMiniTile> createState() => _DraggableMiniTileState();
}

class _DraggableMiniTileState extends State<_DraggableMiniTile> {
  // Default to touch/stylus mode (horizontal swipe pans strip, vertical swipe
  // or long-press drags window). Moving a mouse/trackpad over the tile
  // switches to immediate any-direction drag before the click happens.
  bool _touchOrStylusMode = true;
  bool _hovered = false;

  void _setTouchOrStylusMode(bool value) {
    if (_touchOrStylusMode != value && mounted) {
      setState(() => _touchOrStylusMode = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final staticTile = _TileVisual(
      label: widget.window.shortLabel,
      focused: widget.window.isFocused,
      floating: widget.floating,
      hovered: false,
      scheme: scheme,
    );

    final fadingChild = Opacity(opacity: 0.3, child: staticTile);

    final tapChild = _TileVisual(
      label: widget.window.shortLabel,
      focused: widget.window.isFocused,
      floating: widget.floating,
      hovered: _hovered,
      scheme: scheme,
      onTap: widget.onTap,
      onHover: (v) {
        if (_hovered != v && mounted) {
          setState(() => _hovered = v);
        }
      },
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final fbW = constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : 80.0;
        final fbH = constraints.maxHeight.isFinite && constraints.maxHeight > 0
            ? constraints.maxHeight
            : 44.0;
        final anchor = Offset(fbW / 2, fbH / 2);

        final feedbackWidget = Material(
          color: Colors.transparent,
          child: SizedBox(
            width: fbW,
            height: fbH,
            child: Opacity(opacity: 0.92, child: staticTile),
          ),
        );

        final Widget draggable = _touchOrStylusMode
            ? Draggable<NiriWindowInfo>(
                data: widget.window,
                affinity: Axis.vertical,
                dragAnchorStrategy: (_, _, _) => anchor,
                feedback: feedbackWidget,
                childWhenDragging: fadingChild,
                child: LongPressDraggable<NiriWindowInfo>(
                  data: widget.window,
                  delay: const Duration(milliseconds: 280),
                  dragAnchorStrategy: (_, _, _) => anchor,
                  feedback: feedbackWidget,
                  childWhenDragging: fadingChild,
                  child: tapChild,
                ),
              )
            : Draggable<NiriWindowInfo>(
                data: widget.window,
                dragAnchorStrategy: (_, _, _) => anchor,
                feedback: feedbackWidget,
                childWhenDragging: fadingChild,
                child: tapChild,
              );

        return Listener(
          onPointerHover: (e) =>
              _setTouchOrStylusMode(isMarialTouchOrStylus(e.kind)),
          onPointerDown: (e) {
            if (isMarialTouchOrStylus(e.kind)) {
              _setTouchOrStylusMode(true);
            }
          },
          child: draggable,
        );
      },
    );
  }
}

class _TileVisual extends StatelessWidget {
  const _TileVisual({
    required this.label,
    required this.focused,
    required this.floating,
    required this.hovered,
    required this.scheme,
    this.onTap,
    this.onHover,
  });

  final String label;
  final bool focused;
  final bool floating;
  final bool hovered;
  final ColorScheme scheme;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onHover;

  @override
  Widget build(BuildContext context) {
    final bg = focused
        ? scheme.primaryContainer
        : (floating
            ? scheme.secondaryContainer
            : MarialShadeColors.surfaceEffect2(scheme));
    final fg = focused
        ? scheme.onPrimaryContainer
        : (floating ? scheme.onSecondaryContainer : scheme.onSurface);
    final borderColor = hovered
        ? scheme.primary
        : (focused
            ? scheme.primary.withValues(alpha: 0.85)
            : (floating
                ? scheme.primary.withValues(alpha: 0.45)
                : MarialShadeColors.panelBorder(scheme)));

    final inner = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: fg,
            fontSize: 10,
            fontWeight: focused || hovered ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );

    return Material(
      color: bg,
      elevation: floating ? 2 : 0,
      shadowColor: const Color(0x55000000),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(
          color: borderColor,
          width: focused || floating || hovered ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              onHover: onHover,
              hoverColor: scheme.onSurface.withValues(alpha: 0.12),
              child: inner,
            )
          : inner,
    );
  }
}
