import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind, lerpDouble;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scroll_animator/scroll_animator.dart';
import '../../l10n/l10n.dart';
import '../../services/sqlite_clipboard_store.dart';
import '../../state/clipboard_controller.dart';
import '../theme/marial_theme.dart';
import '../widgets/marial_button_group.dart';
import '../widgets/marial_interaction.dart';
import '../widgets/marial_popover_shell.dart';

part 'clipboard_swipe_card.dart';
part 'clipboard_entry_card.dart';

class ClipboardPanel extends StatefulWidget {
  const ClipboardPanel({
    super.key,
    required this.controller,
    this.keyboardListenable,
    this.isVirtualKeyboardOpen,
    this.onRequestVirtualKeyboard,
    this.onPasteEntry,
  });

  final ClipboardController controller;
  final Listenable? keyboardListenable;
  final bool Function()? isVirtualKeyboardOpen;
  final VoidCallback? onRequestVirtualKeyboard;
  final Future<void> Function(ClipboardEntry entry)? onPasteEntry;

  @override
  State<ClipboardPanel> createState() => _ClipboardPanelState();
}

class _ClipboardPanelState extends State<ClipboardPanel>
    with SingleTickerProviderStateMixin {
  static const double _chromeHeight = 120.0;
  static const double _unavailableBannerHeight = 40.0;
  static const double _emptyListHeight = 88.0;
  static const double _cardTextWidth = 326.0;
  static const double _editCardHeight = 176.0;
  static const double _imageCardHeight = 164.0;
  static const double _expandedActionsExtraHeight = 48.0;

  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;
  final AnimatedScrollController _listScrollController =
      AnimatedScrollController(animationFactory: const ChromiumImpulse());
  late final AnimationController _heightAnim;
  late final CurvedAnimation _heightCurve;

  TextScaler _textScaler = TextScaler.noScaling;
  bool _depsReady = false;
  double _animStartH = ClipboardController.minPanelHeight.toDouble();
  double _animEndH = ClipboardController.minPanelHeight.toDouble();
  double _currentCardHeight = ClipboardController.minPanelHeight.toDouble();
  double _targetCardHeight = ClipboardController.minPanelHeight.toDouble();
  bool _wasOpen = false;
  int? _lastSyncedInputHeight;

  int? _expandedActionsId;
  int? _editingEntryId;
  TextEditingController? _editController;
  FocusNode? _editFocusNode;
  bool _editTextEmpty = false;
  bool _clearArmed = false;
  Timer? _clearArmTimer;

  void _handleClearUnpinnedTap() {
    if (_clearArmed) {
      _clearArmTimer?.cancel();
      _clearArmTimer = null;
      setState(() => _clearArmed = false);
      widget.controller.clearUnpinned();
      return;
    }
    setState(() => _clearArmed = true);
    _clearArmTimer?.cancel();
    _clearArmTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _clearArmed = false);
    });
  }

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController()
      ..addListener(() {
        widget.controller.setSearchQuery(_searchController.text);
      });
    _searchFocusNode = FocusNode()..addListener(_syncTextInputFocus);
    _heightAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      value: 1.0,
    );
    _heightCurve = CurvedAnimation(
      parent: _heightAnim,
      curve: MarialTheme.motionCurve,
    );
    _heightAnim.addListener(_onHeightTick);
    _heightAnim.addStatusListener(_onHeightStatusChanged);
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextScaler = MediaQuery.textScalerOf(context);
    final scalerChanged = nextScaler != _textScaler;
    _textScaler = nextScaler;
    if (!_depsReady) {
      _depsReady = true;
      _syncCardHeight(forceSnap: true);
    } else if (scalerChanged) {
      _syncCardHeight(forceSnap: !widget.controller.isOpen);
    }
  }

  @override
  void dispose() {
    _clearArmTimer?.cancel();
    widget.controller.removeListener(_onControllerChanged);
    _heightAnim.removeListener(_onHeightTick);
    _heightAnim.removeStatusListener(_onHeightStatusChanged);
    _heightCurve.dispose();
    _heightAnim.dispose();
    _disposeEditState();
    _listScrollController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _syncTextInputFocus() {
    widget.controller.setTextInputFocused(
      _searchFocusNode.hasFocus || (_editFocusNode?.hasFocus ?? false),
    );
  }

  void _onEditTextChanged() {
    final nextEmpty = (_editController?.text ?? '').isEmpty;
    if (nextEmpty != _editTextEmpty && mounted) {
      setState(() {
        _editTextEmpty = nextEmpty;
      });
    }
  }

  void _disposeEditState() {
    final ctrl = _editController;
    final focus = _editFocusNode;
    _editingEntryId = null;
    _editController = null;
    _editFocusNode = null;
    _editTextEmpty = false;
    if (ctrl != null) {
      ctrl.removeListener(_onEditTextChanged);
      ctrl.dispose();
    }
    if (focus != null) {
      focus.removeListener(_syncTextInputFocus);
      focus.dispose();
    }
  }

  void _onHeightTick() {
    final next = lerpDouble(_animStartH, _animEndH, _heightCurve.value)!;
    if ((next - _currentCardHeight).abs() > 0.1 && mounted) {
      setState(() {
        _currentCardHeight = next;
      });
    }
  }

  void _onHeightStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        mounted &&
        widget.controller.isOpen &&
        !widget.controller.popover.isClosing) {
      final rounded = _currentCardHeight.round();
      unawaited(
        widget.controller.popover.updateContentSize(
          width: ClipboardController.panelWidth,
          height: rounded,
          syncBlur: false,
        ),
      );
      widget.controller.popover.setBlurRegion(
        width: ClipboardController.panelWidth,
        height: rounded,
        radius: 22,
      );
      _syncInputRect(rounded);
    }
  }

  void _onControllerChanged() {
    final c = widget.controller;
    if (!c.isMounted) {
      if (_searchController.text.isNotEmpty) {
        _searchController.clear();
      }
      _expandedActionsId = null;
      _disposeEditState();
    } else {
      final ids = c.items.map((e) => e.id).toSet();
      if (_expandedActionsId != null && !ids.contains(_expandedActionsId)) {
        _expandedActionsId = null;
      }
      if (_editingEntryId != null && !ids.contains(_editingEntryId)) {
        _disposeEditState();
      }
    }

    if (!c.isOpen) {
      _editFocusNode?.unfocus();
      _lastSyncedInputHeight = null;
    }
    _syncCardHeight();
  }

  static String _previewText(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), ' ').trim();

  double _measureTargetHeight() {
    final c = widget.controller;
    final items = c.filteredItems;
    final chromeH =
        _chromeHeight + (c.available ? 0.0 : _unavailableBannerHeight);
    final maxH = ClipboardController.panelHeight.toDouble();
    final minH = ClipboardController.minPanelHeight.toDouble();
    final maxListH = math.max(0.0, maxH - chromeH);

    double listH;
    if (items.isEmpty) {
      listH = _emptyListHeight;
    } else {
      listH = 4.0;
      for (var i = 0; i < items.length; i++) {
        if (i > 0) listH += 8.0;
        final entry = items[i];
        double cardH;
        if (entry.id == _editingEntryId) {
          cardH = _editCardHeight;
        } else {
          if (entry.kind == ClipboardEntryKind.image) {
            cardH = _imageCardHeight;
          } else if (entry.kind == ClipboardEntryKind.files) {
            final count = entry.filePaths.length;
            cardH = count <= 1 ? 76.0 : (count == 2 ? 96.0 : 114.0);
          } else {
            final display = _previewText(entry.text ?? '');
            final tp = TextPainter(
              text: TextSpan(
                text: display.isEmpty ? ' ' : display,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              textDirection: TextDirection.ltr,
              textScaler: _textScaler,
              maxLines: 3,
              ellipsis: '...',
            )..layout(maxWidth: _cardTextWidth);
            cardH = math.max(60.0, math.max(18.0, tp.height) + 46.0);
          }
          if (entry.id == _expandedActionsId) {
            cardH += _expandedActionsExtraHeight;
          }
        }
        listH += cardH;
        if (listH >= maxListH) {
          listH = maxListH;
          break;
        }
      }
    }

    return (chromeH + listH).clamp(minH, maxH);
  }

  void _syncInputRect(int height) {
    final c = widget.controller;
    if (!c.isOpen || c.popover.isClosing) return;
    if (_lastSyncedInputHeight == height) return;
    _lastSyncedInputHeight = height;
    c.popover.setInputRect(
      x: 0,
      y: 0,
      width: ClipboardController.panelWidth,
      height: height,
    );
  }

  void _syncCardHeight({bool forceSnap = false}) {
    if (!_depsReady) return;
    final c = widget.controller;
    final isOpen = c.isOpen;
    final justOpened = isOpen && !_wasOpen;
    if (justOpened) {
      _expandedActionsId = null;
      _disposeEditState();
    }
    _wasOpen = isOpen;

    final targetH = _measureTargetHeight();
    final snap = forceSnap || !isOpen || justOpened;

    if (snap) {
      _heightAnim.stop();
      _animStartH = targetH;
      _animEndH = targetH;
      _targetCardHeight = targetH;
      _currentCardHeight = targetH;
    } else if ((targetH - _targetCardHeight).abs() > 0.5) {
      _animStartH = _currentCardHeight;
      _animEndH = targetH;
      _targetCardHeight = targetH;
      _heightAnim.forward(from: 0.0);
    }

    if (isOpen && !c.popover.isClosing) {
      final rounded = targetH.round();
      if (snap || rounded > c.popover.contentHeight) {
        unawaited(
          c.popover.updateContentSize(
            width: ClipboardController.panelWidth,
            height: rounded,
            syncBlur: snap,
          ),
        );
      }
      if (justOpened) {
        _lastSyncedInputHeight = null;
        _syncInputRect(rounded);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              !widget.controller.isOpen ||
              widget.controller.popover.isClosing) {
            return;
          }
          final finalH = _targetCardHeight.round();
          unawaited(
            widget.controller.popover.updateContentSize(
              width: ClipboardController.panelWidth,
              height: finalH,
              syncBlur: true,
            ),
          );
          widget.controller.popover.setInputRect(
            x: 0,
            y: 0,
            width: ClipboardController.panelWidth,
            height: finalH,
          );
          _lastSyncedInputHeight = finalH;
        });
      } else {
        _syncInputRect(rounded);
      }
    }
  }

  void _toggleExpandedActions(ClipboardEntry entry) {
    final nextId = _expandedActionsId == entry.id ? null : entry.id;
    final hadEdit = _editingEntryId != null;
    if (hadEdit) {
      _disposeEditState();
    }
    setState(() {
      _expandedActionsId = nextId;
    });
    if (hadEdit) {
      _syncTextInputFocus();
    }
    _syncCardHeight();
  }

  void _startEdit(ClipboardEntry entry) {
    if (entry.kind != ClipboardEntryKind.text) return;
    _disposeEditState();
    final text = entry.text ?? '';
    final ctrl = TextEditingController(text: text);
    ctrl.selection = TextSelection.fromPosition(
      TextPosition(offset: text.length),
    );
    ctrl.addListener(_onEditTextChanged);
    final focus = FocusNode()..addListener(_syncTextInputFocus);

    setState(() {
      _editingEntryId = entry.id;
      _expandedActionsId = null;
      _editController = ctrl;
      _editFocusNode = focus;
      _editTextEmpty = text.isEmpty;
    });
    _syncCardHeight();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _editingEntryId != entry.id) return;
      _editFocusNode?.requestFocus();
      _syncTextInputFocus();
    });
    widget.onRequestVirtualKeyboard?.call();
  }

  void _cancelEdit() {
    if (_editingEntryId == null) return;
    final scope = _editFocusNode?.enclosingScope;
    _disposeEditState();
    setState(() {});
    _syncTextInputFocus();
    _syncCardHeight();
    if (scope != null && widget.controller.isOpen) {
      scope.requestFocus();
    }
  }

  void _commitEdit() {
    final id = _editingEntryId;
    final text = _editController?.text ?? '';
    if (id == null || text.isEmpty) return;
    widget.controller.updateEntryText(id, text);
    _cancelEdit();
  }

  bool _handleEscape() {
    if (_editingEntryId != null) {
      _cancelEdit();
      return true;
    }
    if (_expandedActionsId != null) {
      setState(() {
        _expandedActionsId = null;
      });
      _syncCardHeight();
      return true;
    }
    if (_searchController.text.isNotEmpty) {
      _searchController.clear();
      _searchFocusNode.requestFocus();
      return true;
    }
    return false;
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '${bytes}B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)}KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB';
  }

  static String _formatTime(int timestampMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final listenables = <Listenable>[
      widget.controller,
      if (widget.keyboardListenable != null) widget.keyboardListenable!,
    ];

    return ListenableBuilder(
      listenable: Listenable.merge(listenables),
      builder: (context, _) {
        final c = widget.controller;
        final items = c.filteredItems;
        final totalCount = c.items.length;
        final hasUnpinned = c.items.any((e) => !e.pinned);
        final autoPaste = widget.isVirtualKeyboardOpen?.call() ?? false;
        final cardWidth = ClipboardController.panelWidth.toDouble();
        final cardHeight = _currentCardHeight;

        return MarialPopoverShell(
          controller: c.popover,
          alignment: Alignment.topRight,
          scaleAlignment: Alignment.topRight,
          borderRadius: 22,
          padding: EdgeInsets.zero,
          clipContent: true,
          cardSize: Size(cardWidth, cardHeight),
          blurBackgroundColor: MarialShadeColors.shadePanel(scheme),
          onEscape: _handleEscape,
          onApplyBlur: () => c.popover.setBlurRegionAsync(
            width: ClipboardController.panelWidth,
            height: _currentCardHeight.round(),
            radius: 22,
          ),
          child: SizedBox(
            width: cardWidth,
            height: cardHeight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 36,
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color:
                                scheme.primaryContainer.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Icon(
                            Icons.content_paste_rounded,
                            size: 16,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  l10n.clipboardTitle,
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (totalCount > 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: MarialShadeColors.surfaceEffect2(
                                      scheme,
                                    ),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    '$totalCount',
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                              if (autoPaste) ...[
                                const SizedBox(width: 6),
                                Tooltip(
                                  message: l10n.clipboardAutoPasteHint,
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: scheme.primaryContainer
                                          .withValues(alpha: 0.8),
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: Icon(
                                      Icons.content_paste_go_rounded,
                                      size: 13,
                                      color: scheme.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        MarialButtonGroup<bool>(
                          expand: false,
                          height: 34,
                          fontSize: 12,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          translucent: true,
                          options: [
                            MarialButtonGroupOption(
                              value: false,
                              label: l10n.clipboardAll,
                            ),
                            MarialButtonGroupOption(
                              value: true,
                              label: l10n.clipboardPinned,
                            ),
                          ],
                          selected: c.pinnedOnly,
                          onChanged: c.setPinnedOnly,
                        ),
                        const SizedBox(width: 6),
                        Tooltip(
                          message: _clearArmed
                              ? l10n.qsPowerConfirm
                              : l10n.clipboardClearUnpinned,
                          child: SizedBox(
                            width: 36,
                            height: 36,
                            child: Material(
                              color: _clearArmed
                                  ? scheme.errorContainer
                                  : Colors.transparent,
                              animationDuration:
                                  const Duration(milliseconds: 160),
                              borderRadius: BorderRadius.circular(10),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: hasUnpinned
                                    ? _handleClearUnpinnedTap
                                    : null,
                                child: Icon(
                                  _clearArmed
                                      ? Icons.delete_forever_rounded
                                      : Icons.cleaning_services_rounded,
                                  size: 17,
                                  color: !hasUnpinned
                                      ? scheme.onSurfaceVariant
                                          .withValues(alpha: 0.35)
                                      : (_clearArmed
                                          ? scheme.onErrorContainer
                                          : scheme.onSurfaceVariant),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!c.available) ...[
                    const SizedBox(height: 8),
                    Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: scheme.errorContainer.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        l10n.clipboardUnavailable,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onErrorContainer,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Expanded(
                    child: items.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.content_paste_off_rounded,
                                  size: 28,
                                  color: scheme.onSurfaceVariant
                                      .withValues(alpha: 0.45),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  totalCount == 0
                                      ? l10n.clipboardEmpty
                                      : l10n.clipboardNoMatches,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant
                                        .withValues(alpha: 0.78),
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: ScrollConfiguration(
                              behavior: ScrollConfiguration.of(context)
                                  .copyWith(scrollbars: false),
                              child: ListView.separated(
                                controller: _listScrollController,
                                padding: EdgeInsets.zero,
                                itemCount: items.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final entry = items[index];
                                final isEditing = _editingEntryId == entry.id;
                                final isActionsExpanded =
                                    _expandedActionsId == entry.id;
                                final VoidCallback? alternateAction = autoPaste
                                    ? () => unawaited(c.selectAndCopy(entry))
                                    : (widget.onPasteEntry != null
                                        ? () => unawaited(
                                            widget.onPasteEntry!(entry))
                                        : null);

                                return _SwipeableClipboardCard(
                                  key: ValueKey('swipe_${entry.id}'),
                                  enabled: !isEditing,
                                  isPinned: entry.pinned,
                                  pinLabel: entry.pinned
                                      ? l10n.clipboardUnpinTooltip
                                      : l10n.clipboardPinTooltip,
                                  deleteLabel: l10n.clipboardDeleteTooltip,
                                  onTogglePin: () => c.togglePin(entry.id),
                                  onDelete: () {
                                    if (_expandedActionsId == entry.id) {
                                      setState(() => _expandedActionsId = null);
                                      _syncCardHeight();
                                    }
                                    c.deleteEntry(entry.id);
                                  },
                                  child: _ClipboardEntryCard(
                                    key: ValueKey(entry.id),
                                    entry: entry,
                                    sizeLabel: _formatBytes(entry.byteSize),
                                    timeLabel: _formatTime(entry.updatedAtMs),
                                    autoPaste: autoPaste,
                                    isActionsExpanded: isActionsExpanded,
                                    isEditing: isEditing,
                                    editController:
                                        isEditing ? _editController : null,
                                    editFocusNode:
                                        isEditing ? _editFocusNode : null,
                                    canSaveEdit: !_editTextEmpty,
                                    onTap: () {
                                      if (isEditing) return;
                                      if (autoPaste &&
                                          widget.onPasteEntry != null) {
                                        unawaited(widget.onPasteEntry!(entry));
                                      } else {
                                        unawaited(c.selectAndCopy(entry));
                                      }
                                    },
                                    onLongPress: () {
                                      if (isEditing) return;
                                      _toggleExpandedActions(entry);
                                    },
                                    onSecondaryTap: () {
                                      if (isEditing) return;
                                      _toggleExpandedActions(entry);
                                    },
                                    onAlternateAction: alternateAction,
                                    onStartEdit:
                                        entry.kind == ClipboardEntryKind.text
                                            ? () => _startEdit(entry)
                                            : null,
                                    onSaveEdit: _commitEdit,
                                    onCancelEdit: _cancelEdit,
                                    onRequestVirtualKeyboard:
                                        widget.onRequestVirtualKeyboard,
                                    onTogglePin: () {
                                      if (_expandedActionsId == entry.id) {
                                        setState(
                                            () => _expandedActionsId = null);
                                        _syncCardHeight();
                                      }
                                      c.togglePin(entry.id);
                                    },
                                    onDelete: () {
                                      if (_expandedActionsId == entry.id) {
                                        setState(
                                            () => _expandedActionsId = null);
                                        _syncCardHeight();
                                      }
                                      c.deleteEntry(entry.id);
                                    },
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 40,
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      onTap: widget.onRequestVirtualKeyboard,
                      textAlignVertical: TextAlignVertical.center,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 13,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: l10n.clipboardSearchHint,
                        hintStyle: TextStyle(
                          color:
                              scheme.onSurfaceVariant.withValues(alpha: 0.68),
                          fontSize: 13,
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 18,
                          color: scheme.onSurfaceVariant,
                        ),
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 38,
                          minHeight: 38,
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? InkWell(
                                onTap: _searchController.clear,
                                borderRadius: BorderRadius.circular(18),
                                child: SizedBox(
                                  width: 34,
                                  height: 34,
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              )
                            : null,
                        suffixIconConstraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 34,
                        ),
                        filled: true,
                        fillColor: MarialShadeColors.surfaceEffect1(scheme),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
