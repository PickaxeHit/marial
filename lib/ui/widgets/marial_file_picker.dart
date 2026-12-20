import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:dbus/dbus.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/dbus_hub.dart';
import 'smooth_scroll_builder.dart';

/// Opens a file or directory using the system default application (`xdg-open`).
Future<bool> openWithXdgOpen(String pathOrUri) async {
  try {
    final res = await Process.run('xdg-open', [pathOrUri])
        .timeout(const Duration(seconds: 3));
    return res.exitCode == 0;
  } catch (_) {
    return false;
  }
}

/// Calls `org.freedesktop.portal.FileChooser.OpenFile` on the session bus so
/// the system's native external file picker (e.g. KDE/GTK portal) is used.
///
/// Returns:
/// - `(true, path)` if the user selected a file
/// - `(true, null)` if the portal opened and the user cancelled
/// - `(false, null)` if the portal is unavailable or errored (caller may fall back)
Future<(bool handled, String? path)> _pickViaXdgPortal({
  required String title,
  String? filterLabel,
  Set<String>? allowedExtensions,
}) async {
  StreamSubscription<DBusSignal>? sub;
  try {
    final bus = MarialDbusHub.session;
    // Force D-Bus Hello() handshake & verify portal is reachable so
    // `bus.uniqueName` is guaranteed populated before building Request path.
    await bus
        .getNameOwner('org.freedesktop.portal.Desktop')
        .timeout(const Duration(seconds: 2));
    final token =
        'marial_${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(1 << 20)}';
    final senderSanitized =
        bus.uniqueName.replaceFirst(':', '').replaceAll('.', '_');
    if (senderSanitized.isEmpty) return (false, null);
    final expectedPath =
        '/org/freedesktop/portal/desktop/request/$senderSanitized/$token';

    final completer = Completer<(bool, String?)>();
    sub = DBusSignalStream(
      bus,
      sender: 'org.freedesktop.portal.Desktop',
      interface: 'org.freedesktop.portal.Request',
      name: 'Response',
      path: DBusObjectPath(expectedPath),
    ).listen((sig) {
      if (completer.isCompleted) return;
      if (sig.values.isEmpty || sig.values[0] is! DBusUint32) {
        completer.complete((true, null));
        return;
      }
      final code = (sig.values[0] as DBusUint32).value;
      if (code != 0) {
        completer.complete((true, null));
        return;
      }
      String? pickedPath;
      if (sig.values.length >= 2 && sig.values[1] is DBusDict) {
        final urisVal =
            (sig.values[1] as DBusDict).children[const DBusString('uris')];
        final unwrapped = urisVal is DBusVariant ? urisVal.value : urisVal;
        if (unwrapped is DBusArray && unwrapped.children.isNotEmpty) {
          final first = unwrapped.children.first;
          if (first is DBusString) {
            final uriStr = first.value;
            if (uriStr.startsWith('file://')) {
              pickedPath = Uri.parse(uriStr).toFilePath();
            } else {
              pickedPath = uriStr;
            }
          }
        }
      }
      completer.complete((true, pickedPath));
    });

    final options = <String, DBusValue>{
      'handle_token': DBusString(token),
      'modal': const DBusBoolean(true),
      'multiple': const DBusBoolean(false),
    };
    if (allowedExtensions != null && allowedExtensions.isNotEmpty) {
      final patterns = <DBusValue>[
        for (final ext in allowedExtensions)
          DBusStruct([const DBusUint32(0), DBusString('*.$ext')]),
      ];
      final label = filterLabel ??
          (allowedExtensions.containsAll(const {'png', 'jpg', 'jpeg'})
              ? '图片文件'
              : '支持的文件');
      final filterStruct = DBusStruct([
        DBusString(label),
        DBusArray(DBusSignature('(us)'), patterns),
      ]);
      final allFilesStruct = DBusStruct([
        const DBusString('所有文件'),
        DBusArray(DBusSignature('(us)'), [
          DBusStruct([const DBusUint32(0), const DBusString('*')]),
        ]),
      ]);
      options['filters'] = DBusArray(
        DBusSignature('(sa(us))'),
        [filterStruct, allFilesStruct],
      );
      options['current_filter'] = filterStruct;
    }

    final portal = DBusRemoteObject(
      bus,
      name: 'org.freedesktop.portal.Desktop',
      path: DBusObjectPath('/org/freedesktop/portal/desktop'),
    );
    await portal
        .callMethod(
          'org.freedesktop.portal.FileChooser',
          'OpenFile',
          [
            const DBusString(''),
            DBusString(title),
            DBusDict.stringVariant(options),
          ],
        )
        .timeout(const Duration(seconds: 3));

    return await completer.future.timeout(
      const Duration(minutes: 5),
      onTimeout: () => (true, null),
    );
  } catch (_) {
    return (false, null);
  } finally {
    await sub?.cancel();
  }
}

/// Picks a file via the system `org.freedesktop.portal.FileChooser` first,
/// falling back to the built-in Material 3 file picker dialog only if no
/// desktop file-chooser portal is available.
Future<String?> showMarialFilePicker(
  BuildContext context, {
  String? title,
  String? initialDirectory,
  Set<String>? allowedExtensions,
  bool imagePreview = false,
  String? cancelLabel,
  String? confirmLabel,
}) async {
  final effectiveTitle = title ?? '选择文件';
  final (handled, portalPath) = await _pickViaXdgPortal(
    title: effectiveTitle,
    allowedExtensions: allowedExtensions,
  );
  if (handled) return portalPath;
  if (!context.mounted) return null;
  return showDialog<String>(
    context: context,
    builder: (ctx) => _MarialFilePickerDialog(
      title: effectiveTitle,
      initialDirectory: initialDirectory,
      allowedExtensions: allowedExtensions,
      imagePreview: imagePreview,
      cancelLabel: cancelLabel ?? '取消',
      confirmLabel: confirmLabel ?? '选择',
    ),
  );
}

const Set<String> kMarialImageExtensions = {
  'png',
  'jpg',
  'jpeg',
  'webp',
  'gif',
  'bmp',
  'svg',
};

class _QuickPlace {
  const _QuickPlace(this.label, this.path, this.icon);

  final String label;
  final String path;
  final IconData icon;
}

class _MarialFilePickerDialog extends StatefulWidget {
  const _MarialFilePickerDialog({
    required this.title,
    this.initialDirectory,
    this.allowedExtensions,
    required this.imagePreview,
    required this.cancelLabel,
    required this.confirmLabel,
  });

  final String title;
  final String? initialDirectory;
  final Set<String>? allowedExtensions;
  final bool imagePreview;
  final String cancelLabel;
  final String confirmLabel;

  @override
  State<_MarialFilePickerDialog> createState() =>
      _MarialFilePickerDialogState();
}

class _MarialFilePickerDialogState extends State<_MarialFilePickerDialog> {
  late String _currentDir;
  late List<_QuickPlace> _places;
  List<FileSystemEntity> _entries = const [];
  String? _selectedPath;
  bool _loading = true;
  bool _gridMode = false;
  bool _showHidden = false;
  String? _error;

  static String get _homeDir => Platform.environment['HOME'] ?? '/';

  @override
  void initState() {
    super.initState();
    _gridMode = widget.imagePreview;
    final candidates = <_QuickPlace>[
      _QuickPlace('主目录', _homeDir, Icons.home_rounded),
      _QuickPlace('图片', '$_homeDir/Pictures', Icons.photo_library_rounded),
      _QuickPlace('下载', '$_homeDir/Downloads', Icons.download_rounded),
      _QuickPlace('桌面', '$_homeDir/Desktop', Icons.desktop_windows_rounded),
      _QuickPlace(
        '壁纸',
        '$_homeDir/.local/share/wallpapers',
        Icons.wallpaper_rounded,
      ),
      const _QuickPlace(
        '系统壁纸',
        '/usr/share/wallpapers',
        Icons.collections_rounded,
      ),
    ];
    _places = [
      for (final p in candidates)
        if (Directory(p.path).existsSync()) p,
    ];
    if (_places.isEmpty) {
      _places = [const _QuickPlace('/', '/', Icons.folder_rounded)];
    }

    final start = widget.initialDirectory;
    if (start != null && start.isNotEmpty && Directory(start).existsSync()) {
      _currentDir = start;
    } else if (widget.imagePreview &&
        Directory('$_homeDir/Pictures').existsSync()) {
      _currentDir = '$_homeDir/Pictures';
    } else {
      _currentDir = _places.first.path;
    }
    unawaited(_loadDir(_currentDir));
  }

  String _extOf(String path) {
    final name = _baseName(path);
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  String _baseName(String path) {
    var trimmed = path;
    while (trimmed.length > 1 && trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    final idx = trimmed.lastIndexOf('/');
    return idx >= 0 ? trimmed.substring(idx + 1) : trimmed;
  }

  bool _isImage(String path) => kMarialImageExtensions.contains(_extOf(path));

  bool _matchesFilter(String path) {
    final allowed = widget.allowedExtensions;
    if (allowed == null || allowed.isEmpty) return true;
    return allowed.contains(_extOf(path));
  }

  Future<void> _loadDir(String dirPath) async {
    setState(() {
      _loading = true;
      _error = null;
      _currentDir = dirPath;
      _selectedPath = null;
    });
    try {
      final dir = Directory(dirPath);
      final raw = await dir.list(followLinks: true).toList();
      final dirs = <FileSystemEntity>[];
      final files = <FileSystemEntity>[];
      for (final entity in raw) {
        final name = _baseName(entity.path);
        if (!_showHidden && name.startsWith('.')) continue;
        final stat = await entity.stat();
        if (stat.type == FileSystemEntityType.directory) {
          dirs.add(entity);
        } else if (stat.type == FileSystemEntityType.file &&
            _matchesFilter(entity.path)) {
          files.add(entity);
        }
      }
      int cmp(FileSystemEntity a, FileSystemEntity b) =>
          _baseName(a.path).toLowerCase().compareTo(
                _baseName(b.path).toLowerCase(),
              );
      dirs.sort(cmp);
      files.sort(cmp);
      if (!mounted || _currentDir != dirPath) return;
      setState(() {
        _entries = [...dirs, ...files];
        _loading = false;
      });
    } catch (e) {
      if (!mounted || _currentDir != dirPath) return;
      setState(() {
        _entries = const [];
        _error = '$e';
        _loading = false;
      });
    }
  }

  void _goUp() {
    if (_currentDir == '/') return;
    final parent = Directory(_currentDir).parent.path;
    if (parent != _currentDir) {
      unawaited(_loadDir(parent));
    }
  }

  Widget _buildPreview(FileSystemEntity entity, bool isDir, ColorScheme scheme) {
    if (isDir) {
      return Icon(Icons.folder_rounded, color: scheme.primary, size: 32);
    }
    if (widget.imagePreview && _isImage(entity.path)) {
      if (_extOf(entity.path) == 'svg') {
        return SvgPicture.file(
          File(entity.path),
          fit: BoxFit.cover,
        );
      }
      return Image.file(
        File(entity.path),
        fit: BoxFit.cover,
        cacheWidth: 240,
        filterQuality: FilterQuality.low,
        errorBuilder: (_, _, _) => Icon(
          Icons.broken_image_outlined,
          color: scheme.onSurfaceVariant,
          size: 24,
        ),
      );
    }
    return Icon(
      _isImage(entity.path)
          ? Icons.image_rounded
          : Icons.insert_drive_file_rounded,
      color: scheme.onSurfaceVariant,
      size: 24,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final screen = MediaQuery.sizeOf(context);
    final dialogW = (screen.width * 0.84).clamp(320.0, 720.0);
    final dialogH = (screen.height * 0.78).clamp(380.0, 560.0);

    final displayPath = _currentDir.startsWith(_homeDir)
        ? '~${_currentDir.substring(_homeDir.length)}'
        : _currentDir;

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      backgroundColor: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: SizedBox(
        width: dialogW,
        height: dialogH,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      setState(() => _showHidden = !_showHidden);
                      unawaited(_loadDir(_currentDir));
                    },
                    icon: Icon(
                      _showHidden
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: _showHidden
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    onPressed: () => setState(() => _gridMode = !_gridMode),
                    icon: Icon(
                      _gridMode
                          ? Icons.view_list_rounded
                          : Icons.grid_view_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Quick place chips
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _places.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final place = _places[i];
                    final active = _currentDir == place.path;
                    return FilterChip(
                      selected: active,
                      showCheckmark: false,
                      avatar: Icon(
                        place.icon,
                        size: 16,
                        color: active
                            ? scheme.onSecondaryContainer
                            : scheme.onSurfaceVariant,
                      ),
                      label: Text(place.label),
                      onSelected: (_) => unawaited(_loadDir(place.path)),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              // Current directory bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _currentDir == '/' ? null : _goUp,
                      icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        displayPath.isEmpty ? '/' : displayPath,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // Content area
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLowest,
                    ),
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : _error != null
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Text(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: scheme.error),
                                  ),
                                ),
                              )
                            : _entries.isEmpty
                                ? Center(
                                    child: Icon(
                                      Icons.folder_open_rounded,
                                      size: 40,
                                      color: scheme.onSurfaceVariant
                                          .withValues(alpha: 0.45),
                                    ),
                                  )
                                : _gridMode
                                    ? _buildGrid(scheme)
                                    : _buildList(scheme),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(widget.cancelLabel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _selectedPath == null
                        ? null
                        : () => Navigator.of(context).pop(_selectedPath),
                    child: Text(widget.confirmLabel),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGrid(ColorScheme scheme) {
    return SmoothScrollBuilder(
      key: const ValueKey<String>('file_picker_grid_scroll'),
      builder: (context, scrollController) => GridView.builder(
        controller: scrollController,
        padding: const EdgeInsets.all(10),
        itemCount: _entries.length,
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 124,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 0.92,
        ),
      itemBuilder: (context, i) {
        final entity = _entries[i];
        final isDir = entity is Directory;
        final selected = _selectedPath == entity.path;
        final name = _baseName(entity.path);
        return Material(
          color: selected
              ? scheme.primaryContainer
              : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              if (isDir) {
                unawaited(_loadDir(entity.path));
              } else {
                setState(() => _selectedPath = entity.path);
              }
            },
            onDoubleTap: isDir
                ? null
                : () => Navigator.of(context).pop(entity.path),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? scheme.primary : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(12),
                      ),
                      child: ColoredBox(
                        color: scheme.surfaceContainerHighest
                            .withValues(alpha: 0.45),
                        child: Center(
                          child: SizedBox.expand(
                            child: Center(
                              child: isDir
                                  ? _buildPreview(entity, true, scheme)
                                  : PositionedOrFillPreview(
                                      child: _buildPreview(
                                        entity,
                                        false,
                                        scheme,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 5,
                    ),
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: selected
                            ? scheme.onPrimaryContainer
                            : scheme.onSurface,
                        fontSize: 11.5,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      ),
    );
  }

  Widget _buildList(ColorScheme scheme) {
    return SmoothScrollBuilder(
      key: const ValueKey<String>('file_picker_list_scroll'),
      builder: (context, scrollController) => ListView.separated(
        controller: scrollController,
        padding: const EdgeInsets.all(6),
        itemCount: _entries.length,
        separatorBuilder: (_, _) => const SizedBox(height: 2),
      itemBuilder: (context, i) {
        final entity = _entries[i];
        final isDir = entity is Directory;
        final selected = _selectedPath == entity.path;
        final name = _baseName(entity.path);
        return Material(
          color: selected ? scheme.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            dense: true,
            leading: SizedBox(
              width: 36,
              height: 36,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _buildPreview(entity, isDir, scheme),
              ),
            ),
            title: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
                fontWeight: isDir || selected
                    ? FontWeight.w500
                    : FontWeight.w400,
              ),
            ),
            trailing: isDir
                ? Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  )
                : (selected
                    ? Icon(Icons.check_rounded, size: 18, color: scheme.primary)
                    : null),
            onTap: () {
              if (isDir) {
                unawaited(_loadDir(entity.path));
              } else {
                setState(() => _selectedPath = entity.path);
              }
            },
          ),
        );
      },
      ),
    );
  }
}

class PositionedOrFillPreview extends StatelessWidget {
  const PositionedOrFillPreview({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(child: child);
  }
}
