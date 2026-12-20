import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../l10n/l10n.dart';
import 'dart:math' as math;

enum ShellWindowState {
  normal,
  maximized,
  fullscreen,
}

class OutputLogicalSize {
  const OutputLogicalSize(this.width, this.height);
  final double width;
  final double height;
  double get aspectRatio => height > 0 ? width / height : 16 / 10;
}

class WorkspaceInfo {
  const WorkspaceInfo({
    required this.id,
    required this.idx,
    this.name,
    this.output,
    required this.isFocused,
    required this.isActive,
    required this.isUrgent,
    required this.hasWindow,
    this.activeWindowId,
  });

  final int id;
  final int idx;
  final String? name;
  final String? output;
  final bool isFocused;
  final bool isActive;
  final bool isUrgent;
  final bool hasWindow;
  final int? activeWindowId;

  String get label => (name != null && name!.isNotEmpty) ? name! : '$idx';

  WorkspaceInfo copyWith({
    bool? isFocused,
    bool? isActive,
    bool? isUrgent,
    bool? hasWindow,
    int? activeWindowId,
  }) {
    return WorkspaceInfo(
      id: id,
      idx: idx,
      name: name,
      output: output,
      isFocused: isFocused ?? this.isFocused,
      isActive: isActive ?? this.isActive,
      isUrgent: isUrgent ?? this.isUrgent,
      hasWindow: hasWindow ?? this.hasWindow,
      activeWindowId: activeWindowId ?? this.activeWindowId,
    );
  }

  factory WorkspaceInfo.fromNiriJson(Map<String, dynamic> json) {
    final activeId = (json['active_window_id'] as num?)?.toInt();
    return WorkspaceInfo(
      id: (json['id'] as num).toInt(),
      idx: (json['idx'] as num).toInt(),
      name: json['name'] as String?,
      output: json['output'] as String?,
      isFocused: json['is_focused'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? false,
      isUrgent: json['is_urgent'] as bool? ?? false,
      hasWindow: activeId != null,
      activeWindowId: activeId,
    );
  }
}

class NiriWindowInfo {
  const NiriWindowInfo({
    required this.id,
    required this.title,
    required this.appId,
    required this.workspaceId,
    required this.isFocused,
    required this.isFloating,
    required this.isFullscreen,
    required this.col,
    required this.row,
    required this.tileWidth,
    required this.tileHeight,
    required this.windowWidth,
    required this.windowHeight,
    this.posX,
    this.posY,
  });

  final int id;
  final String title;
  final String appId;
  final int? workspaceId;
  final bool isFocused;
  final bool isFloating;
  final bool isFullscreen;
  final int col;
  final int row;
  final double tileWidth;
  final double tileHeight;
  final double windowWidth;
  final double windowHeight;
  final double? posX;
  final double? posY;

  String get shortLabel {
    if (appId.isNotEmpty) {
      final dot = appId.lastIndexOf('.');
      return dot >= 0 && dot + 1 < appId.length ? appId.substring(dot + 1) : appId;
    }
    return title.isNotEmpty ? title : MarialL10n.current.pagerWindowFallback;
  }

  NiriWindowInfo copyWith({
    int? workspaceId,
    bool? isFocused,
    int? col,
    int? row,
    double? tileWidth,
    double? tileHeight,
    double? windowWidth,
    double? windowHeight,
    double? posX,
    double? posY,
    bool clearPos = false,
  }) {
    return NiriWindowInfo(
      id: id,
      title: title,
      appId: appId,
      workspaceId: workspaceId ?? this.workspaceId,
      isFocused: isFocused ?? this.isFocused,
      isFloating: isFloating,
      isFullscreen: isFullscreen,
      col: col ?? this.col,
      row: row ?? this.row,
      tileWidth: tileWidth ?? this.tileWidth,
      tileHeight: tileHeight ?? this.tileHeight,
      windowWidth: windowWidth ?? this.windowWidth,
      windowHeight: windowHeight ?? this.windowHeight,
      posX: clearPos ? null : (posX ?? this.posX),
      posY: clearPos ? null : (posY ?? this.posY),
    );
  }

  factory NiriWindowInfo.fromNiriJson(Map<String, dynamic> json) {
    final layout = json['layout'] as Map<String, dynamic>?;
    final scrollPos = layout?['pos_in_scrolling_layout'] as List<dynamic>?;
    final tileSize = layout?['tile_size'] as List<dynamic>?;
    final winSize = layout?['window_size'] as List<dynamic>?;
    final tilePos = layout?['tile_pos_in_workspace_view'] as List<dynamic>?;
    return NiriWindowInfo(
      id: (json['id'] as num).toInt(),
      title: json['title'] as String? ?? '',
      appId: json['app_id'] as String? ?? '',
      workspaceId: (json['workspace_id'] as num?)?.toInt(),
      isFocused: json['is_focused'] as bool? ?? false,
      isFloating: json['is_floating'] as bool? ?? false,
      isFullscreen: json['is_fullscreen'] as bool? ?? false,
      col: scrollPos != null && scrollPos.length >= 2
          ? (scrollPos[0] as num).toInt()
          : 1,
      row: scrollPos != null && scrollPos.length >= 2
          ? (scrollPos[1] as num).toInt()
          : 1,
      tileWidth: tileSize != null && tileSize.length >= 2
          ? (tileSize[0] as num).toDouble()
          : 0,
      tileHeight: tileSize != null && tileSize.length >= 2
          ? (tileSize[1] as num).toDouble()
          : 0,
      windowWidth: winSize != null && winSize.length >= 2
          ? (winSize[0] as num).toDouble()
          : 0,
      windowHeight: winSize != null && winSize.length >= 2
          ? (winSize[1] as num).toDouble()
          : 0,
      posX: tilePos != null && tilePos.length >= 2
          ? (tilePos[0] as num).toDouble()
          : null,
      posY: tilePos != null && tilePos.length >= 2
          ? (tilePos[1] as num).toDouble()
          : null,
    );
  }
}

class NiriIpcService {
  NiriIpcService({String? socketPath})
      : _socketPath = socketPath ?? Platform.environment['NIRI_SOCKET'];

  final String? _socketPath;
  final StreamController<List<WorkspaceInfo>> _workspacesController =
      StreamController<List<WorkspaceInfo>>.broadcast();
  final StreamController<List<NiriWindowInfo>> _windowsController =
      StreamController<List<NiriWindowInfo>>.broadcast();
  final StreamController<ShellWindowState> _windowStateController =
      StreamController<ShellWindowState>.broadcast();
  final StreamController<Map<String, ShellWindowState>>
      _windowStatesByOutputController =
      StreamController<Map<String, ShellWindowState>>.broadcast();

  Socket? _eventSocket;
  StreamSubscription<String>? _lineSub;
  Timer? _reconnectTimer;
  bool _disposed = false;
  bool _connected = false;
  bool _overviewOpen = false;

  List<WorkspaceInfo> _workspaces = const [];
  final Map<int, NiriWindowInfo> _windows = {};
  final Map<String, OutputLogicalSize> _outputs = {};
  final Map<String, String> _outputTransforms = {};
  final Map<int, double> _workspaceViewStartX = {};
  ShellWindowState _windowState = ShellWindowState.normal;
  Map<String, ShellWindowState> _windowStatesByOutput = const {};
  int? _pendingWorkspaceIndex;
  DateTime _pendingWorkspaceAt = DateTime.fromMillisecondsSinceEpoch(0);

  Stream<List<WorkspaceInfo>> get workspaces => _workspacesController.stream;
  Stream<List<NiriWindowInfo>> get windows => _windowsController.stream;
  Stream<ShellWindowState> get windowState => _windowStateController.stream;
  Stream<Map<String, ShellWindowState>> get windowStatesByOutput =>
      _windowStatesByOutputController.stream;

  List<WorkspaceInfo> get currentWorkspaces => _workspaces;
  List<NiriWindowInfo> get currentWindows => _windows.values.toList();
  ShellWindowState get currentWindowState => _windowState;
  ShellWindowState windowStateForOutput(String? output) {
    if (output != null && output.isNotEmpty) {
      final st = _windowStatesByOutput[output];
      if (st != null) return st;
    }
    return _windowState;
  }
  bool get isConnected => _connected;

  String? get primaryOutputName => _outputs.keys.firstOrNull;
  String get primaryOutputTransform =>
      _outputTransforms.values.firstOrNull ?? 'Normal';

  OutputLogicalSize get primaryOutputSize =>
      _outputs.values.firstOrNull ?? const OutputLogicalSize(1920, 1200);

  double workspaceViewStartX(int workspaceId) =>
      _workspaceViewStartX[workspaceId] ?? 0.0;

  Future<void> start() async {
    if (_socketPath == null || _socketPath.isEmpty) {
      _connected = false;
      return;
    }
    await _refreshOutputs();
    await _connectEventStream();
  }

  void _notifyWorkspaces() {
    if (!_workspacesController.isClosed) {
      _workspacesController.add(_workspaces);
    }
  }

  void _notifyWindows() {
    if (!_windowsController.isClosed) {
      _windowsController.add(_windows.values.toList());
    }
  }

  Future<void> refreshOutputs() => _refreshOutputs();

  Future<void> _refreshOutputs() async {
    if (_socketPath == null || _socketPath.isEmpty) return;
    Socket? req;
    try {
      final address = InternetAddress(_socketPath, type: InternetAddressType.unix);
      req = await Socket.connect(address, 0);
      req.write('"Outputs"\n');
      await req.flush();
      final line = await utf8.decoder
          .bind(req)
          .transform(const LineSplitter())
          .first
          .timeout(const Duration(seconds: 1));
      final decoded = jsonDecode(line);
      if (decoded is Map<String, dynamic>) {
        final ok = decoded['Ok'];
        final outputsMap = ok is Map<String, dynamic> ? ok['Outputs'] : null;
        if (outputsMap is Map<String, dynamic>) {
          _outputs.clear();
          _outputTransforms.clear();
          outputsMap.forEach((name, value) {
            if (value is Map<String, dynamic>) {
              final logical = value['logical'] as Map<String, dynamic>?;
              if (logical != null) {
                final w = (logical['width'] as num?)?.toDouble();
                final h = (logical['height'] as num?)?.toDouble();
                final transform = logical['transform'] as String?;
                if (w != null && h != null && w > 0 && h > 0) {
                  _outputs[name] = OutputLogicalSize(w, h);
                }
                if (transform != null && transform.isNotEmpty) {
                  _outputTransforms[name] = transform;
                }
              }
            }
          });
        }
      }
    } catch (_) {
      // Best-effort outputs lookup.
    } finally {
      req?.destroy();
    }
  }

  Future<void> _connectEventStream() async {
    if (_disposed || _socketPath == null) return;
    try {
      final address = InternetAddress(_socketPath, type: InternetAddressType.unix);
      final socket = await Socket.connect(address, 0);
      _eventSocket = socket;
      _connected = true;

      socket.write('"EventStream"\n');
      await socket.flush();

      _lineSub = utf8.decoder
          .bind(socket)
          .transform(const LineSplitter())
          .listen(
            _handleEventLine,
            onError: (_) => _scheduleReconnect(),
            onDone: _scheduleReconnect,
            cancelOnError: true,
          );
    } catch (_) {
      _connected = false;
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    _connected = false;
    _lineSub?.cancel();
    _lineSub = null;
    _eventSocket?.destroy();
    _eventSocket = null;
    if (_disposed) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 2), () async {
      await _refreshOutputs();
      await _connectEventStream();
    });
  }

  void _handleEventLine(String line) {
    if (line.isEmpty) return;
    try {
      final decoded = jsonDecode(line);
      if (decoded is! Map<String, dynamic>) return;

      if (decoded.containsKey('ConfigLoaded')) {
        _refreshOutputs().then((_) => _recomputeWindowState());
        return;
      }

      final overview = decoded['OverviewOpenedOrClosed'];
      if (overview is Map<String, dynamic>) {
        _overviewOpen = overview['is_open'] as bool? ?? false;
        _recomputeWindowState();
        return;
      }

      final changed = decoded['WorkspacesChanged'];
      if (changed is Map<String, dynamic>) {
        final rawList = changed['workspaces'];
        if (rawList is List) {
          _workspaces = rawList
              .whereType<Map<String, dynamic>>()
              .map(WorkspaceInfo.fromNiriJson)
              .toList()
            ..sort((a, b) {
              final o = (a.output ?? '').compareTo(b.output ?? '');
              return o != 0 ? o : a.idx.compareTo(b.idx);
            });
          _notifyWorkspaces();
          _recomputeWindowState();
        }
        return;
      }

      final activated = decoded['WorkspaceActivated'];
      if (activated is Map<String, dynamic>) {
        final targetId = (activated['id'] as num?)?.toInt();
        final focused = activated['focused'] as bool? ?? true;
        if (targetId != null && _workspaces.isNotEmpty) {
          final target = _workspaces.where((w) => w.id == targetId).firstOrNull;
          final targetOutput = target?.output;
          _workspaces = _workspaces.map((w) {
            final isTarget = w.id == targetId;
            final sameOutput = targetOutput == null || w.output == targetOutput;
            return w.copyWith(
              isFocused: focused ? isTarget : w.isFocused,
              isActive: sameOutput ? isTarget : w.isActive,
            );
          }).toList();
          _notifyWorkspaces();
          _recomputeWindowState();
        }
        return;
      }

      final windowsChanged = decoded['WindowsChanged'];
      if (windowsChanged is Map<String, dynamic>) {
        final rawList = windowsChanged['windows'];
        if (rawList is List) {
          _windows.clear();
          for (final item in rawList.whereType<Map<String, dynamic>>()) {
            final win = NiriWindowInfo.fromNiriJson(item);
            _windows[win.id] = win;
          }
          _notifyWindows();
          _recomputeWindowState();
        }
        return;
      }

      final winOpenedOrChanged = decoded['WindowOpenedOrChanged'];
      if (winOpenedOrChanged is Map<String, dynamic>) {
        final winJson = winOpenedOrChanged['window'];
        if (winJson is Map<String, dynamic>) {
          final win = NiriWindowInfo.fromNiriJson(winJson);
          _windows[win.id] = win;
          _notifyWindows();
          _recomputeWindowState();
        }
        return;
      }

      final winClosed = decoded['WindowClosed'];
      if (winClosed is Map<String, dynamic>) {
        final id = (winClosed['id'] as num?)?.toInt();
        if (id != null) {
          _windows.remove(id);
          _notifyWindows();
          _recomputeWindowState();
        }
        return;
      }

      final winFocus = decoded['WindowFocusChanged'];
      if (winFocus is Map<String, dynamic>) {
        final focusedId = (winFocus['id'] as num?)?.toInt();
        _windows.updateAll(
          (id, win) => win.copyWith(isFocused: id == focusedId),
        );
        _notifyWindows();
        _recomputeWindowState();
        return;
      }

      final layoutsChanged = decoded['WindowLayoutsChanged'];
      if (layoutsChanged is Map<String, dynamic>) {
        final changes = layoutsChanged['changes'];
        if (changes is List) {
          for (final entry in changes) {
            if (entry is List && entry.length >= 2) {
              final id = (entry[0] as num?)?.toInt();
              final layout = entry[1] as Map<String, dynamic>?;
              if (id != null && layout != null && _windows.containsKey(id)) {
                final scrollPos = layout['pos_in_scrolling_layout'] as List<dynamic>?;
                final tileSize = layout['tile_size'] as List<dynamic>?;
                final winSize = layout['window_size'] as List<dynamic>?;
                final tilePos = layout['tile_pos_in_workspace_view'] as List<dynamic>?;
                final hasTilePos = tilePos != null && tilePos.length >= 2;
                _windows[id] = _windows[id]!.copyWith(
                  col: scrollPos != null && scrollPos.length >= 2
                      ? (scrollPos[0] as num).toInt()
                      : null,
                  row: scrollPos != null && scrollPos.length >= 2
                      ? (scrollPos[1] as num).toInt()
                      : null,
                  tileWidth: tileSize != null && tileSize.length >= 2
                      ? (tileSize[0] as num).toDouble()
                      : null,
                  tileHeight: tileSize != null && tileSize.length >= 2
                      ? (tileSize[1] as num).toDouble()
                      : null,
                  windowWidth: winSize != null && winSize.length >= 2
                      ? (winSize[0] as num).toDouble()
                      : null,
                  windowHeight: winSize != null && winSize.length >= 2
                      ? (winSize[1] as num).toDouble()
                      : null,
                  posX: hasTilePos ? (tilePos[0] as num).toDouble() : null,
                  posY: hasTilePos ? (tilePos[1] as num).toDouble() : null,
                  clearPos: layout.containsKey('tile_pos_in_workspace_view') &&
                      !hasTilePos,
                );
              }
            }
          }
          _notifyWindows();
          _recomputeWindowState();
        }
      }
    } catch (_) {
      // Ignore malformed or unrelated IPC frames.
    }
  }

  ShellWindowState _computeWorkspaceWindowState(
    WorkspaceInfo activeWs,
    OutputLogicalSize? output,
  ) {
    var next = ShellWindowState.normal;
    final wsWindows = _windows.values
        .where((w) => w.workspaceId == activeWs.id)
        .toList();

    // Only consider windows that are currently focused or visible inside
    // the active viewport (Niri workspaces scroll horizontally off-screen).
    final visibleWindows = wsWindows.where((w) {
      if (w.isFocused) return true;
      if (output == null || w.posX == null) return false;
      final wWidth = w.tileWidth > 0 ? w.tileWidth : w.windowWidth;
      return w.posX! < output.width - 2 && (w.posX! + wWidth) > 2;
    }).toList();

    for (final win in visibleWindows) {
      if (win.isFullscreen) {
        return ShellWindowState.fullscreen;
      }
      if (output != null) {
        final fullW = win.windowWidth >= output.width - 4 ||
            win.tileWidth >= output.width - 4;
        final fullH = win.windowHeight >= output.height - 4 ||
            win.tileHeight >= output.height - 4;
        if (fullW && fullH) {
          return ShellWindowState.fullscreen;
        }
      }
    }

    if (output != null) {
      for (final win in visibleWindows) {
        if (!win.isFloating &&
            (win.tileWidth >= output.width - 48 ||
                win.windowWidth >= output.width - 48)) {
          next = ShellWindowState.maximized;
          break;
        }
      }
    }
    return next;
  }

  void _recomputeWindowState() {
    var next = ShellWindowState.normal;
    final perOutput = <String, ShellWindowState>{};

    if (!_overviewOpen) {
      for (final ws in _workspaces) {
        if (!ws.isActive && !ws.isFocused) continue;
        final outName = ws.output;
        if (outName == null || outName.isEmpty) continue;
        final output = _outputs[outName];
        perOutput[outName] = _computeWorkspaceWindowState(ws, output);
      }

      final activeWs = _workspaces.where((w) => w.isFocused).firstOrNull ??
          _workspaces.where((w) => w.isActive).firstOrNull;
      if (activeWs != null) {
        final output = activeWs.output != null
            ? _outputs[activeWs.output]
            : _outputs.values.firstOrNull;
        next = _computeWorkspaceWindowState(activeWs, output);
      }
    } else {
      for (final outName in _outputs.keys) {
        perOutput[outName] = ShellWindowState.normal;
      }
    }

    var mapChanged = perOutput.length != _windowStatesByOutput.length;
    if (!mapChanged) {
      for (final e in perOutput.entries) {
        if (_windowStatesByOutput[e.key] != e.value) {
          mapChanged = true;
          break;
        }
      }
    }
    if (mapChanged) {
      _windowStatesByOutput = Map<String, ShellWindowState>.unmodifiable(perOutput);
      if (!_windowStatesByOutputController.isClosed) {
        _windowStatesByOutputController.add(_windowStatesByOutput);
      }
    }

    if (next != _windowState) {
      _windowState = next;
      if (!_windowStateController.isClosed) {
        _windowStateController.add(next);
      }
    }
    _updateWorkspaceCameras();
  }

  void _updateWorkspaceCameras() {
    const niriGap = 16.0;
    for (final ws in _workspaces) {
      final outW = (ws.output != null ? _outputs[ws.output]?.width : null) ??
          primaryOutputSize.width;
      final tiled = _windows.values
          .where((w) => w.workspaceId == ws.id && !w.isFloating)
          .toList();
      if (tiled.isEmpty) {
        _workspaceViewStartX[ws.id] = 0.0;
        continue;
      }

      final byCol = <int, List<NiriWindowInfo>>{};
      for (final w in tiled) {
        byCol.putIfAbsent(w.col, () => []).add(w);
      }
      final sortedCols = byCol.keys.toList()..sort();

      final colWidths = <int, double>{};
      for (final colKey in sortedCols) {
        final colWins = byCol[colKey]!;
        colWidths[colKey] = colWins.fold<double>(
          0,
          (prev, w) => math.max(prev, w.tileWidth > 0 ? w.tileWidth : outW * 0.5),
        );
      }
      final firstFull = colWidths[sortedCols.first]! >= outW - 4;
      final lastFull = colWidths[sortedCols.last]! >= outW - 4;

      final colStart = <int, double>{};
      var x = firstFull ? 0.0 : niriGap;
      for (var i = 0; i < sortedCols.length; i++) {
        final colKey = sortedCols[i];
        colStart[colKey] = x;
        x += colWidths[colKey]! + niriGap;
      }
      final totalW = math.max(0.0, lastFull ? x - niriGap : x);
      final maxScroll = math.max(0.0, totalW - outW);

      // Primary: exact viewport coordinates from Niri PR #4711
      // (tile_pos_in_workspace_view is non-null for visible tiled windows).
      final visibleAnchored = tiled.where((w) => w.posX != null).toList();
      if (visibleAnchored.isNotEmpty) {
        final anchor = visibleAnchored.where((w) => w.isFocused).firstOrNull ??
            visibleAnchored.first;
        final exactViewX = (colStart[anchor.col] ?? 0.0) - anchor.posX!;
        _workspaceViewStartX[ws.id] = exactViewX.clamp(0.0, maxScroll);
        continue;
      }

      // Simple fallback for older Niri builds without PR #4711.
      final activeWin = tiled.where((w) => w.isFocused).firstOrNull ??
          (ws.activeWindowId != null
              ? tiled.where((w) => w.id == ws.activeWindowId).firstOrNull
              : null);
      if (activeWin != null) {
        _workspaceViewStartX[ws.id] =
            (colStart[activeWin.col] ?? 0.0).clamp(0.0, maxScroll);
      }
    }
  }

  Future<void> _sendAction(Map<String, dynamic> action) async {
    if (_socketPath == null || _socketPath.isEmpty || !_connected) return;
    Socket? req;
    try {
      final address = InternetAddress(_socketPath, type: InternetAddressType.unix);
      req = await Socket.connect(address, 0);
      req.write('${jsonEncode({'Action': action})}\n');
      await req.flush();
      await req.first.timeout(const Duration(milliseconds: 500));
    } catch (_) {
      // EventStream remains authoritative.
    } finally {
      req?.destroy();
    }
  }

  Future<void> focusWorkspace(WorkspaceInfo workspace) async {
    if (!_connected) return;
    await _sendAction({
      'FocusWorkspace': {
        'reference': {'Id': workspace.id},
      },
    });
  }

  Future<void> stepWorkspace(int delta) async {
    if (_workspaces.isEmpty || delta == 0) return;
    final now = DateTime.now();
    final currentIndex = _workspaces.indexWhere((w) => w.isFocused || w.isActive);
    final usePending = _pendingWorkspaceIndex != null &&
        now.difference(_pendingWorkspaceAt).inMilliseconds < 250;
    final base = usePending
        ? _pendingWorkspaceIndex!.clamp(0, _workspaces.length - 1)
        : (currentIndex >= 0 ? currentIndex : 0);
    final nextIndex = (base + delta).clamp(0, _workspaces.length - 1);
    if (nextIndex == base) return;
    _pendingWorkspaceIndex = nextIndex;
    _pendingWorkspaceAt = now;
    await focusWorkspace(_workspaces[nextIndex]);
  }

  Future<void> moveWorkspaceToIndex(int workspaceId, int newIndex) async {
    if (!_connected) return;
    await _sendAction({
      'MoveWorkspaceToIndex': {
        'index': newIndex,
        'reference': {'Id': workspaceId},
      },
    });
  }

  Future<void> focusWindow(int windowId) async {
    if (!_connected) return;
    await _sendAction({
      'FocusWindow': {'id': windowId},
    });
  }

  Future<void> moveWindowToWorkspace(int windowId, int workspaceId) async {
    if (!_connected) return;
    await _sendAction({
      'MoveWindowToWorkspace': {
        'window_id': windowId,
        'reference': {'Id': workspaceId},
        'focus': false,
      },
    });
  }

  Future<void> setOutputTransform(String outputName, String transform) async {
    if (_socketPath == null || _socketPath.isEmpty || !_connected) return;
    Socket? req;
    try {
      final address = InternetAddress(_socketPath, type: InternetAddressType.unix);
      req = await Socket.connect(address, 0);
      req.write(
        '${jsonEncode({
          'Output': {
            'output': outputName,
            'action': {
              'Transform': {'transform': transform},
            },
          },
        })}\n',
      );
      await req.flush();
      await req.first.timeout(const Duration(milliseconds: 500));
      _outputTransforms[outputName] = transform;
    } catch (_) {
      // Ignore if compositor rejects transform.
    } finally {
      req?.destroy();
    }
  }

  Future<void> powerOffMonitors() => _sendAction({'PowerOffMonitors': const {}});

  Future<void> powerOnMonitors() => _sendAction({'PowerOnMonitors': const {}});

  Future<void> quit({bool skipConfirmation = true}) => _sendAction({
        'Quit': {'skip_confirmation': skipConfirmation},
      });

  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _lineSub?.cancel();
    _eventSocket?.destroy();
    _workspacesController.close();
    _windowsController.close();
    _windowStateController.close();
    _windowStatesByOutputController.close();
  }
}
