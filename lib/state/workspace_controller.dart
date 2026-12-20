import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/host_window_service.dart';
import '../services/niri_ipc_service.dart';
import 'bar_mode_controller.dart';
import 'popover_controller.dart';

class WorkspaceController extends ChangeNotifier {
  WorkspaceController(
    this._ipc,
    HostWindowService windowService,
    BarModeController barModeController,
  ) : pagerPopover = PopoverController(
          appId: 'marial-pager',
          windowService: windowService,
          barModeController: barModeController,
          usePopup: true,
          keepWarm: false,
          layer: 'overlay',
          fullScreen: false,
          anchors: const ['top', 'left'],
          marginLeft: 12,
          marginRight: 0,
          gap: 8,
          initialHeight: pagerContentHeight,
        ) {
    pagerPopover.addListener(notifyListeners);
  }

  final NiriIpcService _ipc;
  final PopoverController pagerPopover;

  StreamSubscription<List<WorkspaceInfo>>? _wsSub;
  StreamSubscription<List<NiriWindowInfo>>? _winSub;

  List<WorkspaceInfo> _workspaces = const [];
  List<NiriWindowInfo> _windows = const [];
  String? _pagerOutput;

  static const int pagerContentHeight = 164;

  /// All workspaces across all outputs.
  List<WorkspaceInfo> get allWorkspaces => _workspaces;

  /// Currently focused output name from Niri workspace state, or `null`.
  String? get focusedOutput => _workspaces
      .where((w) => w.isFocused && w.output != null && w.output!.isNotEmpty)
      .map((w) => w.output!)
      .firstOrNull;

  /// Workspaces belonging to the given output, falling back to the focused
  /// output when [output] is null or empty.
  List<WorkspaceInfo> workspacesForOutput(String? output) {
    if (output != null && output.isNotEmpty) {
      final filtered = _workspaces.where((w) => w.output == output).toList();
      if (filtered.isNotEmpty) return filtered;
    }
    return workspaces;
  }

  /// Workspaces shown inside the currently open (or most recently opened)
  /// workspace pager popover.
  List<WorkspaceInfo> get pagerWorkspaces => workspacesForOutput(_pagerOutput);

  /// Workspaces belonging to the currently focused output (avoiding duplicate
  /// `idx` / multiple `isActive` pills when multiple monitors are attached).
  List<WorkspaceInfo> get workspaces {
    if (_workspaces.length <= 1) return _workspaces;
    final focusedOutput = _workspaces
        .where((w) => w.isFocused && w.output != null)
        .map((w) => w.output!)
        .firstOrNull;
    final targetOutput = focusedOutput ??
        _workspaces
            .where((w) => w.output != null)
            .map((w) => w.output!)
            .firstOrNull;
    if (targetOutput == null) return _workspaces;
    final filtered =
        _workspaces.where((w) => w.output == targetOutput).toList();
    return filtered.isNotEmpty ? filtered : _workspaces;
  }

  List<NiriWindowInfo> get windows => _windows;
  OutputLogicalSize get outputSize => _ipc.primaryOutputSize;
  bool get isLiveNiri => _ipc.isConnected;
  int? get pagerViewId => pagerPopover.viewId;
  bool get pagerVisible => pagerPopover.isVisible;
  bool get isPagerOpen => pagerPopover.isOpen;
  bool isPagerOpenOn(String? output) => pagerPopover.isOpenOn(output);

  List<NiriWindowInfo> windowsForWorkspace(int workspaceId) {
    return _windows.where((w) => w.workspaceId == workspaceId).toList();
  }

  double workspaceViewStartX(int workspaceId) =>
      _ipc.workspaceViewStartX(workspaceId);

  Future<void> start() async {
    _wsSub = _ipc.workspaces.listen((list) {
      _workspaces = list;
      notifyListeners();
      _syncOpenPagerSize();
    });
    _winSub = _ipc.windows.listen((list) {
      _windows = list;
      notifyListeners();
    });
    await _ipc.start();
  }

  int _computePagerWidth({String? output}) {
    final out = outputSize;
    // Matches the exact inner preview height inside pagerContentHeight=164
    // (164 - 20 shell padding - 12 card padding - 22 header = 110;
    // Material's border paints over the edge without insetting its child).
    const previewH = 110.0;
    final cardW = previewH * out.aspectRatio + 16.0;
    final count = workspacesForOutput(output ?? _pagerOutput).length.clamp(1, 5);
    final maxAllowed = (out.width - 24).round().clamp(180, 1120);
    return (count * cardW + (count - 1) * 10 + 20)
        .ceil()
        .clamp(180, maxAllowed);
  }

  Future<void> refreshForScreenResize() async {
    await _ipc.refreshOutputs();
    notifyListeners();
    await _syncOpenPagerSize();
  }

  Future<void> _syncOpenPagerSize() async {
    if (!pagerPopover.isOpen) return;
    await pagerPopover.updateContentSize(
      width: _computePagerWidth(),
      height: pagerContentHeight,
    );
  }

  Future<void> focus(WorkspaceInfo workspace) => _ipc.focusWorkspace(workspace);

  Future<void> stepWorkspace(int delta) => _ipc.stepWorkspace(delta);

  Future<void> moveWorkspaceToIndex(int workspaceId, int newIndex) async {
    final fromIdx = _workspaces.indexWhere((w) => w.id == workspaceId);
    final movedOutput = fromIdx >= 0 ? _workspaces[fromIdx].output : null;
    final targetSlot = _workspaces.indexWhere(
      (w) => w.idx == newIndex && (movedOutput == null || w.output == movedOutput),
    );
    if (fromIdx >= 0 && targetSlot >= 0 && fromIdx != targetSlot) {
      final updated = List<WorkspaceInfo>.from(_workspaces);
      final moved = updated.removeAt(fromIdx);
      updated.insert(targetSlot, moved);
      _workspaces = updated;
      notifyListeners();
    }
    await _ipc.moveWorkspaceToIndex(workspaceId, newIndex);
  }

  Future<void> focusWindow(int windowId) async {
    await _ipc.focusWindow(windowId);
    await closePager();
  }

  Future<void> moveWindowToWorkspace(int windowId, int workspaceId) =>
      _ipc.moveWindowToWorkspace(windowId, workspaceId);

  Future<void> togglePager({String? output, int parentView = 0}) async {
    final isSwitchingOutput =
        pagerPopover.isOpen && output != null && output != _pagerOutput;
    if (isSwitchingOutput) {
      await pagerPopover.close();
    }
    if (!pagerPopover.isOpen) {
      _pagerOutput = output;
      await _ipc.refreshOutputs();
    }
    await pagerPopover.toggle(
      width: _computePagerWidth(output: _pagerOutput),
      height: pagerContentHeight,
      output: _pagerOutput,
      parentView: parentView,
    );
  }

  Future<void> closePager() => pagerPopover.close();

  void handleViewClosed(int viewId) => pagerPopover.handleViewClosed(viewId);

  @override
  void dispose() {
    pagerPopover.removeListener(notifyListeners);
    pagerPopover.dispose();
    _wsSub?.cancel();
    _winSub?.cancel();
    super.dispose();
  }
}
