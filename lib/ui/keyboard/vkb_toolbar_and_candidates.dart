part of 'virtual_keyboard_panel.dart';

class _TextEditHeader extends StatelessWidget {
  const _TextEditHeader({required this.controller});

  final VirtualKeyboardController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        _KeyTouch(
          onTap: controller.returnToAlpha,
          borderRadius: BorderRadius.circular(18),
          baseColor: scheme.surfaceContainerHigh,
          pressedColor: scheme.secondaryContainer,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(
              Icons.arrow_back_rounded,
              size: 19,
              color: scheme.onSurface,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          AppLocalizations.of(context).vkbTextEditTitle,
          style: TextStyle(
            fontFamily: 'NotoSans',
            fontFamilyFallback: const ['NotoSansCJK'],
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: scheme.onSurface,
            decoration: TextDecoration.none,
          ),
        ),
        const Spacer(),
        _ToolbarIcon(
          icon: Icons.keyboard_hide_rounded,
          color: scheme.onSurfaceVariant,
          background: scheme.surfaceContainerHigh,
          onTap: controller.close,
        ),
      ],
    );
  }
}

class _ToolbarStrip extends StatelessWidget {
  const _ToolbarStrip({
    required this.controller,
    this.clipboardOpen = false,
    this.onToggleClipboard,
  });

  final VirtualKeyboardController controller;
  final bool clipboardOpen;
  final VoidCallback? onToggleClipboard;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = scheme.onSurfaceVariant;
    final activeBg = scheme.secondaryContainer;
    final activeFg = scheme.onSecondaryContainer;
    final isTkl = controller.layout == KeyboardLayout.tkl87;

    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ModifierChip(
                  label: 'Esc',
                  active: false,
                  onTap: () => controller.pressEvdevKey(EvdevKey.esc),
                ),
                if (!isTkl) ...[
                  const SizedBox(width: 4),
                  _ModifierChip(
                    label: 'Tab',
                    active: false,
                    onTap: () => controller.pressEvdevKey(EvdevKey.tab),
                  ),
                ],
                const SizedBox(width: 4),
                _ModifierChip(
                  label: 'Ctrl',
                  active: controller.ctrlActive,
                  onTap: controller.toggleCtrl,
                ),
                const SizedBox(width: 4),
                _ModifierChip(
                  label: 'Alt',
                  active: controller.altActive,
                  onTap: controller.toggleAlt,
                ),
                const SizedBox(width: 4),
                _ModifierChip(
                  label: 'Super',
                  active: controller.superActive,
                  onTap: controller.toggleSuper,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        if (!isTkl) ...[
          _ToolbarIcon(
            icon: Icons.open_with_rounded,
            color: fg,
            onTap: () => controller.setLayout(KeyboardLayout.textEdit),
          ),
          const SizedBox(width: 2),
        ],
        _ToolbarChip(
          label: isTkl ? AppLocalizations.of(context).vkbCompactChip : '87',
          active: isTkl,
          onTap: controller.toggleTkl87,
        ),
        if (!isTkl) ...[
          const SizedBox(width: 2),
          _ToolbarIcon(
            icon: Icons.dialpad_rounded,
            color: controller.layout == KeyboardLayout.numpad ? activeFg : fg,
            background: controller.layout == KeyboardLayout.numpad
                ? activeBg
                : Colors.transparent,
            onTap: () {
              if (controller.layout == KeyboardLayout.numpad) {
                controller.returnToAlpha();
              } else {
                controller.setLayout(KeyboardLayout.numpad);
              }
            },
          ),
        ],
        const SizedBox(width: 2),
        _ToolbarIcon(
          icon: Icons.keyboard_hide_rounded,
          color: fg,
          background: scheme.surfaceContainerHigh,
          onTap: controller.close,
        ),
      ],
    );
  }
}

class _ModifierChip extends StatelessWidget {
  const _ModifierChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _KeyTouch(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      baseColor: active ? scheme.primaryContainer : scheme.surfaceContainerHigh,
      pressedColor: scheme.secondaryContainer,
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'NotoSans',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color:
                active ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

class _ToolbarChip extends StatelessWidget {
  const _ToolbarChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _KeyTouch(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      baseColor: active ? scheme.secondaryContainer : Colors.transparent,
      pressedColor: scheme.onSurface.withValues(alpha: 0.14),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'NotoSans',
            fontFamilyFallback: const ['NotoSansCJK'],
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color:
                active ? scheme.onSecondaryContainer : scheme.onSurfaceVariant,
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

class _ToolbarIcon extends StatelessWidget {
  const _ToolbarIcon({
    required this.icon,
    required this.color,
    required this.onTap,
    this.background = Colors.transparent,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _KeyTouch(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      baseColor: background,
      pressedColor:
          Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.14),
      child: SizedBox(
        width: 34,
        height: 34,
        child: Icon(icon, size: 19, color: color),
      ),
    );
  }
}

class _PackedCandidate {
  const _PackedCandidate({
    required this.index,
    required this.text,
    required this.width,
  });

  final int index;
  final String text;
  final double width;
}

double _estimateCandidateWidth(
  String text, {
  required double fontSize,
  required double minWidth,
  required double hPad,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'NotoSans',
        fontFamilyFallback: const ['NotoSansCJK'],
        fontSize: fontSize,
        fontWeight: FontWeight.w500,
      ),
    ),
    maxLines: 1,
    textDirection: TextDirection.ltr,
  )..layout();
  return (painter.width + hPad).clamp(minWidth, double.infinity);
}

List<_PackedCandidate> _packSingleRow(
  List<String> candidates, {
  required int startIndex,
  required double maxWidth,
  required double fontSize,
  required double minItemWidth,
  required double hPad,
  int maxItems = 8,
}) {
  final row = <_PackedCandidate>[];
  var used = 0.0;
  for (int i = startIndex; i < candidates.length && row.length < maxItems; i++) {
    final w = _estimateCandidateWidth(
      candidates[i],
      fontSize: fontSize,
      minWidth: minItemWidth,
      hPad: hPad,
    );
    final divider = row.isEmpty ? 0.0 : 1.0;
    if (row.isNotEmpty && used + divider + w > maxWidth) break;
    row.add(_PackedCandidate(index: i, text: candidates[i], width: w));
    used += divider + w;
  }
  return row;
}

class _CandidateStrip extends StatelessWidget {
  const _CandidateStrip({required this.controller});

  final VirtualKeyboardController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final candidates = controller.fcitx.candidates;

    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final row = _packSingleRow(
                candidates,
                startIndex: 0,
                maxWidth: constraints.maxWidth,
                fontSize: 18,
                minItemWidth: 64,
                hPad: 24,
                maxItems: 7,
              );
              return _PackedCandidateRow(
                items: row,
                controller: controller,
                highlightFirst: true,
                fontSize: 18,
              );
            },
          ),
        ),
        _KeyTouch(
          onTap: controller.toggleCandidatesExpanded,
          borderRadius: BorderRadius.circular(18),
          baseColor: Colors.transparent,
          pressedColor: scheme.secondaryContainer,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 22,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _PackedCandidateRow extends StatelessWidget {
  const _PackedCandidateRow({
    required this.items,
    required this.controller,
    required this.fontSize,
    this.highlightFirst = false,
  });

  final List<_PackedCandidate> items;
  final VirtualKeyboardController controller;
  final double fontSize;
  final bool highlightFirst;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (items.isEmpty) return const SizedBox.shrink();

    return Row(
      children: [
        for (int i = 0; i < items.length; i++) ...[
          if (i > 0)
            Center(
              child: Container(
                width: 1,
                height: 18,
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
          Expanded(
            flex: items[i].width.round().clamp(1, 1000),
            child: _KeyTouch(
              onTap: () => controller.selectCandidate(items[i].index),
              borderRadius: BorderRadius.circular(10),
              baseColor: Colors.transparent,
              pressedColor: scheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Center(
                  child: Text(
                    items[i].text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'NotoSans',
                      fontFamilyFallback: const ['NotoSansCJK'],
                      fontSize: fontSize,
                      fontWeight: highlightFirst && items[i].index == 0
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: highlightFirst && items[i].index == 0
                          ? scheme.primary
                          : scheme.onSurface,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ExpandedCandidatesView extends StatefulWidget {
  const _ExpandedCandidatesView({required this.controller});

  final VirtualKeyboardController controller;

  @override
  State<_ExpandedCandidatesView> createState() =>
      _ExpandedCandidatesViewState();
}

class _ExpandedCandidatesViewState extends State<_ExpandedCandidatesView> {
  final List<int> _offsetHistory = [];
  int _offset = 0;
  List<String>? _lastCandidates;
  int _lastPrefetchLen = -1;

  bool _isPrefixOf(List<String>? prev, List<String> next) {
    if (prev == null || prev.isEmpty || next.length < prev.length) {
      return false;
    }
    for (int i = 0; i < prev.length; i++) {
      if (prev[i] != next[i]) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final controller = widget.controller;
    final candidates = controller.fcitx.candidates;
    if (!_isPrefixOf(_lastCandidates, candidates)) {
      _offset = 0;
      _offsetHistory.clear();
      _lastPrefetchLen = -1;
    }
    _lastCandidates = candidates;

    final tonalBg = Color.alphaBlend(
      scheme.primary.withValues(alpha: 0.14),
      scheme.surfaceContainerHighest,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        const rightColWidth = 56.0;
        const gap = 8.0;
        final topAvailW = (constraints.maxWidth - 36.0).clamp(120.0, 2000.0);
        final gridAvailW =
            (constraints.maxWidth - rightColWidth - gap).clamp(120.0, 2000.0);

        final topRow = _packSingleRow(
          candidates,
          startIndex: _offset,
          maxWidth: topAvailW,
          fontSize: 18,
          minItemWidth: 72,
          hPad: 26,
          maxItems: 5,
        );

        final bodyRows = <List<_PackedCandidate>>[];
        var cursor = _offset + topRow.length;
        for (int r = 0; r < 4 && cursor < candidates.length; r++) {
          final row = _packSingleRow(
            candidates,
            startIndex: cursor,
            maxWidth: gridAvailW,
            fontSize: 18,
            minItemWidth: 62,
            hPad: 22,
            maxItems: 6,
          );
          if (row.isEmpty) break;
          bodyRows.add(row);
          cursor += row.length;
        }

        final hasLocalPrev = _offsetHistory.isNotEmpty;
        final hasLocalNext = cursor < candidates.length;
        final hasPrev = hasLocalPrev || controller.fcitx.hasPrev;
        final hasNext = hasLocalNext || controller.fcitx.hasNext;

        // Prefetch next batch before reaching the tail of the buffer so every
        // page stays completely filled across all 4 rows without trailing gaps.
        if (controller.fcitx.hasNext &&
            (candidates.length - cursor) < 32 &&
            _lastPrefetchLen != candidates.length) {
          _lastPrefetchLen = candidates.length;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) controller.candidatesPageDown();
          });
        }

        void onPrev() {
          if (hasLocalPrev) {
            setState(() => _offset = _offsetHistory.removeLast());
          } else if (controller.fcitx.hasPrev) {
            controller.candidatesPageUp();
          }
        }

        void onNext() {
          if (hasLocalNext) {
            setState(() {
              _offsetHistory.add(_offset);
              _offset = cursor;
            });
          } else if (controller.fcitx.hasNext) {
            controller.candidatesPageDown();
          }
        }

        return Column(
          children: [
            SizedBox(
              height: 40,
              child: Row(
                children: [
                  Expanded(
                    child: _PackedCandidateRow(
                      items: topRow,
                      controller: controller,
                      highlightFirst: _offset == 0,
                      fontSize: 18,
                    ),
                  ),
                  _KeyTouch(
                    onTap: controller.toggleCandidatesExpanded,
                    borderRadius: BorderRadius.circular(18),
                    baseColor: Colors.transparent,
                    pressedColor: scheme.secondaryContainer,
                    child: SizedBox(
                      width: 36,
                      height: 36,
                      child: Icon(
                        Icons.keyboard_arrow_up_rounded,
                        size: 22,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        for (int r = 0; r < 4; r++) ...[
                          if (r > 0) const SizedBox(height: 4),
                          Expanded(
                            child: r < bodyRows.length
                                ? _PackedCandidateRow(
                                    items: bodyRows[r],
                                    controller: controller,
                                    fontSize: 18,
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: gap),
                  SizedBox(
                    width: rightColWidth,
                    child: Column(
                      children: [
                        Expanded(
                          child: _KeyTouch(
                            onTap: hasPrev ? onPrev : () {},
                            borderRadius: BorderRadius.circular(12),
                            baseColor: tonalBg,
                            pressedColor: hasPrev
                                ? scheme.primary.withValues(alpha: 0.35)
                                : tonalBg,
                            child: Center(
                              child: Icon(
                                Icons.arrow_drop_up_rounded,
                                size: 28,
                                color: hasPrev
                                    ? scheme.onSecondaryContainer
                                    : scheme.onSurfaceVariant
                                        .withValues(alpha: 0.35),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: _KeyTouch(
                            onTap: hasNext ? onNext : () {},
                            borderRadius: BorderRadius.circular(12),
                            baseColor: tonalBg,
                            pressedColor: hasNext
                                ? scheme.primary.withValues(alpha: 0.35)
                                : tonalBg,
                            child: Center(
                              child: Icon(
                                Icons.arrow_drop_down_rounded,
                                size: 28,
                                color: hasNext
                                    ? scheme.onSecondaryContainer
                                    : scheme.onSurfaceVariant
                                        .withValues(alpha: 0.35),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: _RepeatableActionKey(
                            icon: Icons.backspace_outlined,
                            onFire: () =>
                                controller.pressEvdevKey(EvdevKey.backspace),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: _ActionKey(
                            icon: Icons.keyboard_return_rounded,
                            pill: true,
                            primary: true,
                            onTap: () =>
                                controller.pressEvdevKey(EvdevKey.enter),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BottomHandleRow extends StatelessWidget {
  const _BottomHandleRow({required this.controller});

  final VirtualKeyboardController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 26,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => controller.setResizeMode(true),
              onPanUpdate: (details) => controller.moveBy(details.delta),
              onPanEnd: (_) => controller.setResizeMode(true),
              child: Center(
                child: Container(
                  width: 84,
                  height: 5,
                  decoration: BoxDecoration(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: IgnorePointer(
              ignoring: !controller.resizeMode,
              child: AnimatedOpacity(
                opacity: controller.resizeMode ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                curve: MarialTheme.motionCurve,
                child: _KeyTouch(
                  onTap: controller.resetGeometry,
                  borderRadius: BorderRadius.circular(99),
                  baseColor: scheme.surfaceContainerHighest,
                  pressedColor: scheme.secondaryContainer,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.refresh_rounded,
                          size: 14,
                          color: scheme.onSurface,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          AppLocalizations.of(context).vkbReset,
                          style: TextStyle(
                            fontFamily: 'NotoSans',
                            fontFamilyFallback: const ['NotoSansCJK'],
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: scheme.onSurface,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResizeCornerHandle extends StatelessWidget {
  const _ResizeCornerHandle({
    required this.alignment,
    required this.onDrag,
    this.top,
    this.bottom,
    this.left,
    this.right,
  });

  final Alignment alignment;
  final ValueChanged<Offset> onDrag;
  final double? top;
  final double? bottom;
  final double? left;
  final double? right;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    const visualSize = 48.0;
    const hitSize = 28.0;
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      width: visualSize,
      height: visualSize,
      child: Stack(
        children: [
          IgnorePointer(
            child: CustomPaint(
              size: const Size(visualSize, visualSize),
              painter:
                  _CornerBracketPainter(alignment: alignment, color: color),
            ),
          ),
          Positioned(
            top: top != null ? 0 : null,
            bottom: bottom != null ? 0 : null,
            left: left != null ? 0 : null,
            right: right != null ? 0 : null,
            width: hitSize,
            height: hitSize,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (details) => onDrag(details.delta),
            ),
          ),
        ],
      ),
    );
  }
}

class _CornerBracketPainter extends CustomPainter {
  _CornerBracketPainter({required this.alignment, required this.color});

  final Alignment alignment;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;

    // Outside _KeyboardCard's 24px borderRadius at _bracketPad=14.
    const inset = 2.0;
    const r = 34.0;
    const arm = 5.0;
    final path = Path();

    if (alignment == Alignment.topLeft) {
      final cx = inset + r;
      final cy = inset + r;
      path.moveTo(inset, cy + arm);
      path.lineTo(inset, cy);
      path.arcTo(
        Rect.fromCircle(center: Offset(cx, cy), radius: r),
        math.pi,
        math.pi / 2,
        false,
      );
      path.lineTo(cx + arm, inset);
    } else if (alignment == Alignment.topRight) {
      final rx = size.width - inset;
      final cx = rx - r;
      final cy = inset + r;
      path.moveTo(cx - arm, inset);
      path.lineTo(cx, inset);
      path.arcTo(
        Rect.fromCircle(center: Offset(cx, cy), radius: r),
        -math.pi / 2,
        math.pi / 2,
        false,
      );
      path.lineTo(rx, cy + arm);
    } else if (alignment == Alignment.bottomLeft) {
      final by = size.height - inset;
      final cx = inset + r;
      final cy = by - r;
      path.moveTo(inset, cy - arm);
      path.lineTo(inset, cy);
      path.arcTo(
        Rect.fromCircle(center: Offset(cx, cy), radius: r),
        math.pi,
        -math.pi / 2,
        false,
      );
      path.lineTo(cx + arm, by);
    } else {
      final rx = size.width - inset;
      final by = size.height - inset;
      final cx = rx - r;
      final cy = by - r;
      path.moveTo(cx - arm, by);
      path.lineTo(cx, by);
      path.arcTo(
        Rect.fromCircle(center: Offset(cx, cy), radius: r),
        math.pi / 2,
        -math.pi / 2,
        false,
      );
      path.lineTo(rx, cy - arm);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CornerBracketPainter oldDelegate) =>
      oldDelegate.alignment != alignment || oldDelegate.color != color;
}
