import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../l10n/l10n.dart';
import '../../services/bluetooth_service.dart';
import '../../ui/widgets/marial_status_icons.dart';
import '../settings_controller.dart';
import '../widgets/expressive_widgets.dart';

class BluetoothSettingsPage extends StatefulWidget {
  const BluetoothSettingsPage({
    super.key,
    required this.controller,
    this.onBack,
  });

  final SettingsController controller;
  final VoidCallback? onBack;

  @override
  State<BluetoothSettingsPage> createState() => _BluetoothSettingsPageState();
}

class _BluetoothSettingsPageState extends State<BluetoothSettingsPage> {
  final TextEditingController _pinCtrl = TextEditingController();
  String? _expandedPath;

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _editBluetoothDevice(BluetoothDeviceData dev) async {
    final l10n = AppLocalizations.of(context);
    final cfg = await widget.controller.bluetoothService.readDeviceConfig(dev);
    if (!mounted || cfg == null) return;

    final aliasCtrl = TextEditingController(text: cfg.alias);
    var trusted = cfg.trusted;
    var blocked = cfg.blocked;
    var selectedProfile = cfg.activeAudioProfile;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(dev.name),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: aliasCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.settingsBtAlias,
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.settingsBtTrusted),
                    value: trusted,
                    onChanged: (v) => setDialogState(() => trusted = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.settingsBtBlocked),
                    value: blocked,
                    onChanged: (v) => setDialogState(() => blocked = v),
                  ),
                  if (cfg.audioProfiles.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      l10n.settingsBtAudioProfile,
                      style: Theme.of(ctx).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 6),
                    for (final (pName, pDesc) in cfg.audioProfiles)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          selectedProfile == pName
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          size: 20,
                          color: selectedProfile == pName
                              ? Theme.of(ctx).colorScheme.primary
                              : Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                        title: Text(
                          pDesc,
                          style: const TextStyle(fontSize: 13.5),
                        ),
                        onTap: () =>
                            setDialogState(() => selectedProfile = pName),
                      ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.qsActionCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.settingsActionSave),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      await widget.controller.bluetoothService.updateDeviceConfig(
        cfg,
        alias: aliasCtrl.text,
        trusted: trusted,
        blocked: blocked,
        audioProfile: selectedProfile,
      );
    }
    aliasCtrl.dispose();
  }

  IconData _deviceIcon(BluetoothDeviceKind kind) =>
      marialBluetoothDeviceIcon(kind);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final c = widget.controller;
    final bt = c.bluetooth;

    final connected =
        bt.devices.where((d) => d.connected).toList(growable: false);
    final paired = bt.devices
        .where((d) => !d.connected && d.paired)
        .toList(growable: false);
    final available = bt.devices
        .where((d) => !d.connected && !d.paired)
        .toList(growable: false);
    final pairing = bt.pairingRequest;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpressivePageHeader(
          title: l10n.settingsCatBluetooth,
          onBack: widget.onBack,
        ),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveHighlightPulse(
              targetId: 'power',
              isDefault: true,
              child: ExpressiveSwitchTile(
                leadingIcon: bt.powered
                    ? Icons.bluetooth_rounded
                    : Icons.bluetooth_disabled_rounded,
                title: l10n.qsTileBluetooth,
                subtitle: l10n.settingsBtToggleSub,
                value: bt.powered,
                onChanged: (v) => unawaited(c.bluetoothService.setPowered(v)),
              ),
            ),
          ],
        ),
        if (bt.errorMessage != null && bt.errorMessage!.isNotEmpty) ...[
          const SizedBox(height: 12),
          ExpressiveSegmentCard(
            color: scheme.errorContainer.withValues(alpha: 0.72),
            onTap: c.bluetoothService.clearError,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 18,
                    color: scheme.onErrorContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      bt.errorMessage!,
                      style: TextStyle(
                        color: scheme.onErrorContainer,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (pairing != null) ...[
          const SizedBox(height: 12),
          ExpressiveSettingsGroup(
            children: [
              ExpressiveSegmentCard(
                color: scheme.primaryContainer.withValues(alpha: 0.55),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        pairing.needsConfirmation
                            ? l10n.qsBtPairWithConfirm(pairing.deviceName)
                            : (pairing.kind == BluetoothPairingKind.requestPin
                                ? l10n.qsBtEnterPinFor(pairing.deviceName)
                                : l10n.qsBtEnterPasskeyOn(pairing.deviceName)),
                        style: TextStyle(
                          color: scheme.onPrimaryContainer,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (pairing.passkey != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          pairing.passkey!,
                          style: TextStyle(
                            color: scheme.onPrimaryContainer,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 3,
                          ),
                        ),
                      ],
                      if (pairing.needsInput) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: _pinCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            hintText: l10n.settingsBtPinHint,
                            filled: true,
                            fillColor: scheme.surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () {
                              _pinCtrl.clear();
                              c.bluetoothService.respondToPairing(accept: false);
                            },
                            child: Text(l10n.settingsBtPairReject),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () {
                              final pin = _pinCtrl.text.trim();
                              _pinCtrl.clear();
                              c.bluetoothService.respondToPairing(
                                accept: true,
                                input: pairing.needsInput ? pin : null,
                              );
                            },
                            child: Text(
                              pairing.needsConfirmation
                                  ? l10n.settingsBtPairAccept
                                  : l10n.settingsBtPairSubmit,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
        if (connected.isNotEmpty) ...[
          ExpressiveSectionLabel(label: l10n.settingsBtConnectedGroup),
          ExpressiveSettingsGroup(
            children: [
              for (final dev in connected)
                _buildDeviceRow(context, l10n, scheme, dev, bt),
            ],
          ),
        ],
        if (paired.isNotEmpty) ...[
          ExpressiveSectionLabel(label: l10n.settingsBtPairedGroup),
          ExpressiveSettingsGroup(
            children: [
              for (final dev in paired)
                _buildDeviceRow(context, l10n, scheme, dev, bt),
            ],
          ),
        ],
        ExpressiveSectionLabel(
          label: l10n.settingsBtAvailableGroup,
          trailing: bt.powered
              ? IconButton.filledTonal(
                  tooltip: bt.discovering
                      ? l10n.settingsBtStopScan
                      : l10n.settingsBtScan,
                  onPressed: () => unawaited(
                    bt.discovering
                        ? c.bluetoothService.stopScan()
                        : c.bluetoothService.startContinuousScan(),
                  ),
                  icon: bt.discovering
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.radar_rounded, size: 19),
                )
              : null,
        ),
        if (!bt.powered)
          ExpressiveSettingsGroup(
            children: [
              ExpressivePreferenceTile(
                leadingIcon: Icons.bluetooth_disabled_rounded,
                title: l10n.qsBtTurnOnHint,
              ),
            ],
          )
        else if (available.isEmpty)
          ExpressiveSettingsGroup(
            children: [
              ExpressivePreferenceTile(
                leadingIcon: Icons.bluetooth_searching_rounded,
                title: bt.discovering ? l10n.qsBtScanning : l10n.settingsBtEmpty,
              ),
            ],
          )
        else
          ExpressiveSettingsGroup(
            children: [
              for (final dev in available)
                _buildDeviceRow(context, l10n, scheme, dev, bt),
            ],
          ),
      ],
    );
  }

  Widget _buildDeviceRow(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme scheme,
    BluetoothDeviceData dev,
    BluetoothSnapshot bt,
  ) {
    final c = widget.controller;
    final expanded = _expandedPath == dev.path;
    final connecting = bt.connectingPath == dev.path;

    return ExpressiveSegmentCard(
      rippleRadius: 720,
      onTap: () {
        if (dev.connected || dev.paired) {
          setState(() => _expandedPath = expanded ? null : dev.path);
        } else {
          unawaited(c.bluetoothService.connectDevice(dev.path));
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: dev.connected
                        ? scheme.primaryContainer
                        : scheme.surfaceContainerHighest.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    _deviceIcon(dev.kind),
                    size: 19,
                    color: dev.connected
                        ? scheme.onPrimaryContainer
                        : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dev.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        connecting ? l10n.qsStatusConnecting : dev.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: dev.connected
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (dev.connected || dev.paired)
                  IconButton(
                    tooltip: l10n.settingsEditDevice,
                    onPressed: () => unawaited(_editBluetoothDevice(dev)),
                    icon: Icon(
                      Icons.tune_rounded,
                      size: 19,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                if (connecting)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else if (dev.connected)
                  IconButton(
                    tooltip: l10n.settingsNetworkDisconnect,
                    onPressed: () =>
                        unawaited(c.bluetoothService.disconnectDevice(dev.path)),
                    icon: Icon(
                      Icons.link_off_rounded,
                      size: 20,
                      color: scheme.primary,
                    ),
                  )
                else if (dev.paired)
                  TextButton(
                    onPressed: () =>
                        unawaited(c.bluetoothService.connectDevice(dev.path)),
                    child: Text(l10n.qsActionConnect),
                  ),
              ],
            ),
            if (expanded && dev.detailLines.isNotEmpty) ...[
              const SizedBox(height: 10),
              Divider(
                height: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 10),
              for (final (k, v) in dev.detailLines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 100,
                        child: Text(
                          k,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          v,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (dev.paired)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () =>
                        unawaited(c.bluetoothService.forgetDevice(dev.path)),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 16,
                      color: scheme.error,
                    ),
                    label: Text(
                      l10n.qsActionForget,
                      style: TextStyle(color: scheme.error),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
