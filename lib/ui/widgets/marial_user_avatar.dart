import 'dart:io';

import 'package:material_ui/material_ui.dart';

/// Displays the user's configured avatar image, or a primary-colored circular
/// placeholder showing the first character of the display name / username.
class MarialUserAvatar extends StatelessWidget {
  const MarialUserAvatar({
    super.key,
    required this.initial,
    this.avatarPath = '',
    this.size = 96,
    this.borderColor,
    this.borderWidth = 0,
  });

  final String initial;
  final String avatarPath;
  final double size;
  final Color? borderColor;
  final double borderWidth;

  Widget _buildPlaceholder(ColorScheme scheme) {
    return ColoredBox(
      color: scheme.primary,
      child: Center(
        child: Text(
          initial.isNotEmpty ? initial : '?',
          style: TextStyle(
            color: scheme.onPrimary,
            fontFamily: 'NotoSans',
            fontFamilyFallback: const ['NotoSansCJK'],
            fontSize: size * 0.44,
            fontWeight: FontWeight.w600,
            height: 1.0,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final trimmed = avatarPath.trim();
    final hasFile = trimmed.isNotEmpty && File(trimmed).existsSync();

    final content = hasFile
        ? Image.file(
            File(trimmed),
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) => _buildPlaceholder(scheme),
          )
        : _buildPlaceholder(scheme);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: (borderColor != null && borderWidth > 0)
            ? Border.all(color: borderColor!, width: borderWidth)
            : null,
      ),
      child: ClipOval(
        child: SizedBox(
          width: size,
          height: size,
          child: content,
        ),
      ),
    );
  }
}
