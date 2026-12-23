import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import '../l10n/l10n.dart';
import '../services/host_window_service.dart';
import '../services/interaction_preferences.dart';
import '../ui/theme/marial_theme.dart';
import '../ui/widgets/smooth_scroll_builder.dart';
import '../ui/widgets/marial_window_resize_frame.dart';
import '../ui/widgets/marial_window_title_bar.dart';
import 'pages/account_page.dart';
import 'pages/apps_sound_modes_pages.dart';
import 'pages/bluetooth_page.dart';
import 'pages/display_page.dart';
import 'pages/ime_page.dart';
import 'pages/lock_profile_page.dart';
import 'pages/network_proxy_pages.dart';
import 'pages/storage_battery_pages.dart';
import 'pages/system_about_pages.dart';
import 'pages/time_page.dart';
import 'pages/wallpaper_page.dart';
import 'settings_controller.dart';
import 'widgets/expressive_widgets.dart';

part 'settings_motion_deck.dart';
part 'settings_home.dart';

const double _kTwoPaneBreakpoint = 840.0;

enum _NavMotion { none, push, pop, lateralDown, lateralUp }

const List<SettingsPageId> _kRailOrder = [
  SettingsPageId.account,
  SettingsPageId.network,
  SettingsPageId.bluetooth,
  SettingsPageId.apps,
  SettingsPageId.sound,
  SettingsPageId.modes,
  SettingsPageId.display,
  SettingsPageId.wallpaper,
  SettingsPageId.storage,
  SettingsPageId.battery,
  SettingsPageId.system,
  SettingsPageId.about,
];

class MarialSettingsRoot extends StatefulWidget {
  const MarialSettingsRoot({super.key, this.initialPage = ''});

  final String initialPage;

  @override
  State<MarialSettingsRoot> createState() => _MarialSettingsRootState();
}

class _MarialSettingsRootState extends State<MarialSettingsRoot>
    with WidgetsBindingObserver {
  late final SettingsController _controller;
  final HostWindowService _windowService = HostWindowService();
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final PageStorageBucket _storageBucket = PageStorageBucket();
  final GlobalKey _detailDeckKey = GlobalKey();

  late ThemeData _lightTheme;
  late ThemeData _darkTheme;
  int _cachedSeedColorValue = 0;
  StreamSubscription<HostWindowState>? _windowStateSub;

  bool _compactShowingDetail = false;
  HostWindowState _windowState = const HostWindowState(canMinimize: false);
  int _lastHandledRemoteNonce = 0;
  SettingsPageId _lastObservedPage = SettingsPageId.network;
  _NavMotion _detailMotion = _NavMotion.none;
  _NavMotion _compactSlotMotion = _NavMotion.none;
  String? _lastSentTitle;
  int? _lastSentBgColor;

  static ThemeData _buildOpaqueTheme(Brightness brightness, Color seedColor) {
    final base = MarialTheme.build(
      brightness: brightness,
      seedColor: seedColor,
    );
    final bg = ExpressivePalette.pageBackground(base.colorScheme);
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
    );
  }

  void _syncThemesForSeed(Color seedColor) {
    final val = seedColor.toARGB32();
    if (val == _cachedSeedColorValue) return;
    _cachedSeedColorValue = val;
    _lightTheme = _buildOpaqueTheme(Brightness.light, seedColor);
    _darkTheme = _buildOpaqueTheme(Brightness.dark, seedColor);
  }

  @override
  void initState() {
    super.initState();
    _controller = SettingsController(initialPage: widget.initialPage);
    _syncThemesForSeed(_controller.appearance.seedColor);
    _compactShowingDetail =
        SettingsController.parsePageName(widget.initialPage) != null;
    _lastObservedPage = _controller.selectedPage;

    _windowStateSub = _windowService.onWindowStateChanged.listen((state) {
      if (!mounted || state.viewId != 0) return;
      if (_windowState != state) {
        setState(() => _windowState = state);
      }
    });
    unawaited(_windowService.getWindowState().then((state) {
      if (!mounted || state == null || state.viewId != 0) return;
      if (_windowState != state) {
        setState(() => _windowState = state);
      }
    }));

    _controller.addListener(_onControllerUpdated);
    _searchCtrl.addListener(_onSearchTextChanged);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_controller.start());
  }

  _NavMotion _classifyPageTransition(SettingsPageId from, SettingsPageId to) {
    if (from == to) return _NavMotion.none;
    if ((to == SettingsPageId.proxy && from != SettingsPageId.proxy) ||
        (to == SettingsPageId.interaction &&
            from != SettingsPageId.interaction) ||
        (to == SettingsPageId.ime && from != SettingsPageId.ime) ||
        (to == SettingsPageId.time && from != SettingsPageId.time) ||
        (to == SettingsPageId.lockProfile &&
            from != SettingsPageId.lockProfile)) {
      return _NavMotion.push;
    }
    if ((from == SettingsPageId.proxy && to == SettingsPageId.network) ||
        (from == SettingsPageId.interaction && to == SettingsPageId.system) ||
        (from == SettingsPageId.ime && to == SettingsPageId.system) ||
        (from == SettingsPageId.time && to == SettingsPageId.system) ||
        (from == SettingsPageId.lockProfile && to == SettingsPageId.system)) {
      return _NavMotion.pop;
    }
    final fromIdx =
        _kRailOrder.indexOf(SettingsController.railCategoryFor(from));
    final toIdx = _kRailOrder.indexOf(SettingsController.railCategoryFor(to));
    if (fromIdx >= 0 && toIdx >= 0) {
      if (toIdx > fromIdx) return _NavMotion.lateralDown;
      if (toIdx < fromIdx) return _NavMotion.lateralUp;
    }
    return _NavMotion.lateralDown;
  }

  void _onControllerUpdated() {
    if (!mounted) return;
    final nextPage = _controller.selectedPage;
    var needsRebuild = false;

    if (nextPage != _lastObservedPage) {
      _detailMotion = _classifyPageTransition(_lastObservedPage, nextPage);
      _lastObservedPage = nextPage;
      needsRebuild = true;
    }

    if (_controller.remoteOpenNonce != _lastHandledRemoteNonce) {
      _lastHandledRemoteNonce = _controller.remoteOpenNonce;
      if (_controller.searchQuery.isEmpty && _searchCtrl.text.isNotEmpty) {
        _searchCtrl.clear();
      }
      if (!_compactShowingDetail) {
        _compactSlotMotion = _NavMotion.push;
        _compactShowingDetail = true;
      }
      needsRebuild = true;
    }

    if (needsRebuild) {
      setState(() {});
    }
  }

  void _onSearchTextChanged() {
    _controller.setSearchQuery(_searchCtrl.text);
  }

  void _syncWindowTitle(String title) {
    if (title.isEmpty || title == _lastSentTitle) return;
    _lastSentTitle = title;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_windowService.setTitle(title));
    });
  }

  void _selectCategory(SettingsPageId page) {
    final wasShowingDetail = _compactShowingDetail;
    _detailMotion = _classifyPageTransition(_controller.selectedPage, page);
    _lastObservedPage = page;
    _compactSlotMotion = wasShowingDetail ? _NavMotion.none : _NavMotion.push;
    _compactShowingDetail = true;
    if (_searchCtrl.text.isNotEmpty) {
      _searchCtrl.clear();
    }
    _controller.selectPage(page);
    setState(() {});
  }

  void _selectSearchHit(SettingsSearchHit hit) {
    final wasShowingDetail = _compactShowingDetail;
    _detailMotion = _classifyPageTransition(_controller.selectedPage, hit.page);
    _lastObservedPage = hit.page;
    _compactSlotMotion = wasShowingDetail ? _NavMotion.none : _NavMotion.push;
    _compactShowingDetail = true;
    _searchCtrl.clear();
    _searchFocus.unfocus();
    _controller.selectPage(hit.page);
    setState(() {});
  }

  void _navigateBack() {
    if (_controller.selectedPage == SettingsPageId.proxy) {
      _detailMotion = _NavMotion.pop;
      _lastObservedPage = SettingsPageId.network;
      _controller.selectPage(SettingsPageId.network);
      setState(() {});
      return;
    }
    if (_controller.selectedPage == SettingsPageId.interaction ||
        _controller.selectedPage == SettingsPageId.ime ||
        _controller.selectedPage == SettingsPageId.time ||
        _controller.selectedPage == SettingsPageId.lockProfile) {
      _detailMotion = _NavMotion.pop;
      _lastObservedPage = SettingsPageId.system;
      _controller.selectPage(SettingsPageId.system);
      setState(() {});
      return;
    }
    if (_compactShowingDetail) {
      _compactSlotMotion = _NavMotion.pop;
      _compactShowingDetail = false;
      setState(() {});
    }
  }

  void _syncWindowBackground(Color bg) {
    final argb = bg.toARGB32();
    if (argb == _lastSentBgColor) return;
    _lastSentBgColor = argb;
    unawaited(_windowService.setBackgroundColor(argb));
  }

  @override
  void didChangeMetrics() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    _controller.localeController.handleSystemLocalesChanged();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_windowStateSub?.cancel());
    _searchCtrl.removeListener(_onSearchTextChanged);
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _controller.removeListener(_onControllerUpdated);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return View(
      view: ui.PlatformDispatcher.instance.views.first,
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          _syncThemesForSeed(_controller.appearance.seedColor);
          final activeTheme = _controller.darkTheme ? _darkTheme : _lightTheme;
          _syncWindowBackground(activeTheme.scaffoldBackgroundColor);
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _lightTheme,
            darkTheme: _darkTheme,
            themeMode:
                _controller.darkTheme ? ThemeMode.dark : ThemeMode.light,
            locale: _controller.locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            onGenerateTitle: (ctx) => AppLocalizations.of(ctx).settingsTitle,
            home: _SettingsHome(
              controller: _controller,
              windowService: _windowService,
              storageBucket: _storageBucket,
              detailDeckKey: _detailDeckKey,
              searchController: _searchCtrl,
              searchFocusNode: _searchFocus,
              compactShowingDetail: _compactShowingDetail,
              windowState: _windowState,
              detailMotion: _detailMotion,
              compactSlotMotion: _compactSlotMotion,
              onSyncTitle: _syncWindowTitle,
              onSelectCategory: _selectCategory,
              onSelectSearchHit: _selectSearchHit,
              onBack: _navigateBack,
            ),
          );
        },
      ),
    );
  }
}
