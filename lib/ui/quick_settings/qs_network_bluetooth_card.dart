part of 'quick_settings_panel.dart';

class _ExpandedTileCard extends StatefulWidget {
  const _ExpandedTileCard({
    required this.tileId,
    required this.controller,
    required this.targetWidth,
    required this.targetHeight,
    required this.sourceCompact,
    required this.sourceWidth,
    required this.borderRadius,
    required this.expandProgress,
    required this.expandedDetailId,
    required this.onExpandedDetailChanged,
    required this.onPromptVisibilityChanged,
  });

  final QuickTileId tileId;
  final QuickSettingsController controller;
  final double targetWidth;
  final double targetHeight;
  final bool sourceCompact;
  final double sourceWidth;
  final double borderRadius;
  final double expandProgress;
  final String? expandedDetailId;
  final ValueChanged<String?> onExpandedDetailChanged;
  final ValueChanged<bool> onPromptVisibilityChanged;

  @override
  State<_ExpandedTileCard> createState() => _ExpandedTileCardState();
}

class _ExpandedTileCardState extends State<_ExpandedTileCard> {
  final AnimatedScrollController _scrollController = AnimatedScrollController(
    animationFactory: const ChromiumImpulse(),
  );
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _pinCtrl = TextEditingController();
  String? _copiedDetailKey;
  Timer? _copiedTimer;
  QuickConnectItem? _passwordPromptItem;
  bool _obscurePassword = true;
  bool _btPinKeyboardExclusive = false;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    if (_passwordPromptItem != null || _btPinKeyboardExclusive) {
      widget.controller.setPopoverKeyboardExclusive(false);
    }
    _passwordCtrl.dispose();
    _pinCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _openWifiPasswordPrompt(QuickConnectItem item) {
    _passwordCtrl.clear();
    setState(() {
      _passwordPromptItem = item;
      _obscurePassword = true;
    });
    widget.controller.clearError(QuickTileId.internet);
    widget.controller.setPopoverKeyboardExclusive(true);
    widget.onPromptVisibilityChanged(true);
  }

  void _closeWifiPasswordPrompt() {
    if (_passwordPromptItem == null) return;
    _passwordCtrl.clear();
    setState(() => _passwordPromptItem = null);
    widget.controller.setPopoverKeyboardExclusive(false);
    widget.onPromptVisibilityChanged(false);
  }

  void _submitWifiPassword() {
    final item = _passwordPromptItem;
    final pwd = _passwordCtrl.text;
    if (item == null || pwd.isEmpty) return;
    _closeWifiPasswordPrompt();
    widget.controller.connectWifiWithPassword(item.id, pwd);
  }

  void _toggleItemDetail(String itemId) {
    final nextId = widget.expandedDetailId == itemId ? null : itemId;
    widget.onExpandedDetailChanged(nextId);
  }

  void _copyDetailValue(String rowKey, String value) {
    Clipboard.setData(ClipboardData(text: value));
    _copiedTimer?.cancel();
    setState(() => _copiedDetailKey = rowKey);
    _copiedTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _copiedDetailKey = null);
    });
  }

  Widget _buildDetailLinesBlock(
    ColorScheme scheme,
    String itemId,
    List<(String, String)> lines,
  ) {
    return Column(
      children: [
        for (var i = 0; i < lines.length; i++) ...[
          if (i > 0) const SizedBox(height: 2),
          Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () =>
                  _copyDetailValue('$itemId:${lines[i].$1}', lines[i].$2),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 20.0),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Row(
                    children: [
                      Text(
                        lines[i].$1,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 11,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (_copiedDetailKey == '$itemId:${lines[i].$1}') ...[
                              Icon(
                                Icons.check_rounded,
                                size: 12,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 4),
                            ],
                            Flexible(
                              child: Text(
                                lines[i].$2,
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  height: 1.25,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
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
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final tileId = widget.tileId;
    final controller = widget.controller;
    final t = widget.expandProgress;
    final scanning = controller.isScanning(tileId);

    final (
      icon,
      enabled,
      connectedItems,
      items,
      onToggle,
      fallbackTitle,
      emptyStatus,
    ) = switch (tileId) {
      QuickTileId.internet => (
          controller.wifiEnabled ? Icons.wifi_rounded : Icons.wifi_off_rounded,
          controller.wifiEnabled,
          controller.connectedInternets,
          controller.internetNetworks,
          controller.toggleWifi,
          l10n.qsTileInternet,
          l10n.qsNotConnected,
        ),
      _ => (
          controller.bluetoothEnabled
              ? Icons.bluetooth_rounded
              : Icons.bluetooth_disabled_rounded,
          controller.bluetoothEnabled,
          controller.connectedBluetooths,
          controller.bluetoothDevices,
          controller.toggleBluetooth,
          l10n.qsTileBluetooth,
          l10n.qsNotConnected,
        ),
    };

    final primaryItem = connectedItems.firstOrNull;
    final extraConnected = connectedItems.length > 1
        ? connectedItems.sublist(1)
        : const <QuickConnectItem>[];
    final title = primaryItem?.name ?? fallbackTitle;
    final status = (!enabled && primaryItem == null)
        ? l10n.qsOff
        : (primaryItem != null
            ? primaryItem.subtitle
            : (scanning ? l10n.qsScanning : emptyStatus));

    // If the currently inspected item was disconnected, clear detail state.
    if (widget.expandedDetailId != null &&
        !connectedItems.any((e) => e.id == widget.expandedDetailId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.expandedDetailId == null) return;
        widget.onExpandedDetailChanged(null);
      });
    }

    // Smoothly interpolate geometry & colors from the resting _QuickTile at t=0
    // to the exact same 34px-icon row geometry used by all rows at t=1 so every
    // connected & candidate row aligns on a single unified vertical grid.
    final headerHeight = lerpDouble(60.0, 56.0, t)!;
    const endIconRect = Rect.fromLTWH(16.0, 11.0, 34.0, 34.0);
    final startCenteredX = ((widget.sourceWidth - 44.0) / 2.0).clamp(8.0, 48.0);
    final startIconX = widget.sourceCompact ? startCenteredX : 8.0;
    final startIconRect = Rect.fromLTWH(startIconX, 8.0, 44.0, 44.0);
    final curIconSlotRect = Rect.lerp(startIconRect, endIconRect, t)!;
    final headerTextOpacity = widget.sourceCompact
        ? ((t - 0.15) / 0.65).clamp(0.0, 1.0)
        : 1.0;
    final headerIconSize =
        lerpDouble(widget.sourceCompact ? 24.0 : 20.0, 18.0, t)!;
    final headerTitleSize = lerpDouble(13.0, 12.5, t)!;
    final headerSubSize = lerpDouble(11.0, 10.5, t)!;
    final tileNeutralBg = MarialShadeColors.surfaceEffect1(scheme);
    final cardBg = Color.lerp(tileNeutralBg, scheme.surfaceContainerHighest, t)!;
    final restTitleColor = (widget.sourceCompact && enabled)
        ? scheme.onPrimary
        : scheme.onSurface;
    final titleColor = Color.lerp(restTitleColor, scheme.onSurface, t)!;
    final restSubColor = (widget.sourceCompact && enabled)
        ? scheme.onPrimary.withValues(alpha: 0.8)
        : scheme.onSurfaceVariant;
    final expandedSubColor =
        primaryItem != null ? scheme.primary : scheme.onSurfaceVariant;
    final subColor = Color.lerp(restSubColor, expandedSubColor, t)!;

    final Rect curBlockRect;
    final double curBlockRadius;
    final Color blockBg;
    final Color iconFg;
    if (widget.sourceCompact) {
      if (enabled) {
        curBlockRect = Rect.lerp(
          Rect.fromLTWH(0.0, 0.0, widget.sourceWidth, 60.0),
          endIconRect,
          t,
        )!;
        curBlockRadius = lerpDouble(16.0, 17.0, t)!;
        blockBg = scheme.primary;
        iconFg = scheme.onPrimary;
      } else {
        curBlockRect = curIconSlotRect;
        curBlockRadius = lerpDouble(22.0, 17.0, t)!;
        final dstBg = scheme.surfaceContainerHigh;
        blockBg = dstBg.withValues(alpha: dstBg.a * t);
        iconFg = Color.lerp(scheme.onSurface, scheme.onSurfaceVariant, t)!;
      }
    } else {
      curBlockRect = curIconSlotRect;
      curBlockRadius = lerpDouble(enabled ? 12.0 : 22.0, 17.0, t)!;
      blockBg = enabled
          ? scheme.primary
          : Color.lerp(
              MarialShadeColors.surfaceEffect2(scheme),
              scheme.surfaceContainerHigh,
              t,
            )!;
      iconFg = enabled
          ? scheme.onPrimary
          : Color.lerp(scheme.onSurface, scheme.onSurfaceVariant, t)!;
    }

    final bodyOpacity = ((t - 0.25) / 0.75).clamp(0.0, 1.0);
    final trailingReserve = primaryItem != null ? 116.0 : 78.0;
    final textStartX = widget.sourceCompact ? (startCenteredX + 44.0 + 10.0) : 62.0;
    final textLeft = lerpDouble(textStartX, 60.0, t)!;
    final startTextWidth = math.max(40.0, widget.sourceWidth - textStartX - 12.0);
    final endTextWidth =
        math.max(80.0, widget.targetWidth - 60.0 - 16.0 - trailingReserve);
    final textWidth = lerpDouble(startTextWidth, endTextWidth, t)!;
    final restHadSubtitle = enabled;
    final subVisibility = restHadSubtitle ? 1.0 : bodyOpacity;
    final subHeightFactor = restHadSubtitle ? 1.0 : t;
    final candidates = items.where((e) => !e.connected).toList();
    final primaryExpanded =
        primaryItem != null && widget.expandedDetailId == primaryItem.id;
    final connectingId = controller.connectingId(tileId);
    final errorMsg = controller.errorMessage(tileId);
    final btPairingReq = tileId == QuickTileId.bluetooth
        ? controller.bluetoothPairingRequest
        : null;

    // Manage exclusive keyboard focus automatically for Bluetooth PIN input prompts.
    final needsBtPinKeyboard = btPairingReq != null && btPairingReq.needsInput;
    if (needsBtPinKeyboard != _btPinKeyboardExclusive) {
      _btPinKeyboardExclusive = needsBtPinKeyboard;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (needsBtPinKeyboard) {
          _pinCtrl.clear();
          controller.setPopoverKeyboardExclusive(true);
        } else if (_passwordPromptItem == null) {
          controller.setPopoverKeyboardExclusive(false);
        }
      });
    }

    return Material(
      color: cardBg,
      elevation: 10 * t,
      shadowColor: Colors.black.withValues(alpha: 0.7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.9 * t),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: widget.targetWidth,
        maxWidth: widget.targetWidth,
        minHeight: widget.targetHeight,
        maxHeight: widget.targetHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: headerHeight,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fromRect(
                    rect: curBlockRect,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: blockBg,
                          borderRadius: BorderRadius.circular(curBlockRadius),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fromRect(
                    rect: curIconSlotRect,
                    child: Material(
                      type: MaterialType.transparency,
                      borderRadius: BorderRadius.circular(curBlockRadius),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onToggle,
                        child: Center(
                          child: tileId == QuickTileId.internet
                              ? (primaryItem != null &&
                                      (primaryItem.id.startsWith('eth:') ||
                                          primaryItem.id.startsWith('eth-'))
                                  ? Icon(
                                      Icons.settings_ethernet_rounded,
                                      size: headerIconSize,
                                      color: iconFg,
                                    )
                                  : AnimatedWifiIcon(
                                      enabled: enabled,
                                      scanning: scanning && primaryItem == null,
                                      connected: primaryItem != null,
                                      size: headerIconSize,
                                      color: iconFg,
                                    ))
                              : AnimatedBluetoothIcon(
                                  enabled: enabled,
                                  scanning: scanning && primaryItem == null,
                                  connected: primaryItem != null,
                                  size: headerIconSize,
                                  color: iconFg,
                                ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: textLeft,
                    width: textWidth,
                    top: 0,
                    bottom: 0,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: (primaryItem != null && bodyOpacity > 0.5)
                          ? () => _toggleItemDetail(primaryItem.id)
                          : null,
                      child: Opacity(
                        opacity: headerTextOpacity,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: titleColor,
                                fontSize: headerTitleSize,
                                fontWeight: FontWeight.w600,
                                height: 1.15,
                              ),
                            ),
                            ClipRect(
                              child: Align(
                                alignment: Alignment.topLeft,
                                heightFactor: subHeightFactor,
                                child: Opacity(
                                  opacity: subVisibility,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 1),
                                    child: Text(
                                      status,
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: subColor,
                                        fontSize: headerSubSize,
                                        fontWeight: FontWeight.w500,
                                        height: 1.15,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 16,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: IgnorePointer(
                        ignoring: bodyOpacity < 0.2,
                        child: Opacity(
                          opacity: bodyOpacity,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (primaryItem != null) ...[
                                Tooltip(
                                  message: l10n.qsTooltipDisconnect,
                                  child: Material(
                                    color: scheme.surfaceContainerHigh,
                                    shape: const CircleBorder(),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () => controller.disconnectItem(
                                        tileId,
                                        primaryItem.id,
                                      ),
                                      child: SizedBox(
                                        width: 32,
                                        height: 32,
                                        child: Icon(
                                          Icons.link_off_rounded,
                                          size: 15,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Tooltip(
                                  message: primaryExpanded
                                      ? l10n.qsTooltipHideDetails
                                      : l10n.qsTooltipDetails,
                                  child: Material(
                                    color: primaryExpanded
                                        ? scheme.primaryContainer
                                        : scheme.surfaceContainerHigh,
                                    shape: const CircleBorder(),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () =>
                                          _toggleItemDetail(primaryItem.id),
                                      child: SizedBox(
                                        width: 32,
                                        height: 32,
                                        child: AnimatedRotation(
                                          turns: primaryExpanded ? 0.5 : 0.0,
                                          duration: MarialTheme.shortMotion,
                                          curve: MarialTheme.motionCurve,
                                          child: Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            size: 17,
                                            color: primaryExpanded
                                                ? scheme.onPrimaryContainer
                                                : scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ] else
                                Tooltip(
                                  message: l10n.qsTooltipScan,
                                  child: Material(
                                    color: scanning
                                        ? scheme.primaryContainer
                                        : scheme.surfaceContainerHigh,
                                    shape: const CircleBorder(),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () => controller.triggerScan(tileId),
                                      child: SizedBox(
                                        width: 32,
                                        height: 32,
                                        child: Icon(
                                          Icons.radar_rounded,
                                          size: 16,
                                          color: scanning
                                              ? scheme.onPrimaryContainer
                                              : scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              const SizedBox(width: 6),
                              Tooltip(
                                message: l10n.settingsTitle,
                                child: Material(
                                  color: scheme.surfaceContainerHigh,
                                  shape: const CircleBorder(),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () => controller.openSettings(
                                      tileId == QuickTileId.internet
                                          ? 'network'
                                          : 'bluetooth',
                                    ),
                                    child: SizedBox(
                                      width: 32,
                                      height: 32,
                                      child: Icon(
                                        Icons.settings_outlined,
                                        size: 16,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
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
            if (bodyOpacity > 0.01)
              Expanded(
                child: Opacity(
                  opacity: bodyOpacity,
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                    children: [
                      // Primary item's expandable details (collapsed by default)
                      if (primaryItem != null)
                        AnimatedSize(
                          duration: MarialTheme.shortMotion,
                          curve: MarialTheme.motionCurve,
                          alignment: Alignment.topCenter,
                          child: (primaryExpanded &&
                                  (primaryItem.detailLines.isNotEmpty ||
                                      primaryItem.saved))
                              ? Container(
                                  margin:
                                      const EdgeInsets.fromLTRB(4, 0, 4, 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Column(
                                    children: [
                                      _buildDetailLinesBlock(
                                        scheme,
                                        primaryItem.id,
                                        primaryItem.detailLines,
                                      ),
                                      if (primaryItem.saved) ...[
                                        const SizedBox(height: 8),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: Material(
                                            color: scheme.surfaceContainerHighest,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            clipBehavior: Clip.antiAlias,
                                            child: InkWell(
                                              onTap: () {
                                                _toggleItemDetail(
                                                    primaryItem.id);
                                                controller.forgetItem(
                                                  tileId,
                                                  primaryItem.id,
                                                );
                                              },
                                              child: SizedBox(
                                                height: 24.0,
                                                child: Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 10,
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons
                                                            .delete_outline_rounded,
                                                        size: 13,
                                                        color: scheme.error,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        l10n.qsActionForget,
                                                        style: TextStyle(
                                                          color: scheme.error,
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w600,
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
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      // Additional connected devices above the divider (2nd..Nth)
                      if (extraConnected.isNotEmpty) ...[
                        for (int i = 0; i < extraConnected.length; i++) ...[
                          if (i > 0) const SizedBox(height: 4),
                          _buildConnectedRow(
                            scheme,
                            tileId,
                            extraConnected[i],
                            controller,
                          ),
                        ],
                        const SizedBox(height: 8),
                      ],
                      if (scanning)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: MarialPacedProgressBar(
                            height: 2,
                            color: scheme.primary,
                            backgroundColor:
                                scheme.outlineVariant.withValues(alpha: 0.4),
                          ),
                        )
                      else
                        Divider(
                          height: 1,
                          thickness: 1,
                          indent: 4,
                          endIndent: 4,
                          color: scheme.outlineVariant.withValues(alpha: 0.7),
                        ),
                      if (errorMsg != null)
                        _buildErrorBanner(scheme, tileId, errorMsg, controller),
                      if (tileId == QuickTileId.internet &&
                          _passwordPromptItem != null)
                        _buildWifiPasswordCard(
                          scheme,
                          _passwordPromptItem!,
                        ),
                      if (btPairingReq != null)
                        _buildBluetoothPairingCard(
                          scheme,
                          btPairingReq,
                          controller,
                        ),
                      if (candidates.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        for (int i = 0; i < candidates.length; i++) ...[
                          if (i > 0) const SizedBox(height: 4),
                          _buildCandidateRow(
                            scheme,
                            tileId,
                            candidates[i],
                            controller,
                            isConnecting: connectingId == candidates[i].id,
                          ),
                        ],
                      ] else
                        Padding(
                          padding: const EdgeInsets.fromLTRB(6, 10, 6, 2),
                          child: Text(
                            !enabled
                                ? (tileId == QuickTileId.internet
                                    ? l10n.qsWifiTurnOnHint
                                    : l10n.qsBtTurnOnHint)
                                : (scanning
                                    ? (tileId == QuickTileId.internet
                                        ? l10n.qsWifiScanning
                                        : l10n.qsBtScanning)
                                    : (tileId == QuickTileId.internet
                                        ? l10n.qsWifiNoneFound
                                        : l10n.qsBtNoneFound)),
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildConnectedRow(
    ColorScheme scheme,
    QuickTileId tileId,
    QuickConnectItem item,
    QuickSettingsController controller,
  ) {
    final isExpanded = widget.expandedDetailId == item.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            radius: 420,
            onTap: () => _toggleItemDetail(item.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _itemIcon(tileId, item),
                      size: 17,
                      color: scheme.onPrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          item.subtitle,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.primary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Tooltip(
                    message: AppLocalizations.of(context).qsTooltipDisconnect,
                    child: Material(
                      color: scheme.surfaceContainerHigh,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () =>
                            controller.disconnectItem(tileId, item.id),
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: Icon(
                            Icons.link_off_rounded,
                            size: 15,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Tooltip(
                    message: isExpanded
                        ? AppLocalizations.of(context).qsTooltipHideDetails
                        : AppLocalizations.of(context).qsTooltipDetails,
                    child: Material(
                      color: isExpanded
                          ? scheme.primaryContainer
                          : scheme.surfaceContainerHigh,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _toggleItemDetail(item.id),
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: AnimatedRotation(
                            turns: isExpanded ? 0.5 : 0.0,
                            duration: MarialTheme.shortMotion,
                            curve: MarialTheme.motionCurve,
                            child: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 17,
                              color: isExpanded
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: MarialTheme.shortMotion,
          curve: MarialTheme.motionCurve,
          alignment: Alignment.topCenter,
          child: (isExpanded && item.detailLines.isNotEmpty)
              ? Container(
                  margin: const EdgeInsets.fromLTRB(4, 6, 4, 2),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: _buildDetailLinesBlock(
                    scheme,
                    item.id,
                    item.detailLines,
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildErrorBanner(
    ColorScheme scheme,
    QuickTileId tileId,
    String message,
    QuickSettingsController controller,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(4, 8, 4, 0),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 15,
            color: scheme.onErrorContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: scheme.onErrorContainer,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          InkWell(
            onTap: () => controller.clearError(tileId),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(
                Icons.close_rounded,
                size: 14,
                color: scheme.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWifiPasswordCard(
    ColorScheme scheme,
    QuickConnectItem item,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(4, 8, 4, 2),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: scheme.primary.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.lock_rounded, size: 14, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (item.securityLabel != null || item.security != null)
                Text(
                  item.securityLabel ?? item.security!,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _passwordCtrl,
            autofocus: true,
            obscureText: _obscurePassword,
            style: TextStyle(color: scheme.onSurface, fontSize: 13),
            textInputAction: TextInputAction.done,
            onTapOutside: (_) {},
            onSubmitted: (_) => _submitWifiPassword(),
            decoration: InputDecoration(
              isDense: true,
              hintText: AppLocalizations.of(context).qsWifiPasswordHint,
              hintStyle: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12.5,
              ),
              filled: true,
              fillColor: scheme.surfaceContainerHighest,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 9,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: scheme.primary, width: 1.5),
              ),
              suffixIconConstraints: const BoxConstraints(
                minWidth: 32,
                minHeight: 32,
              ),
              suffixIcon: InkWell(
                onTap: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                borderRadius: BorderRadius.circular(12),
                child: Icon(
                  _obscurePassword
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _closeWifiPasswordPrompt,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: Text(
                  AppLocalizations.of(context).qsActionCancel,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(width: 6),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _passwordCtrl,
                builder: (context, val, _) {
                  final canSubmit = val.text.isNotEmpty;
                  return FilledButton(
                    onPressed: canSubmit ? _submitWifiPassword : null,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: Text(
                      AppLocalizations.of(context).qsActionConnect,
                      style: const TextStyle(fontSize: 12),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBluetoothPairingCard(
    ColorScheme scheme,
    BluetoothPairingRequest req,
    QuickSettingsController controller,
  ) {
    final formattedPasskey = req.passkey != null && req.passkey!.length == 6
        ? '${req.passkey!.substring(0, 3)} ${req.passkey!.substring(3)}'
        : req.passkey;
    return Container(
      margin: const EdgeInsets.fromLTRB(4, 8, 4, 2),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: scheme.primary.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.bluetooth_searching_rounded,
                  size: 15, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  req.isDisplayOnly
                      ? AppLocalizations.of(context)
                          .qsBtEnterPasskeyOn(req.deviceName)
                      : (req.needsInput
                          ? AppLocalizations.of(context)
                              .qsBtEnterPinFor(req.deviceName)
                          : AppLocalizations.of(context)
                              .qsBtPairWithConfirm(req.deviceName)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (formattedPasskey != null) ...[
            const SizedBox(height: 8),
            Center(
              child: Text(
                formattedPasskey,
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
          if (req.needsInput) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _pinCtrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              style: TextStyle(color: scheme.onSurface, fontSize: 13),
              textInputAction: TextInputAction.done,
              onTapOutside: (_) {},
              onSubmitted: (val) {
                if (val.trim().isNotEmpty) {
                  controller.respondBluetoothPairing(
                    accept: true,
                    input: val.trim(),
                  );
                }
              },
              decoration: InputDecoration(
                isDense: true,
                hintText: req.kind == BluetoothPairingKind.requestPasskey
                    ? AppLocalizations.of(context).qsBtPasskeyHint
                    : AppLocalizations.of(context).qsBtPinHint,
                hintStyle: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12.5,
                ),
                filled: true,
                fillColor: scheme.surfaceContainerHighest,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (req.isDisplayOnly)
                TextButton(
                  onPressed: () =>
                      controller.respondBluetoothPairing(accept: true),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(
                    AppLocalizations.of(context).qsActionDismiss,
                    style: const TextStyle(fontSize: 12),
                  ),
                )
              else ...[
                TextButton(
                  onPressed: () =>
                      controller.respondBluetoothPairing(accept: false),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: Text(
                    AppLocalizations.of(context).qsActionCancel,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: () => controller.respondBluetoothPairing(
                    accept: true,
                    input: req.needsInput ? _pinCtrl.text.trim() : null,
                  ),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  child: Text(
                    AppLocalizations.of(context).qsActionPair,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCandidateRow(
    ColorScheme scheme,
    QuickTileId tileId,
    QuickConnectItem item,
    QuickSettingsController controller, {
    bool isConnecting = false,
  }) {
    final l10n = AppLocalizations.of(context);
    final connectingLabel = tileId == QuickTileId.bluetooth && !item.saved
        ? l10n.qsStatusPairing
        : l10n.qsStatusConnecting;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isConnecting
            ? null
            : () {
                if (tileId == QuickTileId.internet && item.requiresPassword) {
                  _openWifiPasswordPrompt(item);
                } else {
                  _closeWifiPasswordPrompt();
                  controller.connectItem(tileId, item.id);
                }
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _itemIcon(tileId, item),
                  size: 17,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      isConnecting ? connectingLabel : item.subtitle,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isConnecting
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                        fontSize: 10.5,
                        fontWeight:
                            isConnecting ? FontWeight.w600 : FontWeight.w400,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              if (isConnecting)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.primary,
                    ),
                  ),
                )
              else if (item.saved)
                Tooltip(
                  message: l10n.qsActionForget,
                  child: Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => controller.forgetItem(tileId, item.id),
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: Icon(
                          Icons.delete_outline_rounded,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                )
              else if (item.requiresPassword)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(
                    Icons.lock_rounded,
                    size: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _itemIcon(QuickTileId id, QuickConnectItem item) {
    if (id == QuickTileId.internet) {
      final isEth = item.id.startsWith('eth:') || item.id.startsWith('eth-');
      return marialNetworkSignalIcon(
        isWifi: !isEth,
        strength: item.strength ?? 100,
      );
    }
    if (id == QuickTileId.bluetooth) {
      return marialBluetoothDeviceIcon(
        item.bluetoothKind ?? BluetoothDeviceKind.other,
        connected: item.connected,
      );
    }
    return Icons.speaker_rounded;
  }
}
