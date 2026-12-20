import 'dart:async';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';
import '../../l10n/l10n.dart';
import '../../services/network_service.dart';
import '../../services/proxy_service.dart';
import '../../ui/widgets/marial_button_group.dart';
import '../../ui/widgets/marial_status_icons.dart';
import '../settings_controller.dart';
import '../widgets/expressive_widgets.dart';

class NetworkSettingsPage extends StatefulWidget {
  const NetworkSettingsPage({
    super.key,
    required this.controller,
    this.onBack,
  });

  final SettingsController controller;
  final VoidCallback? onBack;

  @override
  State<NetworkSettingsPage> createState() => _NetworkSettingsPageState();
}

class _NetworkSettingsPageState extends State<NetworkSettingsPage> {
  String? _expandedId;
  String? _copiedRowKey;
  Timer? _copiedTimer;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  void _copyDetail(String rowKey, String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    _copiedTimer?.cancel();
    setState(() => _copiedRowKey = rowKey);
    _copiedTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _copiedRowKey = null);
    });
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.netCopiedValue(label)),
          duration: const Duration(milliseconds: 1400),
        ),
      );
  }

  String _proxySummary(AppLocalizations l10n, ProxyConfig cfg) {
    return switch (cfg.mode) {
      ProxyMode.none => l10n.qsProxyOff,
      ProxyMode.manual => cfg.primaryEndpoint.isNotEmpty
          ? '${l10n.qsProxyManual} · ${cfg.primaryEndpoint}'
          : l10n.qsProxyManual,
      ProxyMode.auto => cfg.autoconfigUrl.isNotEmpty
          ? '${l10n.qsProxyAuto} · ${cfg.autoconfigUrl}'
          : l10n.qsProxyAuto,
    };
  }

  Future<void> _promptPasswordAndConnect(NetworkItemData item) async {
    final l10n = AppLocalizations.of(context);
    final pwdCtrl = TextEditingController();
    var obscure = true;
    final entered = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(item.name),
          content: TextField(
            controller: pwdCtrl,
            obscureText: obscure,
            autofocus: true,
            onSubmitted: (v) => Navigator.of(ctx).pop(v),
            decoration: InputDecoration(
              hintText: l10n.settingsNetworkPasswordHint,
              suffixIcon: IconButton(
                onPressed: () => setDialogState(() => obscure = !obscure),
                icon: Icon(
                  obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.qsActionCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(pwdCtrl.text),
              child: Text(l10n.settingsNetworkConnect),
            ),
          ],
        ),
      ),
    );
    pwdCtrl.dispose();
    if (entered != null && entered.isNotEmpty) {
      await widget.controller.networkService.connect(item.id, password: entered);
    }
  }

  Future<void> _editSavedWifi(NetworkItemData item) async {
    final l10n = AppLocalizations.of(context);
    final loaded = await widget.controller.networkService
            .readSavedProfile(item.name) ??
        WifiProfileConfig(
          connectionId: item.name,
          autoConnect: true,
          priority: 0,
          manualIpv4: false,
          ipv4AddressCidr: item.ipv4.isNotEmpty ? '${item.ipv4}/24' : '',
          ipv4Gateway: item.gateway,
          ipv4Dns: item.dns.join(','),
        );
    if (!mounted) return;

    var autoConnect = loaded.autoConnect;
    var manualIp = loaded.manualIpv4;
    final prioCtrl = TextEditingController(text: '${loaded.priority}');
    final ipCtrl = TextEditingController(text: loaded.ipv4AddressCidr);
    final gwCtrl = TextEditingController(text: loaded.ipv4Gateway);
    final dnsCtrl = TextEditingController(text: loaded.ipv4Dns);
    final pwdCtrl = TextEditingController();
    var obscure = true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(item.name),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.settingsWifiAutoConnect),
                    value: autoConnect,
                    onChanged: (v) => setDialogState(() => autoConnect = v),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: prioCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.settingsWifiPriority,
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.settingsWifiIpMode,
                    style: Theme.of(ctx).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 6),
                  MarialButtonGroup<bool>(
                    options: [
                      MarialButtonGroupOption(
                        value: false,
                        label: l10n.settingsWifiIpDhcp,
                      ),
                      MarialButtonGroupOption(
                        value: true,
                        label: l10n.settingsWifiIpManual,
                      ),
                    ],
                    selected: manualIp,
                    onChanged: (v) => setDialogState(() => manualIp = v),
                  ),
                  if (manualIp) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: ipCtrl,
                      decoration: InputDecoration(
                        labelText: l10n.settingsWifiIpAddress,
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: gwCtrl,
                      decoration: InputDecoration(
                        labelText: l10n.netDetailGateway,
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: dnsCtrl,
                      decoration: InputDecoration(
                        labelText: l10n.netDetailDns,
                        isDense: true,
                      ),
                    ),
                  ],
                  if (item.isSecured) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: pwdCtrl,
                      obscureText: obscure,
                      decoration: InputDecoration(
                        labelText: l10n.settingsWifiNewPassword,
                        isDense: true,
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setDialogState(() => obscure = !obscure),
                          icon: Icon(
                            obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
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
      await widget.controller.networkService.updateSavedProfile(
        WifiProfileConfig(
          connectionId: loaded.connectionId,
          autoConnect: autoConnect,
          priority: int.tryParse(prioCtrl.text.trim()) ?? loaded.priority,
          manualIpv4: manualIp,
          ipv4AddressCidr: ipCtrl.text.trim(),
          ipv4Gateway: gwCtrl.text.trim(),
          ipv4Dns: dnsCtrl.text.trim(),
        ),
        newPassword: pwdCtrl.text.isEmpty ? null : pwdCtrl.text,
      );
    }
    prioCtrl.dispose();
    ipCtrl.dispose();
    gwCtrl.dispose();
    dnsCtrl.dispose();
    pwdCtrl.dispose();
  }

  IconData _wifiIcon(NetworkItemData item) => marialNetworkSignalIcon(
        isWifi: item.isWifi,
        strength: item.strength,
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final c = widget.controller;
    final net = c.network;
    final connected = net.items.where((e) => e.connected).toList(growable: false);
    final available = net.items.where((e) => !e.connected).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpressivePageHeader(
          title: l10n.settingsCatNetwork,
          onBack: widget.onBack,
        ),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveHighlightPulse(
              targetId: 'wifi',
              isDefault: true,
              child: ExpressiveSwitchTile(
                leadingIcon: net.wifiEnabled
                    ? Icons.wifi_rounded
                    : Icons.wifi_off_rounded,
                title: l10n.settingsNetworkWifi,
                subtitle: l10n.settingsNetworkWifiSub,
                value: net.wifiEnabled,
                onChanged: (v) => unawaited(c.networkService.setWifiEnabled(v)),
              ),
            ),
            ExpressivePreferenceTile(
              leadingIcon: Icons.public_rounded,
              title: l10n.settingsProxySection,
              subtitle: _proxySummary(l10n, c.proxy),
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
              onTap: () => c.selectPage(SettingsPageId.proxy),
            ),
          ],
        ),
        if (net.errorMessage != null && net.errorMessage!.isNotEmpty) ...[
          const SizedBox(height: 12),
          ExpressiveSegmentCard(
            color: scheme.errorContainer.withValues(alpha: 0.72),
            onTap: c.networkService.clearError,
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
                      net.errorMessage!,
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
        if (connected.isNotEmpty) ...[
          ExpressiveSectionLabel(label: l10n.settingsNetworkConnected),
          ExpressiveSettingsGroup(
            children: [
              for (final item in connected)
                ExpressiveSegmentCard(
                  rippleRadius: 720,
                  onTap: () {
                    setState(() {
                      _expandedId = _expandedId == item.id ? null : item.id;
                    });
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: scheme.primaryContainer,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                _wifiIcon(item),
                                size: 19,
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item.subtitle,
                                    style: TextStyle(
                                      color: scheme.primary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (item.saved && item.isWifi)
                              IconButton(
                                tooltip: l10n.settingsEditDevice,
                                onPressed: () => unawaited(_editSavedWifi(item)),
                                icon: Icon(
                                  Icons.tune_rounded,
                                  size: 19,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            IconButton(
                              tooltip: l10n.settingsNetworkDisconnect,
                              onPressed: () => unawaited(
                                c.networkService.disconnect(item.id),
                              ),
                              icon: Icon(
                                Icons.link_off_rounded,
                                size: 20,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(width: 2),
                            IconButton(
                              tooltip: _expandedId == item.id
                                  ? l10n.qsTooltipHideDetails
                                  : l10n.qsTooltipDetails,
                              onPressed: () {
                                setState(() {
                                  _expandedId =
                                      _expandedId == item.id ? null : item.id;
                                });
                              },
                              icon: AnimatedRotation(
                                turns: _expandedId == item.id ? 0.5 : 0.0,
                                duration: const Duration(milliseconds: 160),
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 20,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: (_expandedId == item.id &&
                                  item.detailLines.isNotEmpty)
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const SizedBox(height: 12),
                                    Divider(
                                      height: 1,
                                      color: scheme.outlineVariant
                                          .withValues(alpha: 0.4),
                                    ),
                                    const SizedBox(height: 8),
                                    for (final (k, v) in item.detailLines)
                                      _NetworkDetailRow(
                                        label: k,
                                        value: v,
                                        copied:
                                            _copiedRowKey == '${item.id}:$k',
                                        onTap: () => _copyDetail(
                                          '${item.id}:$k',
                                          k,
                                          v,
                                        ),
                                      ),
                                    if (item.saved)
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton.icon(
                                          onPressed: () => unawaited(
                                            c.networkService.forget(item.id),
                                          ),
                                          icon: Icon(
                                            Icons.delete_outline_rounded,
                                            size: 16,
                                            color: scheme.error,
                                          ),
                                          label: Text(
                                            l10n.settingsNetworkForget,
                                            style:
                                                TextStyle(color: scheme.error),
                                          ),
                                        ),
                                      ),
                                  ],
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
        ExpressiveSectionLabel(
          label: l10n.settingsNetworkAvailable,
          trailing: net.wifiEnabled
              ? IconButton.filledTonal(
                  tooltip:
                      net.scanning ? l10n.qsScanning : l10n.settingsNetworkScan,
                  onPressed: net.scanning
                      ? null
                      : () => unawaited(c.networkService.requestScan()),
                  icon: net.scanning
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 19),
                )
              : null,
        ),
        if (!net.wifiEnabled)
          ExpressiveSettingsGroup(
            children: [
              ExpressivePreferenceTile(
                leadingIcon: Icons.wifi_off_rounded,
                title: l10n.qsWifiTurnOnHint,
              ),
            ],
          )
        else if (available.isEmpty)
          ExpressiveSettingsGroup(
            children: [
              ExpressivePreferenceTile(
                leadingIcon: Icons.wifi_find_rounded,
                title: net.scanning
                    ? l10n.qsWifiScanning
                    : l10n.settingsNetworkEmpty,
              ),
            ],
          )
        else
          ExpressiveSettingsGroup(
            children: [
              for (final item in available)
                ExpressiveSegmentCard(
                  rippleRadius: 720,
                  onTap: () {
                    if (item.requiresPassword) {
                      unawaited(_promptPasswordAndConnect(item));
                    } else {
                      unawaited(c.networkService.connect(item.id));
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest
                                    .withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(11),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                _wifiIcon(item),
                                size: 19,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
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
                                    [
                                      if (item.isWifi)
                                        NetworkService.localizedSecurityLabel(
                                          item.security,
                                        ),
                                      if (item.saved) l10n.netSaved,
                                      if (item.isWifi && item.strength > 0)
                                        '${item.strength}%',
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (net.connectingId == item.id)
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            else
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (item.isSecured)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 4),
                                      child: Icon(
                                        Icons.lock_outline_rounded,
                                        size: 16,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  if (item.detailLines.isNotEmpty)
                                    IconButton(
                                      tooltip: l10n.qsTooltipDetails,
                                      onPressed: () {
                                        setState(() {
                                          _expandedId =
                                              _expandedId == item.id
                                                  ? null
                                                  : item.id;
                                        });
                                      },
                                      icon: Icon(
                                        _expandedId == item.id
                                            ? Icons.expand_less_rounded
                                            : Icons.info_outline_rounded,
                                        size: 18,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  if (item.saved && item.isWifi)
                                    IconButton(
                                      tooltip: l10n.settingsEditDevice,
                                      onPressed: () =>
                                          unawaited(_editSavedWifi(item)),
                                      icon: Icon(
                                        Icons.tune_rounded,
                                        size: 18,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  if (item.saved)
                                    IconButton(
                                      tooltip: l10n.settingsNetworkForget,
                                      onPressed: () => unawaited(
                                        c.networkService.forget(item.id),
                                      ),
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                        if (_expandedId == item.id &&
                            item.detailLines.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Divider(
                            height: 1,
                            color: scheme.outlineVariant.withValues(alpha: 0.35),
                          ),
                          const SizedBox(height: 6),
                          for (final (k, v) in item.detailLines)
                            _NetworkDetailRow(
                              label: k,
                              value: v,
                              copied: _copiedRowKey == '${item.id}:$k',
                              onTap: () => _copyDetail('${item.id}:$k', k, v),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _NetworkDetailRow extends StatelessWidget {
  const _NetworkDetailRow({
    required this.label,
    required this.value,
    required this.copied,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool copied;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          child: Row(
            children: [
              SizedBox(
                width: 116,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (copied) ...[
                      Icon(Icons.check_rounded, size: 14, color: scheme.primary),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        value,
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProxySettingsPage extends StatefulWidget {
  const ProxySettingsPage({
    super.key,
    required this.controller,
    this.onBackToNetwork,
  });

  final SettingsController controller;
  final VoidCallback? onBackToNetwork;

  @override
  State<ProxySettingsPage> createState() => _ProxySettingsPageState();
}

class _ProxySettingsPageState extends State<ProxySettingsPage> {
  late ProxyMode _draftMode;
  late bool _draftUseSame;
  bool _dirty = false;
  bool _savedFlash = false;
  Timer? _savedTimer;

  late final TextEditingController _httpHostCtrl;
  late final TextEditingController _httpPortCtrl;
  late final TextEditingController _httpsHostCtrl;
  late final TextEditingController _httpsPortCtrl;
  late final TextEditingController _socksHostCtrl;
  late final TextEditingController _socksPortCtrl;
  late final TextEditingController _pacUrlCtrl;
  late final TextEditingController _ignoreHostsCtrl;

  @override
  void initState() {
    super.initState();
    final cfg = widget.controller.proxy;
    _draftMode = cfg.mode;
    _draftUseSame = cfg.useSameProxy;
    _httpHostCtrl = TextEditingController();
    _httpPortCtrl = TextEditingController();
    _httpsHostCtrl = TextEditingController();
    _httpsPortCtrl = TextEditingController();
    _socksHostCtrl = TextEditingController();
    _socksPortCtrl = TextEditingController();
    _pacUrlCtrl = TextEditingController();
    _ignoreHostsCtrl = TextEditingController();
    _syncControllers(cfg);
    widget.controller.addListener(_onControllerUpdated);
  }

  @override
  void dispose() {
    _savedTimer?.cancel();
    widget.controller.removeListener(_onControllerUpdated);
    _httpHostCtrl.dispose();
    _httpPortCtrl.dispose();
    _httpsHostCtrl.dispose();
    _httpsPortCtrl.dispose();
    _socksHostCtrl.dispose();
    _socksPortCtrl.dispose();
    _pacUrlCtrl.dispose();
    _ignoreHostsCtrl.dispose();
    super.dispose();
  }

  void _syncControllers(ProxyConfig cfg) {
    _httpHostCtrl.text = cfg.httpHost;
    _httpPortCtrl.text = cfg.httpPort > 0 ? '${cfg.httpPort}' : '';
    _httpsHostCtrl.text = cfg.httpsHost;
    _httpsPortCtrl.text = cfg.httpsPort > 0 ? '${cfg.httpsPort}' : '';
    _socksHostCtrl.text = cfg.socksHost;
    _socksPortCtrl.text = cfg.socksPort > 0 ? '${cfg.socksPort}' : '';
    _pacUrlCtrl.text = cfg.autoconfigUrl;
    _ignoreHostsCtrl.text = cfg.ignoreHosts.join(', ');
  }

  void _onControllerUpdated() {
    if (!mounted || _dirty) return;
    final cfg = widget.controller.proxy;
    setState(() {
      _draftMode = cfg.mode;
      _draftUseSame = cfg.useSameProxy;
      _syncControllers(cfg);
    });
  }

  static int _parsePort(String raw) =>
      (int.tryParse(raw.trim()) ?? 0).clamp(0, 65535);

  Future<void> _applyChanges({ProxyMode? forceMode}) async {
    final cur = widget.controller.proxy;
    final mode = forceMode ?? _draftMode;
    final ignoreList = _ignoreHostsCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    final httpHost = _httpHostCtrl.text.trim();
    final httpPort = _parsePort(_httpPortCtrl.text);
    final next = cur.copyWith(
      mode: mode,
      useSameProxy: _draftUseSame,
      httpHost: httpHost,
      httpPort: httpPort,
      httpsHost: _draftUseSame ? httpHost : _httpsHostCtrl.text.trim(),
      httpsPort: _draftUseSame ? httpPort : _parsePort(_httpsPortCtrl.text),
      socksHost: _draftUseSame ? httpHost : _socksHostCtrl.text.trim(),
      socksPort: _draftUseSame ? httpPort : _parsePort(_socksPortCtrl.text),
      autoconfigUrl: _pacUrlCtrl.text.trim(),
      ignoreHosts: ignoreList,
    );
    _dirty = false;
    FocusScope.of(context).unfocus();
    await widget.controller.proxyService.applyConfig(next);
    if (!mounted) return;
    setState(() => _savedFlash = true);
    _savedTimer?.cancel();
    _savedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _savedFlash = false);
    });
  }

  Future<void> _selectMode(ProxyMode mode) async {
    setState(() {
      _draftMode = mode;
      _dirty = mode != ProxyMode.none;
    });
    if (mode == ProxyMode.none) {
      _dirty = false;
      await widget.controller.proxyService.setMode(ProxyMode.none);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final cfg = widget.controller.proxy;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpressivePageHeader(
          title: l10n.settingsProxySection,
          subtitle: l10n.settingsCatNetwork,
          onBack: widget.onBackToNetwork,
        ),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveHighlightPulse(
              targetId: 'mode',
              isDefault: true,
              child: ExpressiveSegmentCard(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.qsProxyMode,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 12),
                      MarialButtonGroup<ProxyMode>(
                        options: [
                          MarialButtonGroupOption(
                            value: ProxyMode.none,
                            label: l10n.qsProxyOff,
                          ),
                          MarialButtonGroupOption(
                            value: ProxyMode.manual,
                            label: l10n.qsProxyManual,
                          ),
                          MarialButtonGroupOption(
                            value: ProxyMode.auto,
                            label: l10n.qsProxyAuto,
                          ),
                        ],
                        selected: _draftMode,
                        onChanged: (v) => unawaited(_selectMode(v)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ExpressivePreferenceTile(
              leadingIcon: Icons.sync_rounded,
              title: l10n.settingsProxyProtocols,
              trailing: Wrap(
                spacing: 8,
                children: [
                  _SyncBadge(
                    label: l10n.qsProxyProtocolGsettings,
                    active: cfg.gsettingsAvailable,
                  ),
                  _SyncBadge(
                    label: l10n.qsProxyProtocolKde,
                    active: cfg.kdeSynced,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_draftMode == ProxyMode.manual)
          ExpressiveSettingsGroup(
            children: [
              ExpressiveSwitchTile(
                title: l10n.qsProxyUseSame,
                value: _draftUseSame,
                onChanged: (v) {
                  setState(() {
                    _draftUseSame = v;
                    _dirty = true;
                  });
                },
              ),
              ExpressiveSegmentCard(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ProxyEndpointFields(
                        protocol: l10n.qsProxyHttp,
                        hostController: _httpHostCtrl,
                        portController: _httpPortCtrl,
                        hostHint: l10n.qsProxyHost,
                        portHint: l10n.qsProxyPort,
                        onChanged: () => _dirty = true,
                      ),
                      if (!_draftUseSame) ...[
                        const SizedBox(height: 12),
                        _ProxyEndpointFields(
                          protocol: l10n.qsProxyHttps,
                          hostController: _httpsHostCtrl,
                          portController: _httpsPortCtrl,
                          hostHint: l10n.qsProxyHost,
                          portHint: l10n.qsProxyPort,
                          onChanged: () => _dirty = true,
                        ),
                        const SizedBox(height: 12),
                        _ProxyEndpointFields(
                          protocol: l10n.qsProxySocks,
                          hostController: _socksHostCtrl,
                          portController: _socksPortCtrl,
                          hostHint: l10n.qsProxyHost,
                          portHint: l10n.qsProxyPort,
                          onChanged: () => _dirty = true,
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextField(
                        controller: _ignoreHostsCtrl,
                        onChanged: (_) => _dirty = true,
                        decoration: InputDecoration(
                          labelText: l10n.qsProxyIgnoreHosts,
                          hintText: 'localhost, 127.0.0.0/8, ::1',
                          filled: true,
                          fillColor: scheme.surfaceContainerHighest
                              .withValues(alpha: 0.45),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          if (_savedFlash)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 16,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  l10n.settingsProxySaved,
                                  style: TextStyle(
                                    color: scheme.primary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          const Spacer(),
                          FilledButton(
                            onPressed: () => unawaited(_applyChanges()),
                            child: Text(l10n.qsProxyApply),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          )
        else if (_draftMode == ProxyMode.auto)
          ExpressiveSettingsGroup(
            children: [
              ExpressiveSegmentCard(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _pacUrlCtrl,
                        onChanged: (_) => _dirty = true,
                        decoration: InputDecoration(
                          labelText: l10n.qsProxyPacUrl,
                          hintText: 'http://127.0.0.1/proxy.pac',
                          filled: true,
                          fillColor: scheme.surfaceContainerHighest
                              .withValues(alpha: 0.45),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _ignoreHostsCtrl,
                        onChanged: (_) => _dirty = true,
                        decoration: InputDecoration(
                          labelText: l10n.qsProxyIgnoreHosts,
                          hintText: 'localhost, 127.0.0.0/8, ::1',
                          filled: true,
                          fillColor: scheme.surfaceContainerHighest
                              .withValues(alpha: 0.45),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          if (_savedFlash)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 16,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  l10n.settingsProxySaved,
                                  style: TextStyle(
                                    color: scheme.primary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          const Spacer(),
                          FilledButton(
                            onPressed: () => unawaited(_applyChanges()),
                            child: Text(l10n.qsProxyApply),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          )
        else
          ExpressiveSettingsGroup(
            children: [
              ExpressivePreferenceTile(
                leadingIcon: Icons.info_outline_rounded,
                title: cfg.primaryEndpoint.isNotEmpty
                    ? '${l10n.qsProxyManual}: ${cfg.primaryEndpoint}'
                    : l10n.qsProxyNotConfigured,
              ),
            ],
          ),
      ],
    );
  }
}

class _SyncBadge extends StatelessWidget {
  const _SyncBadge({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active
            ? scheme.primaryContainer.withValues(alpha: 0.72)
            : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active ? Icons.check_circle_rounded : Icons.remove_circle_outline,
            size: 14,
            color: active ? scheme.primary : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color:
                  active ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProxyEndpointFields extends StatelessWidget {
  const _ProxyEndpointFields({
    required this.protocol,
    required this.hostController,
    required this.portController,
    required this.hostHint,
    required this.portHint,
    required this.onChanged,
  });

  final String protocol;
  final TextEditingController hostController;
  final TextEditingController portController;
  final String hostHint;
  final String portHint;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        SizedBox(
          width: 60,
          child: Text(
            protocol,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: TextField(
            controller: hostController,
            onChanged: (_) => onChanged(),
            decoration: InputDecoration(
              hintText: hostHint,
              isDense: true,
              filled: true,
              fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 1,
          child: TextField(
            controller: portController,
            keyboardType: TextInputType.number,
            onChanged: (_) => onChanged(),
            decoration: InputDecoration(
              hintText: portHint,
              isDense: true,
              filled: true,
              fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
