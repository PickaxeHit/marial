import 'package:material_ui/material_ui.dart';
import '../../l10n/l10n.dart';
import '../../services/interaction_preferences.dart';
import '../../state/tray_controller.dart';
import '../bar/system_tray_strip.dart';
import '../theme/marial_theme.dart';
import '../widgets/marial_interaction.dart';
import '../widgets/marial_popover_shell.dart';

class SystemTrayPanel extends StatelessWidget {
  const SystemTrayPanel({
    super.key,
    required this.controller,
  });

  final TrayController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return MarialPopoverShell(
          controller: controller.popover,
          alignment: Alignment.topRight,
          scaleAlignment: Alignment.topRight,
          borderRadius: 16,
          padding: const EdgeInsets.all(TrayController.drawerPadding),
          blurBackgroundColor: MarialShadeColors.shadePanel(scheme),
          onApplyBlur: () => controller.popover.setBlurRegionAsync(
            width: controller.popover.contentWidth,
            height: controller.popover.contentHeight,
            radius: 16,
          ),
          child: _TrayIconGridView(
            controller: controller,
            items: controller.hiddenItems,
            onActivate: controller.activateItem,
            onOpenMenu: (id) => controller.openContextMenu(id, fromDrawer: true),
            onReorder: (draggedId, targetIdx) => controller.reorderItemInSection(
              draggedId,
              pinned: false,
              targetIndex: targetIdx,
            ),
          ),
        );
      },
    );
  }
}

class SystemTrayMenuPanel extends StatefulWidget {
  const SystemTrayMenuPanel({
    super.key,
    required this.controller,
  });

  final TrayController controller;

  @override
  State<SystemTrayMenuPanel> createState() => _SystemTrayMenuPanelState();
}

class _SystemTrayMenuPanelState extends State<SystemTrayMenuPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _morphAnim;
  late final CurvedAnimation _morphCurve;

  Size _fromSize = const Size(160, 160);
  Size _toSize = const Size(160, 160);
  int _lastSurfaceWidth = 0;
  int _lastSurfaceHeight = 0;
  bool _wasVisible = false;

  TrayItem? _cachedItem;
  List<int> _cachedSubmenuPath = const [];
  List<TrayMenuAction> _cachedActions = const [];
  String? _cachedSubmenuTitle;

  Size get _currentSize =>
      Size.lerp(_fromSize, _toSize, _morphCurve.value) ?? _toSize;

  @override
  void initState() {
    super.initState();
    _morphAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 190),
      value: 1.0,
    );
    _morphCurve = CurvedAnimation(
      parent: _morphAnim,
      curve: MarialTheme.motionCurve,
    );
    widget.controller.addListener(_onControllerChanged);
    _syncFromController(initial: true);
  }

  @override
  void didUpdateWidget(SystemTrayMenuPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _syncFromController(initial: true);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _morphCurve.dispose();
    _morphAnim.dispose();
    super.dispose();
  }

  void _onControllerChanged() => _syncFromController();

  void _syncInputRect(Size target) {
    final popover = widget.controller.menuPopover;
    final surfaceW = popover.contentWidth;
    final w = target.width.round();
    final h = target.height.round();
    popover.setInputRect(
      x: (surfaceW - w).clamp(0, surfaceW),
      y: 0,
      width: w,
      height: h,
    );
  }

  void _syncBlurRect(Size target) {
    final popover = widget.controller.menuPopover;
    final surfaceW = popover.contentWidth;
    final w = target.width.round();
    final h = target.height.round();
    popover.setBlurRegion(
      x: (surfaceW - w).clamp(0, surfaceW),
      y: 0,
      width: w,
      height: h,
      radius: 16,
    );
  }

  void _syncFromController({bool initial = false}) {
    final popover = widget.controller.menuPopover;
    if (!popover.isMounted) {
      _cachedItem = null;
      _cachedSubmenuPath = const [];
      _cachedActions = const [];
      _cachedSubmenuTitle = null;
      _lastSurfaceWidth = 0;
      _lastSurfaceHeight = 0;
      _wasVisible = false;
      _morphAnim.value = 1.0;
      return;
    }

    final liveItem = widget.controller.contextMenuItem;
    if (liveItem != null) {
      _cachedItem = liveItem;
      _cachedSubmenuPath = List<int>.unmodifiable(widget.controller.submenuPath);
      _cachedActions = widget.controller.currentMenuActions;
      _cachedSubmenuTitle = widget.controller.currentSubmenuTitle;

      final (tw, th) = widget.controller.currentMenuTargetSize;
      final nextSize = Size(tw.toDouble(), th.toDouble());
      final visible = popover.isVisible;
      final surfaceChanged = popover.contentWidth != _lastSurfaceWidth ||
          popover.contentHeight != _lastSurfaceHeight;
      _lastSurfaceWidth = popover.contentWidth;
      _lastSurfaceHeight = popover.contentHeight;

      if (initial || (visible && !_wasVisible)) {
        _fromSize = nextSize;
        _toSize = nextSize;
        _morphAnim.value = 1.0;
        if (visible) {
          _syncInputRect(nextSize);
        }
      } else if (visible) {
        if (nextSize != _toSize) {
          _fromSize = _currentSize;
          _toSize = nextSize;
          _morphAnim.forward(from: 0.0);
        }
        _syncInputRect(_toSize);
        if (surfaceChanged && _morphAnim.status == AnimationStatus.completed) {
          _syncBlurRect(_currentSize);
        }
      }
      _wasVisible = visible;
    } else {
      _wasVisible = popover.isVisible;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: Listenable.merge([widget.controller, _morphAnim]),
      builder: (context, _) {
        final item = _cachedItem ?? widget.controller.contextMenuItem;
        final current = _currentSize;
        return MarialPopoverShell(
          controller: widget.controller.menuPopover,
          alignment: Alignment.topRight,
          scaleAlignment: Alignment.topRight,
          borderRadius: 16,
          padding: EdgeInsets.zero,
          clipContent: true,
          cardSize: current,
          onEscape: () {
            widget.controller.popSubmenu();
            return true;
          },
          blurBackgroundColor: MarialShadeColors.shadePanel(scheme),
          onApplyBlur: () {
            final s = _currentSize;
            final surfaceW = widget.controller.menuPopover.contentWidth;
            final w = s.width.round();
            final h = s.height.round();
            return widget.controller.menuPopover.setBlurRegionAsync(
              x: (surfaceW - w).clamp(0, surfaceW),
              y: 0,
              width: w,
              height: h,
              radius: 16,
            );
          },
          child: item == null
              ? const SizedBox.shrink()
              : _TrayContextMenuView(
                  item: item,
                  submenuPath: _cachedSubmenuPath,
                  actions: _cachedActions,
                  submenuTitle: _cachedSubmenuTitle,
                  targetSize: _toSize,
                  onBackSubmenu: widget.controller.popSubmenu,
                  onOpenSubmenu: widget.controller.openSubmenu,
                  onTriggerAction: (actionId) =>
                      widget.controller.triggerAction(item.id, actionId),
                  onTogglePin: () => widget.controller.togglePinned(item.id),
                ),
        );
      },
    );
  }
}

class _TrayIconGridView extends StatelessWidget {
  const _TrayIconGridView({
    required this.controller,
    required this.items,
    required this.onActivate,
    required this.onOpenMenu,
    required this.onReorder,
  });

  final TrayController controller;
  final List<TrayItem> items;
  final ValueChanged<String> onActivate;
  final ValueChanged<String> onOpenMenu;
  final void Function(String draggedId, int targetIdx) onReorder;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const tileSize = TrayController.drawerTileSize;
    const gap = TrayController.drawerGap;
    const cols = TrayController.drawerColumns;

    if (items.isEmpty) {
      return Center(
        child: SizedBox(
          width: tileSize,
          height: tileSize,
          child: Icon(
            Icons.apps_rounded,
            size: 18,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
          ),
        ),
      );
    }

    final rows = (items.length / cols).ceil();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var r = 0; r < rows; r++) ...[
          if (r > 0) const SizedBox(height: gap),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var c = 0; c < cols && r * cols + c < items.length; c++) ...[
                if (c > 0) const SizedBox(width: gap),
                _TrayGridTile(
                  key: ValueKey('drawer-tile-${items[r * cols + c].id}'),
                  controller: controller,
                  item: items[r * cols + c],
                  index: r * cols + c,
                  items: items,
                  size: tileSize,
                  onActivate: () => onActivate(items[r * cols + c].id),
                  onOpenMenu: () => onOpenMenu(items[r * cols + c].id),
                  onReorder: (draggedId) => onReorder(draggedId, r * cols + c),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _TrayGridTile extends StatefulWidget {
  const _TrayGridTile({
    super.key,
    required this.controller,
    required this.item,
    required this.index,
    required this.items,
    required this.size,
    required this.onActivate,
    required this.onOpenMenu,
    required this.onReorder,
  });

  final TrayController controller;
  final TrayItem item;
  final int index;
  final List<TrayItem> items;
  final double size;
  final VoidCallback onActivate;
  final VoidCallback onOpenMenu;
  final ValueChanged<String> onReorder;

  @override
  State<_TrayGridTile> createState() => _TrayGridTileState();
}

class _TrayGridTileState extends State<_TrayGridTile> {
  Offset? _touchDragOrigin;
  bool _touchDragged = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = widget.size;

    return ListenableBuilder(
      listenable: MarialInteractionPreferences.instance,
      builder: (context, _) {
        final cfg = MarialInteractionPreferences.instance.config;
        final tileBody = SizedBox(
          width: size,
          height: size,
          child: Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onActivate,
              onSecondaryTap:
                  cfg.rightClickSecondary ? widget.onOpenMenu : null,
              hoverColor: scheme.onSurface.withValues(alpha: 0.08),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  TrayItemIcon(
                    item: widget.item,
                    size: 20,
                    color: widget.item.attention
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  if (widget.item.attention)
                    Positioned(
                      right: 5,
                      top: 5,
                      child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );

        final feedback = Material(
          color: scheme.surfaceContainerHighest,
          elevation: 6,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: TrayItemIcon(
                item: widget.item,
                size: 20,
                color: scheme.primary,
              ),
            ),
          ),
        );

        final draggable = isMarialTouchOrStylus(widget.controller.lastPointerKind)
            ? LongPressDraggable<String>(
                data: widget.item.id,
                delay: cfg.longPressDuration,
                onDragStarted: () {
                  _touchDragOrigin = null;
                  _touchDragged = false;
                },
                onDragUpdate: (details) {
                  _touchDragOrigin ??= details.globalPosition;
                  if ((details.globalPosition - _touchDragOrigin!).distance > 8) {
                    _touchDragged = true;
                  }
                },
                onDraggableCanceled: (_, _) {
                  final wasDragged = _touchDragged;
                  _touchDragOrigin = null;
                  _touchDragged = false;
                  if (!wasDragged && cfg.touchLongPressSecondary) {
                    widget.onOpenMenu();
                  }
                },
                onDragEnd: (_) {
                  _touchDragOrigin = null;
                  _touchDragged = false;
                },
                feedback: feedback,
                childWhenDragging: SizedBox(width: size, height: size),
                child: tileBody,
              )
            : Draggable<String>(
                data: widget.item.id,
                feedback: feedback,
                childWhenDragging: SizedBox(width: size, height: size),
                child: tileBody,
              );

        return DragTarget<String>(
          onWillAcceptWithDetails: (details) =>
              details.data != widget.item.id &&
              widget.items.any((e) => e.id == details.data),
          onMove: (details) => widget.onReorder(details.data),
          onAcceptWithDetails: (details) => widget.onReorder(details.data),
          builder: (context, _, _) {
            return Listener(
              onPointerDown: (e) => widget.controller
                  .updateLastPointerKind(e.kind, notify: false),
              onPointerUp: (e) =>
                  widget.controller.updateLastPointerKind(e.kind),
              onPointerCancel: (e) =>
                  widget.controller.updateLastPointerKind(e.kind),
              child: draggable,
            );
          },
        );
      },
    );
  }
}

class _TrayContextMenuView extends StatefulWidget {
  const _TrayContextMenuView({
    required this.item,
    required this.submenuPath,
    required this.actions,
    required this.submenuTitle,
    required this.targetSize,
    required this.onBackSubmenu,
    required this.onOpenSubmenu,
    required this.onTriggerAction,
    required this.onTogglePin,
  });

  final TrayItem item;
  final List<int> submenuPath;
  final List<TrayMenuAction> actions;
  final String? submenuTitle;
  final Size targetSize;
  final VoidCallback onBackSubmenu;
  final ValueChanged<String> onOpenSubmenu;
  final ValueChanged<String> onTriggerAction;
  final VoidCallback onTogglePin;

  @override
  State<_TrayContextMenuView> createState() => _TrayContextMenuViewState();
}

class _TrayContextMenuViewState extends State<_TrayContextMenuView> {
  bool _navForward = true;

  String get _levelKey => '${widget.item.id}:${widget.submenuPath.join('/')}';

  @override
  void didUpdateWidget(_TrayContextMenuView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.item.id != oldWidget.item.id) {
      _navForward = true;
    } else if (widget.submenuPath.length < oldWidget.submenuPath.length) {
      _navForward = false;
    } else if (widget.submenuPath.length > oldWidget.submenuPath.length) {
      _navForward = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inSubmenu = widget.submenuTitle != null;
    final pageKey = ValueKey('menu-page-$_levelKey');

    final page = OverflowBox(
      key: pageKey,
      alignment: Alignment.topLeft,
      minWidth: widget.targetSize.width,
      maxWidth: widget.targetSize.width,
      minHeight: widget.targetSize.height,
      maxHeight: widget.targetSize.height,
      child: SizedBox(
        width: widget.targetSize.width,
        height: widget.targetSize.height,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 36,
                child: Row(
                  children: [
                    if (inSubmenu)
                      Material(
                        type: MaterialType.transparency,
                        borderRadius: BorderRadius.circular(13),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: widget.onBackSubmenu,
                          child: SizedBox(
                            width: 30,
                            height: 30,
                            child: Icon(
                              Icons.arrow_back_rounded,
                              size: 16,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.only(left: 6, right: 6),
                        child: TrayItemIcon(
                          item: widget.item,
                          size: 18,
                          color: widget.item.attention
                              ? scheme.primary
                              : scheme.onSurface,
                        ),
                      ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        widget.submenuTitle ?? widget.item.name,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                ),
              ),
              Divider(
                height: 9,
                thickness: 1,
                indent: 4,
                endIndent: 4,
                color: scheme.outlineVariant.withValues(alpha: 0.65),
              ),
              if (widget.actions.isNotEmpty) ...[
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final action in widget.actions)
                          _TrayMenuRow(
                            key: ValueKey('row-$_levelKey-${action.id}'),
                            label: action.label,
                            enabled: action.enabled,
                            active: action.active,
                            hasSubmenu: action.hasSubmenu,
                            onTap: action.hasSubmenu
                                ? () => widget.onOpenSubmenu(action.id)
                                : (action.enabled
                                    ? () => widget.onTriggerAction(action.id)
                                    : null),
                          ),
                      ],
                    ),
                  ),
                ),
                if (!inSubmenu)
                  Divider(
                    height: 9,
                    thickness: 1,
                    indent: 4,
                    endIndent: 4,
                    color: scheme.outlineVariant.withValues(alpha: 0.65),
                  ),
              ],
              if (!inSubmenu)
                _TrayMenuRow(
                  key: ValueKey('row-pin-$_levelKey-${widget.item.pinned}'),
                  icon: widget.item.pinned
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  label: widget.item.pinned
                      ? AppLocalizations.of(context).trayHideInTray
                      : AppLocalizations.of(context).trayShowInBar,
                  onTap: widget.onTogglePin,
                ),
            ],
          ),
        ),
      ),
    );

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 210),
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          alignment: Alignment.topLeft,
          clipBehavior: Clip.hardEdge,
          children: [
            ...previousChildren,
            ?currentChild,
          ],
        );
      },
      transitionBuilder: (child, animation) {
        final isIncoming = child.key == pageKey;
        if (isIncoming) {
          final fade = animation.drive(
            CurveTween(
              curve: const Interval(0.30, 1.0, curve: Curves.easeOutCubic),
            ),
          );
          final offset = animation.drive(
            Tween<Offset>(
              begin: Offset(_navForward ? 0.24 : -0.24, 0),
              end: Offset.zero,
            ).chain(CurveTween(curve: MarialTheme.motionCurve)),
          );
          return FadeTransition(
            opacity: fade,
            child: SlideTransition(position: offset, child: child),
          );
        }
        final fade = animation.drive(
          CurveTween(curve: const Interval(0.65, 1.0, curve: Curves.easeIn)),
        );
        final offset = animation.drive(
          Tween<Offset>(
            begin: Offset(_navForward ? -0.20 : 0.20, 0),
            end: Offset.zero,
          ).chain(
            CurveTween(
              curve: const Interval(0.50, 1.0, curve: Curves.easeInCubic),
            ),
          ),
        );
        return IgnorePointer(
          child: FadeTransition(
            opacity: fade,
            child: SlideTransition(position: offset, child: child),
          ),
        );
      },
      child: page,
    );
  }
}

class _TrayMenuRow extends StatelessWidget {
  const _TrayMenuRow({
    super.key,
    this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.active = false,
    this.hasSubmenu = false,
  });

  final IconData? icon;
  final String label;
  final VoidCallback? onTap;
  final bool enabled;
  final bool active;
  final bool hasSubmenu;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = !enabled
        ? scheme.onSurface.withValues(alpha: 0.38)
        : (active ? scheme.onPrimaryContainer : scheme.onSurface);
    return Material(
      color: active
          ? scheme.primaryContainer.withValues(alpha: 0.65)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 34,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 12.5,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                if (active)
                  Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: scheme.onPrimaryContainer,
                  )
                else if (hasSubmenu)
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
