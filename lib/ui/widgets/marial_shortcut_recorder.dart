import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Maps a Flutter [LogicalKeyboardKey] to a standard XKB / fcitx5 key name.
String formatLogicalKeyName(LogicalKeyboardKey key) {
  if (key == LogicalKeyboardKey.space) return 'space';
  if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
    return 'Return';
  }
  if (key == LogicalKeyboardKey.tab) return 'Tab';
  if (key == LogicalKeyboardKey.escape) return 'Escape';
  if (key == LogicalKeyboardKey.backspace) return 'BackSpace';
  if (key == LogicalKeyboardKey.delete) return 'Delete';
  if (key == LogicalKeyboardKey.arrowUp) return 'Up';
  if (key == LogicalKeyboardKey.arrowDown) return 'Down';
  if (key == LogicalKeyboardKey.arrowLeft) return 'Left';
  if (key == LogicalKeyboardKey.arrowRight) return 'Right';
  if (key == LogicalKeyboardKey.pageUp) return 'Page_Up';
  if (key == LogicalKeyboardKey.pageDown) return 'Page_Down';
  if (key == LogicalKeyboardKey.home) return 'Home';
  if (key == LogicalKeyboardKey.end) return 'End';
  if (key == LogicalKeyboardKey.shiftLeft) return 'Shift_L';
  if (key == LogicalKeyboardKey.shiftRight) return 'Shift_R';
  if (key == LogicalKeyboardKey.controlLeft) return 'Control_L';
  if (key == LogicalKeyboardKey.controlRight) return 'Control_R';
  if (key == LogicalKeyboardKey.altLeft) return 'Alt_L';
  if (key == LogicalKeyboardKey.altRight) return 'Alt_R';
  if (key == LogicalKeyboardKey.metaLeft) return 'Super_L';
  if (key == LogicalKeyboardKey.metaRight) return 'Super_R';
  if (key == LogicalKeyboardKey.capsLock) return 'Caps_Lock';

  final label = key.keyLabel;
  if (label.length == 1) {
    return label.toLowerCase();
  }
  if (label.isNotEmpty) {
    return label.replaceAll(' ', '_');
  }
  return key.debugName ?? '';
}

bool _isModifierKey(LogicalKeyboardKey key) =>
    key == LogicalKeyboardKey.shiftLeft ||
    key == LogicalKeyboardKey.shiftRight ||
    key == LogicalKeyboardKey.controlLeft ||
    key == LogicalKeyboardKey.controlRight ||
    key == LogicalKeyboardKey.altLeft ||
    key == LogicalKeyboardKey.altRight ||
    key == LogicalKeyboardKey.metaLeft ||
    key == LogicalKeyboardKey.metaRight;

/// Opens a modal dialog that listens to keyboard input, records the pressed key
/// combination, freezes on release, and lets the user confirm or re-record.
Future<String?> showMarialShortcutRecorderDialog(
  BuildContext context, {
  required String title,
  required String pressHint,
  required String capturedHint,
  required String cancelLabel,
  required String retryLabel,
  required String confirmLabel,
}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => _ShortcutRecorderDialog(
      title: title,
      pressHint: pressHint,
      capturedHint: capturedHint,
      cancelLabel: cancelLabel,
      retryLabel: retryLabel,
      confirmLabel: confirmLabel,
    ),
  );
}

class _ShortcutRecorderDialog extends StatefulWidget {
  const _ShortcutRecorderDialog({
    required this.title,
    required this.pressHint,
    required this.capturedHint,
    required this.cancelLabel,
    required this.retryLabel,
    required this.confirmLabel,
  });

  final String title;
  final String pressHint;
  final String capturedHint;
  final String cancelLabel;
  final String retryLabel;
  final String confirmLabel;

  @override
  State<_ShortcutRecorderDialog> createState() =>
      _ShortcutRecorderDialogState();
}

class _ShortcutRecorderDialogState extends State<_ShortcutRecorderDialog> {
  final FocusNode _focusNode = FocusNode();
  final Set<LogicalKeyboardKey> _heldKeys = {};
  bool _recording = true;
  String _liveCombo = '';
  String _capturedCombo = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  String _buildComboFromHeld() {
    final hasCtrl = _heldKeys.contains(LogicalKeyboardKey.controlLeft) ||
        _heldKeys.contains(LogicalKeyboardKey.controlRight);
    final hasAlt = _heldKeys.contains(LogicalKeyboardKey.altLeft) ||
        _heldKeys.contains(LogicalKeyboardKey.altRight);
    final hasShift = _heldKeys.contains(LogicalKeyboardKey.shiftLeft) ||
        _heldKeys.contains(LogicalKeyboardKey.shiftRight);
    final hasSuper = _heldKeys.contains(LogicalKeyboardKey.metaLeft) ||
        _heldKeys.contains(LogicalKeyboardKey.metaRight);

    LogicalKeyboardKey? mainKey;
    for (final k in _heldKeys) {
      if (!_isModifierKey(k)) {
        mainKey = k;
        break;
      }
    }

    // Support modifier-only shortcuts (e.g. Shift_L, Control_L) when no non-modifier key was pressed.
    if (mainKey == null) {
      if (_heldKeys.length == 1) {
        return formatLogicalKeyName(_heldKeys.first);
      }
      final parts = <String>[
        if (hasCtrl) 'Control',
        if (hasAlt) 'Alt',
        if (hasShift) 'Shift',
        if (hasSuper) 'Super',
      ];
      return parts.join('+');
    }

    final parts = <String>[
      if (hasCtrl) 'Control',
      if (hasAlt) 'Alt',
      if (hasShift) 'Shift',
      if (hasSuper) 'Super',
      formatLogicalKeyName(mainKey),
    ];
    return parts.where((e) => e.isNotEmpty).join('+');
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (!_recording) return KeyEventResult.ignored;
    if (event is KeyDownEvent) {
      _heldKeys.add(event.logicalKey);
      final combo = _buildComboFromHeld();
      if (combo.isNotEmpty) {
        setState(() {
          _liveCombo = combo;
          _capturedCombo = combo;
        });
      }
      return KeyEventResult.handled;
    }
    if (event is KeyUpEvent) {
      _heldKeys.remove(event.logicalKey);
      if (_heldKeys.isEmpty && _capturedCombo.isNotEmpty) {
        setState(() {
          _recording = false;
          _liveCombo = _capturedCombo;
        });
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.handled;
  }

  void _restartRecording() {
    setState(() {
      _heldKeys.clear();
      _recording = true;
      _liveCombo = '';
      _capturedCombo = '';
    });
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _onKeyEvent,
      child: AlertDialog(
        title: Text(widget.title),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 20,
                ),
                decoration: BoxDecoration(
                  color: _recording
                      ? scheme.primaryContainer.withValues(alpha: 0.45)
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: _liveCombo.isNotEmpty
                    ? Text(
                        _liveCombo,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.keyboard_rounded,
                            size: 18,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              widget.pressHint,
                              textAlign: TextAlign.center,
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
              if (!_recording) ...[
                const SizedBox(height: 10),
                Text(
                  widget.capturedHint,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(widget.cancelLabel),
          ),
          if (!_recording)
            TextButton(
              onPressed: _restartRecording,
              child: Text(widget.retryLabel),
            ),
          FilledButton(
            onPressed: (!_recording && _capturedCombo.isNotEmpty)
                ? () => Navigator.of(context).pop(_capturedCombo)
                : null,
            child: Text(widget.confirmLabel),
          ),
        ],
      ),
    );
  }
}

/// Reusable shortcut list/single-key row where each shortcut pill is directly
/// clickable to re-capture in place, with an inline remove icon and (for
/// multi-binding fields) a compact add button.
class MarialShortcutField extends StatelessWidget {
  const MarialShortcutField({
    super.key,
    required this.label,
    required this.shortcuts,
    required this.multi,
    required this.onChanged,
    required this.captureLabel,
    required this.emptyLabel,
    required this.pressHint,
    required this.capturedHint,
    required this.cancelLabel,
    required this.retryLabel,
    required this.confirmLabel,
  });

  final String label;
  final List<String> shortcuts;
  final bool multi;
  final ValueChanged<List<String>> onChanged;
  final String captureLabel;
  final String emptyLabel;
  final String pressHint;
  final String capturedHint;
  final String cancelLabel;
  final String retryLabel;
  final String confirmLabel;

  Future<void> _capture(BuildContext context, {int? replaceIndex}) async {
    final recorded = await showMarialShortcutRecorderDialog(
      context,
      title: label,
      pressHint: pressHint,
      capturedHint: capturedHint,
      cancelLabel: cancelLabel,
      retryLabel: retryLabel,
      confirmLabel: confirmLabel,
    );
    if (recorded == null || recorded.isEmpty) return;
    if (!multi) {
      onChanged([recorded]);
      return;
    }
    if (replaceIndex != null &&
        replaceIndex >= 0 &&
        replaceIndex < shortcuts.length) {
      final next = List<String>.from(shortcuts);
      next[replaceIndex] = recorded;
      // Deduplicate while preserving order
      final seen = <String>{};
      onChanged([
        for (final k in next)
          if (seen.add(k)) k,
      ]);
      return;
    }
    if (!shortcuts.contains(recorded)) {
      onChanged([...shortcuts, recorded]);
    }
  }

  Widget _buildShortcutPill(
    BuildContext context, {
    required String keyName,
    required int index,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.secondaryContainer.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => _capture(context, replaceIndex: index),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
              child: Text(
                keyName,
                style: TextStyle(
                  color: scheme.onSecondaryContainer,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          InkWell(
            onTap: () {
              final next = [
                for (var i = 0; i < shortcuts.length; i++)
                  if (i != index) shortcuts[i],
              ];
              onChanged(next);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 9, 6),
              child: Icon(
                Icons.close_rounded,
                size: 14,
                color: scheme.onSecondaryContainer.withValues(alpha: 0.78),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPill(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _capture(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.keyboard_rounded,
                size: 15,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                emptyLabel,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAddButton(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: captureLabel,
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.85),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _capture(context),
          child: SizedBox(
            width: 30,
            height: 30,
            child: Icon(
              Icons.add_rounded,
              size: 17,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                label,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          Flexible(
            flex: 6,
            child: Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (shortcuts.isEmpty)
                    _buildEmptyPill(context)
                  else ...[
                    for (var i = 0; i < shortcuts.length; i++)
                      _buildShortcutPill(
                        context,
                        keyName: shortcuts[i],
                        index: i,
                      ),
                    if (multi) _buildAddButton(context),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
