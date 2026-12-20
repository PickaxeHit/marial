part of 'clipboard_panel.dart';

class _ClipboardEntryCard extends StatefulWidget {
  const _ClipboardEntryCard({
    super.key,
    required this.entry,
    required this.sizeLabel,
    required this.timeLabel,
    required this.autoPaste,
    required this.isActionsExpanded,
    required this.isEditing,
    this.editController,
    this.editFocusNode,
    this.canSaveEdit = true,
    required this.onTap,
    required this.onLongPress,
    required this.onSecondaryTap,
    this.onAlternateAction,
    this.onStartEdit,
    required this.onSaveEdit,
    required this.onCancelEdit,
    this.onRequestVirtualKeyboard,
    required this.onTogglePin,
    required this.onDelete,
  });

  final ClipboardEntry entry;
  final String sizeLabel;
  final String timeLabel;
  final bool autoPaste;
  final bool isActionsExpanded;
  final bool isEditing;
  final TextEditingController? editController;
  final FocusNode? editFocusNode;
  final bool canSaveEdit;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onSecondaryTap;
  final VoidCallback? onAlternateAction;
  final VoidCallback? onStartEdit;
  final VoidCallback onSaveEdit;
  final VoidCallback onCancelEdit;
  final VoidCallback? onRequestVirtualKeyboard;
  final VoidCallback onTogglePin;
  final VoidCallback onDelete;

  @override
  State<_ClipboardEntryCard> createState() => _ClipboardEntryCardState();
}

class _ClipboardEntryCardState extends State<_ClipboardEntryCard> {
  bool _hovered = false;

  void _updateHover(PointerEvent event) {
    final isPointer = event.kind == PointerDeviceKind.mouse ||
        event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;
    if (_hovered != isPointer && mounted) {
      setState(() => _hovered = isPointer);
    }
  }

  void _clearHover() {
    if (_hovered && mounted) {
      setState(() => _hovered = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final entry = widget.entry;
    final isImage = entry.kind == ClipboardEntryKind.image;
    final isFiles = entry.kind == ClipboardEntryKind.files;
    final canEdit = entry.kind == ClipboardEntryKind.text;
    final text = entry.text ?? '';
    final preview = _ClipboardPanelState._previewText(text);
    final filePaths = isFiles ? entry.filePaths : const <String>[];
    final richTag = entry.richFormatTag;
    final metaLabel = isImage
        ? '${l10n.clipboardImageLabel(widget.sizeLabel)} · ${widget.timeLabel}'
        : (isFiles
            ? '${filePaths.length} ${filePaths.length == 1 ? 'file' : 'files'} · ${widget.timeLabel}'
            : '${l10n.clipboardCharsCount(text.length)} · ${widget.timeLabel}');

    final cardColor = widget.isEditing
        ? MarialShadeColors.surfaceEffect1(scheme)
        : (entry.pinned
            ? scheme.primaryContainer.withValues(alpha: 0.28)
            : MarialShadeColors.surfaceEffect1(scheme));
    final borderColor = widget.isEditing
        ? scheme.primary.withValues(alpha: 0.7)
        : (entry.pinned
            ? scheme.primary.withValues(alpha: 0.42)
            : MarialShadeColors.panelBorder(scheme));

    final showHoverPill =
        _hovered && !widget.isEditing && !widget.isActionsExpanded;

    final altIcon = widget.autoPaste
        ? Icons.content_copy_rounded
        : Icons.content_paste_go_rounded;
    final altTooltip = widget.autoPaste
        ? l10n.clipboardCopyTooltip
        : l10n.clipboardPasteTooltip;
    final pinIcon =
        entry.pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined;
    final pinTooltip =
        entry.pinned ? l10n.clipboardUnpinTooltip : l10n.clipboardPinTooltip;

    return MouseRegion(
      onEnter: _updateHover,
      onHover: _updateHover,
      onExit: (_) => _clearHover(),
      child: Stack(
        children: [
          Material(
            color: cardColor,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: MarialPointerAction(
              enabled: !widget.isEditing,
              onPrimary: widget.onTap,
              onSecondary: widget.onSecondaryTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 60),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor, width: 1),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: widget.isEditing &&
                        widget.editController != null &&
                        widget.editFocusNode != null
                    ? _buildInlineEditor(context, scheme, l10n)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isImage && entry.imageBytes != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: Container(
                                height: 116,
                                width: double.infinity,
                                color: scheme.surfaceContainerHighest
                                    .withValues(alpha: 0.4),
                                child: Image.memory(
                                  entry.imageBytes!,
                                  fit: BoxFit.cover,
                                  cacheWidth: 640,
                                  errorBuilder: (_, _, _) => Container(
                                    height: 116,
                                    color: scheme.surfaceContainerHighest,
                                    alignment: Alignment.center,
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      size: 22,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else if (isFiles)
                            _buildFilesPreview(scheme, filePaths)
                          else
                            Text(
                              preview.isEmpty ? ' ' : preview,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSurface,
                                fontSize: 13,
                                height: 1.35,
                              ),
                            ),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 16,
                            child: Row(
                              children: [
                                if (entry.pinned) ...[
                                  Icon(
                                    Icons.push_pin_rounded,
                                    size: 11.5,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                if (richTag != null) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 0.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scheme.secondaryContainer
                                          .withValues(alpha: 0.72),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      richTag,
                                      style: TextStyle(
                                        color: scheme.onSecondaryContainer,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                Expanded(
                                  child: Text(
                                    metaLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant
                                          .withValues(alpha: 0.78),
                                      fontSize: 11,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (widget.isActionsExpanded) ...[
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 40,
                              child: Row(
                                children: [
                                  if (widget.onAlternateAction != null) ...[
                                    Expanded(
                                      child: _ExpandedActionButton(
                                        icon: altIcon,
                                        label: altTooltip,
                                        backgroundColor: scheme.primaryContainer
                                            .withValues(alpha: 0.76),
                                        foregroundColor:
                                            scheme.onPrimaryContainer,
                                        onTap: widget.onAlternateAction!,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  if (canEdit &&
                                      widget.onStartEdit != null) ...[
                                    Expanded(
                                      child: _ExpandedActionButton(
                                        icon: Icons.edit_outlined,
                                        label: l10n.clipboardEditTooltip,
                                        backgroundColor:
                                            MarialShadeColors.surfaceEffect2(
                                          scheme,
                                        ),
                                        foregroundColor: scheme.onSurface,
                                        onTap: widget.onStartEdit!,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Expanded(
                                    child: _ExpandedActionButton(
                                      icon: pinIcon,
                                      label: pinTooltip,
                                      backgroundColor: entry.pinned
                                          ? scheme.primaryContainer
                                              .withValues(alpha: 0.68)
                                          : MarialShadeColors.surfaceEffect2(
                                              scheme,
                                            ),
                                      foregroundColor: entry.pinned
                                          ? scheme.onPrimaryContainer
                                          : scheme.onSurface,
                                      onTap: widget.onTogglePin,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: _ExpandedActionButton(
                                      icon: Icons.delete_outline_rounded,
                                      label: l10n.clipboardDeleteTooltip,
                                      backgroundColor: scheme.errorContainer
                                          .withValues(alpha: 0.76),
                                      foregroundColor: scheme.onErrorContainer,
                                      onTap: widget.onDelete,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ),
          Positioned(
            top: 6,
            right: 6,
            child: IgnorePointer(
              ignoring: !showHoverPill,
              child: AnimatedOpacity(
                opacity: showHoverPill ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutCubic,
                child: AnimatedScale(
                  scale: showHoverPill ? 1.0 : 0.85,
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOutCubic,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Material(
                        color: scheme.secondaryContainer,
                        elevation: 2,
                        shadowColor: Colors.black.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(11),
                        clipBehavior: Clip.antiAlias,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.onAlternateAction != null)
                              _HoverPillButton(
                                icon: altIcon,
                                tooltip: altTooltip,
                                color: widget.autoPaste
                                    ? scheme.onSecondaryContainer
                                    : scheme.primary,
                                onTap: widget.onAlternateAction!,
                              ),
                            if (canEdit && widget.onStartEdit != null)
                              _HoverPillButton(
                                icon: Icons.edit_outlined,
                                tooltip: l10n.clipboardEditTooltip,
                                color: scheme.onSecondaryContainer,
                                onTap: widget.onStartEdit!,
                              ),
                            _HoverPillButton(
                              icon: pinIcon,
                              tooltip: pinTooltip,
                              color: entry.pinned
                                  ? scheme.primary
                                  : scheme.onSecondaryContainer,
                              onTap: widget.onTogglePin,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Material(
                        color: scheme.errorContainer,
                        elevation: 2,
                        shadowColor: Colors.black.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(11),
                        clipBehavior: Clip.antiAlias,
                        child: _HoverPillButton(
                          icon: Icons.delete_outline_rounded,
                          tooltip: l10n.clipboardDeleteTooltip,
                          color: scheme.onErrorContainer,
                          onTap: widget.onDelete,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilesPreview(ColorScheme scheme, List<String> paths) {
    final shown = paths.take(3).toList(growable: false);
    final overflow = paths.length - shown.length;
    String displayName(String path) {
      final clean = path.endsWith('/') && path.length > 1
          ? path.substring(0, path.length - 1)
          : path;
      final idx = clean.lastIndexOf('/');
      return idx >= 0 && idx + 1 < clean.length
          ? clean.substring(idx + 1)
          : clean;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < shown.length; i++) ...[
          if (i > 0) const SizedBox(height: 3),
          Row(
            children: [
              Icon(
                Icons.description_outlined,
                size: 15,
                color: scheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  displayName(shown[i]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (overflow > 0)
          Padding(
            padding: const EdgeInsets.only(top: 2, left: 21),
            child: Text(
              '+$overflow',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildInlineEditor(
    BuildContext context,
    ColorScheme scheme,
    AppLocalizations l10n,
  ) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter, control: true):
            widget.onSaveEdit,
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: widget.editController,
            focusNode: widget.editFocusNode,
            minLines: 3,
            maxLines: 4,
            keyboardType: TextInputType.multiline,
            onTap: widget.onRequestVirtualKeyboard,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 13,
              height: 1.35,
            ),
            decoration: InputDecoration(
              isDense: true,
              hintText: l10n.clipboardEditHint,
              hintStyle: TextStyle(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.65),
                fontSize: 12.5,
              ),
              filled: true,
              fillColor: MarialShadeColors.surfaceEffect1(scheme),
              contentPadding: const EdgeInsets.all(10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.4),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.4),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: scheme.primary,
                  width: 1.4,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Material(
                  color: MarialShadeColors.surfaceEffect2(scheme),
                  borderRadius: BorderRadius.circular(9),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: widget.onCancelEdit,
                    child: Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      child: Text(
                        l10n.clipboardCancel,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: widget.canSaveEdit
                      ? scheme.primary
                      : MarialShadeColors.unavailableTileBg(scheme),
                  borderRadius: BorderRadius.circular(9),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: widget.canSaveEdit ? widget.onSaveEdit : null,
                    child: Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.center,
                      child: Text(
                        l10n.clipboardSave,
                        style: TextStyle(
                          color: widget.canSaveEdit
                              ? scheme.onPrimary
                              : scheme.onSurfaceVariant.withValues(alpha: 0.45),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HoverPillButton extends StatelessWidget {
  const _HoverPillButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 30,
            height: 30,
            child: Icon(icon, size: 16, color: color),
          ),
        ),
      ),
    );
  }
}

class _ExpandedActionButton extends StatelessWidget {
  const _ExpandedActionButton({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 40,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 15, color: foregroundColor),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foregroundColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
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
