part of 'settings_app.dart';

class _CategoryEntry {
  const _CategoryEntry({
    required this.page,
    required this.icon,
    required this.badgeColors,
    required this.title,
    required this.subtitle,
  });

  final SettingsPageId page;
  final IconData icon;
  final ExpressiveBadgeColors badgeColors;
  final String title;
  final String subtitle;
}

class _SearchIndexEntry {
  const _SearchIndexEntry({
    required this.hit,
    required this.keywords,
  });

  final SettingsSearchHit hit;
  final String keywords;
}

class _SettingsHome extends StatelessWidget {
  const _SettingsHome({
    required this.controller,
    required this.windowService,
    required this.storageBucket,
    required this.detailDeckKey,
    required this.searchController,
    required this.searchFocusNode,
    required this.compactShowingDetail,
    required this.windowState,
    required this.detailMotion,
    required this.compactSlotMotion,
    required this.onSyncTitle,
    required this.onSelectCategory,
    required this.onSelectSearchHit,
    required this.onBack,
  });

  final SettingsController controller;
  final HostWindowService windowService;
  final PageStorageBucket storageBucket;
  final GlobalKey detailDeckKey;
  final TextEditingController searchController;
  final FocusNode searchFocusNode;
  final bool compactShowingDetail;
  final HostWindowState windowState;
  final _NavMotion detailMotion;
  final _NavMotion compactSlotMotion;
  final ValueChanged<String> onSyncTitle;
  final ValueChanged<SettingsPageId> onSelectCategory;
  final ValueChanged<SettingsSearchHit> onSelectSearchHit;
  final VoidCallback onBack;

  List<List<_CategoryEntry>> _buildCategoryGroups(
    ColorScheme scheme,
    AppLocalizations l10n,
  ) {
    final c = controller;

    final connectedNet = c.network.items.where((i) => i.connected).firstOrNull;
    var netSub = connectedNet != null
        ? connectedNet.name
        : (!c.network.wifiEnabled
            ? l10n.qsOff
            : (c.network.scanning
                ? l10n.qsScanning
                : l10n.settingsCatNetworkSub));
    if (c.proxy.isEnabled) {
      netSub = connectedNet != null || !c.network.wifiEnabled
          ? '$netSub · ${l10n.qsTileProxy}'
          : l10n.qsTileProxy;
    }

    final btConnected =
        c.bluetooth.devices.where((d) => d.connected).toList(growable: false);
    final btSub = !c.bluetooth.powered
        ? l10n.qsOff
        : (btConnected.isNotEmpty
            ? btConnected.take(2).map((d) => d.name).join(', ')
            : l10n.settingsCatBluetoothSub);

    final appsSub = c.apps.isNotEmpty
        ? l10n.settingsAppsCount(c.apps.length)
        : l10n.settingsCatAppsSub;

    final primaryOut = c.primaryAudioOutput;
    final soundSub = primaryOut != null
        ? (primaryOut.muted
            ? '${primaryOut.name} · ${l10n.hudMute}'
            : '${primaryOut.name} · ${(primaryOut.volume * 100).round()}%')
        : l10n.settingsCatSoundSub;

    final modesSub = c.dnd ? l10n.qsTileDnd : l10n.settingsCatModesSub;

    final primaryDisp = c.primaryDisplay;
    final curMode = primaryDisp?.currentMode;
    final briPct = (c.brightness.clamp(0.0, 1.0) * 100).round();
    final dispSub = curMode != null
        ? (c.nightLight
            ? '${curMode.refreshLabel} · $briPct% · ${l10n.qsTileNightLight}'
            : '${curMode.refreshLabel} · $briPct%')
        : l10n.settingsCatDisplaySub;

    final root = c.rootStorage;
    final storageSub = (root != null && root.totalBytes > 0)
        ? '${root.usedPercent}% · ${l10n.settingsStorageFree(formatStorageBytes(root.availableBytes))}'
        : l10n.settingsCatStorageSub;

    final primaryBat = c.battery.primaryBattery;
    final batterySub = primaryBat != null
        ? '${primaryBat.percentage}% · ${primaryBat.statusSummary}'
        : l10n.settingsCatBatterySub;

    final aboutSub = c.aboutInfo.model.isNotEmpty
        ? c.aboutInfo.model
        : l10n.settingsCatAboutSub;

    final acctCfg = c.lockProfileService.config;
    final acctName = acctCfg.effectiveNameFor(c.lockProfileService.username);

    return [
      [
        _CategoryEntry(
          page: SettingsPageId.account,
          icon: Icons.person_rounded,
          badgeColors: ExpressiveBadgeColors.resolve(
            scheme,
            const Color(0xFFB39DDB),
            const Color(0xFFE5DCFA),
          ),
          title: acctName,
          subtitle: l10n.settingsCatAccountSub,
        ),
      ],
      [
        _CategoryEntry(
          page: SettingsPageId.network,
          icon: Icons.wifi_rounded,
          badgeColors: ExpressiveBadgeColors.resolve(
            scheme,
            const Color(0xFF68C7FF),
            const Color(0xFFB8E6FF),
          ),
          title: l10n.settingsCatNetwork,
          subtitle: netSub,
        ),
        _CategoryEntry(
          page: SettingsPageId.bluetooth,
          icon: Icons.devices_other_rounded,
          badgeColors: ExpressiveBadgeColors.resolve(
            scheme,
            const Color(0xFF68C7FF),
            const Color(0xFFB8E6FF),
          ),
          title: l10n.settingsCatBluetooth,
          subtitle: btSub,
        ),
      ],
      [
        _CategoryEntry(
          page: SettingsPageId.apps,
          icon: Icons.apps_rounded,
          badgeColors: ExpressiveBadgeColors.resolve(
            scheme,
            const Color(0xFF9AB6FF),
            const Color(0xFFD6E2FF),
          ),
          title: l10n.settingsCatApps,
          subtitle: appsSub,
        ),
        _CategoryEntry(
          page: SettingsPageId.sound,
          icon: Icons.volume_up_rounded,
          badgeColors: ExpressiveBadgeColors.resolve(
            scheme,
            const Color(0xFFF7A6DC),
            const Color(0xFFFFD6EF),
          ),
          title: l10n.settingsCatSound,
          subtitle: soundSub,
        ),
        _CategoryEntry(
          page: SettingsPageId.modes,
          icon: Icons.do_not_disturb_on_rounded,
          badgeColors: ExpressiveBadgeColors.resolve(
            scheme,
            const Color(0xFFF7A6DC),
            const Color(0xFFFFD6EF),
          ),
          title: l10n.settingsCatModes,
          subtitle: modesSub,
        ),
      ],
      [
        _CategoryEntry(
          page: SettingsPageId.display,
          icon: Icons.brightness_6_rounded,
          badgeColors: ExpressiveBadgeColors.resolve(
            scheme,
            const Color(0xFFF7B478),
            const Color(0xFFFFDFC2),
          ),
          title: l10n.settingsCatDisplay,
          subtitle: dispSub,
        ),
        _CategoryEntry(
          page: SettingsPageId.wallpaper,
          icon: Icons.palette_rounded,
          badgeColors: ExpressiveBadgeColors.resolve(
            scheme,
            const Color(0xFF9C7CF5),
            const Color(0xFFE6DCFF),
          ),
          title: l10n.settingsCatWallpaper,
          subtitle: l10n.settingsCatWallpaperSub,
        ),
      ],
      [
        _CategoryEntry(
          page: SettingsPageId.storage,
          icon: Icons.storage_rounded,
          badgeColors: ExpressiveBadgeColors.resolve(
            scheme,
            const Color(0xFFF5CA46),
            const Color(0xFFFFE899),
          ),
          title: l10n.settingsCatStorage,
          subtitle: storageSub,
        ),
        _CategoryEntry(
          page: SettingsPageId.battery,
          icon: Icons.battery_full_rounded,
          badgeColors: ExpressiveBadgeColors.resolve(
            scheme,
            const Color(0xFF77DA8B),
            const Color(0xFFC4F3CC),
          ),
          title: l10n.settingsCatBattery,
          subtitle: batterySub,
        ),
      ],
      [
        _CategoryEntry(
          page: SettingsPageId.system,
          icon: Icons.settings_rounded,
          badgeColors: ExpressiveBadgeColors.resolve(
            scheme,
            const Color(0xFFC4C7CE),
            const Color(0xFFE1E3E8),
          ),
          title: l10n.settingsCatSystem,
          subtitle: l10n.settingsCatSystemSub,
        ),
        _CategoryEntry(
          page: SettingsPageId.about,
          icon: Icons.perm_device_information_rounded,
          badgeColors: ExpressiveBadgeColors.resolve(
            scheme,
            const Color(0xFFC4C7CE),
            const Color(0xFFE1E3E8),
          ),
          title: l10n.settingsCatAbout,
          subtitle: aboutSub,
        ),
      ],
    ];
  }

  List<SettingsSearchHit> _searchHits(AppLocalizations l10n, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];

    final entries = <_SearchIndexEntry>[
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.network,
          title: l10n.settingsCatNetwork,
          subtitle: l10n.settingsCatNetworkSub,
        ),
        keywords: 'network internet wifi wlan ethernet 网络 互联网 无线',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.proxy,
          title: l10n.settingsProxySection,
          subtitle: l10n.settingsCatNetwork,
        ),
        keywords: 'proxy http https socks pac bypass 系统代理 代理 gsettings kde',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.bluetooth,
          title: l10n.settingsCatBluetooth,
          subtitle: l10n.settingsCatBluetoothSub,
        ),
        keywords: 'bluetooth devices pair audio 已连接 设备 蓝牙 配对',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.apps,
          title: l10n.settingsCatApps,
          subtitle: l10n.settingsCatAppsSub,
        ),
        keywords: 'apps applications default browser 应用 默认浏览器 chrome firefox',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.sound,
          title: l10n.settingsCatSound,
          subtitle: l10n.settingsCatSoundSub,
        ),
        keywords: 'sound audio volume mute mic output input 声音 音量 音频 麦克风 提示音',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.modes,
          title: l10n.settingsCatModes,
          subtitle: l10n.settingsCatModesSub,
        ),
        keywords: 'modes dnd do not disturb notifications 模式 勿扰 静音 通知',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.display,
          title: l10n.settingsCatDisplay,
          subtitle: l10n.settingsCatDisplaySub,
        ),
        keywords:
            'display brightness adaptive dark theme night light refresh rate scale rotation orientation 显示 亮度 自动亮度 深色 护眼 夜间 刷新率 120hz 144hz 缩放 旋转',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.wallpaper,
          title: l10n.settingsCatWallpaper,
          subtitle: l10n.settingsCatWallpaperSub,
        ),
        keywords:
            'wallpaper style theme color seed dynamic material you 壁纸 风格 主题 取色 配色',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.storage,
          title: l10n.settingsCatStorage,
          subtitle: l10n.settingsCatStorageSub,
        ),
        keywords: 'storage disk partition f2fs clipboard sqlite 存储 空间 分区 剪贴板 数据库',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.battery,
          title: l10n.settingsCatBattery,
          subtitle: l10n.settingsCatBatterySub,
        ),
        keywords: 'battery power profile performance saver balanced 电池 电源 性能 省电 均衡',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.system,
          title: l10n.settingsCatSystem,
          subtitle: l10n.settingsCatSystemSub,
        ),
        keywords:
            'system language locale chinese english power button time timezone 系统 语言 中文 英文 电源键 时区',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.interaction,
          title: l10n.settingsSystemInteraction,
          subtitle: l10n.settingsCatSystem,
        ),
        keywords:
            'input gesture mouse right click long press wheel swipe edge delay sensitivity 输入 交互 手势 鼠标 右键 触屏 长按 滚轮 滑动 灵敏度 延迟',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.ime,
          title: l10n.settingsSystemIme,
          subtitle: l10n.settingsCatSystem,
        ),
        keywords:
            'fcitx fcitx5 ime pinyin rime keyboard layout input method 输入法 拼音 方案 键盘 布局',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.time,
          title: l10n.settingsTimeTitle,
          subtitle: l10n.settingsTimeSub,
        ),
        keywords: 'date time timezone ntp clock chrony 日期 时间 时区 同步 网络时间',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.account,
          title: l10n.settingsCatAccount,
          subtitle: l10n.settingsCatAccountSub,
        ),
        keywords:
            'account user avatar profile display name password polkit 账户 用户 头像 显示名 密码 改密',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.lockProfile,
          title: l10n.settingsLockProfileTitle,
          subtitle: l10n.settingsLockProfileSub,
        ),
        keywords: 'lock screen password require swipe 锁屏 密码 解锁',
      ),
      _SearchIndexEntry(
        hit: SettingsSearchHit(
          page: SettingsPageId.about,
          title: l10n.settingsCatAbout,
          subtitle: l10n.settingsCatAboutSub,
        ),
        keywords:
            'about device model kernel cpu memory uptime hostname 关于 设备 型号 内核 处理器 内存',
      ),
    ];

    return entries
        .where((e) =>
            e.hit.title.toLowerCase().contains(q) ||
            e.hit.subtitle.toLowerCase().contains(q) ||
            e.keywords.contains(q))
        .map((e) => e.hit)
        .toList(growable: false);
  }

  IconData _iconForPage(SettingsPageId page) => switch (page) {
        SettingsPageId.account => Icons.person_rounded,
        SettingsPageId.network => Icons.wifi_rounded,
        SettingsPageId.proxy => Icons.vpn_key_outlined,
        SettingsPageId.bluetooth => Icons.devices_other_rounded,
        SettingsPageId.apps => Icons.apps_rounded,
        SettingsPageId.sound => Icons.volume_up_rounded,
        SettingsPageId.modes => Icons.do_not_disturb_on_rounded,
        SettingsPageId.display => Icons.brightness_6_rounded,
        SettingsPageId.wallpaper => Icons.palette_rounded,
        SettingsPageId.storage => Icons.storage_rounded,
        SettingsPageId.battery => Icons.battery_full_rounded,
        SettingsPageId.system => Icons.settings_rounded,
        SettingsPageId.interaction => Icons.touch_app_rounded,
        SettingsPageId.ime => Icons.keyboard_alt_rounded,
        SettingsPageId.time => Icons.schedule_rounded,
        SettingsPageId.lockProfile => Icons.lock_person_rounded,
        SettingsPageId.about => Icons.perm_device_information_rounded,
      };

  Widget _buildSearchResultsList(
    BuildContext context,
    AppLocalizations l10n,
    List<SettingsSearchHit> hits,
  ) {
    final scheme = Theme.of(context).colorScheme;
    if (hits.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.settingsNoSearchResults,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
          ),
        ),
      );
    }

    return SmoothScrollBuilder(
      key: const ValueKey<String>('settings_search_results_scroll'),
      builder: (context, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          ExpressiveSettingsGroup(
            children: [
              for (final hit in hits)
                ExpressivePreferenceTile(
                  leadingIcon: _iconForPage(hit.page),
                  title: hit.title,
                  subtitle: hit.subtitle,
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                  onTap: () => onSelectSearchHit(hit),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryList(
    BuildContext context,
    ColorScheme scheme,
    AppLocalizations l10n, {
    required bool highlightSelection,
    required EdgeInsets padding,
  }) {
    final query = controller.searchQuery;
    if (query.trim().isNotEmpty) {
      return _buildSearchResultsList(
        context,
        l10n,
        _searchHits(l10n, query),
      );
    }

    final groups = _buildCategoryGroups(scheme, l10n);
    final activeRail = SettingsController.railCategoryFor(controller.selectedPage);

    return SmoothScrollBuilder(
      key: const ValueKey<String>('settings_home_list_scroll'),
      builder: (context, scrollController) => ListView(
        key: const PageStorageKey<String>('settings_home_list'),
        controller: scrollController,
        padding: padding,
        children: [
          for (var i = 0; i < groups.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            ExpressiveSettingsGroup(
              children: [
                for (final item in groups[i])
                  ExpressiveCategoryTile(
                    icon: item.icon,
                    badgeColors: item.badgeColors,
                    title: item.title,
                    subtitle: item.subtitle,
                    selected: highlightSelection && activeRail == item.page,
                    onTap: () => onSelectCategory(item.page),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailPageBody(
    BuildContext context, {
    required bool isTwoPane,
    required EdgeInsets detailPadding,
  }) {
    final c = controller;
    final page = c.selectedPage;

    final Widget pageWidget = switch (page) {
      SettingsPageId.account => AccountSettingsPage(
          controller: c,
          onBack: null,
        ),
      SettingsPageId.network => NetworkSettingsPage(
          controller: c,
          onBack: null,
        ),
      SettingsPageId.proxy => ProxySettingsPage(
          controller: c,
          // In two-pane mode there is no top-bar back button, so show header back.
          onBackToNetwork:
              isTwoPane ? () => c.selectPage(SettingsPageId.network) : null,
        ),
      SettingsPageId.bluetooth => BluetoothSettingsPage(
          controller: c,
          onBack: null,
        ),
      SettingsPageId.apps => AppsSettingsPage(
          controller: c,
          onBack: null,
        ),
      SettingsPageId.sound => SoundSettingsPage(
          controller: c,
          onBack: null,
        ),
      SettingsPageId.modes => ModesSettingsPage(
          controller: c,
          onBack: null,
        ),
      SettingsPageId.display => DisplaySettingsPage(
          controller: c,
          onBack: null,
        ),
      SettingsPageId.wallpaper => WallpaperSettingsPage(
          controller: c,
          showHeader: true,
        ),
      SettingsPageId.storage => StorageSettingsPage(
          controller: c,
          onBack: null,
        ),
      SettingsPageId.battery => BatterySettingsPage(
          controller: c,
          onBack: null,
        ),
      SettingsPageId.system => SystemSettingsPage(
          controller: c,
          onBack: null,
        ),
      SettingsPageId.interaction => InteractionSettingsPage(
          controller: c,
          onBackToSystem:
              isTwoPane ? () => c.selectPage(SettingsPageId.system) : null,
        ),
      SettingsPageId.ime => ImeSettingsPage(
          controller: c,
          onBackToSystem:
              isTwoPane ? () => c.selectPage(SettingsPageId.system) : null,
        ),
      SettingsPageId.time => TimeSettingsPage(
          controller: c,
          onBack:
              isTwoPane ? () => c.selectPage(SettingsPageId.system) : null,
        ),
      SettingsPageId.lockProfile => LockProfileSettingsPage(
          controller: c,
          onBack:
              isTwoPane ? () => c.selectPage(SettingsPageId.system) : null,
        ),
      SettingsPageId.about => AboutSettingsPage(
          controller: c,
          onBack: null,
        ),
    };

    return SmoothScrollBuilder(
      key: ValueKey<String>('settings_detail_scroll_${page.name}'),
      builder: (context, scrollController) => SingleChildScrollView(
        key: PageStorageKey<String>('settings_scroll_${page.name}'),
        controller: scrollController,
        padding: detailPadding,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isTwoPane ? 700 : 640),
            child: ExpressiveHighlightScope(
              nonce: c.highlightNonceFor(page),
              targetId: c.highlightTarget,
              child: pageWidget,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailDeck(
    BuildContext context, {
    required bool isTwoPane,
    required EdgeInsets detailPadding,
  }) {
    final page = controller.selectedPage;
    return _ExpressiveMotionDeck(
      key: detailDeckKey,
      slotKey: 'detail_${page.name}',
      motion: detailMotion,
      child: _buildDetailPageBody(
        context,
        isTwoPane: isTwoPane,
        detailPadding: detailPadding,
      ),
    );
  }

  Widget _buildHomeListPane(
    BuildContext context,
    ColorScheme scheme,
    AppLocalizations l10n, {
    required bool highlightSelection,
    required EdgeInsets listPadding,
    required EdgeInsets searchPadding,
  }) {
    return Column(
      children: [
        Padding(
          padding: searchPadding,
          child: ExpressiveSearchBar(
            controller: searchController,
            focusNode: searchFocusNode,
            hintText: l10n.settingsSearchHint,
          ),
        ),
        Expanded(
          child: _buildCategoryList(
            context,
            scheme,
            l10n,
            highlightSelection: highlightSelection,
            padding: listPadding,
          ),
        ),
      ],
    );
  }

  void _handleEscape(bool isTwoPane) {
    if (searchController.text.isNotEmpty) {
      searchController.clear();
      return;
    }
    if (controller.selectedPage == SettingsPageId.proxy ||
        controller.selectedPage == SettingsPageId.interaction ||
        controller.selectedPage == SettingsPageId.ime ||
        controller.selectedPage == SettingsPageId.time ||
        controller.selectedPage == SettingsPageId.lockProfile ||
        (!isTwoPane && compactShowingDetail)) {
      onBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    onSyncTitle(l10n.settingsTitle);

    final breadcrumb = switch (controller.selectedPage) {
      SettingsPageId.proxy => l10n.settingsCatNetwork,
      SettingsPageId.interaction => l10n.settingsCatSystem,
      SettingsPageId.ime => l10n.settingsCatSystem,
      SettingsPageId.time => l10n.settingsCatSystem,
      SettingsPageId.lockProfile => l10n.settingsCatSystem,
      _ => l10n.settingsTitle,
    };

    return MarialWindowResizeFrame(
      enabled: !windowState.maximized,
      onStartResize: (edges) => unawaited(windowService.startResize(edges)),
      child: Scaffold(
        backgroundColor: ExpressivePalette.pageBackground(scheme),
        body: SafeArea(
          child: PageStorage(
            bucket: storageBucket,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isTwoPane = constraints.maxWidth >= _kTwoPaneBreakpoint;
                final showBackInTitle = !isTwoPane && compactShowingDetail;
                final railWidth =
                    (constraints.maxWidth * 0.34).clamp(300.0, 380.0);
                final compactHoriz =
                    constraints.maxWidth >= 600.0 ? 24.0 : 16.0;

                return CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.escape): () =>
                        _handleEscape(isTwoPane),
                  },
                  child: Focus(
                    autofocus: false,
                    child: Column(
                      children: [
                        _SettingsWindowTitleBar(
                          title: l10n.settingsTitle,
                          breadcrumb: breadcrumb,
                          showBackButton: showBackInTitle,
                          isMaximized: windowState.maximized,
                          isActivated: windowState.activated,
                          canMinimize: windowState.hasWmCapabilities &&
                              windowState.canMinimize,
                          canMaximize: windowState.canMaximize,
                          onBack: onBack,
                          onStartMove: () =>
                              unawaited(windowService.startMove()),
                          onMinimize: () =>
                              unawaited(windowService.minimize()),
                          onToggleMaximize: () =>
                              unawaited(windowService.toggleMaximize()),
                          onClose: () =>
                              unawaited(windowService.requestClose()),
                        ),
                        Expanded(
                          child: isTwoPane
                              ? Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SizedBox(
                                      width: railWidth,
                                      child: _buildHomeListPane(
                                        context,
                                        scheme,
                                        l10n,
                                        highlightSelection: true,
                                        searchPadding:
                                            const EdgeInsets.fromLTRB(
                                          16,
                                          8,
                                          16,
                                          14,
                                        ),
                                        listPadding: const EdgeInsets.fromLTRB(
                                          16,
                                          0,
                                          16,
                                          28,
                                        ),
                                      ),
                                    ),
                                    VerticalDivider(
                                      width: 1,
                                      thickness: 1,
                                      color: scheme.outlineVariant
                                          .withValues(alpha: 0.25),
                                    ),
                                    Expanded(
                                      child: _buildDetailDeck(
                                        context,
                                        isTwoPane: true,
                                        detailPadding:
                                            const EdgeInsets.fromLTRB(
                                          28,
                                          12,
                                          28,
                                          32,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : _EdgeSwipeBackOverlay(
                                  enabled: compactShowingDetail &&
                                      MarialInteractionPreferences
                                          .instance.config.edgeSwipeBack,
                                  onBack: onBack,
                                  child: _ExpressiveMotionDeck(
                                    slotKey: compactShowingDetail
                                        ? 'compact_detail'
                                        : 'compact_home',
                                    motion: compactSlotMotion,
                                    child: compactShowingDetail
                                        ? _buildDetailDeck(
                                            context,
                                            isTwoPane: false,
                                            detailPadding: EdgeInsets.fromLTRB(
                                              compactHoriz,
                                              8,
                                              compactHoriz,
                                              28,
                                            ),
                                          )
                                        : Center(
                                            child: ConstrainedBox(
                                              constraints: const BoxConstraints(
                                                maxWidth: 640,
                                              ),
                                              child: _buildHomeListPane(
                                                context,
                                                scheme,
                                                l10n,
                                                highlightSelection: false,
                                                searchPadding:
                                                    EdgeInsets.fromLTRB(
                                                  compactHoriz,
                                                  8,
                                                  compactHoriz,
                                                  14,
                                                ),
                                                listPadding:
                                                    EdgeInsets.fromLTRB(
                                                  compactHoriz,
                                                  0,
                                                  compactHoriz,
                                                  28,
                                                ),
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
