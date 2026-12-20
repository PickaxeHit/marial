import 'package:flutter_test/flutter_test.dart';
import 'package:marial/services/interaction_preferences.dart';
import 'package:marial/services/network_service.dart';
import 'package:marial/ui/quick_settings/quick_settings_panel.dart';

void main() {
  group('InteractionConfig', () {
    test('serializes and deserializes with clamping', () {
      final raw = InteractionConfig(
        rightClickSecondary: false,
        touchLongPressSecondary: true,
        longPressDelayMs: 50,
        wheelAdjustsControls: true,
        reverseWheelDirection: true,
        wheelStepScale: 9.0,
        edgeSwipeBack: false,
      );
      expect(raw.longPressDelayMs, 100);
      expect(raw.wheelStepScale, 2.0);

      final roundTrip = InteractionConfig.fromJson(raw.toJson());
      expect(roundTrip, raw);

      final upperClamp = InteractionConfig.fromJson({
        'longPressDelayMs': 9999,
        'wheelStepScale': 0.1,
      });
      expect(upperClamp.longPressDelayMs, 1000);
      expect(upperClamp.wheelStepScale, 0.5);
    });

    test('computes wheel step sign and continuous slider delta cleanly', () {
      final normal = InteractionConfig();
      expect(normal.wheelStepSign(0.4), 0);
      expect(normal.wheelStepSign(12.0), 1);
      expect(normal.wheelStepSign(-12.0), -1);
      expect(normal.sliderWheelDelta(-10.0), closeTo(0.05, 1e-6));
      expect(normal.sliderWheelDelta(10.0), closeTo(-0.05, 1e-6));

      final reversedScaled = InteractionConfig(
        reverseWheelDirection: true,
        wheelStepScale: 1.5,
      );
      expect(reversedScaled.wheelStepSign(12.0), -1);
      expect(reversedScaled.wheelStepSign(-12.0), 1);
      expect(reversedScaled.sliderWheelDelta(-10.0), closeTo(-0.075, 1e-6));
      expect(reversedScaled.sliderWheelDelta(10.0), closeTo(0.075, 1e-6));

      final disabled = InteractionConfig(wheelAdjustsControls: false);
      expect(disabled.wheelStepSign(12.0), 0);
      expect(disabled.sliderWheelDelta(-10.0), 0.0);
    });
  });

  group('computeQuickTileExpandedHeight', () {
    double h(int cand, {int lines = 0, bool forget = false, double? max}) =>
        computeQuickTileExpandedHeight(
          extraConnectedCount: 0,
          candidateCount: cand,
          expandedDetailLineCount: lines,
          expandedDetailHasForgetAction: forget,
          hasPrompt: false,
          hasError: false,
          maxAvailable: max,
        );

    test('shrinks below 4 candidates and stabilizes at 4', () {
      expect(h(1), lessThan(h(2)));
      expect(h(3), lessThan(h(4)));
      expect(h(4), h(10));
    });

    test('details grow beyond 480 and clamp only at maxAvailable', () {
      final open = h(4, lines: 11, forget: true);
      expect(open, greaterThan(480.0));
      expect(h(4, lines: 11, forget: true, max: 400), 400.0);
    });
  });

  group('NetworkItemData.frequencyToChannel', () {
    test('maps 2.4 GHz, 5 GHz, and 6 GHz frequencies accurately', () {
      expect(NetworkItemData.frequencyToChannel(2412), 1);
      expect(NetworkItemData.frequencyToChannel(2437), 6);
      expect(NetworkItemData.frequencyToChannel(2462), 11);
      expect(NetworkItemData.frequencyToChannel(2484), 14);
      expect(NetworkItemData.frequencyToChannel(5180), 36);
      expect(NetworkItemData.frequencyToChannel(5745), 149);
      expect(NetworkItemData.frequencyToChannel(5955), 1);
      expect(NetworkItemData.frequencyToChannel(0), isNull);
    });
  });
}
