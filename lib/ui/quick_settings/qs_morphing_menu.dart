part of 'quick_settings_panel.dart';

class _MorphingMenuEntry {
  const _MorphingMenuEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.selected = false,
    this.destructive = false,
    this.confirmLabel,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  /// When non-null the first tap only arms the entry (for 3 seconds) and shows
  /// this label; a second tap inside the window runs [onTap].
  final String? confirmLabel;
  final VoidCallback onTap;
  final bool selected;
  final bool destructive;
}

class _MorphingActionMenu extends StatelessWidget {
  const _MorphingActionMenu({
    required this.animation,
    required this.anchor,
    required this.alignRight,
    required this.anchorIndex,
    required this.sourceBgColor,
    required this.sourceIconColor,
    required this.menuWidth,
    required this.panelOuterRadius,
    required this.scrimWidth,
    required this.scrimHeight,
    required this.onDismiss,
    required this.entries,
  });

  final Animation<double> animation;
  final Rect anchor;
  final bool alignRight;
  final int anchorIndex;
  final Color sourceBgColor;
  final Color sourceIconColor;
  final double menuWidth;
  final double panelOuterRadius;
  final double scrimWidth;
  final double scrimHeight;
  final VoidCallback onDismiss;
  final List<_MorphingMenuEntry> entries;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const rowHeight = 44.0;
    const rowGap = 4.0;
    const pad = 6.0;
    const rowPadH = 5.0;
    const badgeSize = 34.0;
    final safeIdx = anchorIndex.clamp(0, entries.length - 1);
    final anchorEntry = entries[safeIdx];

    final targetH =
        entries.length * rowHeight + (entries.length - 1) * rowGap + pad * 2;
    final targetLeft =
        alignRight ? (anchor.right + 4 - menuWidth) : (anchor.left - 4);
    final targetTop = anchor.top - 4;
    final targetRect = Rect.fromLTWH(
      targetLeft,
      targetTop,
      menuWidth,
      targetH,
    );

    // Exact final rect of the anchor entry's circular icon badge inside targetRect.
    final targetBadgeLeft = targetLeft + pad + rowPadH;
    final targetBadgeTop = targetTop +
        pad +
        safeIdx * (rowHeight + rowGap) +
        (rowHeight - badgeSize) / 2;
    final targetBadgeRect = Rect.fromLTWH(
      targetBadgeLeft,
      targetBadgeTop,
      badgeSize,
      badgeSize,
    );

    final Color dstBadgeBg;
    final Color dstBadgeFg;
    if (anchorEntry.destructive) {
      dstBadgeBg = scheme.errorContainer;
      dstBadgeFg = scheme.onErrorContainer;
    } else if (anchorEntry.selected) {
      dstBadgeBg = scheme.primary;
      dstBadgeFg = scheme.onPrimary;
    } else {
      dstBadgeBg = scheme.surfaceContainerHigh;
      dstBadgeFg = scheme.onSurfaceVariant;
    }

    return FocusScope(
      autofocus: true,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final t = animation.value;
          final curRect = Rect.lerp(anchor, targetRect, t)!;
          final curBadgeRect = Rect.lerp(anchor, targetBadgeRect, t)!;
          final radius = lerpDouble(anchor.height / 2, 20.0, t)!;
          final contentOpacity = ((t - 0.14) / 0.86).clamp(0.0, 1.0);
          final badgeBg = Color.lerp(sourceBgColor, dstBadgeBg, t)!;
          final badgeFg = Color.lerp(sourceIconColor, dstBadgeFg, t)!;
          final iconSize = lerpDouble(18.0, 18.0, t)!;

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: 0,
                right: 0,
                width: scrimWidth,
                height: scrimHeight,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(panelOuterRadius),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onDismiss,
                    child: ColoredBox(
                      color: Colors.black.withValues(alpha: 0.28 * t),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: scrimHeight,
                left: 0,
                right: 0,
                bottom: 0,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: onDismiss,
                  child: const SizedBox.expand(),
                ),
              ),
              Positioned.fromRect(
                rect: curRect,
                child: Material(
                  color: Color.lerp(
                    sourceBgColor,
                    scheme.surfaceContainerHighest,
                    t,
                  )!,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(radius),
                    side: BorderSide(
                      color: scheme.outlineVariant.withValues(alpha: 0.85 * t),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: menuWidth,
                    maxWidth: menuWidth,
                    minHeight: targetH,
                    maxHeight: targetH,
                    child: Padding(
                      padding: const EdgeInsets.all(pad),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (int i = 0; i < entries.length; i++) ...[
                            if (i > 0) const SizedBox(height: rowGap),
                            _MorphingMenuRow(
                              entry: entries[i],
                              textOpacity: contentOpacity,
                              rowOpacity: i == safeIdx ? 1.0 : contentOpacity,
                              hideBadge: i == safeIdx && t < 1.0,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Shared-element flying icon badge: starts pixel-locked to the
              // tapped source button and glides/scales smoothly into its exact
              // left-side slot inside the expanded card.
              if (t < 1.0)
                Positioned.fromRect(
                  rect: curBadgeRect,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: badgeBg,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          anchorEntry.icon,
                          size: iconSize,
                          color: badgeFg,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _MorphingMenuRow extends StatefulWidget {
  const _MorphingMenuRow({
    required this.entry,
    required this.textOpacity,
    required this.rowOpacity,
    required this.hideBadge,
  });

  final _MorphingMenuEntry entry;
  final double textOpacity;
  final double rowOpacity;
  final bool hideBadge;

  @override
  State<_MorphingMenuRow> createState() => _MorphingMenuRowState();
}

class _MorphingMenuRowState extends State<_MorphingMenuRow> {
  Timer? _armTimer;
  bool _armed = false;

  _MorphingMenuEntry get entry => widget.entry;
  double get textOpacity => widget.textOpacity;
  double get rowOpacity => widget.rowOpacity;
  bool get hideBadge => widget.hideBadge;

  @override
  void dispose() {
    _armTimer?.cancel();
    super.dispose();
  }

  void _handleTap() {
    if (entry.confirmLabel == null || _armed) {
      _armTimer?.cancel();
      entry.onTap();
      return;
    }
    setState(() => _armed = true);
    _armTimer?.cancel();
    _armTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _armed = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Color badgeBg;
    final Color badgeFg;
    final Color titleColor;

    if (entry.destructive) {
      badgeBg = scheme.errorContainer;
      badgeFg = scheme.onErrorContainer;
      titleColor = scheme.error;
    } else if (entry.selected) {
      badgeBg = scheme.primary;
      badgeFg = scheme.onPrimary;
      titleColor = scheme.onSurface;
    } else {
      badgeBg = scheme.surfaceContainerHigh;
      badgeFg = scheme.onSurfaceVariant;
      titleColor = scheme.onSurface;
    }

    final effectiveTextAlpha = (rowOpacity * textOpacity).clamp(0.0, 1.0);
    final effectiveBadgeAlpha = hideBadge ? 0.0 : rowOpacity.clamp(0.0, 1.0);

    return Material(
      color: _armed
          ? scheme.errorContainer.withValues(alpha: 0.55 * effectiveTextAlpha)
          : (entry.selected
              ? scheme.primaryContainer
                  .withValues(alpha: 0.35 * effectiveTextAlpha)
              : Colors.transparent),
      animationDuration: const Duration(milliseconds: 160),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _handleTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Row(
              children: [
                if (hideBadge || effectiveBadgeAlpha <= 0.0)
                  const SizedBox(width: 34, height: 34)
                else
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: badgeBg.withValues(
                        alpha: badgeBg.a * effectiveBadgeAlpha,
                      ),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      entry.icon,
                      size: 18,
                      color: badgeFg.withValues(
                        alpha: badgeFg.a * effectiveBadgeAlpha,
                      ),
                    ),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: titleColor.withValues(
                            alpha: titleColor.a * effectiveTextAlpha,
                          ),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        _armed ? entry.confirmLabel! : entry.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: (_armed
                                  ? scheme.error
                                  : scheme.onSurfaceVariant)
                              .withValues(
                            alpha: (_armed
                                    ? scheme.error.a
                                    : scheme.onSurfaceVariant.a) *
                                effectiveTextAlpha,
                          ),
                          fontSize: 11,
                          fontWeight:
                              _armed ? FontWeight.w600 : FontWeight.w400,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
