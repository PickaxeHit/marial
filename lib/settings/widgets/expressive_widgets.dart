import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../ui/widgets/marial_slider.dart';

/// AOSP Material 3 Expressive Settings palette helpers.
///
/// Matches Android 16 Settings visual hierarchy:
/// - Deep neutral surface background (`#141218` dark / `#F4F3F7` light)
/// - Grouped card segments with `2px` vertical spacing and large outer radii (`22px`)
/// - Pastel circular icon badges (`40px`) on category rows
class ExpressivePalette {
  ExpressivePalette._();

  static Color pageBackground(ColorScheme scheme) =>
      scheme.brightness == Brightness.dark
          ? scheme.surfaceContainerLowest
          : scheme.surfaceContainerLow;

  static Color cardSurface(ColorScheme scheme) =>
      scheme.brightness == Brightness.dark
          ? scheme.surfaceContainer
          : scheme.surfaceContainerLowest;

  static Color searchBarSurface(ColorScheme scheme) =>
      scheme.brightness == Brightness.dark
          ? scheme.surfaceContainerHigh
          : scheme.surfaceContainerHighest;
}

class ExpressiveBadgeColors {
  const ExpressiveBadgeColors(this.background, this.foreground);
  final Color background;
  final Color foreground;

  static ExpressiveBadgeColors resolve(
    ColorScheme scheme,
    Color darkBg,
    Color lightBg,
  ) {
    final isDark = scheme.brightness == Brightness.dark;
    final bg = isDark ? darkBg : lightBg;
    return ExpressiveBadgeColors(bg, const Color(0xFF16161B));
  }
}

/// Groups preference rows vertically with a crisp `2px` divider gap and
/// AOSP Material 3 Expressive outer `22px` corners + inner `4px` corners.
class ExpressiveSettingsGroup extends StatelessWidget {
  const ExpressiveSettingsGroup({
    super.key,
    required this.children,
  });

  final List<Widget> children;

  static BorderRadius radiusFor(int index, int count) {
    if (count <= 1) return BorderRadius.circular(22);
    if (index == 0) {
      return const BorderRadius.vertical(
        top: Radius.circular(22),
        bottom: Radius.circular(4),
      );
    }
    if (index == count - 1) {
      return const BorderRadius.vertical(
        top: Radius.circular(4),
        bottom: Radius.circular(22),
      );
    }
    return BorderRadius.circular(4);
  }

  @override
  Widget build(BuildContext context) {
    final visible = children;
    if (visible.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final cardBg = ExpressivePalette.cardSurface(scheme);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < visible.length; i++) ...[
          if (i > 0) const SizedBox(height: 2),
          _ExpressiveSegmentScope(
            borderRadius: radiusFor(i, visible.length),
            backgroundColor: cardBg,
            child: visible[i],
          ),
        ],
      ],
    );
  }
}

class _ExpressiveSegmentScope extends InheritedWidget {
  const _ExpressiveSegmentScope({
    required this.borderRadius,
    required this.backgroundColor,
    required super.child,
  });

  final BorderRadius borderRadius;
  final Color backgroundColor;

  static _ExpressiveSegmentScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ExpressiveSegmentScope>();

  @override
  bool updateShouldNotify(_ExpressiveSegmentScope oldWidget) =>
      borderRadius != oldWidget.borderRadius ||
      backgroundColor != oldWidget.backgroundColor;
}

class ExpressiveHighlightScope extends InheritedWidget {
  const ExpressiveHighlightScope({
    super.key,
    required this.nonce,
    required this.targetId,
    required super.child,
  });

  final int nonce;
  final String targetId;

  static ExpressiveHighlightScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ExpressiveHighlightScope>();

  @override
  bool updateShouldNotify(ExpressiveHighlightScope oldWidget) =>
      nonce != oldWidget.nonce || targetId != oldWidget.targetId;
}

class _ExpressivePulseTintScope extends InheritedWidget {
  const _ExpressivePulseTintScope({
    required this.intensity,
    required super.child,
  });

  final double intensity;

  static double intensityOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_ExpressivePulseTintScope>()
          ?.intensity ??
      0.0;

  @override
  bool updateShouldNotify(_ExpressivePulseTintScope oldWidget) =>
      intensity != oldWidget.intensity;
}

/// Wraps a settings item/card and smoothly pulses a subtle surface highlight
/// 3 times when opened directly from Quick Settings or an external app.
/// The tint blends directly into [ExpressiveSegmentCard]'s own surface so it
/// naturally follows any corner radius without borders or shape mismatch.
class ExpressiveHighlightPulse extends StatefulWidget {
  const ExpressiveHighlightPulse({
    super.key,
    required this.targetId,
    this.isDefault = false,
    required this.child,
  });

  final String targetId;
  final bool isDefault;
  final Widget child;

  @override
  State<ExpressiveHighlightPulse> createState() =>
      _ExpressiveHighlightPulseState();
}

class _ExpressiveHighlightPulseState extends State<ExpressiveHighlightPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  int _lastPlayedNonce = 0;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1650),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = ExpressiveHighlightScope.maybeOf(context);
    if (scope == null || scope.nonce <= 0 || scope.nonce == _lastPlayedNonce) {
      return;
    }
    final matches = scope.targetId.isEmpty
        ? widget.isDefault
        : scope.targetId == widget.targetId;
    if (matches) {
      _lastPlayedNonce = scope.nonce;
      _anim.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      child: widget.child,
      builder: (context, child) {
        final wave = _anim.isAnimating
            ? math
                .sin(((_anim.value * 3.0) - (_anim.value * 3.0).floor()) *
                    math.pi)
                .clamp(0.0, 1.0)
            : 0.0;
        return _ExpressivePulseTintScope(
          intensity: wave,
          child: child!,
        );
      },
    );
  }
}

class ExpressiveSegmentCard extends StatelessWidget {
  const ExpressiveSegmentCard({
    super.key,
    this.color,
    this.selected = false,
    this.selectedBorderRadius,
    this.onTap,
    this.rippleRadius,
    required this.child,
  });

  /// Fixed spark radius for cards whose size changes while the ripple plays
  /// (e.g. expandable detail cards).
  final double? rippleRadius;
  final Color? color;
  final bool selected;
  final BorderRadius? selectedBorderRadius;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scope = _ExpressiveSegmentScope.maybeOf(context);
    final baseRadius = scope?.borderRadius ?? BorderRadius.circular(22);
    final effectiveRadius =
        selected ? (selectedBorderRadius ?? baseRadius) : baseRadius;
    final defaultBg = scope?.backgroundColor ??
        ExpressivePalette.cardSurface(scheme);
    final baseBg = color ??
        (selected
            ? scheme.secondaryContainer.withValues(alpha: 0.78)
            : defaultBg);
    final pulseIntensity = _ExpressivePulseTintScope.intensityOf(context);
    final bg = pulseIntensity > 0.001
        ? Color.alphaBlend(
            scheme.primary.withValues(alpha: 0.16 * pulseIntensity),
            baseBg,
          )
        : baseBg;

    return Material(
      color: bg,
      borderRadius: effectiveRadius,
      animationDuration: pulseIntensity > 0.001
          ? Duration.zero
          : const Duration(milliseconds: 160),
      clipBehavior: Clip.antiAlias,
      child: onTap != null
          ? InkWell(
              borderRadius: effectiveRadius,
              radius: rippleRadius,
              onTap: onTap,
              child: child,
            )
          : child,
    );
  }
}

class ExpressiveCategoryTile extends StatelessWidget {
  const ExpressiveCategoryTile({
    super.key,
    required this.icon,
    required this.badgeColors,
    required this.title,
    this.subtitle,
    this.selected = false,
    required this.onTap,
  });

  final IconData icon;
  final ExpressiveBadgeColors badgeColors;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExpressiveSegmentCard(
      selected: selected,
      selectedBorderRadius: BorderRadius.circular(28),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: badgeColors.background,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                icon,
                size: 21,
                color: badgeColors.foreground,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected
                          ? scheme.onSecondaryContainer
                          : scheme.onSurface,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      height: 1.25,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected
                            ? scheme.onSecondaryContainer.withValues(alpha: 0.82)
                            : scheme.onSurfaceVariant,
                        fontSize: 12.5,
                        height: 1.25,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ExpressivePreferenceTile extends StatelessWidget {
  const ExpressivePreferenceTile({
    super.key,
    this.leadingIcon,
    this.leadingWidget,
    required this.title,
    this.subtitle,
    this.trailing,
    this.highlightColor,
    this.onTap,
  });

  final IconData? leadingIcon;
  final Widget? leadingWidget;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Color? highlightColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExpressiveSegmentCard(
      color: highlightColor,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            if (leadingWidget != null) ...[
              leadingWidget!,
              const SizedBox(width: 14),
            ] else if (leadingIcon != null) ...[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: Icon(
                  leadingIcon,
                  size: 19,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      height: 1.25,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

class ExpressiveSwitchTile extends StatelessWidget {
  const ExpressiveSwitchTile({
    super.key,
    this.leadingIcon,
    required this.title,
    this.subtitle,
    required this.value,
    this.enabled = true,
    required this.onChanged,
  });

  final IconData? leadingIcon;
  final String title;
  final String? subtitle;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return ExpressivePreferenceTile(
      leadingIcon: leadingIcon,
      title: title,
      subtitle: subtitle,
      onTap: enabled ? () => onChanged(!value) : null,
      trailing: Switch(
        value: value,
        onChanged: enabled ? onChanged : null,
      ),
    );
  }
}

class ExpressiveSliderTile extends StatelessWidget {
  const ExpressiveSliderTile({
    super.key,
    this.leadingIcon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.onDragStateChanged,
    this.trailingLabel,
  });

  final IconData? leadingIcon;
  final String title;
  final double value;
  final ValueChanged<double> onChanged;
  final VoidCallback? onChangeEnd;
  final ValueChanged<bool>? onDragStateChanged;
  final String? trailingLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pct = trailingLabel ?? '${(value.clamp(0.0, 1.0) * 100).round()}%';

    return ExpressiveSegmentCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (leadingIcon != null) ...[
                  Icon(leadingIcon, size: 19, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  pct,
                  style: TextStyle(
                    color: scheme.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            MarialSlider(
              value: value.clamp(0.0, 1.0),
              onChanged: onChanged,
              onChangeEnd: onChangeEnd,
              onDragStateChanged: onDragStateChanged,
              showValueIndicator: false,
              inactiveColor: scheme.surfaceContainerHighest,
            ),
          ],
        ),
      ),
    );
  }
}

class ExpressiveSectionLabel extends StatelessWidget {
  const ExpressiveSectionLabel({
    super.key,
    required this.label,
    this.trailing,
  });

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: scheme.primary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class ExpressivePageHeader extends StatelessWidget {
  const ExpressivePageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (onBack != null) ...[
            Material(
              color: ExpressivePalette.cardSurface(scheme),
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onBack,
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(
                    Icons.arrow_back_rounded,
                    size: 20,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                    height: 1.18,
                    letterSpacing: -0.3,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class ExpressiveSearchBar extends StatelessWidget {
  const ExpressiveSearchBar({
    super.key,
    required this.controller,
    required this.hintText,
    this.focusNode,
  });

  final TextEditingController controller;
  final String hintText;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasText = controller.text.isNotEmpty;
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: ExpressivePalette.searchBarSurface(scheme),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
          width: 1,
        ),
      ),
      alignment: Alignment.center,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        textAlignVertical: TextAlignVertical.center,
        style: TextStyle(color: scheme.onSurface, fontSize: 15),
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          hintText: hintText,
          hintStyle: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 15,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 16, right: 10),
            child: Icon(
              Icons.search_rounded,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 46,
            minHeight: 46,
          ),
          suffixIcon: hasText
              ? IconButton(
                  onPressed: controller.clear,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }
}

String formatStorageBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  var val = bytes / 1024.0;
  var idx = 0;
  while (val >= 1024.0 && idx < units.length - 1) {
    val /= 1024.0;
    idx++;
  }
  final decimals = val >= 100 ? 0 : (val >= 10 ? 1 : 2);
  return '${val.toStringAsFixed(math.min(decimals, 2))} ${units[idx]}';
}
