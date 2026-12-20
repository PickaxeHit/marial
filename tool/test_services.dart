import 'dart:async';
import 'dart:io';

import 'package:marial/services/audio_service.dart';
import 'package:marial/services/battery_service.dart';
import 'package:marial/services/bluetooth_service.dart';
import 'package:marial/services/light_service.dart';
import 'package:marial/services/network_service.dart';
import 'package:marial/services/niri_ipc_service.dart';
import 'package:marial/services/system_control_service.dart';
import 'package:marial/services/tray_sni_service.dart';

/// Standalone non-UI verification harness for all Marial control services.
/// Strictly read-only / non-destructive (never plays audio, never reboots).
Future<void> main() async {
  stdout.writeln('=== Marial Non-UI Services Verification ===');

  // 1. Niri Workspace IPC
  final niri = NiriIpcService();
  await niri.start();
  await Future<void>.delayed(const Duration(milliseconds: 300));
  stdout.writeln(
    '[Workspace/Niri] connected=${niri.isConnected} '
    'output=${niri.primaryOutputName} '
    'size=${niri.primaryOutputSize.width.round()}x${niri.primaryOutputSize.height.round()} '
    'workspaces=${niri.currentWorkspaces.length} windows=${niri.currentWindows.length}',
  );
  for (final ws in niri.currentWorkspaces) {
    stdout.writeln(
      '  ws #${ws.idx} (id=${ws.id}) focused=${ws.isFocused} active=${ws.isActive} hasWin=${ws.hasWindow}',
    );
  }

  // 2. NetworkManager
  final net = NetworkService();
  await net.start();
  stdout.writeln(
    '[Network/NM] wifiEnabled=${net.current.wifiEnabled} items=${net.current.items.length}',
  );
  for (final item in net.current.items.take(5)) {
    stdout.writeln(
      '  ${item.connected ? '*' : ' '} ${item.name} (${item.subtitle}) '
      'details=${item.detailLines.map((e) => '${e.$1}=${e.$2}').join(', ')}',
    );
  }

  // 3. BlueZ
  final bt = BluetoothService();
  await bt.start();
  stdout.writeln(
    '[Bluetooth/BlueZ] hasAdapter=${bt.current.hasAdapter} '
    'powered=${bt.current.powered} discovering=${bt.current.discovering} '
    'devices=${bt.current.devices.length}',
  );
  for (final d in bt.current.devices.take(5)) {
    stdout.writeln('  ${d.connected ? '*' : ' '} ${d.name} [${d.address}] (${d.subtitle})');
  }

  // 4. PipeWire Audio (control-only, zero sound emitted)
  final audio = AudioService();
  await audio.start();
  stdout.writeln('[Audio/PipeWire] devices=${audio.currentDevices.length}');
  for (final d in audio.currentDevices) {
    final kind = d.isInput ? 'IN ' : 'OUT';
    stdout.writeln(
      '  ${d.isDefault ? '*' : ' '} [$kind] id=${d.id} "${d.name}" '
      'vol=${(d.volume * 100).round()}% muted=${d.muted}',
    );
  }

  // 5. Light / Brightness (sysfs + elogind + SensorProxy)
  final light = LightService();
  await light.start();
  final ls = light.current;
  stdout.writeln(
    '[Light] available=${ls.availableChannels.map((c) => c.name).toList()} '
    'display=${ls.displayDeviceName} (${((ls.levels[LightChannelId.display] ?? 0) * 100).round()}%) '
    'flash=${ls.flashlightDeviceName} (${((ls.levels[LightChannelId.flashlight] ?? 0) * 100).round()}%) '
    'ambientSensor=${ls.hasAmbientLightSensor}',
  );

  // 6. Battery & Power Profiles (UPower + PowerDevil / power-profiles-daemon)
  final battery = BatteryService();
  await battery.start();
  final bs = battery.current;
  stdout.writeln(
    '[Battery/UPower] devices=${bs.devices.length} '
    'profile=${bs.activeProfile} available=${bs.availableProfiles} '
    'backend=${bs.profileBackend}',
  );
  for (final d in bs.devices) {
    stdout.writeln(
      '  [${d.kind.name}] ${d.name}: ${d.percentage}% (${d.statusSummary}) '
      'rate=${d.energyRateW.toStringAsFixed(2)}W temp=${d.temperatureC.toStringAsFixed(1)}C '
      'health=${d.healthPercent.toStringAsFixed(1)}% cycles=${d.chargeCycles}',
    );
  }

  // 7. System Control (elogind + SensorProxy + gsettings + power-key inhibitor)
  final sys = SystemControlService(niriIpc: niri);
  await sys.start();
  final ss = sys.current;
  stdout.writeln(
    '[System] darkTheme=${ss.darkThemeEnabled} dnd=${ss.dndEnabled} '
    'accel=${ss.hasAccelerometer} powerKeyInhibitor=${sys.hasPowerKeyInhibitor} '
    'powerKeyAction=${ss.powerKeyShortAction.name}',
  );

  // 8. System Tray (SNI)
  final tray = TraySniService();
  await tray.start();
  await Future<void>.delayed(const Duration(milliseconds: 300));
  stdout.writeln(
    '[Tray/SNI] primaryWatcher=${tray.isPrimaryWatcher} items=${tray.currentItems.length}',
  );
  for (final t in tray.currentItems) {
    stdout.writeln(
      '  id="${t.itemId}" title="${t.displayName}" status=${t.status} '
      'icon="${t.iconName}" pixmap=${t.pixmap != null} file=${t.iconFilePath}',
    );
  }

  // Clean shutdown
  await tray.dispose();
  await sys.dispose();
  await battery.dispose();
  await light.dispose();
  await audio.dispose();
  await bt.dispose();
  await net.dispose();
  niri.dispose();
  stdout.writeln('=== Verification Complete ===');
}
