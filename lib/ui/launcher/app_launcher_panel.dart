import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scroll_animator/scroll_animator.dart';
import '../../l10n/l10n.dart';
import '../../services/app_launcher_service.dart';
import '../../state/app_launcher_controller.dart';
import '../theme/marial_theme.dart';
import '../widgets/marial_popover_shell.dart';

class AppLauncherPanel extends StatefulWidget {
  const AppLauncherPanel({
    super.key,
    required this.controller,
    this.onRequestVirtualKeyboard,
  });

  final AppLauncherController controller;
  final VoidCallback? onRequestVirtualKeyboard;

  @override
  State<AppLauncherPanel> createState() => _AppLauncherPanelState();
}

class _AppLauncherPanelState extends State<AppLauncherPanel>
    with TickerProviderStateMixin {
  static const int _kGridCols = 5;

  TabController? _tabController;
  List<AppCategory> _categories = const [];
  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;
  String _searchQuery = '';
  int _selectedIndex = -1;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController()
      ..addListener(() {
        final next = _searchController.text.trim();
        if (next != _searchQuery && mounted) {
          setState(() {
            _searchQuery = next;
            _selectedIndex = -1;
          });
        }
      });
    _searchFocusNode = FocusNode();
    widget.controller.addListener(_onLauncherControllerChanged);
    _syncTabController();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onLauncherControllerChanged);
    _tabController?.removeListener(_onTabChanged);
    _tabController?.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onLauncherControllerChanged() {
    if (!widget.controller.isMounted) {
      if (_searchQuery.isNotEmpty) {
        _searchQuery = '';
        _searchController.clear();
      }
      _selectedIndex = -1;
    }
    _syncTabController();
  }

  bool _handleEscape() {
    if (_selectedIndex >= 0) {
      setState(() => _selectedIndex = -1);
      return true;
    }
    if (_searchQuery.isNotEmpty) {
      _searchController.clear();
      _searchFocusNode.requestFocus();
      return true;
    }
    return false;
  }

  List<DesktopAppEntry> _activeFilteredApps() {
    final tc = _tabController;
    final cat = (_categories.isEmpty || tc == null)
        ? AppCategory.all
        : _categories[tc.index.clamp(0, _categories.length - 1)];
    return _filterCategoryApps(
      widget.controller.appsForCategory(cat),
      _searchQuery,
    );
  }

  KeyEventResult _handlePanelKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      final key = event.logicalKey;
      final isArrow = key == LogicalKeyboardKey.arrowDown ||
          key == LogicalKeyboardKey.arrowUp ||
          key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.arrowRight;
      if (isArrow) {
        final isHoriz = key == LogicalKeyboardKey.arrowLeft ||
            key == LogicalKeyboardKey.arrowRight;
        // Let TextField move its text caret with Left/Right while typing unless
        // grid selection is already active.
        if (isHoriz &&
            _selectedIndex < 0 &&
            _searchFocusNode.hasFocus &&
            _searchController.text.isNotEmpty) {
          return KeyEventResult.ignored;
        }
        final apps = _activeFilteredApps();
        if (apps.isEmpty) return KeyEventResult.ignored;
        int next = _selectedIndex;
        if (next < 0) {
          if (key == LogicalKeyboardKey.arrowUp) {
            return KeyEventResult.handled;
          }
          next = 0;
        } else if (key == LogicalKeyboardKey.arrowRight) {
          next = (next + 1).clamp(0, apps.length - 1);
        } else if (key == LogicalKeyboardKey.arrowLeft) {
          next = (next - 1).clamp(0, apps.length - 1);
        } else if (key == LogicalKeyboardKey.arrowDown) {
          next = (next + _kGridCols).clamp(0, apps.length - 1);
        } else if (key == LogicalKeyboardKey.arrowUp) {
          if (next >= _kGridCols) {
            next = (next - _kGridCols).clamp(0, apps.length - 1);
          }
        }
        if (next != _selectedIndex && mounted) {
          setState(() => _selectedIndex = next);
        }
        return KeyEventResult.handled;
      }
      if (event is KeyDownEvent &&
          (key == LogicalKeyboardKey.enter ||
              key == LogicalKeyboardKey.numpadEnter) &&
          _selectedIndex >= 0) {
        final apps = _activeFilteredApps();
        if (_selectedIndex < apps.length) {
          widget.controller.launchApp(apps[_selectedIndex]);
          return KeyEventResult.handled;
        }
      }
    }
    if (event is KeyDownEvent &&
        !_searchFocusNode.hasFocus &&
        !HardwareKeyboard.instance.isControlPressed &&
        !HardwareKeyboard.instance.isAltPressed &&
        !HardwareKeyboard.instance.isMetaPressed) {
      final ch = event.character;
      if (ch != null && ch.trim().isNotEmpty && ch.codeUnitAt(0) >= 0x20) {
        final nextText = _searchController.text + ch;
        _searchController.value = TextEditingValue(
          text: nextText,
          selection: TextSelection.collapsed(offset: nextText.length),
        );
        _searchFocusNode.requestFocus();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  static final RegExp _wsSplit = RegExp(r'\s+');
  static final RegExp _wordSplit = RegExp(r'[\s\-_./]+');

  static String _execBaseName(String exec) {
    final trimmed = exec.trimLeft();
    if (trimmed.isEmpty) return '';
    String token;
    final first = trimmed[0];
    if (first == '"' || first == "'") {
      final end = trimmed.indexOf(first, 1);
      token = end > 1 ? trimmed.substring(1, end) : trimmed.substring(1);
    } else {
      final ws = trimmed.indexOf(_wsSplit);
      token = ws >= 0 ? trimmed.substring(0, ws) : trimmed;
    }
    final slash = token.lastIndexOf('/');
    return slash >= 0 ? token.substring(slash + 1) : token;
  }

  static bool _isWordBoundary(String rawTarget, int idx) {
    if (idx <= 0) return true;
    final prev = rawTarget.codeUnitAt(idx - 1);
    if (prev == 0x20 ||
        prev == 0x2D ||
        prev == 0x5F ||
        prev == 0x2E ||
        prev == 0x2F) {
      return true;
    }
    final curr = rawTarget.codeUnitAt(idx);
    final prevLower = prev >= 0x61 && prev <= 0x7A;
    final currUpper = curr >= 0x41 && curr <= 0x5A;
    return prevLower && currUpper;
  }

  static bool _damerauLevenshteinAtMostOne(String a, String b) {
    final la = a.length;
    final lb = b.length;
    if ((la - lb).abs() > 1) return false;
    if (la == lb) {
      var diffs = 0;
      var i = 0;
      while (i < la) {
        if (a.codeUnitAt(i) != b.codeUnitAt(i)) {
          diffs++;
          if (diffs > 1) return false;
          if (i + 1 < la &&
              a.codeUnitAt(i) == b.codeUnitAt(i + 1) &&
              a.codeUnitAt(i + 1) == b.codeUnitAt(i)) {
            i += 2;
            continue;
          }
        }
        i++;
      }
      return true;
    }
    final shorter = la < lb ? a : b;
    final longer = la < lb ? b : a;
    var i = 0;
    var j = 0;
    var skipped = false;
    while (i < shorter.length && j < longer.length) {
      if (shorter.codeUnitAt(i) == longer.codeUnitAt(j)) {
        i++;
        j++;
      } else {
        if (skipped) return false;
        skipped = true;
        j++;
      }
    }
    return true;
  }

  static int? _scoreSubsequence(
    String token,
    String text,
    String rawTarget, {
    required bool preferBoundary,
  }) {
    var scan = 0;
    var firstIdx = -1;
    var prevIdx = -1;
    var lastIdx = -1;
    var boundaryHits = 0;
    var consecutiveHits = 0;

    for (var ti = 0; ti < token.length; ti++) {
      final ch = token[ti];
      int found = -1;
      if (preferBoundary) {
        var bScan = scan;
        while (true) {
          final idx = text.indexOf(ch, bScan);
          if (idx < 0) break;
          if (_isWordBoundary(rawTarget, idx)) {
            found = idx;
            break;
          }
          bScan = idx + 1;
        }
      }
      found = found >= 0 ? found : text.indexOf(ch, scan);
      if (found < 0) return null;

      if (firstIdx < 0) firstIdx = found;
      if (_isWordBoundary(rawTarget, found)) boundaryHits++;
      if (prevIdx >= 0 && found == prevIdx + 1) consecutiveHits++;
      prevIdx = found;
      lastIdx = found;
      scan = found + 1;
    }

    final gaps = (lastIdx - firstIdx + 1) - token.length;
    final bonus =
        (firstIdx == 0 ? 35 : 0) + boundaryHits * 28 + consecutiveHits * 18;
    return (420 + bonus - gaps * 2).clamp(150, 580);
  }

  static int? _scoreTokenMatch(String token, String rawTarget) {
    final text = rawTarget.toLowerCase();
    if (text.isEmpty) return null;
    if (text == token) return 1000;
    if (text.startsWith(token)) {
      return 850 - (text.length - token.length).clamp(0, 100);
    }
    final subIdx = text.indexOf(token);
    if (subIdx >= 0) {
      final base =
          (subIdx == 0 || _isWordBoundary(rawTarget, subIdx)) ? 720 : 620;
      return base - subIdx.clamp(0, 80);
    }

    final greedyScore = _scoreSubsequence(
      token,
      text,
      rawTarget,
      preferBoundary: false,
    );
    if (greedyScore != null) {
      final boundaryScore = _scoreSubsequence(
        token,
        text,
        rawTarget,
        preferBoundary: true,
      );
      return boundaryScore != null
          ? math.max(greedyScore, boundaryScore)
          : greedyScore;
    }

    if (token.length >= 4) {
      for (final word in text.split(_wordSplit)) {
        if (word.isEmpty) continue;
        if (_damerauLevenshteinAtMostOne(token, word)) return 120;
        if (word.length > token.length &&
            _damerauLevenshteinAtMostOne(
              token,
              word.substring(0, token.length),
            )) {
          return 120;
        }
      }
    }
    return null;
  }

  List<DesktopAppEntry> _filterCategoryApps(
    List<DesktopAppEntry> source,
    String rawQuery,
  ) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return source;
    final tokens =
        q.split(_wsSplit).where((t) => t.isNotEmpty).toList(growable: false);
    if (tokens.isEmpty) return source;

    final scored = <({int index, int score, DesktopAppEntry app})>[];
    for (var i = 0; i < source.length; i++) {
      final app = source[i];
      final idClean = app.id.endsWith('.desktop')
          ? app.id.substring(0, app.id.length - 8)
          : app.id;
      final fields = <(String, int)>[
        (app.name, 80),
        (app.englishName, 60),
        (app.genericName, 20),
        (idClean, 10),
        (_execBaseName(app.exec), 10),
      ];

      var totalScore = 0;
      var matchedAll = true;
      for (final token in tokens) {
        int? bestFieldScore;
        for (final (rawTarget, weight) in fields) {
          final s = _scoreTokenMatch(token, rawTarget);
          if (s != null) {
            final weighted = s + weight;
            if (bestFieldScore == null || weighted > bestFieldScore) {
              bestFieldScore = weighted;
            }
          }
        }
        if (bestFieldScore == null) {
          matchedAll = false;
          break;
        }
        totalScore += bestFieldScore;
      }
      if (matchedAll) {
        scored.add((index: i, score: totalScore, app: app));
      }
    }

    scored.sort((a, b) {
      final cmp = b.score.compareTo(a.score);
      return cmp != 0 ? cmp : a.index.compareTo(b.index);
    });
    return [for (final item in scored) item.app];
  }

  void _syncTabController() {
    final nextCats = widget.controller.availableCategories;
    final selectedIdx = nextCats
        .indexOf(widget.controller.selectedCategory)
        .clamp(0, math.max(0, nextCats.length - 1))
        .toInt();

    final sameList = _categories.length == nextCats.length &&
        List.generate(
          nextCats.length,
          (i) => _categories[i] == nextCats[i],
        ).every((v) => v);

    if (_tabController == null || !sameList) {
      _tabController?.removeListener(_onTabChanged);
      _tabController?.dispose();
      _categories = nextCats;
      _tabController = TabController(
        length: nextCats.length,
        vsync: this,
        initialIndex: selectedIdx,
      )..addListener(_onTabChanged);
    } else if (_tabController!.index != selectedIdx &&
        !_tabController!.indexIsChanging) {
      _tabController!.animateTo(selectedIdx);
    }
  }

  void _onTabChanged() {
    final tc = _tabController;
    if (tc == null || _categories.isEmpty) return;
    final idx = tc.index.clamp(0, _categories.length - 1);
    final cat = _categories[idx];
    if (_selectedIndex >= 0 && mounted) {
      setState(() => _selectedIndex = -1);
    }
    if (widget.controller.selectedCategory != cat) {
      // Update controller state silently so TabBarView doesn't rebuild mid-swipe.
      widget.controller.selectCategory(cat, notify: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        _syncTabController();
        final c = widget.controller;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final l10n = AppLocalizations.of(context);
        final tc = _tabController!;
        return MarialPopoverShell(
          controller: c.popover,
          alignment: Alignment.topLeft,
          scaleAlignment: Alignment.topLeft,
          borderRadius: 24,
          padding: EdgeInsets.zero,
          initialFocusNode: _searchFocusNode,
          onEscape: _handleEscape,
          blurBackgroundColor: MarialShadeColors.shadePanel(scheme),
          onApplyBlur: () => c.popover.setBlurRegionAsync(
            width: AppLauncherController.panelWidth,
            height: AppLauncherController.panelHeight,
            radius: 24,
          ),
          child: Focus(
            canRequestFocus: false,
            onKeyEvent: _handlePanelKeyEvent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Header: Category TabBar across full width
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: scheme.outlineVariant.withValues(alpha: 0.55),
                        width: 1,
                      ),
                    ),
                  ),
                  child: TabBar(
                    controller: tc,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 14),
                    dividerColor: Colors.transparent,
                    dividerHeight: 0,
                    labelColor: scheme.primary,
                    unselectedLabelColor: scheme.onSurfaceVariant,
                    labelStyle: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                    indicatorSize: TabBarIndicatorSize.label,
                    indicator: _M3PrimaryTabIndicator(
                      color: scheme.primary,
                      height: 3,
                      radius: 3,
                    ),
                    splashBorderRadius: const BorderRadius.vertical(
                      top: Radius.circular(12),
                    ),
                    tabs: [
                      for (final cat in _categories)
                        Tab(text: cat.localizedLabel(l10n)),
                    ],
                  ),
                ),
                // Swipeable category pages (filtered by bottom search query)
                Expanded(
                  child: TabBarView(
                    controller: tc,
                    physics: const BouncingScrollPhysics(),
                    children: [
                      for (final cat in _categories)
                        RepaintBoundary(
                          key: ValueKey(cat),
                          child: _CategoryAppsPage(
                            category: cat,
                            apps: _filterCategoryApps(
                              c.appsForCategory(cat),
                              _searchQuery,
                            ),
                            query: _searchQuery,
                            loading: c.isLoading,
                            selectedIndex: cat ==
                                    (_categories.isEmpty
                                        ? AppCategory.all
                                        : _categories[tc.index
                                            .clamp(0, _categories.length - 1)])
                                ? _selectedIndex
                                : -1,
                            emptyText: _searchQuery.isNotEmpty
                                ? l10n.launcherNoMatches
                                : null,
                            onLaunch: c.launchApp,
                          ),
                        ),
                    ],
                  ),
                ),
                // Permanent bottom search capsule (auto-focused on panel open)
                Container(
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: scheme.outlineVariant.withValues(alpha: 0.45),
                        width: 1,
                      ),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Container(
                    height: 40,
                    decoration: BoxDecoration(
                      color: MarialShadeColors.surfaceEffect1(scheme),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: MarialShadeColors.panelBorder(scheme),
                        width: 1,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: AnimatedBuilder(
                      animation: tc,
                      builder: (context, _) {
                        final activeCat = _categories.isEmpty
                            ? AppCategory.all
                            : _categories[
                                tc.index.clamp(0, _categories.length - 1)];
                        return Row(
                          children: [
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                _searchFocusNode.requestFocus();
                                widget.onRequestVirtualKeyboard?.call();
                              },
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Icon(
                                  Symbols.search_rounded,
                                  size: 18,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                focusNode: _searchFocusNode,
                                onTap: () =>
                                    widget.onRequestVirtualKeyboard?.call(),
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontSize: 13.5,
                                ),
                                decoration: InputDecoration(
                                  hintText: l10n.launcherSearchHint(
                                    activeCat.localizedLabel(l10n),
                                  ),
                                  hintStyle: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 13.5,
                                  ),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                ),
                                textInputAction: TextInputAction.search,
                                onSubmitted: (_) {
                                  final matches = _activeFilteredApps();
                                  if (matches.isNotEmpty) {
                                    final idx = (_selectedIndex >= 0 &&
                                            _selectedIndex < matches.length)
                                        ? _selectedIndex
                                        : 0;
                                    c.launchApp(matches[idx]);
                                  }
                                },
                              ),
                            ),
                            if (_searchQuery.isNotEmpty)
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () {
                                  _searchController.clear();
                                  _searchFocusNode.requestFocus();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    Symbols.close_rounded,
                                    size: 16,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// M3 Primary Tab rounded-top indicator that slides continuously with TabBar.
class _M3PrimaryTabIndicator extends Decoration {
  const _M3PrimaryTabIndicator({
    required this.color,
    this.height = 3.0,
    this.radius = 3.0,
  });

  final Color color;
  final double height;
  final double radius;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _M3PrimaryTabIndicatorPainter(this);
}

class _M3PrimaryTabIndicatorPainter extends BoxPainter {
  _M3PrimaryTabIndicatorPainter(this.decoration);

  final _M3PrimaryTabIndicator decoration;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;
    final rect = Rect.fromLTWH(
      offset.dx,
      offset.dy + size.height - decoration.height,
      size.width,
      decoration.height,
    );
    final rrect = RRect.fromRectAndCorners(
      rect,
      topLeft: Radius.circular(decoration.radius),
      topRight: Radius.circular(decoration.radius),
    );
    canvas.drawRRect(rrect, Paint()..color = decoration.color);
  }
}

class _CategoryAppsPage extends StatefulWidget {
  const _CategoryAppsPage({
    required this.category,
    required this.apps,
    required this.loading,
    required this.onLaunch,
    this.query = '',
    this.selectedIndex = -1,
    this.emptyText,
  });

  final AppCategory category;
  final List<DesktopAppEntry> apps;
  final bool loading;
  final ValueChanged<DesktopAppEntry> onLaunch;
  final String query;
  final int selectedIndex;
  final String? emptyText;

  @override
  State<_CategoryAppsPage> createState() => _CategoryAppsPageState();
}

class _CategoryAppsPageState extends State<_CategoryAppsPage>
    with AutomaticKeepAliveClientMixin {
  final AnimatedScrollController _gridScroll = AnimatedScrollController(
    animationFactory: const ChromiumImpulse(),
  );
  final ValueNotifier<double> _thumbFraction = ValueNotifier<double>(0.0);
  final ValueNotifier<bool> _scrubbing = ValueNotifier<bool>(false);
  final ValueNotifier<String> _scrubLetter = ValueNotifier<String>('');

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _gridScroll.addListener(_onGridScroll);
  }

  @override
  void didUpdateWidget(_CategoryAppsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != oldWidget.query) {
      if (_gridScroll.hasClients && _gridScroll.offset > 0) {
        _gridScroll.jumpTo(0);
      }
      _thumbFraction.value = 0.0;
    }
  }

  @override
  void dispose() {
    _gridScroll.removeListener(_onGridScroll);
    _gridScroll.dispose();
    _thumbFraction.dispose();
    _scrubbing.dispose();
    _scrubLetter.dispose();
    super.dispose();
  }

  void _onGridScroll() {
    if (_scrubbing.value || !_gridScroll.hasClients) return;
    final max = _gridScroll.position.maxScrollExtent;
    final next = max > 0 ? (_gridScroll.offset / max).clamp(0.0, 1.0) : 0.0;
    if ((next - _thumbFraction.value).abs() > 0.002) {
      _thumbFraction.value = next;
    }
  }

  String _letterForFraction(double fraction) {
    final apps = widget.apps;
    if (apps.isEmpty) return '';
    final idx = (fraction * (apps.length - 1)).round().clamp(0, apps.length - 1);
    return apps[idx].sectionLetter;
  }

  void _updateScrub(double localY, double trackHeight) {
    const thumbH = 44.0;
    final usable = math.max(1.0, trackHeight - thumbH);
    final frac = ((localY - thumbH / 2) / usable).clamp(0.0, 1.0);
    if (_gridScroll.hasClients) {
      final max = _gridScroll.position.maxScrollExtent;
      if (max > 0) {
        _gridScroll.jumpTo(frac * max);
      }
    }
    _scrubbing.value = true;
    _thumbFraction.value = frac;
    _scrubLetter.value = _letterForFraction(frac);
  }

  void _endScrub() {
    if (!_scrubbing.value) return;
    _scrubbing.value = false;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final scheme = Theme.of(context).colorScheme;
    final apps = widget.apps;

    if (apps.isEmpty) {
      return _EmptyAppsPlaceholder(
        category: widget.category,
        loading: widget.loading,
        emptyText: widget.emptyText,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final trackH = math.max(80.0, constraints.maxHeight - 28.0);
        const thumbH = 44.0;
        final usable = math.max(1.0, trackH - thumbH);
        final showFastScroll = apps.length > 5;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                scrollbars: false,
              ),
              child: GridView.builder(
                controller: _gridScroll,
                padding: EdgeInsets.fromLTRB(
                  16,
                  14,
                  showFastScroll ? 28 : 16,
                  16,
                ),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.84,
                ),
                itemCount: apps.length,
                itemBuilder: (context, index) {
                  final app = apps[index];
                  return _AppGridTile(
                    key: ValueKey(app.id),
                    app: app,
                    scrubbing: _scrubbing,
                    scrubLetter: _scrubLetter,
                    selected: index == widget.selectedIndex,
                    onTap: () => widget.onLaunch(app),
                  );
                },
              ),
            ),
            // AOSP Launcher3-style Fast Scroller (isolated from GridView rebuilds)
            if (showFastScroll)
              Positioned(
                top: 14,
                bottom: 14,
                right: 4,
                width: 24,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: (d) =>
                      _updateScrub(d.localPosition.dy, trackH),
                  onVerticalDragUpdate: (d) =>
                      _updateScrub(d.localPosition.dy, trackH),
                  onVerticalDragEnd: (_) => _endScrub(),
                  onVerticalDragCancel: _endScrub,
                  onTapDown: (d) => _updateScrub(d.localPosition.dy, trackH),
                  onTapUp: (_) => _endScrub(),
                  onTapCancel: _endScrub,
                  child: Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      Positioned(
                        top: 0,
                        bottom: 0,
                        right: 6,
                        child: Container(
                          width: 3.5,
                          decoration: BoxDecoration(
                            color: scheme.outlineVariant.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment.topRight,
                          child: AnimatedBuilder(
                            animation:
                                Listenable.merge([_thumbFraction, _scrubbing]),
                            builder: (context, _) {
                              final scrubbing = _scrubbing.value;
                              final dy = (_thumbFraction.value * usable)
                                  .clamp(0.0, usable);
                              return Transform.translate(
                                offset: Offset(-4.5, dy),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 120),
                                  width: scrubbing ? 7.5 : 6.0,
                                  height: thumbH,
                                  decoration: BoxDecoration(
                                    color: scrubbing
                                        ? scheme.primaryContainer
                                        : scheme.onSurfaceVariant
                                            .withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            // 1-to-1 AOSP Launcher3 FastScrollThumbDrawable popup bubble
            if (showFastScroll)
              Positioned.fill(
                child: IgnorePointer(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: AnimatedBuilder(
                      animation: Listenable.merge(
                          [_thumbFraction, _scrubbing, _scrubLetter]),
                      builder: (context, _) {
                        final letter = _scrubLetter.value;
                        if (letter.isEmpty) return const SizedBox.shrink();
                        final scrubbing = _scrubbing.value;
                        final thumbTop = 14.0 + _thumbFraction.value * usable;
                        final dy = (thumbTop + thumbH / 2 - 34)
                            .clamp(8.0, constraints.maxHeight - 76.0);
                        return Transform.translate(
                          offset: Offset(-26, dy),
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 120),
                            opacity: scrubbing ? 1.0 : 0.0,
                            child: AnimatedScale(
                              duration: const Duration(milliseconds: 150),
                              curve: Curves.easeOutCubic,
                              alignment: Alignment.centerRight,
                              scale: scrubbing ? 1.0 : 0.70,
                              child: _Launcher3FastScrollPopup(letter: letter),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AppGridTile extends StatefulWidget {
  const _AppGridTile({
    super.key,
    required this.app,
    required this.scrubbing,
    required this.scrubLetter,
    this.selected = false,
    required this.onTap,
  });

  final DesktopAppEntry app;
  final ValueListenable<bool> scrubbing;
  final ValueListenable<String> scrubLetter;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_AppGridTile> createState() => _AppGridTileState();
}

class _AppGridTileState extends State<_AppGridTile> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (_pressed == next || !mounted) return;
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tileContent = Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 80),
        curve: Curves.easeOut,
        child: Material(
          color: widget.selected
              ? scheme.primaryContainer.withValues(alpha: 0.55)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(16),
            hoverColor: scheme.primary.withValues(alpha: 0.10),
            highlightColor: scheme.primary.withValues(alpha: 0.14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 52,
                    height: 52,
                    child: Center(
                      child: _DesktopAppIcon(app: widget.app, size: 46),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.app.name,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 11.5,
                      height: 1.18,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return AnimatedBuilder(
      animation: Listenable.merge([widget.scrubbing, widget.scrubLetter]),
      child: tileContent,
      builder: (context, child) {
        if (!widget.scrubbing.value) return child!;
        final highlighted = widget.app.sectionLetter == widget.scrubLetter.value;
        return AnimatedSlide(
          offset: highlighted ? const Offset(0, -0.10) : Offset.zero,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: AnimatedScale(
            scale: highlighted ? 1.12 : 1.0,
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            child: child,
          ),
        );
      },
    );
  }
}

class _DesktopAppIcon extends StatelessWidget {
  const _DesktopAppIcon({
    required this.app,
    required this.size,
  });

  final DesktopAppEntry app;
  final double size;

  Widget _fallback(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        Symbols.apps_rounded,
        size: size * 0.54,
        color: scheme.onSecondaryContainer,
        fill: 1.0,
        weight: 500,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final svgPicture = app.svgPicture;
    if (svgPicture != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: CustomPaint(
          size: Size.square(size),
          painter: _PictureIconPainter(svgPicture),
        ),
      );
    }
    final svgBytes = app.svgBytes;
    if (svgBytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SvgPicture.memory(
          svgBytes,
          width: size,
          height: size,
          fit: BoxFit.contain,
          placeholderBuilder: (_) => SizedBox.square(dimension: size),
        ),
      );
    }
    final path = app.iconPath;
    if (path == null || path.isEmpty) {
      return _fallback(context);
    }
    if (app.isSvgIcon) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SvgPicture.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.contain,
          placeholderBuilder: (_) => SizedBox.square(dimension: size),
        ),
      );
    }
    final decodePx = (size * 2.75).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.file(
        File(path),
        width: size,
        height: size,
        cacheWidth: decodePx,
        cacheHeight: decodePx,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        errorBuilder: (ctx, _, _) => _fallback(ctx),
      ),
    );
  }
}

class _PictureIconPainter extends CustomPainter {
  const _PictureIconPainter(this.info);

  final PictureInfo info;

  @override
  void paint(Canvas canvas, Size size) {
    if (info.size.isEmpty) {
      canvas.drawPicture(info.picture);
      return;
    }
    final fitted = applyBoxFit(BoxFit.contain, info.size, size);
    final dst = Alignment.center.inscribe(fitted.destination, Offset.zero & size);
    canvas.save();
    canvas.translate(dst.left, dst.top);
    canvas.scale(dst.width / info.size.width, dst.height / info.size.height);
    canvas.drawPicture(info.picture);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PictureIconPainter oldDelegate) =>
      oldDelegate.info != info;
}

class _EmptyAppsPlaceholder extends StatelessWidget {
  const _EmptyAppsPlaceholder({
    required this.category,
    required this.loading,
    this.emptyText,
  });

  final AppCategory category;
  final bool loading;
  final String? emptyText;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final text = emptyText ??
        (loading
            ? l10n.launcherLoading
            : (category == AppCategory.recent
                ? l10n.launcherEmptyRecent
                : l10n.launcherEmptyCategory));
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            category == AppCategory.recent
                ? Symbols.history_rounded
                : Symbols.apps_rounded,
            size: 32,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

/// Exact 1-to-1 Flutter Canvas port of AOSP Launcher3's
/// `com.android.launcher3.graphics.FastScrollThumbDrawable`:
/// a square of side `2*r` with three corners of radius `r` and the bottom-right
/// corner of radius `r/5`, rotated `-45°` around its center `(r, r)`.
class _Launcher3FastScrollPopup extends StatelessWidget {
  const _Launcher3FastScrollPopup({required this.letter});

  final String letter;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const double d = 68.0;
    return SizedBox(
      width: d + 12,
      height: d,
      child: CustomPaint(
        painter: _Launcher3FastScrollThumbPainter(
          fillColor: scheme.primaryContainer,
          shadowColor: Colors.black.withValues(alpha: 0.30),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: d,
            height: d,
            child: Center(
              child: Text(
                letter,
                style: TextStyle(
                  color: scheme.onPrimaryContainer,
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  height: 1.0,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Launcher3FastScrollThumbPainter extends CustomPainter {
  const _Launcher3FastScrollThumbPainter({
    required this.fillColor,
    required this.shadowColor,
  });

  final Color fillColor;
  final Color shadowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height * 0.5;
    final diameter = r * 2.0;
    final r2 = r / 5.0;

    final rrect = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, 0, diameter, diameter),
      topLeft: Radius.circular(r),
      topRight: Radius.circular(r),
      bottomRight: Radius.circular(r2),
      bottomLeft: Radius.circular(r),
    );

    canvas.save();
    canvas.translate(r, r);
    canvas.rotate(-math.pi / 4.0);
    canvas.translate(-r, -r);
    final path = Path()..addRRect(rrect);
    canvas.drawShadow(path, shadowColor, 8, false);
    canvas.drawPath(path, Paint()..color = fillColor);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _Launcher3FastScrollThumbPainter oldDelegate) =>
      oldDelegate.fillColor != fillColor ||
      oldDelegate.shadowColor != shadowColor;
}
