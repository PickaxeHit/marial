import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import '../l10n/l10n.dart';
import '../services/host_window_service.dart';
import '../services/tray_sni_service.dart';
import 'bar_mode_controller.dart';
import 'popover_controller.dart';

class TrayMenuAction {
  const TrayMenuAction({
    required this.id,
    required this.label,
    this.enabled = true,
    this.active = false,
    this.hasSubmenu = false,
    this.children = const [],
  });

  final String id;
  final String label;
  final bool enabled;
  final bool active;
  final bool hasSubmenu;
  final List<TrayMenuAction> children;

  TrayMenuAction copyWith({
    bool? active,
    bool? hasSubmenu,
    List<TrayMenuAction>? children,
  }) {
    return TrayMenuAction(
      id: id,
      label: label,
      enabled: enabled,
      active: active ?? this.active,
      hasSubmenu: hasSubmenu ?? this.hasSubmenu,
      children: children ?? this.children,
    );
  }
}

class TrayItem {
  const TrayItem({
    required this.id,
    required this.name,
    required this.status,
    required this.icon,
    required this.pinned,
    required this.actions,
    this.attention = false,
    this.itemIsMenu = false,
    this.iconFilePath,
    this.pixmap,
  });

  final String id;
  final String name;
  final String status;
  final IconData icon;
  final bool pinned;
  final List<TrayMenuAction> actions;
  final bool attention;
  final bool itemIsMenu;
  final String? iconFilePath;
  final TrayPixmapData? pixmap;

  TrayItem copyWith({
    String? name,
    String? status,
    IconData? icon,
    bool? pinned,
    List<TrayMenuAction>? actions,
    bool? attention,
    bool? itemIsMenu,
    String? iconFilePath,
    TrayPixmapData? pixmap,
  }) {
    return TrayItem(
      id: id,
      name: name ?? this.name,
      status: status ?? this.status,
      icon: icon ?? this.icon,
      pinned: pinned ?? this.pinned,
      actions: actions ?? this.actions,
      attention: attention ?? this.attention,
      itemIsMenu: itemIsMenu ?? this.itemIsMenu,
      iconFilePath: iconFilePath ?? this.iconFilePath,
      pixmap: pixmap ?? this.pixmap,
    );
  }
}

class TrayController extends ChangeNotifier {
  TrayController(
    this._sniService,
    HostWindowService windowService,
    BarModeController barModeController,
  )   : popover = PopoverController(
          appId: 'marial-tray',
          windowService: windowService,
          barModeController: barModeController,
          usePopup: true,
          layer: 'overlay',
          fullScreen: false,
          keepWarm: false,
          anchors: const ['top', 'right'],
          marginLeft: 0,
          marginRight: 88,
          gap: 8,
          animDuration: const Duration(milliseconds: 160),
          initialWidth: 54,
          initialHeight: 54,
        ),
        menuPopover = PopoverController(
          appId: 'marial-tray-menu',
          windowService: windowService,
          barModeController: barModeController,
          usePopup: true,
          layer: 'overlay',
          fullScreen: false,
          keepWarm: false,
          anchors: const ['top', 'right'],
          marginLeft: 0,
          marginRight: 88,
          gap: 8,
          animDuration: const Duration(milliseconds: 160),
          initialWidth: 160,
          initialHeight: 160,
        ) {
    popover.addListener(notifyListeners);
    menuPopover.addListener(notifyListeners);
  }

  final TraySniService _sniService;
  final PopoverController popover;
  final PopoverController menuPopover;
  StreamSubscription<List<SniTrayEntry>>? _sniSub;

  static const int drawerColumns = 4;
  static const double drawerTileSize = 36.0;
  static const double drawerGap = 4.0;
  static const double drawerPadding = 8.0;
  static const int minMenuWidth = 136;
  static const int maxMenuWidth = 248;
  static const int maxMenuHeight = 400;

  String? _contextMenuItemId;
  final List<int> _submenuPath = [];
  PointerDeviceKind _lastPointerKind = PointerDeviceKind.mouse;
  final Map<String, bool> _pinnedPrefs = {};
  List<TrayItem> _items = const [];
  bool _openingContextMenu = false;

  int? get viewId => popover.viewId;
  int? get menuViewId => menuPopover.viewId;
  bool get isOpen => popover.isOpen || menuPopover.isOpen;
  bool get isDrawerOpen => popover.isOpen;
  bool get hasContextMenu => menuPopover.isOpen && _contextMenuItemId != null;
  bool get isInSubmenu => _submenuPath.isNotEmpty;
  List<int> get submenuPath => List.unmodifiable(_submenuPath);
  PointerDeviceKind get lastPointerKind => _lastPointerKind;
  TrayItem? get contextMenuItem => _contextMenuItemId == null
      ? null
      : _items.where((e) => e.id == _contextMenuItemId).firstOrNull;
  List<TrayItem> get items => List.unmodifiable(_items);
  List<TrayItem> get pinnedItems =>
      _items.where((item) => item.pinned).toList(growable: false);
  List<TrayItem> get hiddenItems =>
      _items.where((item) => !item.pinned).toList(growable: false);

  void updateLastPointerKind(PointerDeviceKind kind, {bool notify = true}) {
    if (_lastPointerKind == kind) return;
    _lastPointerKind = kind;
    if (notify) notifyListeners();
  }

  String? get currentSubmenuTitle {
    final item = contextMenuItem;
    if (item == null || _submenuPath.isEmpty) return null;
    var level = item.actions;
    String? title;
    for (final id in _submenuPath) {
      final found = level.where((a) => a.id == '$id').firstOrNull;
      if (found == null) return null;
      title = found.label;
      level = found.children;
    }
    return title;
  }

  List<TrayMenuAction> get currentMenuActions {
    final item = contextMenuItem;
    if (item == null) return const [];
    var level = item.actions;
    for (final id in _submenuPath) {
      final found = level.where((a) => a.id == '$id').firstOrNull;
      if (found == null) return item.actions;
      level = found.children;
    }
    return level;
  }

  Future<void> start() async {
    _sniSub = _sniService.items.listen(_syncFromSni);
    await _sniService.start();
    _syncFromSni(_sniService.currentItems);
  }

  static bool _isFcitxTrayEntry(SniTrayEntry e) {
    final id = e.itemId.toLowerCase();
    final app = e.appName.toLowerCase();
    final icon = e.iconName.toLowerCase();
    final key = e.key.toLowerCase();
    return id.contains('fcitx') ||
        app.contains('fcitx') ||
        icon.contains('fcitx') ||
        key.contains('fcitx');
  }

  void _syncFromSni(List<SniTrayEntry> entries) {
    final filtered = [
      for (final e in entries)
        if (!_isFcitxTrayEntry(e)) e,
    ];
    final prevOrder = [for (final item in _items) item.id];
    final byKey = <String, SniTrayEntry>{for (final e in filtered) e.key: e};

    final orderedKeys = <String>[
      for (final k in prevOrder)
        if (byKey.containsKey(k)) k,
      for (final e in filtered)
        if (!prevOrder.contains(e.key)) e.key,
    ];

    _items = [
      for (final key in orderedKeys) _toTrayItem(byKey[key]!),
    ];

    if (_contextMenuItemId != null && !byKey.containsKey(_contextMenuItemId)) {
      _contextMenuItemId = null;
      _submenuPath.clear();
      if (menuPopover.isOpen) {
        unawaited(menuPopover.close());
      }
    } else if (menuPopover.isOpen && !_openingContextMenu) {
      unawaited(_ensureMenuSurfaceEnvelope(contextMenuItem));
    }

    if (popover.isOpen) {
      if (hiddenItems.isEmpty) {
        unawaited(popover.close());
      } else {
        final (dw, dh) = computeDrawerSize();
        unawaited(popover.updateContentSize(width: dw, height: dh));
      }
    }
    notifyListeners();
  }

  static String _prefKeyForSni(SniTrayEntry e) {
    final idLower = e.itemId.toLowerCase();
    final isGeneric = idLower.isEmpty ||
        idLower.startsWith('chrome_status_icon') ||
        idLower.startsWith('electron_') ||
        idLower.startsWith('status_notifier') ||
        idLower.startsWith('appindicator');
    if (!isGeneric) return e.itemId;
    if (e.appName.isNotEmpty) return e.appName;
    return e.key;
  }

  void _savePinnedPref(String key, bool pinned) {
    final sni = _sniService.currentItems.where((e) => e.key == key).firstOrNull;
    final prefKey = sni != null ? _prefKeyForSni(sni) : key;
    _pinnedPrefs[prefKey] = pinned;
  }

  static TrayMenuAction _toTrayMenuAction(SniMenuEntry m) {
    return TrayMenuAction(
      id: '${m.id}',
      label: m.label,
      enabled: m.enabled,
      active: m.checked,
      hasSubmenu: m.hasSubmenu,
      children: [for (final c in m.children) _toTrayMenuAction(c)],
    );
  }

  TrayItem _toTrayItem(SniTrayEntry e) {
    final prefKey = _prefKeyForSni(e);
    final pinned = _pinnedPrefs[prefKey] ?? true;
    return TrayItem(
      id: e.key,
      name: e.displayName,
      status: e.displayStatus,
      icon: _iconForName(e.iconName, e.itemId),
      pinned: pinned,
      attention: e.attention,
      itemIsMenu: e.itemIsMenu,
      iconFilePath: e.iconFilePath,
      pixmap: e.pixmap,
      actions: [for (final m in e.menuEntries) _toTrayMenuAction(m)],
    );
  }

  static IconData _iconForName(String iconName, String itemId) {
    final s = '${iconName.toLowerCase()} ${itemId.toLowerCase()}';
    if (s.contains('fcitx') || s.contains('input') || s.contains('keyboard')) {
      return Icons.keyboard_rounded;
    }
    if (s.contains('network') || s.contains('wifi') || s.contains('nm-')) {
      return Icons.wifi_rounded;
    }
    if (s.contains('bluetooth')) return Icons.bluetooth_rounded;
    if (s.contains('audio') || s.contains('volume')) {
      return Icons.volume_up_rounded;
    }
    if (s.contains('telegram') || s.contains('chat') || s.contains('mail')) {
      return Icons.chat_bubble_outline_rounded;
    }
    if (s.contains('cloud') || s.contains('sync') || s.contains('dropbox')) {
      return Icons.cloud_done_rounded;
    }
    if (s.contains('proxy') ||
        s.contains('vpn') ||
        s.contains('clash') ||
        s.contains('mihomo')) {
      return Icons.public_rounded;
    }
    if (s.contains('obs') || s.contains('record')) {
      return Icons.fiber_manual_record_rounded;
    }
    if (s.contains('steam') || s.contains('game')) {
      return Icons.sports_esports_rounded;
    }
    if (s.contains('kdeconnect') || s.contains('phone')) {
      return Icons.devices_rounded;
    }
    return Icons.apps_rounded;
  }

  (int, int) computeDrawerSize() {
    final count = hiddenItems.length;
    final cols = count == 0 ? 1 : math.min(drawerColumns, count);
    final rows = count == 0 ? 1 : (count / drawerColumns).ceil();
    final w = (drawerPadding * 2 +
            cols * drawerTileSize +
            (cols - 1) * drawerGap +
            2)
        .round();
    final h = (drawerPadding * 2 +
            rows * drawerTileSize +
            (rows - 1) * drawerGap +
            2)
        .round();
    return (w, h);
  }

  static double _measureTextWidth(String text, TextStyle style) {
    if (text.isEmpty) return 0.0;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    return painter.width;
  }

  (int, int) get currentMenuTargetSize => computeMenuSize(contextMenuItem);

  (int, int) _computeLevelSize({
    required TrayItem? item,
    required bool inSubmenu,
    required String headerText,
    required List<TrayMenuAction> actions,
  }) {
    var maxContentW = (inSubmenu ? 30.0 : 32.0) +
        _measureTextWidth(
          headerText,
          const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ) +
        12.0;

    for (final a in actions) {
      final labelW = _measureTextWidth(
        a.label,
        const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      );
      final trailingW = (a.active || a.hasSubmenu) ? 24.0 : 4.0;
      maxContentW = math.max(maxContentW, 20.0 + labelW + trailingW);
    }

    if (!inSubmenu && item != null) {
      final l10n = MarialL10n.current;
      final toggleLabel =
          item.pinned ? l10n.trayHideInTray : l10n.trayShowInBar;
      final toggleW = 20.0 +
          16.0 +
          8.0 +
          _measureTextWidth(
            toggleLabel,
            const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
          ) +
          4.0;
      maxContentW = math.max(maxContentW, toggleW);
    }

    final w = (maxContentW + 16.0 + 6.0).ceil().clamp(
          minMenuWidth,
          maxMenuWidth,
        );

    if (inSubmenu) {
      final actionsCount = actions.length;
      final actionsBlock = actionsCount > 0 ? actionsCount * 34 : 34;
      final h = (16 + 36 + 9 + actionsBlock).clamp(100, maxMenuHeight);
      return (w, h);
    }
    final actionsCount = actions.length;
    final actionsBlock = actionsCount > 0 ? actionsCount * 34 + 9 : 0;
    final h = (16 + 36 + 9 + actionsBlock + 34).clamp(
      100,
      maxMenuHeight,
    );
    return (w, h);
  }

  (int, int) computeMenuSize(TrayItem? item) {
    final inSubmenu = item != null && isInSubmenu;
    final actions = inSubmenu
        ? currentMenuActions
        : (item?.actions ?? const <TrayMenuAction>[]);
    final headerText =
        inSubmenu ? (currentSubmenuTitle ?? '') : (item?.name ?? '');
    return _computeLevelSize(
      item: item,
      inSubmenu: inSubmenu,
      headerText: headerText,
      actions: actions,
    );
  }

  (int, int) computeMenuEnvelopeSize(TrayItem? item) {
    var (maxW, maxH) = _computeLevelSize(
      item: item,
      inSubmenu: false,
      headerText: item?.name ?? '',
      actions: item?.actions ?? const <TrayMenuAction>[],
    );
    if (item == null) return (maxW, maxH);

    void visitActions(List<TrayMenuAction> list) {
      for (final action in list) {
        if (action.hasSubmenu || action.children.isNotEmpty) {
          final (sw, sh) = _computeLevelSize(
            item: item,
            inSubmenu: true,
            headerText: action.label,
            actions: action.children,
          );
          if (sw > maxW) maxW = sw;
          if (sh > maxH) maxH = sh;
        }
        if (action.children.isNotEmpty) {
          visitActions(action.children);
        }
      }
    }

    visitActions(item.actions);
    return (maxW, maxH);
  }

  Future<void> _ensureMenuSurfaceEnvelope(TrayItem? item) async {
    final (envW, envH) = computeMenuEnvelopeSize(item);
    final (curW, curH) = computeMenuSize(item);
    final reqW = math.max(envW, curW);
    final reqH = math.max(envH, curH);
    if (reqW > menuPopover.contentWidth || reqH > menuPopover.contentHeight) {
      await menuPopover.updateContentSize(
        width: math.max(reqW, menuPopover.contentWidth),
        height: math.max(reqH, menuPopover.contentHeight),
        syncBlur: false,
      );
    }
  }

  void updateBarTrayAnchor(
    Rect rect, {
    required double screenWidth,
    required bool isFlat,
  }) {
    final rightInset = (screenWidth - rect.right)
        .round()
        .clamp(12, math.max(12, screenWidth.round()))
        .toInt();
    popover.updateMargins(marginRight: rightInset);
    menuPopover.updateMargins(marginRight: rightInset);
  }

  bool isDrawerOpenOn(String? output) => popover.isOpenOn(output);

  Future<void> toggleDrawer({String? output, int parentView = 0}) async {
    if (menuPopover.isOpen) {
      await closeContextMenu();
    }
    if (popover.isOpen && output != null && !popover.isOpenOn(output)) {
      await popover.close();
    } else if (popover.isOpen) {
      await popover.close();
      return;
    }
    final (w, h) = computeDrawerSize();
    await popover.toggle(
      width: w,
      height: h,
      output: output,
      parentView: parentView,
    );
  }

  Future<void> openContextMenu(
    String itemId, {
    bool fromDrawer = false,
    String? output,
    int parentView = 0,
  }) async {
    final item = _items.where((e) => e.id == itemId).firstOrNull;
    if (item == null) return;
    if (!fromDrawer && popover.isOpen) {
      unawaited(popover.close());
    }
    final menuGap =
        (fromDrawer && popover.isOpen) ? (8 + popover.contentHeight + 8) : 8;
    menuPopover.updateGap(menuGap);
    _contextMenuItemId = itemId;
    _submenuPath.clear();
    _openingContextMenu = true;
    try {
      final fetchTimeout = Duration(
        milliseconds: item.actions.isEmpty ? 280 : 80,
      );
      await _sniService
          .fetchMenu(itemId)
          .timeout(fetchTimeout, onTimeout: () => const []);
      final latestItem = contextMenuItem;
      if (latestItem == null) return;
      final (envW, envH) = computeMenuEnvelopeSize(latestItem);
      final stackOnDrawer =
          fromDrawer && popover.isOpen && popover.viewId != null;
      final effectiveOutput = stackOnDrawer ? popover.targetOutput : output;
      final effectiveParent = stackOnDrawer ? popover.viewId! : parentView;
      if (menuPopover.isOpen &&
          effectiveOutput != null &&
          !menuPopover.isOpenOn(effectiveOutput)) {
        await menuPopover.close();
      }
      if (menuPopover.isOpen) {
        await _ensureMenuSurfaceEnvelope(latestItem);
        notifyListeners();
      } else {
        await menuPopover.toggle(
          width: envW,
          height: envH,
          output: effectiveOutput,
          parentView: effectiveParent,
          popupX: stackOnDrawer ? (popover.contentWidth - envW) : null,
          popupY: stackOnDrawer ? (popover.contentHeight + 8) : null,
        );
        if (menuPopover.isOpen && _contextMenuItemId == itemId) {
          await _ensureMenuSurfaceEnvelope(contextMenuItem);
          notifyListeners();
        }
      }
    } finally {
      _openingContextMenu = false;
    }
  }

  Future<void> openSubmenu(String actionId) async {
    final menuId = int.tryParse(actionId);
    final itemId = _contextMenuItemId;
    if (menuId == null || itemId == null) return;
    final target = currentMenuActions.where((a) => a.id == actionId).firstOrNull;
    _submenuPath.add(menuId);
    notifyListeners();

    if (target == null || target.children.isEmpty) {
      await _sniService.fetchSubmenu(itemId, menuId);
      if (menuPopover.isOpen &&
          _contextMenuItemId == itemId &&
          _submenuPath.isNotEmpty &&
          _submenuPath.last == menuId) {
        await _ensureMenuSurfaceEnvelope(contextMenuItem);
        notifyListeners();
      }
    }
  }

  Future<void> popSubmenu() async {
    if (_submenuPath.isNotEmpty) {
      _submenuPath.removeLast();
      notifyListeners();
      return;
    }
    await closeContextMenu();
  }

  Future<void> closeContextMenu() async {
    if (_contextMenuItemId == null &&
        _submenuPath.isEmpty &&
        !menuPopover.isOpen) {
      return;
    }
    _contextMenuItemId = null;
    _submenuPath.clear();
    await menuPopover.close();
  }

  Future<void> closePanel() async {
    _contextMenuItemId = null;
    _submenuPath.clear();
    await Future.wait([
      if (menuPopover.isOpen) menuPopover.close(),
      if (popover.isOpen) popover.close(),
    ]);
  }

  void handleViewClosed(int closedViewId) {
    if (menuPopover.viewId == closedViewId) {
      _contextMenuItemId = null;
      _submenuPath.clear();
    }
    popover.handleViewClosed(closedViewId);
    menuPopover.handleViewClosed(closedViewId);
  }

  Future<void> activateItem(
    String itemId, {
    String? output,
    int parentView = 0,
  }) async {
    final idx = _items.indexWhere((e) => e.id == itemId);
    if (idx < 0) return;
    final item = _items[idx];
    if (item.itemIsMenu) {
      await openContextMenu(
        itemId,
        fromDrawer: isDrawerOpen,
        output: output,
        parentView: parentView,
      );
      return;
    }
    await _sniService.activate(itemId);
    if (isOpen) {
      await closePanel();
    }
  }

  void reorderItemInSection(
    String draggedId, {
    required bool pinned,
    required int targetIndex,
  }) {
    final fromIdx = _items.indexWhere((e) => e.id == draggedId);
    if (fromIdx < 0 || _items[fromIdx].pinned != pinned) return;

    final section = [
      for (final e in _items)
        if (e.pinned == pinned) e,
    ];
    final curSectionIdx = section.indexWhere((e) => e.id == draggedId);
    if (curSectionIdx < 0 || section.length <= 1) return;
    final clamped = targetIndex.clamp(0, section.length - 1);
    if (curSectionIdx == clamped) return;

    final moved = section.removeAt(curSectionIdx);
    section.insert(clamped, moved);

    final sectionIter = section.iterator;
    _items = [
      for (final e in _items)
        if (e.pinned == pinned && sectionIter.moveNext())
          sectionIter.current
        else
          e,
    ];
    notifyListeners();
  }

  Future<void> togglePinned(String id) async {
    final idx = _items.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final current = _items[idx];
    final nextPinned = !current.pinned;
    _savePinnedPref(id, nextPinned);
    final updated = List<TrayItem>.from(_items)..removeAt(idx);
    updated.add(current.copyWith(pinned: nextPinned));
    _items = updated;
    notifyListeners();

    await closeContextMenu();
    if (popover.isOpen) {
      if (hiddenItems.isEmpty) {
        await popover.close();
      } else {
        final (w, h) = computeDrawerSize();
        await popover.updateContentSize(width: w, height: h);
      }
    }
  }

  Future<void> triggerAction(String itemId, String actionId) async {
    final menuId = int.tryParse(actionId);
    if (menuId != null) {
      unawaited(_sniService.triggerMenuAction(itemId, menuId));
    }
    await closePanel();
  }

  @override
  void dispose() {
    _sniSub?.cancel();
    popover.removeListener(notifyListeners);
    menuPopover.removeListener(notifyListeners);
    popover.dispose();
    menuPopover.dispose();
    super.dispose();
  }
}
