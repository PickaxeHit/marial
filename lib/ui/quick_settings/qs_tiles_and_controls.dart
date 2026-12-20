part of 'quick_settings_panel.dart';

class _TopUtilityBar extends StatelessWidget {
  const _TopUtilityBar({
    required this.powerButtonKey,
    required this.hidePowerButton,
    required this.editingTiles,
    required this.onSettingsTap,
    required this.onEditTap,
    required this.onPowerTap,
  });

  final GlobalKey powerButtonKey;
  final bool hidePowerButton;
  final bool editingTiles;
  final VoidCallback onSettingsTap;
  final VoidCallback onEditTap;
  final VoidCallback onPowerTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _UtilityIconButton(
          icon: Icons.settings_rounded,
          onTap: onSettingsTap,
        ),
        const SizedBox(width: 8),
        _UtilityIconButton(
          icon: editingTiles ? Icons.check_rounded : Icons.edit_rounded,
          active: editingTiles,
          onTap: onEditTap,
        ),
        const Spacer(),
        Opacity(
          opacity: hidePowerButton ? 0.0 : 1.0,
          child: _UtilityIconButton(
            key: powerButtonKey,
            icon: Icons.power_settings_new_rounded,
            onTap: onPowerTap,
          ),
        ),
      ],
    );
  }
}

class _UtilityIconButton extends StatelessWidget {
  const _UtilityIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inactiveBg = MarialShadeColors.surfaceEffect1(scheme);
    return Material(
      color: active ? scheme.primary : inactiveBg,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            icon,
            size: 18,
            color: active ? scheme.onPrimary : scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _SliderSideButton extends StatelessWidget {
  const _SliderSideButton({
    super.key,
    required this.icon,
    this.iconBuilder,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final Widget Function(Color color, double size)? iconBuilder;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inactiveBg = MarialShadeColors.surfaceEffect1(scheme);
    final fg = active ? scheme.onPrimary : scheme.onSurface;
    return Material(
      color: active ? scheme.primary : inactiveBg,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: iconBuilder != null
                ? iconBuilder!(fg, 18)
                : Icon(
                    icon,
                    size: 18,
                    color: fg,
                  ),
          ),
        ),
      ),
    );
  }
}

class _SliderSideTextButton extends StatelessWidget {
  const _SliderSideTextButton({
    required this.label,
    required this.active,
    this.enabled = true,
    required this.onTap,
  });

  final String label;
  final bool active;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inactiveBg = MarialShadeColors.surfaceEffect1(scheme);
    final bgColor = !enabled
        ? scheme.onSurface.withValues(alpha: 0.08)
        : (active ? scheme.primary : inactiveBg);
    final fgColor = !enabled
        ? scheme.onSurface.withValues(alpha: 0.34)
        : (active ? scheme.onPrimary : scheme.onSurface);
    return Material(
      color: bgColor,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: fgColor,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clean icon-less horizontal slider bar with a vertical handle indicator.
/// Supports smooth wheel stepping, tap-to-seek, 1:1 pointer dragging,
/// keyboard arrow/Home/End stepping, and an MD3 floating value indicator pill.
class _QuickTile extends StatelessWidget {
  const _QuickTile({
    super.key,
    required this.icon,
    this.iconBuilder,
    required this.title,
    this.subtitle,
    required this.active,
    this.unavailable = false,
    required this.onToggle,
    this.expandable = false,
    this.hasToggle = true,
    this.compact = false,
    this.hiddenByOverlay = false,
    this.editing = false,
    this.selected = false,
    this.colWidth = 78.0,
    this.liveWidth,
    this.isResizing = false,
    this.onSelectEdit,
    this.onExpand,
    this.onOpenSettings,
  });

  final IconData icon;
  final Widget Function(Color color, double size)? iconBuilder;
  final String title;
  final String? subtitle;
  final bool active;
  final bool unavailable;
  final bool expandable;
  final bool hasToggle;
  final bool compact;
  final bool hiddenByOverlay;
  final bool editing;
  final bool selected;
  final double colWidth;
  final double? liveWidth;
  final bool isResizing;
  final VoidCallback? onSelectEdit;
  final VoidCallback onToggle;
  final VoidCallback? onExpand;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // AOSP M3 Expressive QS TileDefaults:
    // - Inactive & 2x1 dual-target bodies use surfaceEffect1 (0.54 alpha) so
    //   tiles inherit the parent panel's background blur.
    // - Dual-target inactive icon circle uses surfaceEffect2 (0.32 light / 0.15 dark).
    // - Active single-target tiles, active 1x1 tiles, and active dual-target
    //   inner icon boxes use solid scheme.primary + scheme.onPrimary.
    // - Unavailable tiles use surface @ 0.18 with onSurfaceVariant @ 0.38.
    // In tile edit mode, render every tile in its inactive neutral style so
    // active primary-colored tiles don't visually merge into the resize handle.
    final isActive = !editing && active && !unavailable;
    final tileNeutralBg = unavailable
        ? MarialShadeColors.unavailableTileBg(scheme)
        : MarialShadeColors.surfaceEffect1(scheme);
    final activeFullBg = scheme.primary;
    final twoLayerBg = unavailable
        ? MarialShadeColors.unavailableTileBg(scheme)
        : (isActive
            ? scheme.primary
            : MarialShadeColors.surfaceEffect2(scheme));
    final unavailableFg = MarialShadeColors.unavailableTileFg(scheme);
    final twoLayerFg = unavailable
        ? unavailableFg
        : (isActive ? scheme.onPrimary : scheme.onSurface);
    final flatFg = unavailable
        ? unavailableFg
        : (isActive ? scheme.onPrimary : scheme.onSurface);

    // AOSP 1x1 vs 2x1 interaction rules:
    // - Edit mode: tap selects the tile; long-press drag is handled by outer
    //   LongPressDraggable.
    // - Compact (span == 1):
    //   * Dual-action (expandable && hasToggle, e.g. Wi-Fi/BT): tap toggles,
    //     touch long-press or mouse right-click expands panel.
    //   * Expand-only (expandable && !hasToggle, e.g. Battery): tap expands.
    //   * Toggle-only (!expandable): tap toggles.
    // - Expanded (span == 2):
    //   * Tap body expands (if expandable) or toggles.
    //   * Tap icon circle toggles (only on dual-action tiles).
    final VoidCallback? bodyTap;
    final VoidCallback? bodySecondary;
    if (editing) {
      bodyTap = onSelectEdit;
      bodySecondary = null;
    } else if (unavailable) {
      bodyTap = null;
      bodySecondary = null;
    } else if (compact) {
      if (expandable && hasToggle) {
        bodyTap = onToggle;
        bodySecondary = onExpand;
      } else if (expandable) {
        bodyTap = onExpand ?? onToggle;
        bodySecondary = onOpenSettings;
      } else {
        bodyTap = onToggle;
        bodySecondary = onOpenSettings;
      }
    } else {
      bodyTap = expandable ? (onExpand ?? onToggle) : onToggle;
      bodySecondary = onOpenSettings;
    }

    final targetExpandT = (liveWidth != null && colWidth > 0)
        ? ((liveWidth! - colWidth) / (colWidth + 10.0)).clamp(0.0, 1.0)
        : (compact ? 0.0 : 1.0);
    final hasTwoLayer = expandable && hasToggle;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: isActive ? 1.0 : 0.0),
      duration: MarialTheme.shortMotion,
      curve: MarialTheme.motionCurve,
      builder: (context, activeT, _) {
        // AOSP M3 Expressive tile shape:
        // inactive -> pill/circle (30px outer, 22px inner circle)
        // active   -> rounded square/rect (16px outer, 12px inner rounded square)
        final tileRadius = lerpDouble(30.0, 16.0, activeT)!;
        final iconBoxRadius = lerpDouble(22.0, 12.0, activeT)!;

        return TweenAnimationBuilder<double>(
          tween: Tween<double>(end: targetExpandT),
          duration: isResizing ? Duration.zero : MarialTheme.shortMotion,
          curve: MarialTheme.motionCurve,
          builder: (context, t, _) {
            final circleAlpha = hasTwoLayer ? t : 0.0;
            // Dual-action 2x1 tiles keep a neutral outer pill while the inner
            // icon box carries the active primary accent; when shrunk to 1x1
            // (t -> 0) the outer tile smoothly becomes primary.
            final curTileBg = isActive
                ? Color.lerp(activeFullBg, tileNeutralBg, circleAlpha)!
                : tileNeutralBg;
            final curTitleColor = unavailable
                ? unavailableFg
                : (isActive
                    ? Color.lerp(
                        scheme.onPrimary,
                        scheme.onSurface,
                        circleAlpha,
                      )!
                    : scheme.onSurface);
            final curSubColor = unavailable
                ? unavailableFg
                : (isActive
                    ? Color.lerp(
                        scheme.onPrimary.withValues(alpha: 0.8),
                        scheme.onSurfaceVariant,
                        circleAlpha,
                      )!
                    : scheme.onSurfaceVariant);
            final curIconBg = twoLayerBg.withValues(
              alpha: twoLayerBg.a * circleAlpha,
            );
            final curIconFg = Color.lerp(flatFg, twoLayerFg, circleAlpha)!;
            final textOpacity = ((t - 0.35) / 0.55).clamp(0.0, 1.0);
            final separateIconButton = hasTwoLayer && !editing && t >= 0.5;
            // 1x1 tiles use 24px icon; 2x1 tiles use 20px so the icon
            // stays balanced and doesn't overpower the label text.
            final iconSize = lerpDouble(24.0, 20.0, t)!;

            final iconWidget = Center(
              child: iconBuilder != null
                  ? iconBuilder!(curIconFg, iconSize)
                  : Icon(
                      icon,
                      size: iconSize,
                      color: curIconFg,
                    ),
            );

            final tileBody = DecoratedBox(
              decoration: BoxDecoration(
                color: curTileBg,
                borderRadius: BorderRadius.circular(tileRadius),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(tileRadius),
                child: Material(
                  type: MaterialType.transparency,
                  child: MarialPointerAction(
                    onPrimary: bodyTap,
                    onSecondary: bodySecondary,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final curW = constraints.maxWidth;
                        final centeredLeft = ((colWidth - 44.0) / 2.0).clamp(
                          8.0,
                          48.0,
                        );
                        final iconLeft = lerpDouble(centeredLeft, 8.0, t)!;
                        final textLeft = iconLeft + 44.0 + 10.0;
                        return SizedBox(
                          height: 60,
                          child: Stack(
                            clipBehavior: Clip.hardEdge,
                            children: [
                              Positioned(
                                left: iconLeft,
                                top: 8,
                                width: 44,
                                height: 44,
                                child: separateIconButton
                                    ? DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: curIconBg,
                                          borderRadius: BorderRadius.circular(
                                            iconBoxRadius,
                                          ),
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            iconBoxRadius,
                                          ),
                                          child: Material(
                                            type: MaterialType.transparency,
                                            child: InkWell(
                                              onTap:
                                                  unavailable ? null : onToggle,
                                              child: iconWidget,
                                            ),
                                          ),
                                        ),
                                      )
                                    : IgnorePointer(
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: curIconBg,
                                            borderRadius: BorderRadius.circular(
                                              iconBoxRadius,
                                            ),
                                          ),
                                          child: iconWidget,
                                        ),
                                      ),
                              ),
                              if (textOpacity > 0.01 && curW - textLeft > 16)
                                Positioned(
                                  left: textLeft,
                                  right: 12,
                                  top: 0,
                                  bottom: 0,
                                  child: IgnorePointer(
                                    child: Opacity(
                                      opacity: textOpacity,
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          MarialMarqueeText(
                                            text: title,
                                            enabled: t >= 0.95 && !isResizing,
                                            style: TextStyle(
                                              color: curTitleColor,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              height: 1.25,
                                            ),
                                          ),
                                          if (subtitle case final sub?
                                              when sub.isNotEmpty) ...[
                                            const SizedBox(height: 1),
                                            MarialMarqueeText(
                                              text: sub,
                                              enabled: t >= 0.95 && !isResizing,
                                              style: TextStyle(
                                                color: curSubColor,
                                                fontSize: 11,
                                                height: 1.3,
                                              ),
                                            ),
                                          ],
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
                  ),
                ),
              ),
            );

            return Opacity(
              opacity: hiddenByOverlay ? 0.0 : 1.0,
              child: tileBody,
            );
          },
        );
      },
    );
  }
}

class _TileResizeHandle extends StatefulWidget {
  const _TileResizeHandle({
    required this.pillCenterX,
    required this.pillTop,
    required this.initialWidth,
    this.onTap,
    this.onResizeStart,
    this.onResizeAbsoluteWidth,
    this.onResizeEnd,
  });

  final double pillCenterX;
  final double pillTop;
  final double initialWidth;
  final VoidCallback? onTap;
  final ValueChanged<double>? onResizeStart;
  final ValueChanged<double>? onResizeAbsoluteWidth;
  final ValueChanged<bool>? onResizeEnd;

  @override
  State<_TileResizeHandle> createState() => _TileResizeHandleState();
}

class _TileResizeHandleState extends State<_TileResizeHandle> {
  int? _activePointer;
  double _startX = 0.0;
  double _startWidth = 0.0;
  bool _moved = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (_activePointer != null) return;
          _activePointer = e.pointer;
          _startX = e.position.dx;
          _startWidth = widget.initialWidth;
          _moved = false;
          widget.onResizeStart?.call(_startWidth);
        },
        onPointerMove: (e) {
          if (e.pointer != _activePointer) return;
          final dx = e.position.dx - _startX;
          if (!_moved && dx.abs() > 4.0) {
            _moved = true;
          }
          widget.onResizeAbsoluteWidth?.call(_startWidth + dx);
        },
        onPointerUp: (e) {
          if (e.pointer != _activePointer) return;
          final wasTap = !_moved;
          _activePointer = null;
          widget.onResizeEnd?.call(wasTap);
          if (wasTap) {
            widget.onTap?.call();
          }
        },
        onPointerCancel: (e) {
          if (e.pointer != _activePointer) return;
          _activePointer = null;
          widget.onResizeEnd?.call(false);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragDown: (_) {},
          onHorizontalDragUpdate: (_) {},
          onTap: () {},
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: widget.pillCenterX - 3.0,
                top: widget.pillTop,
                width: 6.0,
                height: 18.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
