import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

enum CaptureMode { region, window, fullscreen }

class CapturedFrame {
  const CapturedFrame({
    required this.rgbaPath,
    required this.width,
    required this.height,
    required this.image,
  });

  final String rgbaPath;
  final int width;
  final int height;
  final ui.Image image;

  void dispose() {
    image.dispose();
    try {
      final f = File(rgbaPath);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }
}

class ToplevelInfo {
  const ToplevelInfo({
    required this.identifier,
    required this.appId,
    required this.title,
  });

  final String identifier;
  final String appId;
  final String title;

  String get displayTitle {
    if (title.trim().isNotEmpty) return title.trim();
    if (appId.trim().isNotEmpty) return appId.trim();
    return identifier;
  }
}

class ScreenWindowCandidate {
  const ScreenWindowCandidate({
    required this.niriId,
    required this.appId,
    required this.title,
    required this.fullRect,
    required this.visibleRect,
    required this.isFloating,
    required this.isFocused,
    required this.clippedLeft,
    required this.clippedRight,
    required this.clippedTop,
    required this.clippedBottom,
    this.toplevelIdentifier,
  });

  final int niriId;
  final String appId;
  final String title;
  final Rect fullRect;
  final Rect visibleRect;
  final bool isFloating;
  final bool isFocused;
  final bool clippedLeft;
  final bool clippedRight;
  final bool clippedTop;
  final bool clippedBottom;
  final String? toplevelIdentifier;

  bool get isPartiallyOffscreen =>
      clippedLeft || clippedRight || clippedTop || clippedBottom;

  String get displayTitle {
    if (title.trim().isNotEmpty) return title.trim();
    if (appId.trim().isNotEmpty) return appId.trim();
    return 'Window #$niriId';
  }
}

class LaunchArgs {
  const LaunchArgs({
    required this.initialMode,
    required this.outputName,
    required this.paintCursors,
    required this.immediate,
  });

  final CaptureMode initialMode;
  final String? outputName;
  final bool paintCursors;
  final bool immediate;

  static LaunchArgs parse(List<String> args) {
    CaptureMode mode = CaptureMode.region;
    String? output;
    bool cursor = false;
    bool immediate = false;
    for (final a in args) {
      if (a.startsWith('--mode=')) {
        final v = a.substring('--mode='.length).toLowerCase();
        if (v == 'fullscreen' || v == 'screen') {
          mode = CaptureMode.fullscreen;
        } else if (v == 'window' || v == 'toplevel') {
          mode = CaptureMode.window;
        } else {
          mode = CaptureMode.region;
        }
      } else if (a.startsWith('--output=')) {
        final v = a.substring('--output='.length);
        if (v.isNotEmpty) output = v;
      } else if (a == '--cursor') {
        cursor = true;
      } else if (a == '--immediate') {
        immediate = true;
      }
    }
    return LaunchArgs(
      initialMode: mode,
      outputName: output,
      paintCursors: cursor,
      immediate: immediate,
    );
  }
}

void main(List<String> args) {
  WidgetsFlutterBinding.ensureInitialized();
  final launch = LaunchArgs.parse(args);
  runApp(MarialScreenshotApp(launch: launch));
}

class MarialScreenshotApp extends StatelessWidget {
  const MarialScreenshotApp({super.key, required this.launch});

  final LaunchArgs launch;

  static ({Color seed, Brightness brightness}) _loadMarialThemeConfig() {
    Color seed = const Color(0xFF6750A4);
    Brightness brightness = Brightness.dark;
    final home = Platform.environment['HOME'] ?? '/tmp';
    try {
      final f = File('$home/.config/marial/appearance.json');
      if (f.existsSync()) {
        final raw = jsonDecode(f.readAsStringSync());
        if (raw is Map<String, dynamic>) {
          final src = raw['colorSource']?.toString();
          final val = src == 'fixed'
              ? raw['fixedSeedColorValue']
              : (raw['extractedSeedColorValue'] ?? raw['fixedSeedColorValue']);
          if (val is int) seed = Color(val);
        }
      }
    } catch (_) {}
    try {
      final f = File('$home/.config/marial/ime_palette.json');
      if (f.existsSync()) {
        final raw = jsonDecode(f.readAsStringSync());
        if (raw is Map<String, dynamic> && raw['dark'] is bool) {
          brightness =
              (raw['dark'] as bool) ? Brightness.dark : Brightness.light;
        }
      }
    } catch (_) {}
    return (seed: seed, brightness: brightness);
  }

  @override
  Widget build(BuildContext context) {
    final cfg = _loadMarialThemeConfig();
    final scheme = ColorScheme.fromSeed(
      seedColor: cfg.seed,
      brightness: cfg.brightness,
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Marial Screenshot',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        fontFamily: 'NotoSans',
        fontFamilyFallback: const ['NotoSansCJK'],
        splashFactory: InkSparkle.splashFactory,
        scaffoldBackgroundColor: Colors.transparent,
        canvasColor: Colors.transparent,
      ),
      home: ScreenshotOverlayPage(launch: launch),
    );
  }
}

enum _DragHandle {
  none,
  newRect,
  move,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  top,
  bottom,
  left,
  right,
}

class ScreenshotOverlayPage extends StatefulWidget {
  const ScreenshotOverlayPage({super.key, required this.launch});

  final LaunchArgs launch;

  @override
  State<ScreenshotOverlayPage> createState() => _ScreenshotOverlayPageState();
}

class _ScreenshotOverlayPageState extends State<ScreenshotOverlayPage> {
  static const MethodChannel _screencopy =
      MethodChannel('flutter_wayland/screencopy', JSONMethodCodec());
  static const MethodChannel _clipboard =
      MethodChannel('flutter_wayland/clipboard', JSONMethodCodec());
  static const MethodChannel _window =
      MethodChannel('flutter_wayland/window', JSONMethodCodec());

  final FocusNode _focusNode = FocusNode();

  late CaptureMode _mode;
  bool _paintCursors = false;
  CapturedFrame? _outputFrame;
  List<ToplevelInfo> _toplevels = const [];
  List<ScreenWindowCandidate> _visibleWindows = const [];
  int? _hoveredWindowId;
  int? _selectedWindowId;
  String? _selectedToplevelId;
  bool _busy = false;
  bool _dismissing = false;
  String? _error;

  /// Selection rectangle in logical screen coordinates.
  Rect? _selection;
  _DragHandle _activeHandle = _DragHandle.none;
  Offset? _dragStart;
  Rect? _dragStartRect;
  DateTime? _lastInsideTapAt;
  Offset? _lastInsideTapPos;
  Offset _toolbarManualOffset = Offset.zero;
  Offset? _frozenToolbarPos;
  final GlobalKey _toolbarKey = GlobalKey();
  Size _toolbarSize = const Size(540, 60);

  @override
  void initState() {
    super.initState();
    _mode = widget.launch.initialMode;
    _paintCursors = widget.launch.paintCursors;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
      _captureInitial();
    });
  }

  @override
  void dispose() {
    _outputFrame?.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<CapturedFrame> _decodeFrame(Map<dynamic, dynamic> res) async {
    final path = res['path'] as String;
    final width = (res['width'] as num).toInt();
    final height = (res['height'] as num).toInt();
    final bytes = await File(path).readAsBytes();
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      bytes,
      width,
      height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final img = await completer.future;
    return CapturedFrame(
      rgbaPath: path,
      width: width,
      height: height,
      image: img,
    );
  }

  String? _findNiriSocketPath() {
    final env = Platform.environment['NIRI_SOCKET'];
    if (env != null && env.isNotEmpty && File(env).existsSync()) {
      return env;
    }
    final runtimeDir = Platform.environment['XDG_RUNTIME_DIR'];
    if (runtimeDir == null || runtimeDir.isEmpty) return null;
    try {
      final dir = Directory(runtimeDir);
      final matches = dir
          .listSync(followLinks: false)
          .where((e) {
            final name = e.path.split('/').last;
            return name.startsWith('niri.') && name.endsWith('.sock');
          })
          .toList();
      if (matches.isEmpty) return null;
      matches.sort((a, b) =>
          b.statSync().modified.compareTo(a.statSync().modified));
      return matches.first.path;
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _queryNiriIpc(String sockPath, String requestJson) async {
    Socket? socket;
    try {
      socket = await Socket.connect(
        InternetAddress(sockPath, type: InternetAddressType.unix),
        0,
      ).timeout(const Duration(milliseconds: 500));
      socket.write('$requestJson\n');
      await socket.flush();
      final completer = Completer<String>();
      final buf = StringBuffer();
      late final StreamSubscription<List<int>> sub;
      sub = socket.listen(
        (chunk) {
          buf.write(utf8.decode(chunk, allowMalformed: true));
          final text = buf.toString();
          final nl = text.indexOf('\n');
          if (nl >= 0 && !completer.isCompleted) {
            completer.complete(text.substring(0, nl));
            unawaited(sub.cancel());
          }
        },
        onDone: () {
          if (!completer.isCompleted) completer.complete(buf.toString().trim());
        },
        onError: (_) {
          if (!completer.isCompleted) completer.complete('');
        },
      );
      final line =
          await completer.future.timeout(const Duration(milliseconds: 500));
      if (line.isEmpty) return null;
      final decoded = jsonDecode(line);
      if (decoded is Map && decoded['Ok'] != null) {
        return decoded['Ok'];
      }
    } catch (_) {
    } finally {
      socket?.destroy();
    }
    return null;
  }

  Future<List<ScreenWindowCandidate>> _fetchNiriVisibleWindows(
    Size screen,
    List<ToplevelInfo> toplevels,
  ) async {
    final sock = _findNiriSocketPath();
    if (sock == null) return const [];
    final replies = await Future.wait([
      _queryNiriIpc(sock, '"Workspaces"'),
      _queryNiriIpc(sock, '"FocusedOutput"'),
      _queryNiriIpc(sock, '"Windows"'),
    ]);
    final wsReply = replies[0];
    final outReply = replies[1];
    final winReply = replies[2];
    if (wsReply is! Map || winReply is! Map) return const [];
    final workspaces = wsReply['Workspaces'] as List<dynamic>? ?? const [];
    final windows = winReply['Windows'] as List<dynamic>? ?? const [];

    String? targetOutput = widget.launch.outputName;
    if (targetOutput == null && outReply is Map) {
      final fo = outReply['FocusedOutput'];
      if (fo is Map) {
        targetOutput = fo['name']?.toString();
      }
    }

    int? activeWsId;
    for (final ws in workspaces) {
      if (ws is! Map) continue;
      final isActive = ws['is_active'] == true;
      final isFocused = ws['is_focused'] == true;
      final out = ws['output']?.toString();
      if (targetOutput != null && out == targetOutput && isActive) {
        activeWsId = (ws['id'] as num?)?.toInt();
        break;
      }
      if (targetOutput == null && isFocused) {
        activeWsId = (ws['id'] as num?)?.toInt();
        break;
      }
    }
    if (activeWsId == null) return const [];

    final screenRect = Rect.fromLTWH(0, 0, screen.width, screen.height);
    final usedToplevelIds = <String>{};

    String? matchToplevel(String appId, String title) {
      for (final tl in toplevels) {
        if (usedToplevelIds.contains(tl.identifier)) continue;
        if (tl.appId == appId && tl.title == title) {
          usedToplevelIds.add(tl.identifier);
          return tl.identifier;
        }
      }
      for (final tl in toplevels) {
        if (usedToplevelIds.contains(tl.identifier)) continue;
        if (appId.isNotEmpty && tl.appId == appId) {
          usedToplevelIds.add(tl.identifier);
          return tl.identifier;
        }
      }
      for (final tl in toplevels) {
        if (usedToplevelIds.contains(tl.identifier)) continue;
        if (title.isNotEmpty && tl.title == title) {
          usedToplevelIds.add(tl.identifier);
          return tl.identifier;
        }
      }
      return null;
    }

    final candidates = <ScreenWindowCandidate>[];
    for (final raw in windows) {
      if (raw is! Map) continue;
      final wsId = (raw['workspace_id'] as num?)?.toInt();
      if (wsId != activeWsId) continue;
      final appId = raw['app_id']?.toString() ?? '';
      if (appId == 'marial-screenshot') continue;
      final layout = raw['layout'];
      if (layout is! Map) continue;
      final tilePos = layout['tile_pos_in_workspace_view'];
      final winSize = layout['window_size'];
      if (tilePos is! List || tilePos.length < 2) continue;
      if (winSize is! List || winSize.length < 2) continue;
      final winOffset = layout['window_offset_in_tile'];
      final ox = (winOffset is List && winOffset.length >= 2)
          ? (winOffset[0] as num).toDouble()
          : 0.0;
      final oy = (winOffset is List && winOffset.length >= 2)
          ? (winOffset[1] as num).toDouble()
          : 0.0;
      final tx = (tilePos[0] as num).toDouble();
      final ty = (tilePos[1] as num).toDouble();
      final w = (winSize[0] as num).toDouble();
      final h = (winSize[1] as num).toDouble();
      if (w < 8 || h < 8) continue;

      final fullRect = Rect.fromLTWH(tx + ox, ty + oy, w, h);
      final visibleRect = fullRect.intersect(screenRect);
      if (visibleRect.width < 8 || visibleRect.height < 8) continue;

      final title = raw['title']?.toString() ?? '';
      candidates.add(ScreenWindowCandidate(
        niriId: (raw['id'] as num).toInt(),
        appId: appId,
        title: title,
        fullRect: fullRect,
        visibleRect: visibleRect,
        isFloating: raw['is_floating'] == true,
        isFocused: raw['is_focused'] == true,
        clippedLeft: fullRect.left < -1.0,
        clippedRight: fullRect.right > screen.width + 1.0,
        clippedTop: fullRect.top < -1.0,
        clippedBottom: fullRect.bottom > screen.height + 1.0,
        toplevelIdentifier: matchToplevel(appId, title),
      ));
    }

    // Floating windows sit on top of tiled windows; focused on top within group.
    candidates.sort((a, b) {
      if (a.isFloating != b.isFloating) return a.isFloating ? -1 : 1;
      if (a.isFocused != b.isFocused) return a.isFocused ? -1 : 1;
      return a.visibleRect.left.compareTo(b.visibleRect.left);
    });
    return candidates;
  }

  Future<void> _captureInitial() async {
    try {
      final results = await Future.wait([
        _screencopy.invokeMethod<dynamic>('captureOutput', {
          if (widget.launch.outputName != null)
            'outputName': widget.launch.outputName,
          'paintCursors': _paintCursors,
        }),
        _screencopy.invokeMethod<dynamic>('listToplevels'),
      ]);

      final capMap = results[0] as Map<dynamic, dynamic>?;
      if (capMap == null) {
        setState(() => _error = '无法捕获屏幕画面');
        return;
      }

      final frame = await _decodeFrame(capMap);
      final rawTls = results[1] as List<dynamic>? ?? const [];
      final toplevels = <ToplevelInfo>[];
      for (final item in rawTls) {
        if (item is Map) {
          final id = item['identifier']?.toString() ?? '';
          final appId = item['appId']?.toString() ?? '';
          final title = item['title']?.toString() ?? '';
          if (id.isEmpty || appId == 'marial-screenshot') continue;
          toplevels.add(ToplevelInfo(
            identifier: id,
            appId: appId,
            title: title,
          ));
        }
      }

      if (!mounted) {
        frame.dispose();
        return;
      }

      final screen = MediaQuery.sizeOf(context);
      final visibleWins = await _fetchNiriVisibleWindows(screen, toplevels);
      if (!mounted) {
        frame.dispose();
        return;
      }

      _outputFrame?.dispose();
      setState(() {
        _outputFrame = frame;
        _toplevels = toplevels;
        _visibleWindows = visibleWins;
        if (visibleWins.isEmpty && toplevels.isNotEmpty) {
          _selectedToplevelId = toplevels.first.identifier;
        }
        _error = null;
      });

      if (widget.launch.immediate) {
        await _commitCapture(saveFile: true, copyClipboard: true);
        return;
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = '抓屏失败：$e');
      }
    }
  }

  ScreenWindowCandidate? _windowById(int? id) {
    if (id == null) return null;
    for (final w in _visibleWindows) {
      if (w.niriId == id) return w;
    }
    return null;
  }

  ScreenWindowCandidate? _hitTestWindow(Offset pos) {
    for (final w in _visibleWindows) {
      if (w.visibleRect.contains(pos)) return w;
    }
    return null;
  }

  Future<void> _setMode(CaptureMode next) async {
    if (_mode == next) return;
    setState(() {
      _mode = next;
      _error = null;
      if (next != CaptureMode.window) {
        _hoveredWindowId = null;
      }
    });
  }

  String _defaultScreenshotPath() {
    final home = Platform.environment['HOME'] ?? '/tmp';
    final now = DateTime.now();
    String p2(int n) => n.toString().padLeft(2, '0');
    final stamp =
        '${now.year}${p2(now.month)}${p2(now.day)}_${p2(now.hour)}${p2(now.minute)}${p2(now.second)}';
    return '$home/Pictures/Screenshots/Screenshot_$stamp.png';
  }

  Future<void> _notify(String title, String body) async {
    try {
      await Process.start('notify-send', ['-a', 'Marial Screenshot', title, body]);
    } catch (_) {}
  }

  Future<void> _commitCapture({
    required bool saveFile,
    required bool copyClipboard,
  }) async {
    if (_busy) return;
    final screen = MediaQuery.sizeOf(context);
    final selectedWin =
        _mode == CaptureMode.window ? _windowById(_selectedWindowId) : null;
    final fallbackToplevelId =
        (_mode == CaptureMode.window && _visibleWindows.isEmpty)
            ? _selectedToplevelId
            : null;

    if (_mode == CaptureMode.window &&
        selectedWin == null &&
        fallbackToplevelId == null) {
      return;
    }
    if (_mode != CaptureMode.window && _outputFrame == null) {
      return;
    }

    setState(() {
      _busy = true;
      _dismissing = true;
    });
    // Release input region & hide overlay immediately so the user gets
    // instant (< 1 frame) visual dismissal while capture / PNG save finishes.
    unawaited(_window.invokeMethod<dynamic>('setInputRegion', {
      'viewId': 0,
      'x': 0,
      'y': 0,
      'width': 0,
      'height': 0,
    }).catchError((_) {}));
    // Yield one frame so the transparent frame presents immediately.
    await Future<void>.delayed(const Duration(milliseconds: 16));

    String? tempPngPath;
    String? tempWindowRgbaPath;
    try {
      String rgbaPath;
      int srcW;
      int srcH;
      int cropX = 0;
      int cropY = 0;
      int cropW = 0;
      int cropH = 0;

      if (_mode == CaptureMode.window) {
        final tlId = selectedWin?.toplevelIdentifier ?? fallbackToplevelId;
        Map<dynamic, dynamic>? tlRes;
        if (tlId != null) {
          try {
            final res =
                await _screencopy.invokeMethod<dynamic>('captureToplevel', {
              'identifier': tlId,
              'paintCursors': _paintCursors,
            });
            if (res is Map) tlRes = res;
          } catch (_) {}
        }
        if (tlRes != null) {
          rgbaPath = tlRes['path'] as String;
          tempWindowRgbaPath = rgbaPath;
          srcW = (tlRes['width'] as num).toInt();
          srcH = (tlRes['height'] as num).toInt();
          cropW = srcW;
          cropH = srcH;
        } else if (selectedWin != null && _outputFrame != null) {
          final src = _outputFrame!;
          rgbaPath = src.rgbaPath;
          srcW = src.width;
          srcH = src.height;
          final scaleX = srcW / math.max(1.0, screen.width);
          final scaleY = srcH / math.max(1.0, screen.height);
          final r = selectedWin.visibleRect;
          cropX = (r.left * scaleX).round().clamp(0, srcW - 1);
          cropY = (r.top * scaleY).round().clamp(0, srcH - 1);
          cropW = (r.width * scaleX).round().clamp(1, srcW - cropX);
          cropH = (r.height * scaleY).round().clamp(1, srcH - cropY);
        } else {
          throw StateError('无法捕获所选窗口');
        }
      } else {
        final src = _outputFrame!;
        rgbaPath = src.rgbaPath;
        srcW = src.width;
        srcH = src.height;
        if (_mode == CaptureMode.region && _selection != null) {
          final scaleX = srcW / math.max(1.0, screen.width);
          final scaleY = srcH / math.max(1.0, screen.height);
          final norm = _normalizeRect(_selection!, screen);
          cropX = (norm.left * scaleX).round().clamp(0, srcW - 1);
          cropY = (norm.top * scaleY).round().clamp(0, srcH - 1);
          cropW = (norm.width * scaleX).round().clamp(1, srcW - cropX);
          cropH = (norm.height * scaleY).round().clamp(1, srcH - cropY);
        } else {
          cropW = srcW;
          cropH = srcH;
        }
      }

      final outPath = saveFile
          ? _defaultScreenshotPath()
          : '${Platform.environment['XDG_RUNTIME_DIR'] ?? '/tmp'}/marial-shot-${DateTime.now().microsecondsSinceEpoch}.png';
      if (!saveFile) tempPngPath = outPath;

      await _screencopy.invokeMethod<dynamic>('saveCropPng', {
        'rgbaPath': rgbaPath,
        'width': srcW,
        'height': srcH,
        'cropX': cropX,
        'cropY': cropY,
        'cropW': cropW,
        'cropH': cropH,
        'outputPath': outPath,
      });

      if (copyClipboard) {
        final pngBytes = await File(outPath).readAsBytes();
        await _clipboard.invokeMethod<dynamic>('setImage', {
          'mime': 'image/png',
          'dataBase64': base64Encode(pngBytes),
        });
        // Give Marial's ext-data-control clipboard manager time to ingest the offer.
        await Future<void>.delayed(const Duration(milliseconds: 280));
      }

      if (saveFile && copyClipboard) {
        unawaited(_notify('截图已保存并复制', outPath));
      } else if (saveFile) {
        unawaited(_notify('截图已保存', outPath));
      } else if (copyClipboard) {
        unawaited(_notify('截图已复制到剪贴板', '$cropW × $cropH'));
      }

      if (tempPngPath != null) {
        try {
          File(tempPngPath).deleteSync();
        } catch (_) {}
      }
      if (tempWindowRgbaPath != null) {
        try {
          File(tempWindowRgbaPath).deleteSync();
        } catch (_) {}
      }
      _exitClean();
    } catch (e) {
      if (tempPngPath != null) {
        try {
          File(tempPngPath).deleteSync();
        } catch (_) {}
      }
      if (tempWindowRgbaPath != null) {
        try {
          File(tempWindowRgbaPath).deleteSync();
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _dismissing = false;
          _error = '保存/复制失败：$e';
        });
      }
    }
  }

  void _exitClean() {
    if (!_dismissing && mounted) {
      setState(() => _dismissing = true);
    }
    _outputFrame?.dispose();
    _outputFrame = null;
    unawaited(SystemNavigator.pop());
  }

  Rect _normalizeRect(Rect r, Size bounds) {
    final l = math.min(r.left, r.right).clamp(0.0, bounds.width);
    final t = math.min(r.top, r.bottom).clamp(0.0, bounds.height);
    final ri = math.max(r.left, r.right).clamp(0.0, bounds.width);
    final b = math.max(r.top, r.bottom).clamp(0.0, bounds.height);
    return Rect.fromLTRB(l, t, ri, b);
  }

  _DragHandle _hitTestHandle(Offset pos, Rect? rect) {
    if (rect == null) return _DragHandle.newRect;
    const hit = 26.0; // 52x52 logical px touch-friendly handle zone
    if ((pos - rect.topLeft).distance <= hit) return _DragHandle.topLeft;
    if ((pos - rect.topRight).distance <= hit) return _DragHandle.topRight;
    if ((pos - rect.bottomLeft).distance <= hit) return _DragHandle.bottomLeft;
    if ((pos - rect.bottomRight).distance <= hit) {
      return _DragHandle.bottomRight;
    }
    if ((pos.dy - rect.top).abs() <= hit &&
        pos.dx >= rect.left &&
        pos.dx <= rect.right) {
      return _DragHandle.top;
    }
    if ((pos.dy - rect.bottom).abs() <= hit &&
        pos.dx >= rect.left &&
        pos.dx <= rect.right) {
      return _DragHandle.bottom;
    }
    if ((pos.dx - rect.left).abs() <= hit &&
        pos.dy >= rect.top &&
        pos.dy <= rect.bottom) {
      return _DragHandle.left;
    }
    if ((pos.dx - rect.right).abs() <= hit &&
        pos.dy >= rect.top &&
        pos.dy <= rect.bottom) {
      return _DragHandle.right;
    }
    if (rect.contains(pos)) return _DragHandle.move;
    return _DragHandle.newRect;
  }

  void _onTapUp(TapUpDetails d) {
    if (_mode != CaptureMode.region || _selection == null || _busy) return;
    final pos = d.localPosition;
    if (!_selection!.contains(pos)) {
      _lastInsideTapAt = null;
      _lastInsideTapPos = null;
      return;
    }
    final now = DateTime.now();
    if (_lastInsideTapAt != null &&
        _lastInsideTapPos != null &&
        now.difference(_lastInsideTapAt!) <= const Duration(milliseconds: 350) &&
        (pos - _lastInsideTapPos!).distance <= 28.0) {
      _lastInsideTapAt = null;
      _lastInsideTapPos = null;
      unawaited(_commitCapture(saveFile: true, copyClipboard: true));
      return;
    }
    _lastInsideTapAt = now;
    _lastInsideTapPos = pos;
  }

  void _onPanStart(DragStartDetails d) {
    if (_mode != CaptureMode.region || _outputFrame == null) return;
    _lastInsideTapAt = null;
    _lastInsideTapPos = null;
    final pos = d.localPosition;
    final handle = _hitTestHandle(pos, _selection);
    setState(() {
      _activeHandle = handle;
      _dragStart = pos;
      _dragStartRect = _selection;
      _toolbarManualOffset = Offset.zero;
      if (handle == _DragHandle.newRect) {
        _selection = Rect.fromPoints(pos, pos);
      }
    });
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_mode != CaptureMode.region || _dragStart == null) return;
    final bounds = MediaQuery.sizeOf(context);
    final pos = Offset(
      d.localPosition.dx.clamp(0.0, bounds.width),
      d.localPosition.dy.clamp(0.0, bounds.height),
    );
    final delta = pos - _dragStart!;
    final base = _dragStartRect;

    Rect next;
    switch (_activeHandle) {
      case _DragHandle.newRect:
        next = _normalizeRect(Rect.fromPoints(_dragStart!, pos), bounds);
      case _DragHandle.move:
        if (base == null) return;
        final dx = delta.dx.clamp(-base.left, bounds.width - base.right);
        final dy = delta.dy.clamp(-base.top, bounds.height - base.bottom);
        next = base.shift(Offset(dx, dy));
      case _DragHandle.topLeft:
        if (base == null) return;
        next = _normalizeRect(
            Rect.fromLTRB(pos.dx, pos.dy, base.right, base.bottom), bounds);
      case _DragHandle.topRight:
        if (base == null) return;
        next = _normalizeRect(
            Rect.fromLTRB(base.left, pos.dy, pos.dx, base.bottom), bounds);
      case _DragHandle.bottomLeft:
        if (base == null) return;
        next = _normalizeRect(
            Rect.fromLTRB(pos.dx, base.top, base.right, pos.dy), bounds);
      case _DragHandle.bottomRight:
        if (base == null) return;
        next = _normalizeRect(
            Rect.fromLTRB(base.left, base.top, pos.dx, pos.dy), bounds);
      case _DragHandle.top:
        if (base == null) return;
        next = _normalizeRect(
            Rect.fromLTRB(base.left, pos.dy, base.right, base.bottom), bounds);
      case _DragHandle.bottom:
        if (base == null) return;
        next = _normalizeRect(
            Rect.fromLTRB(base.left, base.top, base.right, pos.dy), bounds);
      case _DragHandle.left:
        if (base == null) return;
        next = _normalizeRect(
            Rect.fromLTRB(pos.dx, base.top, base.right, base.bottom), bounds);
      case _DragHandle.right:
        if (base == null) return;
        next = _normalizeRect(
            Rect.fromLTRB(base.left, base.top, pos.dx, base.bottom), bounds);
      case _DragHandle.none:
        return;
    }
    setState(() => _selection = next);
  }

  void _onPanEnd(DragEndDetails d) {
    if (_selection != null &&
        (_selection!.width < 8 || _selection!.height < 8)) {
      setState(() => _selection = null);
    }
    setState(() {
      _activeHandle = _DragHandle.none;
      _dragStart = null;
      _dragStartRect = null;
    });
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final ctrl = HardwareKeyboard.instance.isControlPressed;
    if (key == LogicalKeyboardKey.escape) {
      _exitClean();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        (ctrl && key == LogicalKeyboardKey.keyC)) {
      if (_canCommit) _commitCapture(saveFile: false, copyClipboard: true);
      return KeyEventResult.handled;
    }
    if (ctrl && key == LogicalKeyboardKey.keyS) {
      if (_canCommit) _commitCapture(saveFile: true, copyClipboard: false);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit1) {
      _setMode(CaptureMode.region);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit2) {
      _setMode(CaptureMode.window);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.digit3) {
      _setMode(CaptureMode.fullscreen);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  bool get _canCommit {
    if (_busy) return false;
    return switch (_mode) {
      CaptureMode.region => _outputFrame != null && _selection != null,
      CaptureMode.fullscreen => _outputFrame != null,
      CaptureMode.window => _visibleWindows.isNotEmpty
          ? _windowById(_selectedWindowId) != null
          : _selectedToplevelId != null,
    };
  }

  void _syncToolbarSize() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _toolbarKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize && box.size != _toolbarSize) {
        setState(() => _toolbarSize = box.size);
      }
    });
  }

  Offset _computeToolbarPosition(Size screen) {
    final barW = math.min(_toolbarSize.width, math.max(200.0, screen.width - 32));
    final barH = _toolbarSize.height;
    const margin = 16.0;
    const gap = 14.0;

    double left = ((screen.width - barW) / 2).clamp(margin, math.max(margin, screen.width - barW - margin));
    double top = screen.height - barH - 24.0;

    if (_mode == CaptureMode.region && _selection != null) {
      final sel = _selection!;
      final spaceBottom = screen.height - sel.bottom;
      final spaceTop = sel.top;
      final spaceRight = screen.width - sel.right;
      final spaceLeft = sel.left;

      if (spaceBottom >= barH + gap + margin) {
        // 1. Below selection
        top = sel.bottom + gap;
        left = (sel.center.dx - barW / 2)
            .clamp(margin, math.max(margin, screen.width - barW - margin));
      } else if (spaceTop >= barH + gap + margin) {
        // 2. Above selection
        top = sel.top - barH - gap;
        left = (sel.center.dx - barW / 2)
            .clamp(margin, math.max(margin, screen.width - barW - margin));
      } else if (spaceRight >= barW + gap + margin) {
        // 3. Right of tall/narrow selection
        left = sel.right + gap;
        top = (sel.bottom - barH)
            .clamp(margin, math.max(margin, screen.height - barH - margin));
      } else if (spaceLeft >= barW + gap + margin) {
        // 4. Left of tall/narrow selection
        left = sel.left - barW - gap;
        top = (sel.bottom - barH)
            .clamp(margin, math.max(margin, screen.height - barH - margin));
      } else {
        // 5. Nearly fullscreen: inset inside above bottom handles (44px clearance)
        left = ((screen.width - barW) / 2)
            .clamp(margin, math.max(margin, screen.width - barW - margin));
        top = (sel.bottom - barH - 44.0)
            .clamp(margin + 36.0, math.max(margin + 36.0, screen.height - barH - 44.0));
      }
    }

    final finalLeft = (left + _toolbarManualOffset.dx)
        .clamp(margin, math.max(margin, screen.width - barW - margin))
        .toDouble();
    final finalTop = (top + _toolbarManualOffset.dy)
        .clamp(margin, math.max(margin, screen.height - barH - margin))
        .toDouble();
    return Offset(finalLeft, finalTop);
  }

  bool get _hideToolbar {
    return _mode == CaptureMode.region && _activeHandle != _DragHandle.none;
  }

  @override
  Widget build(BuildContext context) {
    // Stay completely transparent before the initial desktop frame is captured
    // (or immediately upon dismissal so closing feels instantaneous).
    if (_dismissing || (_outputFrame == null && _error == null)) {
      return const ColoredBox(color: Colors.transparent);
    }

    final scheme = Theme.of(context).colorScheme;
    final screen = MediaQuery.sizeOf(context);
    final hideBar = _hideToolbar;
    final toolbarPos = hideBar
        ? (_frozenToolbarPos ?? _computeToolbarPosition(screen))
        : _computeToolbarPosition(screen);
    if (!hideBar) {
      _frozenToolbarPos = toolbarPos;
    }
    final toolbarRect = Rect.fromLTWH(
      toolbarPos.dx,
      toolbarPos.dy,
      math.min(_toolbarSize.width, math.max(200.0, screen.width - 32)),
      _toolbarSize.height,
    );

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Material(
        color: Colors.transparent,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_outputFrame != null)
              RawImage(
                image: _outputFrame!.image,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
              ),

            if (_mode == CaptureMode.region)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: _onTapUp,
                onPanStart: _onPanStart,
                onPanUpdate: _onPanUpdate,
                onPanEnd: _onPanEnd,
                child: CustomPaint(
                  painter: _RegionOverlayPainter(
                    selection: _selection,
                    accent: scheme.primary,
                    dragging: _activeHandle != _DragHandle.none,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),

            if (_mode == CaptureMode.fullscreen)
              IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: scheme.primary, width: 3),
                  ),
                ),
              ),

            if (_mode == CaptureMode.window)
              _buildWindowPreviewLayer(scheme, screen, toolbarRect),

            if (_mode == CaptureMode.region &&
                _selection == null &&
                _error == null)
              IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      '拖动框选截图区域 · Esc 取消',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),

            if (_mode == CaptureMode.region &&
                _selection != null &&
                _outputFrame != null)
              _buildSelectionSizeBadge(
                scheme,
                screen,
                hideBar ? null : toolbarRect,
              ),

            if (_error != null)
              Positioned(
                top: 24,
                left: 24,
                right: 24,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      _error!,
                      style: TextStyle(color: scheme.onErrorContainer),
                    ),
                  ),
                ),
              ),

            Builder(
              builder: (context) {
                _syncToolbarSize();
                return Positioned(
                  left: toolbarPos.dx,
                  top: toolbarPos.dy,
                  child: IgnorePointer(
                    ignoring: hideBar,
                    child: AnimatedOpacity(
                      duration: hideBar
                          ? const Duration(milliseconds: 60)
                          : const Duration(milliseconds: 120),
                      curve: Curves.easeOut,
                      opacity: hideBar ? 0.0 : 1.0,
                      child: GestureDetector(
                        onPanUpdate: (d) {
                          setState(() {
                            _toolbarManualOffset += d.delta;
                          });
                        },
                        child: KeyedSubtree(
                          key: _toolbarKey,
                          child: _buildFloatingToolbar(scheme),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionSizeBadge(
    ColorScheme scheme,
    Size screen,
    Rect? avoidRect,
  ) {
    final sel = _selection!;
    final scaleX = _outputFrame!.width / math.max(1.0, screen.width);
    final scaleY = _outputFrame!.height / math.max(1.0, screen.height);
    final pxW = (sel.width * scaleX).round();
    final pxH = (sel.height * scaleY).round();
    const badgeW = 108.0;
    const badgeH = 28.0;
    const gap = 10.0;

    final clampedLeft =
        sel.left.clamp(8.0, math.max(8.0, screen.width - badgeW - 8.0)).toDouble();
    final clampedTop =
        sel.top.clamp(12.0, math.max(12.0, screen.height - badgeH - 12.0)).toDouble();

    final candidates = <Rect>[
      if (sel.top >= badgeH + gap + 6)
        Rect.fromLTWH(clampedLeft, sel.top - badgeH - gap, badgeW, badgeH),
      if (screen.height - sel.bottom >= badgeH + gap + 6)
        Rect.fromLTWH(clampedLeft, sel.bottom + gap, badgeW, badgeH),
      if (screen.width - sel.right >= badgeW + gap + 8)
        Rect.fromLTWH(sel.right + gap + 4, clampedTop, badgeW, badgeH),
      if (sel.left >= badgeW + gap + 8)
        Rect.fromLTWH(sel.left - badgeW - gap - 4, clampedTop, badgeW, badgeH),
      if (avoidRect != null && avoidRect.top >= badgeH + gap + 6)
        Rect.fromLTWH(clampedLeft, avoidRect.top - badgeH - 8, badgeW, badgeH),
      Rect.fromLTWH(
        (sel.left + 22.0)
            .clamp(8.0, math.max(8.0, screen.width - badgeW - 8.0))
            .toDouble(),
        (sel.top + 22.0)
            .clamp(8.0, math.max(8.0, screen.height - badgeH - 8.0))
            .toDouble(),
        badgeW,
        badgeH,
      ),
    ];

    final paddedAvoid = avoidRect?.inflate(6.0);
    Rect chosen = candidates.first;
    if (paddedAvoid != null) {
      for (final c in candidates) {
        if (!c.overlaps(paddedAvoid)) {
          chosen = c;
          break;
        }
      }
    }

    return Positioned(
      left: chosen.left,
      top: chosen.top,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: scheme.inverseSurface.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$pxW × $pxH',
            style: TextStyle(
              color: scheme.onInverseSurface,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWindowPreviewLayer(
    ColorScheme scheme,
    Size screen,
    Rect toolbarRect,
  ) {
    // Direct Spectacle-style overlay on top of the frozen screen when Niri IPC
    // window geometry is available (zero extra captureToplevel calls).
    if (_visibleWindows.isNotEmpty) {
      final selected = _windowById(_selectedWindowId);
      final activeWin = selected ?? _windowById(_hoveredWindowId);
      final scaleX = (_outputFrame?.width ?? screen.width.round()) /
          math.max(1.0, screen.width);
      final scaleY = (_outputFrame?.height ?? screen.height.round()) /
          math.max(1.0, screen.height);

      Widget? infoBadge;
      if (activeWin != null) {
        final fullPxW = (activeWin.fullRect.width * scaleX).round();
        final fullPxH = (activeWin.fullRect.height * scaleY).round();
        final vr = activeWin.visibleRect;
        final badgeLeft = (vr.left + 12.0)
            .clamp(12.0, math.max(12.0, screen.width - 320.0))
            .toDouble();
        double badgeTop = (vr.top + 12.0)
            .clamp(12.0, math.max(12.0, screen.height - 52.0))
            .toDouble();
        final badgeProbe = Rect.fromLTWH(badgeLeft, badgeTop, 280, 38);
        if (badgeProbe.overlaps(toolbarRect.inflate(8))) {
          badgeTop = (toolbarRect.top - 48.0)
              .clamp(12.0, math.max(12.0, screen.height - 52.0))
              .toDouble();
        }
        infoBadge = Positioned(
          left: badgeLeft,
          top: badgeTop,
          child: IgnorePointer(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 340),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: scheme.inverseSurface.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      activeWin.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onInverseSurface,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$fullPxW × $fullPxH',
                    style: TextStyle(
                      color: scheme.onInverseSurface.withValues(alpha: 0.78),
                      fontSize: 11.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (activeWin.isPartiallyOffscreen &&
                      activeWin.toplevelIdentifier != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '完整窗口',
                        style: TextStyle(
                          color: scheme.onPrimary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      }

      return Stack(
        fit: StackFit.expand,
        children: [
          MouseRegion(
            cursor: activeWin != null
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            onHover: (e) {
              final hit = _hitTestWindow(e.localPosition);
              if (hit?.niriId != _hoveredWindowId) {
                setState(() => _hoveredWindowId = hit?.niriId);
              }
            },
            onExit: (_) {
              if (_hoveredWindowId != null) {
                setState(() => _hoveredWindowId = null);
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                if (_busy) return;
                final hit = _hitTestWindow(d.localPosition);
                if (hit == null) {
                  if (_selectedWindowId != null) {
                    setState(() => _selectedWindowId = null);
                  }
                  return;
                }
                if (_selectedWindowId == hit.niriId) {
                  // Second tap/click on the selected window copies immediately.
                  unawaited(
                    _commitCapture(saveFile: false, copyClipboard: true),
                  );
                } else {
                  setState(() => _selectedWindowId = hit.niriId);
                }
              },
              child: CustomPaint(
                painter: _WindowOverlayPainter(
                  activeWindow: activeWin,
                  selected: selected != null,
                  accent: scheme.primary,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          ?infoBadge,
          if (activeWin == null)
            IgnorePointer(
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    '点选屏幕上的窗口 · 再次点击快速复制 · Esc 取消',
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    }

    // Fallback for non-Niri compositors: pick from toplevel list without
    // eagerly capturing every window (captured once on confirm).
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.68),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460, maxHeight: 420),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(24),
          ),
          child: _toplevels.isEmpty
              ? Text(
                  '当前没有可捕获的窗口',
                  style: TextStyle(color: scheme.onSurface, fontSize: 15),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  itemCount: _toplevels.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final tl = _toplevels[index];
                    final selected = tl.identifier == _selectedToplevelId;
                    return Material(
                      color: selected
                          ? scheme.primaryContainer
                          : scheme.surfaceContainerHighest
                              .withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          if (selected) {
                            unawaited(_commitCapture(
                                saveFile: false, copyClipboard: true));
                          } else {
                            setState(() => _selectedToplevelId = tl.identifier);
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tl.displayTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: selected
                                      ? scheme.onPrimaryContainer
                                      : scheme.onSurface,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (tl.appId.isNotEmpty)
                                Text(
                                  tl.appId,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: (selected
                                            ? scheme.onPrimaryContainer
                                            : scheme.onSurfaceVariant)
                                        .withValues(alpha: 0.8),
                                    fontSize: 11.5,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildFloatingToolbar(ColorScheme scheme) {
    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.94),
      elevation: 10,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _modeChip(
                scheme: scheme,
                mode: CaptureMode.region,
                icon: Icons.crop_rounded,
                label: '选区',
              ),
              const SizedBox(width: 4),
              _modeChip(
                scheme: scheme,
                mode: CaptureMode.window,
                icon: Icons.web_asset_rounded,
                label: '窗口',
              ),
              const SizedBox(width: 4),
              _modeChip(
                scheme: scheme,
                mode: CaptureMode.fullscreen,
                icon: Icons.fullscreen_rounded,
                label: '全屏',
              ),
              Container(
                width: 1,
                height: 26,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: scheme.outlineVariant.withValues(alpha: 0.5),
              ),
              FilledButton.icon(
                onPressed: _canCommit
                    ? () => _commitCapture(saveFile: false, copyClipboard: true)
                    : null,
                icon: const Icon(Icons.content_copy_rounded, size: 18),
                label: const Text('复制'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: _canCommit
                    ? () => _commitCapture(saveFile: true, copyClipboard: false)
                    : null,
                icon: const Icon(Icons.save_alt_rounded, size: 18),
                label: const Text('保存'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: '保存并复制',
                onPressed: _canCommit
                    ? () => _commitCapture(saveFile: true, copyClipboard: true)
                    : null,
                icon: const Icon(Icons.done_all_rounded, size: 20),
                style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: '取消 (Esc)',
                onPressed: _exitClean,
                icon: const Icon(Icons.close_rounded, size: 20),
                style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeChip({
    required ColorScheme scheme,
    required CaptureMode mode,
    required IconData icon,
    required String label,
  }) {
    final active = _mode == mode;
    return Material(
      color: active ? scheme.secondaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _setMode(mode),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: active
                    ? scheme.onSecondaryContainer
                    : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: active
                      ? scheme.onSecondaryContainer
                      : scheme.onSurfaceVariant,
                  fontSize: 14,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WindowOverlayPainter extends CustomPainter {
  const _WindowOverlayPainter({
    required this.activeWindow,
    required this.selected,
    required this.accent,
  });

  final ScreenWindowCandidate? activeWindow;
  final bool selected;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    final dimPaint = Paint()..color = Colors.black.withValues(alpha: 0.45);
    final win = activeWindow;
    if (win == null) {
      canvas.drawRect(full, dimPaint);
      return;
    }

    final r = win.visibleRect;
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(full)
      ..addRect(r);
    canvas.drawPath(path, dimPaint);

    if (selected) {
      canvas.drawRect(
        r,
        Paint()..color = accent.withValues(alpha: 0.08),
      );
    }

    final solidPaint = Paint()
      ..color = selected ? accent : accent.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = selected ? 2.5 : 2.0;

    void drawEdge(Offset a, Offset b, bool clipped) {
      if (!clipped) {
        canvas.drawLine(a, b, solidPaint);
        return;
      }
      final dashPaint = Paint()
        ..color = accent.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0;
      final total = (b - a).distance;
      if (total <= 0) return;
      final dir = (b - a) / total;
      const dash = 8.0;
      const gap = 6.0;
      double d = 0;
      while (d < total) {
        final end = math.min(d + dash, total);
        canvas.drawLine(a + dir * d, a + dir * end, dashPaint);
        d += dash + gap;
      }
    }

    drawEdge(r.topLeft, r.topRight, win.clippedTop);
    drawEdge(r.bottomLeft, r.bottomRight, win.clippedBottom);
    drawEdge(r.topLeft, r.bottomLeft, win.clippedLeft);
    drawEdge(r.topRight, r.bottomRight, win.clippedRight);
  }

  @override
  bool shouldRepaint(covariant _WindowOverlayPainter old) =>
      old.activeWindow != activeWindow ||
      old.selected != selected ||
      old.accent != accent;
}

class _RegionOverlayPainter extends CustomPainter {
  const _RegionOverlayPainter({
    required this.selection,
    required this.accent,
    required this.dragging,
  });

  final Rect? selection;
  final Color accent;
  final bool dragging;

  @override
  void paint(Canvas canvas, Size size) {
    final scrimPaint = Paint()..color = Colors.black.withValues(alpha: 0.48);
    final full = Offset.zero & size;

    if (selection == null) {
      canvas.drawRect(full, scrimPaint);
      return;
    }

    final sel = selection!;
    final cutout = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(full)
      ..addRect(sel);
    canvas.drawPath(cutout, scrimPaint);

    // Border
    final borderPaint = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawRect(sel, borderPaint);

    // Subtle rule-of-thirds grid while dragging
    if (dragging && sel.width > 48 && sel.height > 48) {
      final gridPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.32)
        ..strokeWidth = 1.0;
      for (int i = 1; i <= 2; i++) {
        final gx = sel.left + sel.width * i / 3;
        final gy = sel.top + sel.height * i / 3;
        canvas.drawLine(Offset(gx, sel.top), Offset(gx, sel.bottom), gridPaint);
        canvas.drawLine(Offset(sel.left, gy), Offset(sel.right, gy), gridPaint);
      }
    }

    // Touch-friendly corner handles
    final fillPaint = Paint()..color = Colors.white;
    final strokePaint = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    for (final pt in [
      sel.topLeft,
      sel.topRight,
      sel.bottomLeft,
      sel.bottomRight,
    ]) {
      canvas.drawCircle(pt, 8.5, fillPaint);
      canvas.drawCircle(pt, 8.5, strokePaint);
    }

    // Mid-edge pill handles when rect is wide/tall enough
    if (sel.width > 80) {
      for (final y in [sel.top, sel.bottom]) {
        final pill = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(sel.center.dx, y), width: 28, height: 7),
          const Radius.circular(4),
        );
        canvas.drawRRect(pill, fillPaint);
        canvas.drawRRect(pill, strokePaint);
      }
    }
    if (sel.height > 80) {
      for (final x in [sel.left, sel.right]) {
        final pill = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, sel.center.dy), width: 7, height: 28),
          const Radius.circular(4),
        );
        canvas.drawRRect(pill, fillPaint);
        canvas.drawRRect(pill, strokePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RegionOverlayPainter oldDelegate) =>
      oldDelegate.selection != selection ||
      oldDelegate.accent != accent ||
      oldDelegate.dragging != dragging;
}
