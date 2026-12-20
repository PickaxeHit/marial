import 'package:flutter_test/flutter_test.dart';
import 'package:marial/services/virtual_keyboard_service.dart';
import 'package:marial/state/virtual_keyboard_controller.dart';

void main() {
  test('VirtualKeyboardController.evdevToText maps letters and shifted symbols', () {
    expect(VirtualKeyboardController.evdevToText(EvdevKey.a, shift: false), 'a');
    expect(VirtualKeyboardController.evdevToText(EvdevKey.a, shift: true), 'A');
    expect(VirtualKeyboardController.evdevToText(EvdevKey.digit1, shift: false), '1');
    expect(VirtualKeyboardController.evdevToText(EvdevKey.digit1, shift: true), '!');
    expect(VirtualKeyboardController.evdevToText(EvdevKey.digit2, shift: true), '@');
    expect(VirtualKeyboardController.evdevToText(EvdevKey.minus, shift: true), '_');
    expect(VirtualKeyboardController.evdevToText(EvdevKey.space, shift: false), ' ');
    expect(VirtualKeyboardController.evdevToText(EvdevKey.esc, shift: false), isNull);
  });

  test('embedded VirtualKeyboardController routes keys directly without Wayland', () async {
    final buf = StringBuffer();
    var submits = 0;
    var closes = 0;
    final ctrl = VirtualKeyboardController.embedded(
      DirectTextInputTarget(
        onInsertText: buf.write,
        onBackspace: () {
          final s = buf.toString();
          if (s.isNotEmpty) {
            buf
              ..clear()
              ..write(s.substring(0, s.length - 1));
          }
        },
        onSubmit: () => submits++,
        onClose: () => closes++,
      ),
    );
    expect(ctrl.isEmbedded, isTrue);
    expect(ctrl.layout, KeyboardLayout.english);
    ctrl.cycleShift();
    await ctrl.pressAlphaKey(EvdevKey.a);
    await ctrl.pressAlphaKey(EvdevKey.b);
    await ctrl.pressSymbol('!');
    await ctrl.pressEvdevKey(EvdevKey.backspace);
    await ctrl.pressEvdevKey(EvdevKey.enter);
    await ctrl.close();
    expect(buf.toString(), 'Ab');
    expect(submits, 1);
    expect(closes, 1);
    ctrl.dispose();
  });
}
