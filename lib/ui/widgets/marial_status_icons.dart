import 'package:material_ui/material_ui.dart';
import '../../l10n/l10n.dart';
import '../../services/battery_service.dart';
import '../../services/bluetooth_service.dart';

/// Granular Material rounded battery icon for a percentage and charging state.
IconData marialBatteryIcon(int? percent, bool charging) {
  if (charging) return Icons.battery_charging_full_rounded;
  if (percent == null) return Icons.battery_unknown_rounded;
  if (percent >= 92) return Icons.battery_full_rounded;
  if (percent >= 75) return Icons.battery_6_bar_rounded;
  if (percent >= 60) return Icons.battery_5_bar_rounded;
  if (percent >= 45) return Icons.battery_4_bar_rounded;
  if (percent >= 30) return Icons.battery_3_bar_rounded;
  if (percent >= 18) return Icons.battery_2_bar_rounded;
  if (percent >= 8) return Icons.battery_1_bar_rounded;
  return Icons.battery_alert_rounded;
}

/// Icon for a UPower peripheral/system battery device.
IconData marialBatteryDeviceIcon(BatteryDeviceData device) =>
    switch (device.kind) {
      BatteryDeviceKind.systemBattery =>
        marialBatteryIcon(device.percentage, device.isCharging),
      BatteryDeviceKind.stylus => Icons.edit_rounded,
      BatteryDeviceKind.mouse => Icons.mouse_rounded,
      BatteryDeviceKind.keyboard => Icons.keyboard_rounded,
      BatteryDeviceKind.headset => Icons.headphones_rounded,
      BatteryDeviceKind.phone => Icons.smartphone_rounded,
      BatteryDeviceKind.linePower => Icons.power_rounded,
      BatteryDeviceKind.other => Icons.battery_unknown_rounded,
    };

/// Localized label for a power-profiles-daemon profile string.
String marialPowerProfileLabel(AppLocalizations l10n, String profile) =>
    switch (profile) {
      'power-saver' => l10n.batteryProfilePowerSaver,
      'performance' => l10n.batteryProfilePerformance,
      _ => l10n.batteryProfileBalanced,
    };

/// Icon for a Wi-Fi / Ethernet network entry given signal strength (0–100).
IconData marialNetworkSignalIcon({
  required bool isWifi,
  required int strength,
}) {
  if (!isWifi) return Icons.settings_ethernet_rounded;
  if (strength >= 70) return Icons.wifi_rounded;
  if (strength >= 35) return Icons.wifi_2_bar_rounded;
  return Icons.wifi_1_bar_rounded;
}

/// Icon for a Bluetooth device by [BluetoothDeviceKind].
IconData marialBluetoothDeviceIcon(
  BluetoothDeviceKind kind, {
  bool connected = false,
}) =>
    switch (kind) {
      BluetoothDeviceKind.audio => Icons.headphones_rounded,
      BluetoothDeviceKind.mouse => Icons.mouse_rounded,
      BluetoothDeviceKind.keyboard => Icons.keyboard_rounded,
      BluetoothDeviceKind.stylus => Icons.edit_rounded,
      BluetoothDeviceKind.phone => Icons.smartphone_rounded,
      BluetoothDeviceKind.controller => Icons.sports_esports_rounded,
      BluetoothDeviceKind.input => Icons.input_rounded,
      BluetoothDeviceKind.other =>
        connected ? Icons.bluetooth_connected_rounded : Icons.bluetooth_rounded,
    };
