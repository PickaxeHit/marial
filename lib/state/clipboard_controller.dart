import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/clipboard_service.dart';
import '../services/host_window_service.dart';
import '../services/sqlite_clipboard_store.dart';
import 'bar_mode_controller.dart';
import 'popover_controller.dart';

class ClipboardController extends ChangeNotifier {
  ClipboardController(
    this._service,
    HostWindowService windowService,
    BarModeController barModeController,
  ) : popover = PopoverController(
          appId: 'marial-clipboard',
          windowService: windowService,
          barModeController: barModeController,
          usePopup: true,
          layer: 'overlay',
          fullScreen: false,
          keepWarm: false,
          anchors: const ['top', 'right'],
          marginLeft: 0,
          marginRight: 12,
          gap: 8,
          animDuration: const Duration(milliseconds: 160),
          initialWidth: panelWidth,
          initialHeight: minPanelHeight,
        ) {
    popover.addListener(_onPopoverChanged);
  }

  static const int panelWidth = 380;
  static const int panelHeight = 520;
  static const int minPanelHeight = 196;

  final ClipboardService _service;
  final PopoverController popover;
  StreamSubscription<ClipboardSnapshot>? _sub;

  ClipboardSnapshot _snapshot = const ClipboardSnapshot();
  bool _pinnedOnly = false;
  String _searchQuery = '';
  bool _disposed = false;

  int? get viewId => popover.viewId;
  bool get isOpen => popover.isOpen;
  bool get isMounted => popover.isMounted;
  bool get available => _snapshot.available;
  bool get pinnedOnly => _pinnedOnly;
  String get searchQuery => _searchQuery;
  List<ClipboardEntry> get items => _snapshot.items;

  void Function(bool active)? onTextInputFocusChanged;

  List<ClipboardEntry> get filteredItems {
    final q = _searchQuery.trim().toLowerCase();
    return _snapshot.items.where((entry) {
      if (_pinnedOnly && !entry.pinned) return false;
      if (q.isEmpty) return true;
      if (entry.kind == ClipboardEntryKind.text) {
        final textMatch = (entry.text ?? '').toLowerCase().contains(q);
        final tagMatch =
            (entry.richFormatTag ?? '').toLowerCase().contains(q);
        return textMatch || tagMatch;
      }
      if (entry.kind == ClipboardEntryKind.files) {
        return entry.filePaths.any((p) => p.toLowerCase().contains(q)) ||
            entry.mime.toLowerCase().contains(q) ||
            'file'.contains(q);
      }
      return entry.mime.toLowerCase().contains(q) || 'image'.contains(q);
    }).toList(growable: false);
  }

  Future<void> start() async {
    _sub = _service.snapshots.listen((snap) {
      if (_disposed) return;
      _snapshot = snap;
      notifyListeners();
    });
    await _service.start();
    if (_disposed) return;
    _snapshot = _service.current;
    notifyListeners();
  }

  void _onPopoverChanged() {
    if (!popover.isOpen) {
      onTextInputFocusChanged?.call(false);
    }
    notifyListeners();
  }

  void updateAnchorRight(int marginRight) {
    popover.updateMargins(marginRight: marginRight);
  }

  void setPinnedOnly(bool pinnedOnly) {
    if (_pinnedOnly == pinnedOnly) return;
    _pinnedOnly = pinnedOnly;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  void setTextInputFocused(bool focused) {
    onTextInputFocusChanged?.call(focused);
  }

  bool isOpenOn(String? output) => popover.isOpenOn(output);

  int estimateInitialHeight() {
    final chromeH = 120 + (available ? 0 : 40);
    final list = filteredItems;
    final maxListH = panelHeight - chromeH;
    int listH;
    if (list.isEmpty) {
      listH = 88;
    } else {
      listH = 4;
      for (var i = 0; i < list.length; i++) {
        if (i > 0) listH += 8;
        final entry = list[i];
        if (entry.kind == ClipboardEntryKind.image) {
          listH += 164;
        } else if (entry.kind == ClipboardEntryKind.files) {
          final count = entry.filePaths.length;
          listH += count <= 1 ? 76 : (count == 2 ? 96 : 114);
        } else {
          final len = (entry.text ?? '').trim().length;
          listH += len <= 36 ? 64 : (len <= 80 ? 82 : 100);
        }
        if (listH >= maxListH) {
          listH = maxListH;
          break;
        }
      }
    }
    return (chromeH + listH).clamp(minPanelHeight, panelHeight);
  }

  Future<void> togglePanel({String? output, int parentView = 0}) async {
    if (popover.isOpen && output != null && !popover.isOpenOn(output)) {
      await popover.close();
    }
    final opening = !popover.isOpen;
    if (!opening) {
      onTextInputFocusChanged?.call(false);
    } else if (_searchQuery.isNotEmpty) {
      _searchQuery = '';
      notifyListeners();
    }
    final initialHeight = opening ? estimateInitialHeight() : panelHeight;
    await popover.toggle(
      width: panelWidth,
      height: initialHeight,
      output: output,
      parentView: parentView,
    );
  }

  Future<void> closePanel() async {
    onTextInputFocusChanged?.call(false);
    await popover.close();
  }

  void handleViewClosed(int closedViewId) {
    onTextInputFocusChanged?.call(false);
    popover.handleViewClosed(closedViewId);
  }

  Future<bool> selectAndCopy(ClipboardEntry entry) async {
    final ok = await _service.copyEntryToClipboard(entry.id);
    await closePanel();
    return ok;
  }

  void togglePin(int id) {
    _service.togglePin(id);
  }

  bool updateEntryText(int id, String newText) =>
      _service.updateEntryText(id, newText);

  void deleteEntry(int id) {
    _service.deleteEntry(id);
  }

  void clearUnpinned() {
    _service.clearUnpinned();
  }

  Future<void> clearAll() async {
    await _service.clearAll();
  }

  @override
  void dispose() {
    _disposed = true;
    onTextInputFocusChanged?.call(false);
    _sub?.cancel();
    popover.removeListener(_onPopoverChanged);
    popover.dispose();
    super.dispose();
  }
}
