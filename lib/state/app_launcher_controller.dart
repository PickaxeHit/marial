import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../services/app_launcher_service.dart';
import '../services/host_window_service.dart';
import 'bar_mode_controller.dart';
import 'popover_controller.dart';

class AppLauncherController extends ChangeNotifier {
  AppLauncherController(
    HostWindowService windowService,
    BarModeController barModeController, {
    required AppLauncherService launcherService,
  })  : _service = launcherService,
        popover = PopoverController(
          appId: 'marial-launcher',
          windowService: windowService,
          barModeController: barModeController,
          usePopup: true,
          keepWarm: false,
          fullScreen: false,
          anchors: const ['top', 'left'],
          marginLeft: 12,
          marginRight: 0,
          gap: 8,
          initialWidth: panelWidth,
          initialHeight: panelHeight,
        ) {
    popover.addListener(notifyListeners);
  }

  static const int panelWidth = 524;
  static const int panelHeight = 560;

  final AppLauncherService _service;
  final PopoverController popover;

  List<DesktopAppEntry> _allApps = const [];
  Map<AppCategory, List<DesktopAppEntry>> _categoryCache = const {};
  List<AppCategory> _availableCategoriesCache = const [
    AppCategory.recent,
    AppCategory.all,
  ];
  AppCategory _selectedCategory = AppCategory.all;
  bool _loading = false;
  bool _pendingRefresh = false;
  bool _disposed = false;
  bool _darkTheme = true;

  final List<StreamSubscription<FileSystemEvent>> _dirWatchSubs = [];
  final Set<String> _watchedDirs = {};
  Timer? _watchDebounce;
  Map<String, int> _lastDirMtimes = const {};

  int? get viewId => popover.viewId;
  bool get isOpen => popover.isOpen;
  bool get isMounted => popover.isMounted;
  bool get isLoading => _loading;
  int get appCount => _allApps.length;
  AppCategory get selectedCategory => _selectedCategory;

  List<AppCategory> get availableCategories => _availableCategoriesCache;

  List<DesktopAppEntry> get visibleApps => appsForCategory(_selectedCategory);

  List<DesktopAppEntry> appsForCategory(AppCategory category) =>
      _categoryCache[category] ?? const [];

  void _rebuildCategoryCache() {
    final cats = <AppCategory>[
      AppCategory.recent,
      AppCategory.all,
    ];
    final byId = {for (final a in _allApps) a.id: a};
    final recent = <DesktopAppEntry>[];
    for (final id in _service.recentIds) {
      final entry = byId[id];
      if (entry != null) recent.add(entry);
    }
    final cache = <AppCategory, List<DesktopAppEntry>>{
      AppCategory.recent: List.unmodifiable(recent),
      AppCategory.all: List.unmodifiable(_allApps),
    };
    for (final cat in AppCategory.values) {
      if (cat == AppCategory.recent || cat == AppCategory.all) continue;
      final list = _allApps
          .where((a) => a.categories.contains(cat))
          .toList(growable: false);
      if (list.isNotEmpty) {
        cats.add(cat);
        cache[cat] = list;
      }
    }
    _availableCategoriesCache = List.unmodifiable(cats);
    _categoryCache = cache;
  }

  Future<void> start({bool darkTheme = true}) async {
    _darkTheme = darkTheme;
    await refresh(clearIconCache: true);
    if (_disposed) return;
    _lastDirMtimes = await _service.snapshotDirMtimes();
    if (_disposed) return;
    _syncDirWatchers();
  }

  void _syncDirWatchers() {
    if (_disposed) return;
    for (final dirPath in _service.applicationDirs) {
      if (_watchedDirs.contains(dirPath)) continue;
      final dir = Directory(dirPath);
      try {
        if (!dir.existsSync()) continue;
        final sub = dir.watch().listen(
          _handleDirEvent,
          onError: (_) {
            _watchedDirs.remove(dirPath);
          },
          onDone: () {
            _watchedDirs.remove(dirPath);
          },
        );
        _watchedDirs.add(dirPath);
        _dirWatchSubs.add(sub);
      } catch (_) {}
    }
  }

  void _handleDirEvent(FileSystemEvent event) {
    if (_disposed) return;
    final pathMatches = event.path.endsWith('.desktop');
    final moveMatches = event is FileSystemMoveEvent &&
        (event.destination?.endsWith('.desktop') ?? false);
    if (!pathMatches && !moveMatches) return;
    _scheduleWatchRefresh();
  }

  void _scheduleWatchRefresh() {
    _watchDebounce?.cancel();
    _watchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (_disposed) return;
      unawaited(refresh(clearIconCache: true));
    });
  }

  Future<void> _checkDirsChangedAndRefresh() async {
    if (_disposed) return;
    _syncDirWatchers();
    final current = await _service.snapshotDirMtimes();
    if (_disposed) return;
    var changed = current.length != _lastDirMtimes.length;
    if (!changed) {
      for (final entry in current.entries) {
        if (_lastDirMtimes[entry.key] != entry.value) {
          changed = true;
          break;
        }
      }
    }
    if (changed) {
      await refresh(clearIconCache: true);
    }
  }

  Future<void> refresh({bool clearIconCache = false}) async {
    if (_loading) {
      _pendingRefresh = true;
      return;
    }
    _loading = true;
    notifyListeners();
    try {
      final loaded = await _service.loadApps(
        darkTheme: _darkTheme,
        clearIconCache: clearIconCache,
      );
      if (_disposed) {
        for (final e in loaded) {
          e.svgPicture?.picture.dispose();
        }
        return;
      }
      final prev = _allApps;
      _allApps = loaded;
      Future<void>.delayed(const Duration(milliseconds: 250), () {
        for (final e in prev) {
          e.svgPicture?.picture.dispose();
        }
      });
      _rebuildCategoryCache();
      if (!_availableCategoriesCache.contains(_selectedCategory)) {
        _selectedCategory = AppCategory.all;
      }
      _lastDirMtimes = await _service.snapshotDirMtimes();
      _syncDirWatchers();
    } finally {
      _loading = false;
      if (!_disposed) {
        notifyListeners();
        if (_pendingRefresh) {
          _pendingRefresh = false;
          unawaited(refresh(clearIconCache: true));
        }
      }
    }
  }

  void selectCategory(AppCategory category, {bool notify = true}) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    if (notify) notifyListeners();
  }

  Future<void> launchApp(DesktopAppEntry app) async {
    unawaited(_service.launch(app));
    await closePanel();
    _rebuildCategoryCache();
    notifyListeners();
  }

  bool isOpenOn(String? output) => popover.isOpenOn(output);

  Future<void> togglePanel({
    bool? darkTheme,
    String? output,
    int parentView = 0,
  }) async {
    if (darkTheme != null) _darkTheme = darkTheme;
    if (popover.isOpen && output != null && !popover.isOpenOn(output)) {
      await popover.close();
    }
    if (!popover.isOpen) {
      if (_selectedCategory != AppCategory.all) {
        _selectedCategory = AppCategory.all;
        notifyListeners();
      }
      if (_allApps.isEmpty) {
        unawaited(refresh(clearIconCache: true));
      } else {
        unawaited(_checkDirsChangedAndRefresh());
      }
    }
    await popover.toggle(
      width: panelWidth,
      height: panelHeight,
      output: output,
      parentView: parentView,
    );
  }

  Future<void> closePanel() async {
    await popover.close();
  }

  void handleViewClosed(int closedViewId) {
    popover.handleViewClosed(closedViewId);
  }

  @override
  void dispose() {
    _disposed = true;
    _watchDebounce?.cancel();
    for (final sub in _dirWatchSubs) {
      unawaited(sub.cancel());
    }
    _dirWatchSubs.clear();
    _watchedDirs.clear();
    for (final e in _allApps) {
      e.svgPicture?.picture.dispose();
    }
    popover.removeListener(notifyListeners);
    popover.dispose();
    super.dispose();
  }
}
