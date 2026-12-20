import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../l10n/l10n.dart';
import '../../services/interaction_preferences.dart';
import '../../services/virtual_keyboard_service.dart';
import '../../state/virtual_keyboard_controller.dart';
import '../theme/marial_theme.dart';

part 'vkb_toolbar_and_candidates.dart';
part 'vkb_layouts.dart';
part 'vkb_keys.dart';

class _KeyPopupState {
  const _KeyPopupState({
    required this.rect,
    required this.label,
    required this.accent,
  });

  final Rect rect;
  final String label;
  final bool accent;
}

class _KeyPopupScope extends InheritedWidget {
  const _KeyPopupScope({
    required this.showPopup,
    required this.hidePopup,
    required this.cardKey,
    required super.child,
  });

  final void Function(Rect localRect, String label, {bool accent}) showPopup;
  final VoidCallback hidePopup;
  final GlobalKey cardKey;

  static _KeyPopupScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_KeyPopupScope>();

  @override
  bool updateShouldNotify(covariant _KeyPopupScope oldWidget) => false;
}

class VirtualKeyboardPanel extends StatefulWidget {
  const VirtualKeyboardPanel({
    super.key,
    required this.controller,
    this.clipboardOpen = false,
    this.onToggleClipboard,
  });

  final VirtualKeyboardController controller;
  final bool clipboardOpen;
  final VoidCallback? onToggleClipboard;

  @override
  State<VirtualKeyboardPanel> createState() => _VirtualKeyboardPanelState();
}

class _VirtualKeyboardPanelState extends State<VirtualKeyboardPanel> {
  static const double _bracketPad = 14.0;
  static const double _preeditHeight = 30.0;
  final GlobalKey _floatingCandidateKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ctrl.updateScreenSize(screenSize);
          if (ctrl.isOpen) {
            final pos = ctrl.position;
            final sz = ctrl.size;
            final pad = ctrl.resizeMode ? _bracketPad : 2.0;
            final topExtra =
                ctrl.fcitx.showPreedit && ctrl.fcitx.preedit.isNotEmpty
                    ? _preeditHeight
                    : 0.0;
            ctrl.syncInputRegion(Rect.fromLTWH(
              pos.dx - pad,
              pos.dy - pad - topExtra,
              sz.width + pad * 2,
              sz.height + pad * 2 + topExtra,
            ));
          } else if (ctrl.showFloatingCandidateBar) {
            final box = _floatingCandidateKey.currentContext?.findRenderObject()
                as RenderBox?;
            if (box != null && box.hasSize) {
              final topLeft = box.localToGlobal(Offset.zero);
              ctrl.syncInputRegion(
                Rect.fromLTWH(
                  topLeft.dx - 4,
                  topLeft.dy - 4,
                  box.size.width + 8,
                  box.size.height + 8,
                ),
              );
            }
          }
        });

        if (!ctrl.isMounted) {
          if (ctrl.showFloatingCandidateBar) {
            return Stack(
              children: [
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24, left: 24, right: 24),
                    child: _PhysicalImeCandidateBar(
                      key: _floatingCandidateKey,
                      controller: ctrl,
                    ),
                  ),
                ),
              ],
            );
          }
          return const SizedBox.shrink();
        }

        final sz = ctrl.size;
        final showPreeditChip =
            ctrl.fcitx.showPreedit && ctrl.fcitx.preedit.isNotEmpty;
        final topExtra = showPreeditChip ? _preeditHeight : 0.0;
        const pad = _bracketPad;

        final keyboardBody = RepaintBoundary(
          child: AnimatedOpacity(
            opacity: ctrl.isOpen ? 1.0 : 0.0,
            duration: VirtualKeyboardController.animationDuration,
            curve: MarialTheme.motionCurve,
            child: AnimatedScale(
              scale: ctrl.isOpen ? 1.0 : 0.95,
              duration: VirtualKeyboardController.animationDuration,
              curve: MarialTheme.motionCurve,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (showPreeditChip)
                    Positioned(
                      left: pad + 24,
                      top: pad,
                      child: _PreeditChip(text: ctrl.fcitx.preedit),
                    ),
                  Positioned(
                    left: pad,
                    top: pad + topExtra,
                    width: sz.width,
                    height: sz.height,
                    child: _KeyboardCard(
                      controller: ctrl,
                      clipboardOpen: widget.clipboardOpen,
                      onToggleClipboard: widget.onToggleClipboard,
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: topExtra,
                    width: sz.width + pad * 2,
                    height: sz.height + pad * 2,
                    child: IgnorePointer(
                      ignoring: !ctrl.resizeMode,
                      child: AnimatedOpacity(
                        opacity: ctrl.resizeMode ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 180),
                        curve: MarialTheme.motionCurve,
                        child: AnimatedScale(
                          scale: ctrl.resizeMode ? 1.0 : 0.94,
                          duration: const Duration(milliseconds: 180),
                          curve: MarialTheme.motionCurve,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              _ResizeCornerHandle(
                                alignment: Alignment.topLeft,
                                top: 0,
                                left: 0,
                                onDrag: (d) =>
                                    ctrl.resizeBy(dLeft: d.dx, dTop: d.dy),
                              ),
                              _ResizeCornerHandle(
                                alignment: Alignment.topRight,
                                top: 0,
                                right: 0,
                                onDrag: (d) =>
                                    ctrl.resizeBy(dRight: d.dx, dTop: d.dy),
                              ),
                              _ResizeCornerHandle(
                                alignment: Alignment.bottomLeft,
                                bottom: 0,
                                left: 0,
                                onDrag: (d) => ctrl.resizeBy(
                                  dLeft: d.dx,
                                  dBottom: d.dy,
                                ),
                              ),
                              _ResizeCornerHandle(
                                alignment: Alignment.bottomRight,
                                bottom: 0,
                                right: 0,
                                onDrag: (d) => ctrl.resizeBy(
                                  dRight: d.dx,
                                  dBottom: d.dy,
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
            ),
          ),
        );

        return ValueListenableBuilder<int>(
          valueListenable: ctrl.positionTick,
          child: keyboardBody,
          builder: (context, _, cachedChild) {
            final pos = ctrl.position;
            if (ctrl.isOpen) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted || !ctrl.isOpen) return;
                final p = ctrl.position;
                final s = ctrl.size;
                final activePad = ctrl.resizeMode ? _bracketPad : 2.0;
                final activeTopExtra =
                    ctrl.fcitx.showPreedit && ctrl.fcitx.preedit.isNotEmpty
                        ? _preeditHeight
                        : 0.0;
                ctrl.syncInputRegion(Rect.fromLTWH(
                  p.dx - activePad,
                  p.dy - activePad - activeTopExtra,
                  s.width + activePad * 2,
                  s.height + activePad * 2 + activeTopExtra,
                ));
              });
            }
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: pos.dx - pad,
                  top: pos.dy - pad - topExtra,
                  width: sz.width + pad * 2,
                  height: sz.height + pad * 2 + topExtra,
                  child: cachedChild!,
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _PreeditChip extends StatelessWidget {
  const _PreeditChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cardBg = Color.alphaBlend(
      scheme.surfaceTint.withValues(alpha: 0.04),
      scheme.surfaceContainerLow,
    );
    final borderSide = BorderSide(
      color: scheme.outlineVariant.withValues(alpha: 0.28),
      width: 1,
    );
    return Container(
      height: _VirtualKeyboardPanelState._preeditHeight,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
        border: Border(
          top: borderSide,
          left: borderSide,
          right: borderSide,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'NotoSans',
          fontFamilyFallback: const ['NotoSansCJK'],
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: scheme.onSurface,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }
}

/// Reusable embedded view of the real Marial virtual keyboard card.
///
/// Used by overlays such as the lock screen and polkit authentication dialog
/// so they share the exact same layout, theme, popups, and key behavior as the
/// desktop VKB without spawning a separate Wayland layer surface.
class VirtualKeyboardCard extends StatelessWidget {
  const VirtualKeyboardCard({
    super.key,
    required this.controller,
    this.width,
    this.height,
  });

  final VirtualKeyboardController controller;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final sz = controller.size;
        return SizedBox(
          width: width ?? sz.width,
          height: height ?? sz.height,
          child: _KeyboardCard(controller: controller),
        );
      },
    );
  }
}

class _KeyboardCard extends StatefulWidget {
  const _KeyboardCard({
    required this.controller,
    this.clipboardOpen = false,
    this.onToggleClipboard,
  });

  final VirtualKeyboardController controller;
  final bool clipboardOpen;
  final VoidCallback? onToggleClipboard;

  @override
  State<_KeyboardCard> createState() => _KeyboardCardState();
}

class _KeyboardCardState extends State<_KeyboardCard> {
  final GlobalKey _cardKey = GlobalKey();
  _KeyPopupState? _popup;

  void _showPopup(Rect localRect, String label, {bool accent = false}) {
    setState(() {
      _popup = _KeyPopupState(rect: localRect, label: label, accent: accent);
    });
  }

  void _hidePopup() {
    if (_popup != null) {
      setState(() => _popup = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ctrl = widget.controller;
    final cardBg = Color.alphaBlend(
      scheme.surfaceTint.withValues(alpha: 0.04),
      scheme.surfaceContainerLow,
    );

    return _KeyPopupScope(
      showPopup: _showPopup,
      hidePopup: _hidePopup,
      cardKey: _cardKey,
      child: Stack(
        key: _cardKey,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.28),
                    width: 1,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                    child: Column(
                      children: [
                        Expanded(
                          child: Listener(
                            behavior: HitTestBehavior.translucent,
                            onPointerDown: (_) {
                              if (ctrl.resizeMode) {
                                ctrl.setResizeMode(false);
                              }
                            },
                            child: Column(
                              children: [
                                if (ctrl.candidatesExpanded && ctrl.isComposing)
                                  Expanded(
                                    child: _ExpandedCandidatesView(
                                      controller: ctrl,
                                    ),
                                  )
                                else ...[
                                  SizedBox(
                                    height: 40,
                                    child: _buildTopStrip(ctrl),
                                  ),
                                  const SizedBox(height: 4),
                                  Expanded(child: _buildKeyArea(ctrl)),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (!ctrl.isEmbedded) ...[
                          const SizedBox(height: 6),
                          _BottomHandleRow(controller: ctrl),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_popup != null) _buildPopupBubble(context, _popup!),
        ],
      ),
    );
  }

  Widget _buildTopStrip(VirtualKeyboardController ctrl) {
    if (ctrl.layout == KeyboardLayout.textEdit) {
      return _TextEditHeader(controller: ctrl);
    }
    if (ctrl.isComposing) {
      return _CandidateStrip(controller: ctrl);
    }
    return _ToolbarStrip(
      controller: ctrl,
      clipboardOpen: widget.clipboardOpen,
      onToggleClipboard: widget.onToggleClipboard,
    );
  }

  Widget _buildKeyArea(VirtualKeyboardController ctrl) {
    return switch (ctrl.layout) {
      KeyboardLayout.pinyin => _AlphaKeyArea(controller: ctrl, isPinyin: true),
      KeyboardLayout.english =>
        _AlphaKeyArea(controller: ctrl, isPinyin: false),
      KeyboardLayout.numpad => _NumpadKeyArea(controller: ctrl),
      KeyboardLayout.symbols1 => _Symbols1KeyArea(controller: ctrl),
      KeyboardLayout.symbols2 => _Symbols2KeyArea(controller: ctrl),
      KeyboardLayout.textEdit => _TextEditKeyArea(controller: ctrl),
      KeyboardLayout.tkl87 => _Tkl87KeyArea(controller: ctrl),
    };
  }

  Widget _buildPopupBubble(BuildContext context, _KeyPopupState popup) {
    final scheme = Theme.of(context).colorScheme;
    final bubbleW = (popup.rect.width + 12).clamp(44.0, 68.0);
    const bubbleH = 52.0;
    final left = popup.rect.center.dx - bubbleW / 2;
    final top = popup.rect.top - bubbleH - 6;

    return Positioned(
      left: left,
      top: top,
      width: bubbleW,
      height: bubbleH,
      child: IgnorePointer(
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: popup.accent
                ? scheme.primaryContainer
                : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: popup.accent
                  ? scheme.primary.withValues(alpha: 0.5)
                  : scheme.outlineVariant.withValues(alpha: 0.45),
              width: 1,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Text(
            popup.label,
            style: TextStyle(
              fontFamily: 'NotoSans',
              fontFamilyFallback: const ['NotoSansCJK'],
              fontSize: 24,
              fontWeight: FontWeight.w500,
              color:
                  popup.accent ? scheme.onPrimaryContainer : scheme.onSurface,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    );
  }
}
