import 'package:material_ui/material_ui.dart';
import '../theme/marial_theme.dart';

class MarialButtonGroupOption<T> {
  const MarialButtonGroupOption({
    required this.value,
    required this.label,
    this.icon,
    this.iconQuarterTurns = 0,
  });

  final T value;
  final String label;
  final IconData? icon;
  final int iconQuarterTurns;
}

/// Material 3 Expressive connected single-select button group.
///
/// Outer ends use full pill corners (`20px`), inner corners use soft `8px`
/// corners separated by a `2px` gap, and the active item smoothly morphs into
/// a full primary pill.
class MarialButtonGroup<T> extends StatelessWidget {
  const MarialButtonGroup({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.expand = true,
    this.height = 40,
    this.fontSize = 13.5,
    this.iconSize = 17,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
    this.translucent = false,
  });

  final List<MarialButtonGroupOption<T>> options;
  final T selected;
  final ValueChanged<T>? onChanged;
  final bool expand;
  final double height;
  final double fontSize;
  final double iconSize;
  final EdgeInsetsGeometry padding;
  final bool translucent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onChanged != null;
    final outerR = Radius.circular(height / 2);
    const innerR = Radius.circular(8);

    Widget buildItem(int i) {
      final opt = options[i];
      final isSelected = opt.value == selected;
      final isFirst = i == 0;
      final isLast = i == options.length - 1;
      final radius = isSelected
          ? BorderRadius.all(outerR)
          : BorderRadius.horizontal(
              left: isFirst ? outerR : innerR,
              right: isLast ? outerR : innerR,
            );
      final bg = isSelected
          ? (enabled
              ? scheme.primary
              : scheme.onSurface.withValues(alpha: 0.14))
          : (translucent
              ? (enabled
                  ? MarialShadeColors.surfaceEffect1(scheme)
                  : MarialShadeColors.unavailableTileBg(scheme))
              : scheme.surfaceContainerHighest.withValues(
                  alpha: enabled ? 0.78 : 0.4,
                ));
      final fg = isSelected
          ? (enabled
              ? scheme.onPrimary
              : scheme.onSurface.withValues(alpha: 0.45))
          : (enabled
              ? scheme.onSurface
              : scheme.onSurfaceVariant.withValues(alpha: 0.45));

      final btn = Material(
        color: bg,
        borderRadius: radius,
        animationDuration: MarialTheme.shortMotion,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? () => onChanged!(opt.value) : null,
          borderRadius: radius,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: padding,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  if (opt.icon != null) ...[
                    opt.iconQuarterTurns != 0
                        ? RotatedBox(
                            quarterTurns: opt.iconQuarterTurns,
                            child: Icon(opt.icon, size: iconSize, color: fg),
                          )
                        : Icon(opt.icon, size: iconSize, color: fg),
                    const SizedBox(width: 5),
                  ],
                  Flexible(
                    child: Text(
                      opt.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: fontSize,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      return expand ? Expanded(child: btn) : btn;
    }

    return Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 2.5),
          buildItem(i),
        ],
      ],
    );
  }
}
