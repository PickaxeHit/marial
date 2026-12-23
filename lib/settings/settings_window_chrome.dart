part of 'settings_app.dart';

class _SettingsWindowTitleBar extends StatelessWidget {
  const _SettingsWindowTitleBar({
    required this.title,
    required this.breadcrumb,
    required this.showBackButton,
    required this.isMaximized,
    required this.isActivated,
    this.canMinimize = false,
    this.canMaximize = true,
    required this.onBack,
    required this.onStartMove,
    this.onMinimize,
    required this.onToggleMaximize,
    required this.onClose,
  });

  final String title;
  final String breadcrumb;
  final bool showBackButton;
  final bool isMaximized;
  final bool isActivated;
  final bool canMinimize;
  final bool canMaximize;
  final VoidCallback onBack;
  final VoidCallback onStartMove;
  final VoidCallback? onMinimize;
  final VoidCallback onToggleMaximize;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fgAlpha = isActivated ? 1.0 : 0.68;

    return Container(
      height: 48,
      padding: const EdgeInsets.only(left: 8, right: 10),
      color: ExpressivePalette.pageBackground(scheme),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) => onStartMove(),
              onDoubleTap: canMaximize ? onToggleMaximize : null,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedOpacity(
                    opacity: fgAlpha,
                    duration: const Duration(milliseconds: 150),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 150),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previous, ?current],
                      ),
                      transitionBuilder: (child, anim) =>
                          FadeTransition(opacity: anim, child: child),
                      child: showBackButton
                          ? InkWell(
                              key: ValueKey('back_$breadcrumb'),
                              onTap: onBack,
                              borderRadius: BorderRadius.circular(18),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color:
                                            ExpressivePalette.cardSurface(scheme),
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: Icon(
                                        Icons.arrow_back_rounded,
                                        size: 18,
                                        color: scheme.onSurface,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        breadcrumb,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: scheme.onSurfaceVariant,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : Row(
                              key: ValueKey('brand_$title'),
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(width: 8),
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF4F7498),
                                    borderRadius: BorderRadius.circular(7.5),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.settings_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.1,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              AnimatedOpacity(
                opacity: fgAlpha,
                duration: const Duration(milliseconds: 150),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (canMinimize && onMinimize != null) ...[
                      _WindowControlButton(
                        icon: Icons.remove_rounded,
                        iconSize: 18,
                        onTap: onMinimize!,
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (canMaximize) ...[
                      _WindowControlButton(
                        icon: isMaximized
                            ? Icons.close_fullscreen_rounded
                            : Icons.open_in_full_rounded,
                        iconSize: 16,
                        onTap: onToggleMaximize,
                      ),
                      const SizedBox(width: 6),
                    ],
                    _WindowControlButton(
                      icon: Icons.close_rounded,
                      iconSize: 18,
                      isClose: true,
                      onTap: onClose,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WindowControlButton extends StatelessWidget {
  const _WindowControlButton({
    required this.icon,
    required this.iconSize,
    required this.onTap,
    this.isClose = false,
  });

  final IconData icon;
  final double iconSize;
  final VoidCallback onTap;
  final bool isClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = ExpressivePalette.cardSurface(scheme);
    return Material(
      color: bg,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: isClose
            ? scheme.errorContainer.withValues(alpha: 0.7)
            : scheme.onSurface.withValues(alpha: 0.08),
        splashColor: isClose
            ? scheme.error.withValues(alpha: 0.25)
            : scheme.primary.withValues(alpha: 0.18),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            icon,
            size: iconSize,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Directional Material 3 Expressive route switcher (push, pop, lateral slide).
/// Never holds GlobalKeys on children so rapid reversals cleanly replace stale exits.
