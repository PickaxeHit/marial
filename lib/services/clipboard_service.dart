import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'sqlite_clipboard_store.dart';

class ClipboardSnapshot {
  const ClipboardSnapshot({
    this.available = false,
    this.items = const [],
  });

  final bool available;
  final List<ClipboardEntry> items;
}

class ClipboardService {
  ClipboardService({
    MethodChannel? channel,
    SqliteClipboardStore? store,
  })  : _channel = channel ??
            const MethodChannel(
              'flutter_wayland/clipboard',
              JSONMethodCodec(),
            ),
        _store = store ?? SqliteClipboardStore();

  final MethodChannel _channel;
  final SqliteClipboardStore _store;
  final StreamController<ClipboardSnapshot> _controller =
      StreamController<ClipboardSnapshot>.broadcast();

  bool _started = false;
  bool _disposed = false;
  ClipboardSnapshot _current = const ClipboardSnapshot();

  Stream<ClipboardSnapshot> get snapshots => _controller.stream;
  ClipboardSnapshot get current => _current;

  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;

    _channel.setMethodCallHandler(_onHostCall);
    await _store.open();

    var available = false;
    try {
      available = await _channel.invokeMethod<bool>('isAvailable') ?? false;
    } catch (_) {
      available = false;
    }

    if (available) {
      try {
        final cur = await _channel.invokeMethod<dynamic>('getCurrent');
        if (cur is Map) {
          _ingestPayload(cur);
        }
      } catch (_) {}
    }

    _refreshAndEmit(available: available);
  }

  Future<dynamic> _onHostCall(MethodCall call) async {
    if (_disposed) return null;
    if (call.method == 'changed' && call.arguments is Map) {
      final args = call.arguments as Map;
      if (_ingestPayload(args)) {
        _refreshAndEmit(available: true);
      }
    }
    return null;
  }

  bool _ingestPayload(Map<dynamic, dynamic> payload) {
    final kind = payload['kind'] as String?;
    final mime = (payload['mime'] as String?) ?? 'text/plain;charset=utf-8';
    if (kind == 'text') {
      final text = payload['text'] as String?;
      if (text == null || text.isEmpty) return false;
      final richMime = payload['richMime'] as String?;
      final richText = payload['richText'] as String?;
      _store.upsertText(
        text,
        mime: mime,
        richMime: (richMime != null && richMime.isNotEmpty) ? richMime : null,
        richText: (richText != null && richText.isNotEmpty) ? richText : null,
      );
      return true;
    }
    if (kind == 'files') {
      final raw = payload['text'] as String?;
      if (raw == null || raw.isEmpty) return false;
      final uris = ClipboardEntry.parseUriList(raw);
      if (uris.isEmpty) return false;
      _store.upsertFiles(uris);
      return true;
    }
    if (kind == 'image') {
      final b64 = payload['dataBase64'] as String?;
      if (b64 == null || b64.isEmpty) return false;
      try {
        final bytes = Uint8List.fromList(base64Decode(b64));
        if (bytes.isEmpty) return false;
        _store.upsertImage(bytes, mime);
        return true;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  void _refreshAndEmit({bool? available}) {
    if (_disposed) return;
    final items = _store.listItems();
    _current = ClipboardSnapshot(
      available: available ?? _current.available,
      items: List<ClipboardEntry>.unmodifiable(items),
    );
    if (!_controller.isClosed) {
      _controller.add(_current);
    }
  }

  Future<bool> copyEntryToClipboard(int id) async {
    final entry = _current.items.where((e) => e.id == id).firstOrNull;
    if (entry == null) return false;

    bool ok = false;
    try {
      if (entry.kind == ClipboardEntryKind.text && entry.text != null) {
        ok = await _channel.invokeMethod<bool>('setText', {
              'text': entry.text!,
              if (entry.hasRichFormat) 'richMime': entry.extraMime!,
              if (entry.hasRichFormat) 'richText': entry.extraText!,
            }) ??
            false;
      } else if (entry.kind == ClipboardEntryKind.files) {
        final uris = entry.fileUris;
        if (uris.isNotEmpty) {
          final uriList = '${uris.join('\r\n')}\r\n';
          final gnomeCopied = 'copy\n${uris.join('\n')}';
          final plainText = entry.filePaths.join('\n');
          ok = await _channel.invokeMethod<bool>('setFiles', {
                'uriList': uriList,
                'gnomeCopiedFiles': gnomeCopied,
                'plainText': plainText,
              }) ??
              false;
        }
      } else if (entry.kind == ClipboardEntryKind.image &&
          entry.imageBytes != null) {
        ok = await _channel.invokeMethod<bool>('setImage', {
              'mime': entry.mime,
              'dataBase64': base64Encode(entry.imageBytes!),
            }) ??
            false;
      }
    } catch (_) {
      ok = false;
    }

    _store.touchItem(id);
    _refreshAndEmit();
    return ok;
  }

  Future<bool> setText(String text) async {
    if (text.isEmpty) return false;
    _store.upsertText(text);
    bool ok = false;
    try {
      ok = await _channel.invokeMethod<bool>('setText', {'text': text}) ?? false;
    } catch (_) {
      ok = false;
    }
    _refreshAndEmit();
    return ok;
  }

  void togglePin(int id) {
    final entry = _current.items.where((e) => e.id == id).firstOrNull;
    if (entry == null) return;
    _store.setPinned(id, !entry.pinned);
    _refreshAndEmit();
  }

  bool updateEntryText(int id, String newText) {
    final ok = _store.updateText(id, newText);
    if (ok) {
      _refreshAndEmit();
    }
    return ok;
  }

  void deleteEntry(int id) {
    _store.deleteItem(id);
    _refreshAndEmit();
  }

  void clearUnpinned() {
    _store.clearUnpinned();
    _refreshAndEmit();
  }

  Future<void> clearAll() async {
    _store.clearAll();
    try {
      await _channel.invokeMethod<bool>('clear');
    } catch (_) {}
    _refreshAndEmit();
  }

  void dispose() {
    _disposed = true;
    _channel.setMethodCallHandler(null);
    _store.close();
    unawaited(_controller.close());
  }
}
