import 'dart:io';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import '../../services/interaction_preferences.dart';
import '../../services/tray_sni_service.dart';
import '../../state/tray_controller.dart';
import '../theme/marial_theme.dart';
import '../widgets/marial_interaction.dart';

class TrayItemIcon extends StatefulWidget {
  const TrayItemIcon({
    super.key,
    required this.item,
    required this.size,
    required this.color,
  });

  final TrayItem item;
  final double size;
  final Color color;

  @override
  State<TrayItemIcon> createState() => _TrayItemIconState();
}

class _TrayItemIconState extends State<TrayItemIcon> {
  ui.Image? _decoded;
  TrayPixmapData? _lastPixmap;

  @override
  void initState() {
    super.initState();
    _syncPixmap();
  }

  @override
  void didUpdateWidget(TrayItemIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.item.pixmap != _lastPixmap) {
      _syncPixmap();
    }
  }

  void _syncPixmap() {
    final pix = widget.item.pixmap;
    _lastPixmap = pix;
    if (pix == null) {
      _decoded?.dispose();
      _decoded = null;
      return;
    }
    ui.decodeImageFromPixels(
      pix.rgba,
      pix.width,
      pix.height,
      ui.PixelFormat.rgba8888,
      (img) {
        if (!mounted || _lastPixmap != pix) {
          img.dispose();
          return;
        }
        _decoded?.dispose();
        setState(() => _decoded = img);
      },
    );
  }

  @override
  void dispose() {
    _decoded?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_decoded != null) {
      return RawImage(
        image: _decoded,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      );
    }
    final filePath = widget.item.iconFilePath;
    if (filePath != null && filePath.isNotEmpty) {
      return Image.file(
        File(filePath),
        width: widget.size,
        height: widget.size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => Icon(
          widget.item.icon,
          size: widget.size,
          color: widget.color,
        ),
      );
    }
    return Icon(
      widget.item.icon,
      size: widget.size,
      color: widget.color,
    );
  }
}

class SystemTrayStrip extends StatelessWidget {
  const SystemTrayStrip({
    super.key,
    required this.controller,
    required this.compact,
    required this.onToggleDrawer,
    required this.onActivateItem,
    required this.onOpenItemMenu,
    this.outputName,
    this.onPrepareDrawer,
  });

  final TrayController controller;
  final bool compact;
  final VoidCallback onToggleDrawer;
  final ValueChanged<String> onActivateItem;
  final ValueChanged<String> onOpenItemMenu;
  final String? outputName;
  final VoidCallback? onPrepareDrawer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hitSize = compact ? 28.0 : 32.0;
    final hitHeight = compact ? 34.0 : 38.0;
    final gap = compact ? 4.0 : 5.0;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final pinned = controller.pinnedItems;
        final hiddenCount = controller.hiddenItems.length;
        final showToggle =
            hiddenCount > 0 || controller.isDrawerOpenOn(outputName);
        final stride = hitSize + gap;
        final stripWidth = pinned.isEmpty
            ? 0.0
            : pinned.length * hitSize + (pinned.length - 1) * gap;

        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: MarialTheme.motionCurve,
              width: stripWidth,
              height: hitHeight,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var i = 0; i < pinned.length; i++)
                    AnimatedPositioned(
                      key: ValueKey('bar-pos-${pinned[i].id}'),
                      duration: const Duration(milliseconds: 180),
                      curve: MarialTheme.motionCurve,
                      left: i * stride,
                      top: 0,
                      width: hitSize,
                      height: hitHeight,
                      child: DragTarget<String>(
                        onWillAcceptWithDetails: (details) =>
                            details.data != pinned[i].id &&
                            pinned.any((e) => e.id == details.data),
                        onMove: (details) => controller.reorderItemInSection(
                          details.data,
                          pinned: true,
                          targetIndex: i,
                        ),
                        onAcceptWithDetails: (details) =>
                            controller.reorderItemInSection(
                          details.data,
                          pinned: true,
                          targetIndex: i,
                        ),
                        builder: (context, _, _) => _TrayBarIcon(
                          key: ValueKey('bar-${pinned[i].id}'),
                          controller: controller,
                          item: pinned[i],
                          compact: compact,
                          active: controller.hasContextMenu &&
                              controller.contextMenuItem?.id == pinned[i].id,
                          onActivate: () => onActivateItem(pinned[i].id),
                          onOpenMenu: () => onOpenItemMenu(pinned[i].id),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: MarialTheme.motionCurve,
              child: showToggle
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (pinned.isNotEmpty)
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 4 : 6,
                            ),
                            child: Container(
                              width: 1,
                              height: compact ? 14 : 16,
                              color: scheme.outlineVariant
                                  .withValues(alpha: 0.7),
                            ),
                          ),
                        _TrayToggleButton(
                          isOpen: controller.isDrawerOpenOn(outputName),
                          hasHidden: hiddenCount > 0,
                          compact: compact,
                          scheme: scheme,
                          onTap: onToggleDrawer,
                          onPrepare: onPrepareDrawer,
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        );
      },
    );
  }
}

class _TrayBarIcon extends StatefulWidget {
  const _TrayBarIcon({
    super.key,
    required this.controller,
    required this.item,
    required this.compact,
    required this.active,
    required this.onActivate,
    required this.onOpenMenu,
  });

  final TrayController controller;
  final TrayItem item;
  final bool compact;
  final bool active;
  final VoidCallback onActivate;
  final VoidCallback onOpenMenu;

  @override
  State<_TrayBarIcon> createState() => _TrayBarIconState();
}

class _TrayBarIconState extends State<_TrayBarIcon> {
  Offset? _touchDragOrigin;
  bool _touchDragged = false;
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hitSize = widget.compact ? 28.0 : 32.0;
    final hitHeight = widget.compact ? 34.0 : 38.0;
    final iconSize = widget.compact ? 16.0 : 18.0;

    final Color bg;
    if (widget.active) {
      bg = scheme.primaryContainer;
    } else if (_pressed) {
      bg = scheme.primary.withValues(alpha: 0.16);
    } else if (_hovered) {
      bg = scheme.primary.withValues(alpha: 0.10);
    } else {
      bg = Colors.transparent;
    }

    return ListenableBuilder(
      listenable: MarialInteractionPreferences.instance,
      builder: (context, _) {
        final cfg = MarialInteractionPreferences.instance.config;
        final mouseSecondary =
            cfg.rightClickSecondary ? widget.onOpenMenu : null;

        final iconCore = MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) {
            if (!_hovered) setState(() => _hovered = true);
          },
          onExit: (_) {
            if (_hovered || _pressed) {
              setState(() {
                _hovered = false;
                _pressed = false;
              });
            }
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onActivate,
            onSecondaryTap: mouseSecondary,
            child: SizedBox(
              width: hitSize,
              height: hitHeight,
              child: Center(
                child: AnimatedScale(
                  scale: _pressed ? 0.92 : 1.0,
                  duration: const Duration(milliseconds: 80),
                  curve: Curves.easeOut,
                  child: AnimatedContainer(
                    duration: MarialTheme.shortMotion,
                    curve: MarialTheme.motionCurve,
                    width: hitSize,
                    height: hitSize,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(hitSize / 2),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        TrayItemIcon(
                          item: widget.item,
                          size: iconSize,
                          color: widget.active
                              ? scheme.onPrimaryContainer
                              : (widget.item.attention
                                  ? scheme.primary
                                  : scheme.onSurface),
                        ),
                        if (widget.item.attention)
                          Positioned(
                            right: widget.compact ? 3 : 4,
                            top: widget.compact ? 3 : 4,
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
              ),
            ),
          ),
        );

        final feedback = Material(
          color: scheme.surfaceContainerHighest,
          elevation: 6,
          borderRadius: BorderRadius.circular(hitSize / 2),
          child: SizedBox(
            width: hitSize,
            height: hitSize,
            child: Center(
              child: TrayItemIcon(
                item: widget.item,
                size: iconSize,
                color: scheme.primary,
              ),
            ),
          ),
        );

        final draggableChild =
            isMarialTouchOrStylus(widget.controller.lastPointerKind)
                ? LongPressDraggable<String>(
                    data: widget.item.id,
                    delay: cfg.longPressDuration,
                    onDragStarted: () {
                      _touchDragOrigin = null;
                      _touchDragged = false;
                      if (_pressed) setState(() => _pressed = false);
                    },
                    onDragUpdate: (details) {
                      _touchDragOrigin ??= details.globalPosition;
                      if ((details.globalPosition - _touchDragOrigin!).distance >
                          8) {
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
                    childWhenDragging:
                        SizedBox(width: hitSize, height: hitHeight),
                    child: iconCore,
                  )
                : Draggable<String>(
                    data: widget.item.id,
                    onDragStarted: () {
                      if (_pressed) setState(() => _pressed = false);
                    },
                    feedback: feedback,
                    childWhenDragging:
                        SizedBox(width: hitSize, height: hitHeight),
                    child: iconCore,
                  );

        return Listener(
          onPointerDown: (e) {
            widget.controller.updateLastPointerKind(e.kind, notify: false);
            if (!_pressed) setState(() => _pressed = true);
          },
          onPointerUp: (e) {
            widget.controller.updateLastPointerKind(e.kind);
            if (_pressed) setState(() => _pressed = false);
          },
          onPointerCancel: (e) {
            widget.controller.updateLastPointerKind(e.kind);
            if (_pressed) setState(() => _pressed = false);
          },
          child: draggableChild,
        );
      },
    );
  }
}

class _TrayToggleButton extends StatefulWidget {
  const _TrayToggleButton({
    required this.isOpen,
    required this.hasHidden,
    required this.compact,
    required this.scheme,
    required this.onTap,
    this.onPrepare,
  });

  final bool isOpen;
  final bool hasHidden;
  final bool compact;
  final ColorScheme scheme;
  final VoidCallback onTap;
  final VoidCallback? onPrepare;

  @override
  State<_TrayToggleButton> createState() => _TrayToggleButtonState();
}

class _TrayToggleButtonState extends State<_TrayToggleButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final size = widget.compact ? 28.0 : 32.0;
    final hitH = widget.compact ? 34.0 : 38.0;
    final scheme = widget.scheme;

    final Color bg;
    if (widget.isOpen) {
      bg = scheme.primaryContainer;
    } else if (_pressed) {
      bg = scheme.primary.withValues(alpha: 0.16);
    } else if (_hovered) {
      bg = scheme.primary.withValues(alpha: 0.10);
    } else {
      bg = Colors.transparent;
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        widget.onPrepare?.call();
        if (!_pressed) setState(() => _pressed = true);
      },
      onPointerUp: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      onPointerCancel: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) {
          if (!_hovered) setState(() => _hovered = true);
        },
        onExit: (_) {
          if (_hovered || _pressed) {
            setState(() {
              _hovered = false;
              _pressed = false;
            });
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: SizedBox(
            width: size,
            height: hitH,
            child: Center(
              child: AnimatedScale(
                scale: _pressed ? 0.92 : 1.0,
                duration: const Duration(milliseconds: 80),
                curve: Curves.easeOut,
                child: AnimatedContainer(
                  duration: MarialTheme.shortMotion,
                  curve: MarialTheme.motionCurve,
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(size / 2),
                  ),
                  child: AnimatedRotation(
                    turns: widget.isOpen ? 0.5 : 0.0,
                    duration: MarialTheme.shortMotion,
                    curve: MarialTheme.motionCurve,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: widget.compact ? 17 : 18,
                      color: widget.isOpen
                          ? scheme.onPrimaryContainer
                          : (widget.hasHidden
                              ? scheme.onSurface
                              : scheme.onSurface.withValues(alpha: 0.65)),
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
