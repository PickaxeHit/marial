part of 'virtual_keyboard_panel.dart';

// ---------------------------------------------------------------------------
// 7 Layouts: Pinyin, English, Numpad, Symbols 1, Symbols 2, TextEdit, TKL 87
// ---------------------------------------------------------------------------

class _AlphaSpec {
  const _AlphaSpec(this.label, this.keycode, this.hint);
  final String label;
  final int keycode;
  final String hint;
}

class _AlphaKeyArea extends StatelessWidget {
  const _AlphaKeyArea({
    required this.controller,
    required this.isPinyin,
  });

  final VirtualKeyboardController controller;
  final bool isPinyin;

  static const List<_AlphaSpec> _row1 = [
    _AlphaSpec('q', EvdevKey.q, '1'),
    _AlphaSpec('w', EvdevKey.w, '2'),
    _AlphaSpec('e', EvdevKey.e, '3'),
    _AlphaSpec('r', EvdevKey.r, '4'),
    _AlphaSpec('t', EvdevKey.t, '5'),
    _AlphaSpec('y', EvdevKey.y, '6'),
    _AlphaSpec('u', EvdevKey.u, '7'),
    _AlphaSpec('i', EvdevKey.i, '8'),
    _AlphaSpec('o', EvdevKey.o, '9'),
    _AlphaSpec('p', EvdevKey.p, '0'),
  ];

  static const List<_AlphaSpec> _row2 = [
    _AlphaSpec('a', EvdevKey.a, '@'),
    _AlphaSpec('s', EvdevKey.s, '#'),
    _AlphaSpec('d', EvdevKey.d, '\$'),
    _AlphaSpec('f', EvdevKey.f, '_'),
    _AlphaSpec('g', EvdevKey.g, '&'),
    _AlphaSpec('h', EvdevKey.h, '-'),
    _AlphaSpec('j', EvdevKey.j, '+'),
    _AlphaSpec('k', EvdevKey.k, '('),
    _AlphaSpec('l', EvdevKey.l, ')'),
  ];

  static const List<_AlphaSpec> _row3Pinyin = [
    _AlphaSpec('z', EvdevKey.z, '`'),
    _AlphaSpec('x', EvdevKey.x, '"'),
    _AlphaSpec('c', EvdevKey.c, '.'),
    _AlphaSpec('v', EvdevKey.v, ':'),
    _AlphaSpec('b', EvdevKey.b, ';'),
    _AlphaSpec('n', EvdevKey.n, '!'),
    _AlphaSpec('m', EvdevKey.m, '?'),
  ];

  static const List<_AlphaSpec> _row3English = [
    _AlphaSpec('z', EvdevKey.z, '*'),
    _AlphaSpec('x', EvdevKey.x, '"'),
    _AlphaSpec('c', EvdevKey.c, "'"),
    _AlphaSpec('v', EvdevKey.v, ':'),
    _AlphaSpec('b', EvdevKey.b, ';'),
    _AlphaSpec('n', EvdevKey.n, '!'),
    _AlphaSpec('m', EvdevKey.m, '?'),
  ];

  @override
  Widget build(BuildContext context) {
    final shifted = controller.isLettersUpper;
    final row3 = isPinyin ? _row3Pinyin : _row3English;
    final showWordSep = isPinyin && controller.isComposing;

    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              for (int i = 0; i < _row1.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  child: _LetterKey(
                    label: shifted
                        ? _row1[i].label.toUpperCase()
                        : _row1[i].label,
                    hint: _row1[i].hint,
                    onTap: () => controller.pressAlphaKey(_row1[i].keycode),
                    onLongPress: () => controller.pressSymbol(_row1[i].hint),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            children: [
              const Spacer(flex: 5),
              for (int i = 0; i < _row2.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  flex: 10,
                  child: _LetterKey(
                    label: shifted
                        ? _row2[i].label.toUpperCase()
                        : _row2[i].label,
                    hint: _row2[i].hint,
                    onTap: () => controller.pressAlphaKey(_row2[i].keycode),
                    onLongPress: () => controller.pressSymbol(_row2[i].hint),
                  ),
                ),
              ],
              const Spacer(flex: 5),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            children: [
              Expanded(
                flex: 15,
                child: showWordSep
                    ? _ActionKey(
                        label: AppLocalizations.of(context).vkbWordSep,
                        onTap: () =>
                            controller.pressEvdevKey(EvdevKey.apostrophe),
                      )
                    : _ShiftKey(
                        state: controller.shiftState,
                        onTap: controller.cycleShift,
                      ),
              ),
              const SizedBox(width: 5),
              for (int i = 0; i < row3.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  flex: 10,
                  child: _LetterKey(
                    label:
                        shifted ? row3[i].label.toUpperCase() : row3[i].label,
                    hint: row3[i].hint,
                    onTap: () => controller.pressAlphaKey(row3[i].keycode),
                    onLongPress: () => controller.pressSymbol(row3[i].hint),
                  ),
                ),
              ],
              const SizedBox(width: 5),
              Expanded(
                flex: 15,
                child: _RepeatableActionKey(
                  icon: Icons.backspace_outlined,
                  onFire: () => controller.pressEvdevKey(EvdevKey.backspace),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            children: [
              Expanded(
                flex: 14,
                child: _ActionKey(
                  label: '?123',
                  pill: true,
                  onTap: () => controller.setLayout(KeyboardLayout.symbols1),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 10,
                child: _CommaKey(
                  onTap: () => controller.pressEvdevKey(EvdevKey.comma),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 10,
                child: _ActionKey(
                  icon: Icons.language_rounded,
                  onTap: controller.toggleLanguage,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 42,
                child: _SpacebarKey(
                  label: controller.imDisplayName,
                  onTap: () => controller.pressEvdevKey(EvdevKey.space),
                  onCursorStep: (dir) => controller.pressEvdevKey(
                    dir < 0 ? EvdevKey.left : EvdevKey.right,
                    consumeModifiers: false,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 10,
                child: _ActionKey(
                  label: isPinyin ? '。' : '.',
                  onTap: () => controller.pressEvdevKey(EvdevKey.dot),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 14,
                child: _ActionKey(
                  icon: Icons.keyboard_return_rounded,
                  pill: true,
                  primary: true,
                  onTap: () => controller.pressEvdevKey(EvdevKey.enter),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TextEditKeyArea extends StatelessWidget {
  const _TextEditKeyArea({required this.controller});

  final VirtualKeyboardController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tonalBg = Color.alphaBlend(
      scheme.primary.withValues(alpha: 0.14),
      scheme.surfaceContainerHighest,
    );

    return Column(
      children: [
        Expanded(
          flex: 3,
          child: Row(
            children: [
              // Tall Left Arrow
              Expanded(
                flex: 22,
                child: _RepeatableActionKey(
                  icon: Icons.chevron_left_rounded,
                  iconSize: 28,
                  baseColor: scheme.surfaceContainerHigh,
                  iconColor: scheme.onSurface,
                  onFire: () => controller.pressNavKey(EvdevKey.left),
                ),
              ),
              const SizedBox(width: 6),
              // Center: Up, Select toggle, Down
              Expanded(
                flex: 22,
                child: Column(
                  children: [
                    Expanded(
                      child: _RepeatableActionKey(
                        icon: Icons.keyboard_arrow_up_rounded,
                        iconSize: 26,
                        baseColor: scheme.surfaceContainerHigh,
                        iconColor: scheme.onSurface,
                        onFire: () => controller.pressNavKey(EvdevKey.up),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: _KeyTouch(
                        onTap: controller.toggleSelectMode,
                        borderRadius: BorderRadius.circular(12),
                        baseColor: controller.selectMode
                            ? scheme.primaryContainer
                            : scheme.surfaceContainerHigh,
                        pressedColor: scheme.secondaryContainer,
                        child: Center(
                          child: Text(
                            AppLocalizations.of(context).vkbSelect,
                            style: TextStyle(
                              fontFamily: 'NotoSans',
                              fontFamilyFallback: const ['NotoSansCJK'],
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: controller.selectMode
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurface,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: _RepeatableActionKey(
                        icon: Icons.keyboard_arrow_down_rounded,
                        iconSize: 26,
                        baseColor: scheme.surfaceContainerHigh,
                        iconColor: scheme.onSurface,
                        onFire: () => controller.pressNavKey(EvdevKey.down),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              // Tall Right Arrow
              Expanded(
                flex: 22,
                child: _RepeatableActionKey(
                  icon: Icons.chevron_right_rounded,
                  iconSize: 28,
                  baseColor: scheme.surfaceContainerHigh,
                  iconColor: scheme.onSurface,
                  onFire: () => controller.pressNavKey(EvdevKey.right),
                ),
              ),
              const SizedBox(width: 6),
              // Right actions: Select All, Copy, Paste
              Expanded(
                flex: 22,
                child: Column(
                  children: [
                    Expanded(
                      child: _ActionKey(
                        label: AppLocalizations.of(context).vkbSelectAll,
                        onTap: () => controller.pressEvdevKey(
                          EvdevKey.a,
                          ctrl: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: _ActionKey(
                        label: AppLocalizations.of(context).vkbCopy,
                        onTap: () => controller.pressEvdevKey(
                          EvdevKey.c,
                          ctrl: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: _ActionKey(
                        label: AppLocalizations.of(context).vkbPaste,
                        onTap: () => controller.pressEvdevKey(
                          EvdevKey.v,
                          ctrl: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          flex: 1,
          child: Row(
            children: [
              Expanded(
                flex: 33,
                child: _KeyTouch(
                  onTap: () => controller.pressNavKey(EvdevKey.home),
                  borderRadius: BorderRadius.circular(12),
                  baseColor: scheme.surfaceContainerHigh,
                  pressedColor: scheme.secondaryContainer,
                  child: Center(
                    child: Icon(
                      Icons.first_page_rounded,
                      size: 24,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 33,
                child: _KeyTouch(
                  onTap: () => controller.pressNavKey(EvdevKey.end),
                  borderRadius: BorderRadius.circular(12),
                  baseColor: scheme.surfaceContainerHigh,
                  pressedColor: scheme.secondaryContainer,
                  child: Center(
                    child: Icon(
                      Icons.last_page_rounded,
                      size: 24,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 22,
                child: _RepeatableActionKey(
                  icon: Icons.backspace_outlined,
                  baseColor: tonalBg,
                  iconColor: scheme.onSecondaryContainer,
                  onFire: () => controller.pressEvdevKey(EvdevKey.backspace),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Tkl87KeyArea extends StatelessWidget {
  const _Tkl87KeyArea({required this.controller});

  final VirtualKeyboardController controller;

  static const _numRow = [
    ('`', '~', EvdevKey.grave),
    ('1', '!', EvdevKey.digit1),
    ('2', '@', EvdevKey.digit2),
    ('3', '#', EvdevKey.digit3),
    ('4', '\$', EvdevKey.digit4),
    ('5', '%', EvdevKey.digit5),
    ('6', '^', EvdevKey.digit6),
    ('7', '&', EvdevKey.digit7),
    ('8', '*', EvdevKey.digit8),
    ('9', '(', EvdevKey.digit9),
    ('0', ')', EvdevKey.digit0),
    ('-', '_', EvdevKey.minus),
    ('=', '+', EvdevKey.equal),
  ];

  static const _qRow = <(String, String?, int)>[
    ('q', null, EvdevKey.q),
    ('w', null, EvdevKey.w),
    ('e', null, EvdevKey.e),
    ('r', null, EvdevKey.r),
    ('t', null, EvdevKey.t),
    ('y', null, EvdevKey.y),
    ('u', null, EvdevKey.u),
    ('i', null, EvdevKey.i),
    ('o', null, EvdevKey.o),
    ('p', null, EvdevKey.p),
    ('[', '{', EvdevKey.leftBrace),
    (']', '}', EvdevKey.rightBrace),
    ('\\', '|', EvdevKey.backslash),
  ];

  static const _aRow = <(String, String?, int)>[
    ('a', null, EvdevKey.a),
    ('s', null, EvdevKey.s),
    ('d', null, EvdevKey.d),
    ('f', null, EvdevKey.f),
    ('g', null, EvdevKey.g),
    ('h', null, EvdevKey.h),
    ('j', null, EvdevKey.j),
    ('k', null, EvdevKey.k),
    ('l', null, EvdevKey.l),
    (';', ':', EvdevKey.semicolon),
    ("'", '"', EvdevKey.apostrophe),
  ];

  static const _zRow = <(String, String?, int)>[
    ('z', null, EvdevKey.z),
    ('x', null, EvdevKey.x),
    ('c', null, EvdevKey.c),
    ('v', null, EvdevKey.v),
    ('b', null, EvdevKey.b),
    ('n', null, EvdevKey.n),
    ('m', null, EvdevKey.m),
    (',', '<', EvdevKey.comma),
    ('.', '>', EvdevKey.dot),
    ('/', '?', EvdevKey.slash),
  ];

  static const _fKeys = [
    ('F1', EvdevKey.f1),
    ('F2', EvdevKey.f2),
    ('F3', EvdevKey.f3),
    ('F4', EvdevKey.f4),
    ('F5', EvdevKey.f5),
    ('F6', EvdevKey.f6),
    ('F7', EvdevKey.f7),
    ('F8', EvdevKey.f8),
    ('F9', EvdevKey.f9),
    ('F10', EvdevKey.f10),
    ('F11', EvdevKey.f11),
    ('F12', EvdevKey.f12),
  ];

  @override
  Widget build(BuildContext context) {
    final lettersUpper = controller.isLettersUpper;
    final symbolsShifted = controller.isSymbolsShifted;
    final caps = controller.isCapsLocked;
    final shiftActive = controller.isShiftActive;

    return Row(
      children: [
        // Main 60%+F-row block
        Expanded(
          flex: 79,
          child: Column(
            children: [
              // Row 0: Esc + F1..F12
              Expanded(
                flex: 8,
                child: Row(
                  children: [
                    Expanded(
                      flex: 12,
                      child: _TklKey(
                        label: 'Esc',
                        tonal: true,
                        fontSize: 11,
                        onTap: () => controller.pressEvdevKey(EvdevKey.esc),
                      ),
                    ),
                    const SizedBox(width: 6),
                    for (int i = 0; i < _fKeys.length; i++) ...[
                      if (i > 0) SizedBox(width: i % 4 == 0 ? 6 : 3),
                      Expanded(
                        flex: 10,
                        child: _TklKey(
                          label: _fKeys[i].$1,
                          tonal: true,
                          fontSize: 10.5,
                          onTap: () => controller.pressEvdevKey(_fKeys[i].$2),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 5),
              // Row 1: ` 1..0 - = Backspace
              Expanded(
                flex: 10,
                child: Row(
                  children: [
                    for (int i = 0; i < _numRow.length; i++) ...[
                      if (i > 0) const SizedBox(width: 3),
                      Expanded(
                        flex: 10,
                        child: _TklKey(
                          label: symbolsShifted ? _numRow[i].$2 : _numRow[i].$1,
                          hint: symbolsShifted ? _numRow[i].$1 : _numRow[i].$2,
                          popup: true,
                          onTap: () => controller.pressEvdevKey(_numRow[i].$3),
                          onLongPress: () =>
                              controller.pressSymbol(_numRow[i].$2),
                        ),
                      ),
                    ],
                    const SizedBox(width: 3),
                    Expanded(
                      flex: 18,
                      child: _RepeatableActionKey(
                        icon: Icons.backspace_outlined,
                        iconSize: 17,
                        onFire: () =>
                            controller.pressEvdevKey(EvdevKey.backspace),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              // Row 2: Tab + q..\
              Expanded(
                flex: 10,
                child: Row(
                  children: [
                    Expanded(
                      flex: 14,
                      child: _TklKey(
                        label: 'Tab',
                        tonal: true,
                        fontSize: 11.5,
                        onTap: () => controller.pressEvdevKey(EvdevKey.tab),
                      ),
                    ),
                    for (int i = 0; i < _qRow.length; i++) ...[
                      const SizedBox(width: 3),
                      Expanded(
                        flex: i == _qRow.length - 1 ? 14 : 10,
                        child: _qRow[i].$2 != null
                            ? _TklKey(
                                label: symbolsShifted
                                    ? _qRow[i].$2!
                                    : _qRow[i].$1,
                                hint: symbolsShifted
                                    ? _qRow[i].$1
                                    : _qRow[i].$2!,
                                popup: true,
                                onTap: () =>
                                    controller.pressEvdevKey(_qRow[i].$3),
                                onLongPress: () =>
                                    controller.pressSymbol(_qRow[i].$2!),
                              )
                            : _TklKey(
                                label: lettersUpper
                                    ? _qRow[i].$1.toUpperCase()
                                    : _qRow[i].$1,
                                popup: true,
                                onTap: () =>
                                    controller.pressAlphaKey(_qRow[i].$3),
                              ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 4),
              // Row 3: Caps + a..' + Enter
              Expanded(
                flex: 10,
                child: Row(
                  children: [
                    Expanded(
                      flex: 17,
                      child: _TklKey(
                        label: 'Caps',
                        tonal: true,
                        active: caps,
                        fontSize: 11.5,
                        onTap: controller.toggleCapsLock,
                      ),
                    ),
                    for (int i = 0; i < _aRow.length; i++) ...[
                      const SizedBox(width: 3),
                      Expanded(
                        flex: 10,
                        child: _aRow[i].$2 != null
                            ? _TklKey(
                                label: symbolsShifted
                                    ? _aRow[i].$2!
                                    : _aRow[i].$1,
                                hint: symbolsShifted
                                    ? _aRow[i].$1
                                    : _aRow[i].$2!,
                                popup: true,
                                onTap: () =>
                                    controller.pressEvdevKey(_aRow[i].$3),
                                onLongPress: () =>
                                    controller.pressSymbol(_aRow[i].$2!),
                              )
                            : _TklKey(
                                label: lettersUpper
                                    ? _aRow[i].$1.toUpperCase()
                                    : _aRow[i].$1,
                                popup: true,
                                onTap: () =>
                                    controller.pressAlphaKey(_aRow[i].$3),
                              ),
                      ),
                    ],
                    const SizedBox(width: 3),
                    Expanded(
                      flex: 21,
                      child: _ActionKey(
                        icon: Icons.keyboard_return_rounded,
                        primary: true,
                        onTap: () => controller.pressEvdevKey(EvdevKey.enter),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              // Row 4: Shift + z../ + Shift
              Expanded(
                flex: 10,
                child: Row(
                  children: [
                    Expanded(
                      flex: 22,
                      child: _TklKey(
                        label: 'Shift',
                        tonal: true,
                        active: shiftActive,
                        fontSize: 11.5,
                        onTap: controller.toggleTklShift,
                      ),
                    ),
                    for (int i = 0; i < _zRow.length; i++) ...[
                      const SizedBox(width: 3),
                      Expanded(
                        flex: 10,
                        child: _zRow[i].$2 != null
                            ? _TklKey(
                                label: symbolsShifted
                                    ? _zRow[i].$2!
                                    : _zRow[i].$1,
                                hint: symbolsShifted
                                    ? _zRow[i].$1
                                    : _zRow[i].$2!,
                                popup: true,
                                onTap: () =>
                                    controller.pressEvdevKey(_zRow[i].$3),
                                onLongPress: () =>
                                    controller.pressSymbol(_zRow[i].$2!),
                              )
                            : _TklKey(
                                label: lettersUpper
                                    ? _zRow[i].$1.toUpperCase()
                                    : _zRow[i].$1,
                                popup: true,
                                onTap: () =>
                                    controller.pressAlphaKey(_zRow[i].$3),
                              ),
                      ),
                    ],
                    const SizedBox(width: 3),
                    Expanded(
                      flex: 26,
                      child: _TklKey(
                        label: 'Shift',
                        tonal: true,
                        active: shiftActive,
                        fontSize: 11.5,
                        onTap: controller.toggleTklShift,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              // Row 5: Ctrl Super Alt Space Alt Menu Ctrl
              Expanded(
                flex: 10,
                child: Row(
                  children: [
                    Expanded(
                      flex: 14,
                      child: _TklKey(
                        label: 'Ctrl',
                        tonal: true,
                        active: controller.ctrlActive,
                        fontSize: 11.5,
                        onTap: controller.toggleCtrl,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      flex: 13,
                      child: _TklKey(
                        label: 'Super',
                        tonal: true,
                        active: controller.superActive,
                        fontSize: 11,
                        onTap: controller.toggleSuper,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      flex: 13,
                      child: _TklKey(
                        label: 'Alt',
                        tonal: true,
                        active: controller.altActive,
                        fontSize: 11.5,
                        onTap: controller.toggleAlt,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      flex: 62,
                      child: _SpacebarKey(
                        label: controller.imDisplayName,
                        onTap: () => controller.pressEvdevKey(EvdevKey.space),
                        onCursorStep: (dir) => controller.pressEvdevKey(
                          dir < 0 ? EvdevKey.left : EvdevKey.right,
                          consumeModifiers: false,
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      flex: 13,
                      child: _TklKey(
                        label: 'Alt',
                        tonal: true,
                        active: controller.altActive,
                        fontSize: 11.5,
                        onTap: controller.toggleAlt,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      flex: 13,
                      child: _TklKey(
                        label: controller.imBadgeLabel,
                        tonal: true,
                        fontSize: 10.5,
                        onTap: controller.toggleLanguage,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      flex: 14,
                      child: _TklKey(
                        label: 'Ctrl',
                        tonal: true,
                        active: controller.ctrlActive,
                        fontSize: 11.5,
                        onTap: controller.toggleCtrl,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        // Right Nav + Arrow Cluster (3 columns × 6 rows)
        Expanded(
          flex: 21,
          child: Column(
            children: [
              // Row 0: Prt Scr Pau
              Expanded(
                flex: 8,
                child: Row(
                  children: [
                    Expanded(
                      child: _TklKey(
                        label: 'Prt',
                        tonal: true,
                        fontSize: 10,
                        onTap: () => controller.pressEvdevKey(EvdevKey.sysrq),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: _TklKey(
                        label: 'Scr',
                        tonal: true,
                        fontSize: 10,
                        onTap: () =>
                            controller.pressEvdevKey(EvdevKey.scrollLock),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: _TklKey(
                        label: 'Pau',
                        tonal: true,
                        fontSize: 10,
                        onTap: () => controller.pressEvdevKey(EvdevKey.pause),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              // Row 1: Ins Hom PgU
              Expanded(
                flex: 10,
                child: Row(
                  children: [
                    Expanded(
                      child: _TklKey(
                        label: 'Ins',
                        tonal: true,
                        fontSize: 10.5,
                        onTap: () => controller.pressEvdevKey(EvdevKey.insert),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: _TklKey(
                        label: 'Hom',
                        tonal: true,
                        fontSize: 10,
                        onTap: () => controller.pressEvdevKey(EvdevKey.home),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: _TklKey(
                        label: 'PgU',
                        tonal: true,
                        fontSize: 10,
                        onTap: () => controller.pressEvdevKey(EvdevKey.pageUp),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              // Row 2: Del End PgD
              Expanded(
                flex: 10,
                child: Row(
                  children: [
                    Expanded(
                      child: _TklKey(
                        label: 'Del',
                        tonal: true,
                        fontSize: 10.5,
                        onTap: () => controller.pressEvdevKey(EvdevKey.delete),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: _TklKey(
                        label: 'End',
                        tonal: true,
                        fontSize: 10.5,
                        onTap: () => controller.pressEvdevKey(EvdevKey.end),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: _TklKey(
                        label: 'PgD',
                        tonal: true,
                        fontSize: 10,
                        onTap: () =>
                            controller.pressEvdevKey(EvdevKey.pageDown),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              // Row 3: spacer
              const Expanded(flex: 10, child: SizedBox.shrink()),
              const SizedBox(height: 4),
              // Row 4: Up arrow centered
              Expanded(
                flex: 10,
                child: Row(
                  children: [
                    const Expanded(child: SizedBox.shrink()),
                    const SizedBox(width: 3),
                    Expanded(
                      child: _RepeatableActionKey(
                        icon: Icons.keyboard_arrow_up_rounded,
                        iconSize: 18,
                        onFire: () => controller.pressEvdevKey(
                          EvdevKey.up,
                          consumeModifiers: false,
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Expanded(child: SizedBox.shrink()),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              // Row 5: Left Down Right
              Expanded(
                flex: 10,
                child: Row(
                  children: [
                    Expanded(
                      child: _RepeatableActionKey(
                        icon: Icons.keyboard_arrow_left_rounded,
                        iconSize: 18,
                        onFire: () => controller.pressEvdevKey(
                          EvdevKey.left,
                          consumeModifiers: false,
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: _RepeatableActionKey(
                        icon: Icons.keyboard_arrow_down_rounded,
                        iconSize: 18,
                        onFire: () => controller.pressEvdevKey(
                          EvdevKey.down,
                          consumeModifiers: false,
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: _RepeatableActionKey(
                        icon: Icons.keyboard_arrow_right_rounded,
                        iconSize: 18,
                        onFire: () => controller.pressEvdevKey(
                          EvdevKey.right,
                          consumeModifiers: false,
                        ),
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
  }
}

class _TklKey extends StatelessWidget {
  const _TklKey({
    required this.label,
    required this.onTap,
    this.hint,
    this.onLongPress,
    this.tonal = false,
    this.active = false,
    this.popup = false,
    this.fontSize = 14,
  });

  final String label;
  final String? hint;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool tonal;
  final bool active;
  final bool popup;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = active
        ? scheme.primaryContainer
        : tonal
            ? Color.alphaBlend(
                scheme.primary.withValues(alpha: 0.14),
                scheme.surfaceContainerHighest,
              )
            : scheme.surfaceContainerHigh;
    final fg = active
        ? scheme.onPrimaryContainer
        : tonal
            ? scheme.onSecondaryContainer
            : scheme.onSurface;

    return _KeyTouch(
      onTap: onTap,
      onLongPress: onLongPress,
      popupLabel: popup ? label : null,
      longPressPopupLabel: popup ? hint : null,
      borderRadius: BorderRadius.circular(8),
      baseColor: bg,
      pressedColor: scheme.primary.withValues(alpha: 0.35),
      child: Stack(
        children: [
          if (hint != null)
            Positioned(
              top: 1,
              right: 3,
              child: Text(
                hint!,
                style: TextStyle(
                  fontFamily: 'NotoSans',
                  fontSize: 8.5,
                  color: fg.withValues(alpha: 0.65),
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: TextStyle(
                fontFamily: 'NotoSans',
                fontFamilyFallback: const ['NotoSansCJK'],
                fontSize: fontSize,
                fontWeight: tonal ? FontWeight.w500 : FontWeight.w400,
                color: fg,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NumpadKeyArea extends StatelessWidget {
  const _NumpadKeyArea({required this.controller});

  final VirtualKeyboardController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final opBg = Color.alphaBlend(
      scheme.primary.withValues(alpha: 0.14),
      scheme.surfaceContainerHighest,
    );

    return Column(
      children: [
        Expanded(
          flex: 3,
          child: Row(
            children: [
              // Left operator strip: + - * /
              Expanded(
                flex: 12,
                child: Container(
                  decoration: BoxDecoration(
                    color: opBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      for (final op in const ['+', '-', '*', '/'])
                        Expanded(
                          child: _KeyTouch(
                            onTap: () => controller.pressSymbol(op),
                            popupLabel: op,
                            borderRadius: BorderRadius.circular(10),
                            baseColor: Colors.transparent,
                            pressedColor: scheme.primaryContainer,
                            child: Center(
                              child: Text(
                                op,
                                style: TextStyle(
                                  fontFamily: 'NotoSans',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w500,
                                  color: scheme.onSecondaryContainer,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Center 3x3 digits
              Expanded(
                flex: 38,
                child: Column(
                  children: [
                    for (final row in const [
                      ['1', '2', '3'],
                      ['4', '5', '6'],
                      ['7', '8', '9'],
                    ]) ...[
                      if (row[0] != '1') const SizedBox(height: 6),
                      Expanded(
                        child: Row(
                          children: [
                            for (int i = 0; i < row.length; i++) ...[
                              if (i > 0) const SizedBox(width: 6),
                              Expanded(
                                child: _SymbolKey(
                                  label: row[i],
                                  fontSize: 22,
                                  onTap: () => controller.pressSymbol(row[i]),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              // Right column: %, space, backspace
              Expanded(
                flex: 12,
                child: Column(
                  children: [
                    Expanded(
                      child: _ActionKey(
                        label: '%',
                        onTap: () => controller.pressSymbol('%'),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: _ActionKey(
                        icon: Icons.space_bar_rounded,
                        onTap: () => controller.pressEvdevKey(EvdevKey.space),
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
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          flex: 1,
          child: Row(
            children: [
              Expanded(
                flex: 12,
                child: _ActionKey(
                  label: AppLocalizations.of(context).vkbReturn,
                  pill: true,
                  onTap: controller.returnToAlpha,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 9,
                child: _ActionKey(
                  label: ',',
                  onTap: () => controller.pressSymbol(','),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 10,
                child: _SymbolKey(
                  label: '!?#',
                  fontSize: 15,
                  showPopup: false,
                  onTap: () => controller.setLayout(KeyboardLayout.symbols1),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 15,
                child: _SymbolKey(
                  label: '0',
                  fontSize: 22,
                  onTap: () => controller.pressSymbol('0'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 10,
                child: _SymbolKey(
                  label: '=',
                  fontSize: 20,
                  onTap: () => controller.pressSymbol('='),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 9,
                child: _ActionKey(
                  label: '.',
                  onTap: () => controller.pressSymbol('.'),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 12,
                child: _ActionKey(
                  icon: Icons.keyboard_return_rounded,
                  pill: true,
                  primary: true,
                  onTap: () => controller.pressEvdevKey(EvdevKey.enter),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Symbols1KeyArea extends StatelessWidget {
  const _Symbols1KeyArea({required this.controller});

  final VirtualKeyboardController controller;

  static const _r1 = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'];
  static const _r2 = ['@', '#', '\$', '_', '&', '-', '+', '(', ')', '/'];
  static const _r3 = ['、', '“', '”', ':', ';', '!', '?'];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              for (int i = 0; i < _r1.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  child: _SymbolKey(
                    label: _r1[i],
                    onTap: () => controller.pressSymbol(_r1[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            children: [
              for (int i = 0; i < _r2.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  child: _SymbolKey(
                    label: _r2[i],
                    onTap: () => controller.pressSymbol(_r2[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            children: [
              Expanded(
                flex: 15,
                child: _ActionKey(
                  label: '=\\<',
                  onTap: () => controller.setLayout(KeyboardLayout.symbols2),
                ),
              ),
              const SizedBox(width: 5),
              for (int i = 0; i < _r3.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  flex: 10,
                  child: _SymbolKey(
                    label: _r3[i],
                    onTap: () => controller.pressSymbol(_r3[i]),
                  ),
                ),
              ],
              const SizedBox(width: 5),
              Expanded(
                flex: 15,
                child: _RepeatableActionKey(
                  icon: Icons.backspace_outlined,
                  onFire: () => controller.pressEvdevKey(EvdevKey.backspace),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            children: [
              Expanded(
                flex: 14,
                child: _ActionKey(
                  label: AppLocalizations.of(context).vkbReturn,
                  pill: true,
                  onTap: controller.returnToAlpha,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 10,
                child: _ActionKey(
                  label: ',',
                  onTap: () => controller.pressSymbol(','),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 10,
                child: _NumpadSwitchKey(
                  onTap: () => controller.setLayout(KeyboardLayout.numpad),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 42,
                child: _SpacebarKey(
                  label: controller.imDisplayName,
                  onTap: () => controller.pressEvdevKey(EvdevKey.space),
                  onCursorStep: (dir) => controller.pressEvdevKey(
                    dir < 0 ? EvdevKey.left : EvdevKey.right,
                    consumeModifiers: false,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 10,
                child: _ActionKey(
                  label: '.',
                  onTap: () => controller.pressSymbol('.'),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 14,
                child: _ActionKey(
                  icon: Icons.keyboard_return_rounded,
                  pill: true,
                  primary: true,
                  onTap: () => controller.pressEvdevKey(EvdevKey.enter),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Symbols2KeyArea extends StatelessWidget {
  const _Symbols2KeyArea({required this.controller});

  final VirtualKeyboardController controller;

  static const _r1 = ['~', '`', '|', '·', '√', 'π', '÷', '×', '*', '§'];
  static const _r2 = ['£', '¢', '€', '¥', '^', '°', '=', '「', '」', '\\'];
  static const _r3 = ['%', '‘', '’', '™', '✓', '[', ']'];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              for (int i = 0; i < _r1.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  child: _SymbolKey(
                    label: _r1[i],
                    onTap: () => controller.pressSymbol(_r1[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            children: [
              for (int i = 0; i < _r2.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  child: _SymbolKey(
                    label: _r2[i],
                    onTap: () => controller.pressSymbol(_r2[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            children: [
              Expanded(
                flex: 15,
                child: _ActionKey(
                  label: '?123',
                  onTap: () => controller.setLayout(KeyboardLayout.symbols1),
                ),
              ),
              const SizedBox(width: 5),
              for (int i = 0; i < _r3.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  flex: 10,
                  child: _SymbolKey(
                    label: _r3[i],
                    onTap: () => controller.pressSymbol(_r3[i]),
                  ),
                ),
              ],
              const SizedBox(width: 5),
              Expanded(
                flex: 15,
                child: _RepeatableActionKey(
                  icon: Icons.backspace_outlined,
                  onFire: () => controller.pressEvdevKey(EvdevKey.backspace),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            children: [
              Expanded(
                flex: 14,
                child: _ActionKey(
                  label: AppLocalizations.of(context).vkbReturn,
                  pill: true,
                  onTap: controller.returnToAlpha,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 10,
                child: _ActionKey(
                  label: '<',
                  onTap: () => controller.pressSymbol('<'),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 10,
                child: _NumpadSwitchKey(
                  onTap: () => controller.setLayout(KeyboardLayout.numpad),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 42,
                child: _SpacebarKey(
                  label: controller.imDisplayName,
                  onTap: () => controller.pressEvdevKey(EvdevKey.space),
                  onCursorStep: (dir) => controller.pressEvdevKey(
                    dir < 0 ? EvdevKey.left : EvdevKey.right,
                    consumeModifiers: false,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 10,
                child: _ActionKey(
                  label: '>',
                  onTap: () => controller.pressSymbol('>'),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 14,
                child: _ActionKey(
                  icon: Icons.keyboard_return_rounded,
                  pill: true,
                  primary: true,
                  onTap: () => controller.pressEvdevKey(EvdevKey.enter),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
