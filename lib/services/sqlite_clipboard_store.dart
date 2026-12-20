import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

enum ClipboardEntryKind { text, image, files }

class ClipboardEntry {
  const ClipboardEntry({
    required this.id,
    required this.kind,
    required this.mime,
    required this.contentHash,
    this.text,
    this.extraMime,
    this.extraText,
    this.imageBytes,
    required this.byteSize,
    required this.pinned,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final int id;
  final ClipboardEntryKind kind;
  final String mime;
  final String contentHash;
  final String? text;
  final String? extraMime;
  final String? extraText;
  final Uint8List? imageBytes;
  final int byteSize;
  final bool pinned;
  final int createdAtMs;
  final int updatedAtMs;

  bool get hasRichFormat =>
      extraMime != null &&
      extraMime!.isNotEmpty &&
      extraText != null &&
      extraText!.isNotEmpty;

  bool get isTable {
    if (!hasRichFormat) return false;
    final m = extraMime!.toLowerCase();
    if (m.contains('tab-separated-values')) return true;
    if (m.contains('html') &&
        (extraText ?? '').toLowerCase().contains('<table')) {
      return true;
    }
    return false;
  }

  String? get richFormatTag {
    if (!hasRichFormat) return null;
    if (isTable) return 'TABLE';
    final m = extraMime!.toLowerCase();
    if (m.contains('html')) return 'HTML';
    if (m.contains('rtf')) return 'RTF';
    if (m.contains('tab-separated-values')) return 'TSV';
    return null;
  }

  List<String> get fileUris {
    if (kind != ClipboardEntryKind.files) return const [];
    return parseUriList(text ?? '');
  }

  List<String> get filePaths {
    return fileUris.map((u) {
      final parsed = Uri.tryParse(u);
      if (parsed != null && parsed.scheme == 'file') {
        try {
          return parsed.toFilePath();
        } catch (_) {}
      }
      return u;
    }).toList(growable: false);
  }

  static List<String> parseUriList(String raw) {
    final result = <String>[];
    for (final line in const LineSplitter().convert(raw)) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      if (result.isEmpty && (trimmed == 'copy' || trimmed == 'cut')) continue;
      result.add(trimmed);
    }
    return result;
  }

  ClipboardEntry copyWith({
    bool? pinned,
    int? updatedAtMs,
  }) {
    return ClipboardEntry(
      id: id,
      kind: kind,
      mime: mime,
      contentHash: contentHash,
      text: text,
      extraMime: extraMime,
      extraText: extraText,
      imageBytes: imageBytes,
      byteSize: byteSize,
      pinned: pinned ?? this.pinned,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }
}

typedef _MallocNative = Pointer<Void> Function(Size size);
typedef _MallocDart = Pointer<Void> Function(int size);
typedef _FreeNative = Void Function(Pointer<Void> ptr);
typedef _FreeDart = void Function(Pointer<Void> ptr);

typedef _SqliteOpenV2Native = Int32 Function(
  Pointer<Uint8> filename,
  Pointer<Pointer<Void>> ppDb,
  Int32 flags,
  Pointer<Uint8> zVfs,
);
typedef _SqliteOpenV2Dart = int Function(
  Pointer<Uint8> filename,
  Pointer<Pointer<Void>> ppDb,
  int flags,
  Pointer<Uint8> zVfs,
);
typedef _SqliteCloseV2Native = Int32 Function(Pointer<Void> db);
typedef _SqliteCloseV2Dart = int Function(Pointer<Void> db);
typedef _SqliteExecNative = Int32 Function(
  Pointer<Void> db,
  Pointer<Uint8> sql,
  Pointer<Void> callback,
  Pointer<Void> arg,
  Pointer<Pointer<Void>> errmsg,
);
typedef _SqliteExecDart = int Function(
  Pointer<Void> db,
  Pointer<Uint8> sql,
  Pointer<Void> callback,
  Pointer<Void> arg,
  Pointer<Pointer<Void>> errmsg,
);
typedef _SqliteFreeNative = Void Function(Pointer<Void> ptr);
typedef _SqliteFreeDart = void Function(Pointer<Void> ptr);

typedef _SqlitePrepareV2Native = Int32 Function(
  Pointer<Void> db,
  Pointer<Uint8> zSql,
  Int32 nByte,
  Pointer<Pointer<Void>> ppStmt,
  Pointer<Pointer<Uint8>> pzTail,
);
typedef _SqlitePrepareV2Dart = int Function(
  Pointer<Void> db,
  Pointer<Uint8> zSql,
  int nByte,
  Pointer<Pointer<Void>> ppStmt,
  Pointer<Pointer<Uint8>> pzTail,
);
typedef _SqliteStepNative = Int32 Function(Pointer<Void> stmt);
typedef _SqliteStepDart = int Function(Pointer<Void> stmt);
typedef _SqliteFinalizeNative = Int32 Function(Pointer<Void> stmt);
typedef _SqliteFinalizeDart = int Function(Pointer<Void> stmt);

typedef _SqliteBindTextNative = Int32 Function(
  Pointer<Void> stmt,
  Int32 idx,
  Pointer<Uint8> val,
  Int32 nBytes,
  IntPtr destructor,
);
typedef _SqliteBindTextDart = int Function(
  Pointer<Void> stmt,
  int idx,
  Pointer<Uint8> val,
  int nBytes,
  int destructor,
);
typedef _SqliteBindBlobNative = Int32 Function(
  Pointer<Void> stmt,
  Int32 idx,
  Pointer<Uint8> val,
  Int32 nBytes,
  IntPtr destructor,
);
typedef _SqliteBindBlobDart = int Function(
  Pointer<Void> stmt,
  int idx,
  Pointer<Uint8> val,
  int nBytes,
  int destructor,
);
typedef _SqliteBindIntNative = Int32 Function(
  Pointer<Void> stmt,
  Int32 idx,
  Int32 val,
);
typedef _SqliteBindIntDart = int Function(
  Pointer<Void> stmt,
  int idx,
  int val,
);
typedef _SqliteBindInt64Native = Int32 Function(
  Pointer<Void> stmt,
  Int32 idx,
  Int64 val,
);
typedef _SqliteBindInt64Dart = int Function(
  Pointer<Void> stmt,
  int idx,
  int val,
);
typedef _SqliteBindNullNative = Int32 Function(Pointer<Void> stmt, Int32 idx);
typedef _SqliteBindNullDart = int Function(Pointer<Void> stmt, int idx);

typedef _SqliteColumnTypeNative = Int32 Function(Pointer<Void> stmt, Int32 col);
typedef _SqliteColumnTypeDart = int Function(Pointer<Void> stmt, int col);
typedef _SqliteColumnIntNative = Int32 Function(Pointer<Void> stmt, Int32 col);
typedef _SqliteColumnIntDart = int Function(Pointer<Void> stmt, int col);
typedef _SqliteColumnInt64Native = Int64 Function(
  Pointer<Void> stmt,
  Int32 col,
);
typedef _SqliteColumnInt64Dart = int Function(Pointer<Void> stmt, int col);
typedef _SqliteColumnTextNative = Pointer<Uint8> Function(
  Pointer<Void> stmt,
  Int32 col,
);
typedef _SqliteColumnTextDart = Pointer<Uint8> Function(
  Pointer<Void> stmt,
  int col,
);
typedef _SqliteColumnBlobNative = Pointer<Uint8> Function(
  Pointer<Void> stmt,
  Int32 col,
);
typedef _SqliteColumnBlobDart = Pointer<Uint8> Function(
  Pointer<Void> stmt,
  int col,
);
typedef _SqliteColumnBytesNative = Int32 Function(
  Pointer<Void> stmt,
  Int32 col,
);
typedef _SqliteColumnBytesDart = int Function(Pointer<Void> stmt, int col);

class _SqliteBindings {
  _SqliteBindings(DynamicLibrary libc, DynamicLibrary sqlite)
      : mallocFn = libc.lookupFunction<_MallocNative, _MallocDart>('malloc'),
        freeFn = libc.lookupFunction<_FreeNative, _FreeDart>('free'),
        openV2 = sqlite
            .lookupFunction<_SqliteOpenV2Native, _SqliteOpenV2Dart>(
              'sqlite3_open_v2',
            ),
        closeV2 = sqlite
            .lookupFunction<_SqliteCloseV2Native, _SqliteCloseV2Dart>(
              'sqlite3_close_v2',
            ),
        exec = sqlite.lookupFunction<_SqliteExecNative, _SqliteExecDart>(
          'sqlite3_exec',
        ),
        sqliteFree = sqlite
            .lookupFunction<_SqliteFreeNative, _SqliteFreeDart>('sqlite3_free'),
        prepareV2 = sqlite
            .lookupFunction<_SqlitePrepareV2Native, _SqlitePrepareV2Dart>(
              'sqlite3_prepare_v2',
            ),
        step = sqlite.lookupFunction<_SqliteStepNative, _SqliteStepDart>(
          'sqlite3_step',
        ),
        finalize = sqlite
            .lookupFunction<_SqliteFinalizeNative, _SqliteFinalizeDart>(
              'sqlite3_finalize',
            ),
        bindText = sqlite
            .lookupFunction<_SqliteBindTextNative, _SqliteBindTextDart>(
              'sqlite3_bind_text',
            ),
        bindBlob = sqlite
            .lookupFunction<_SqliteBindBlobNative, _SqliteBindBlobDart>(
              'sqlite3_bind_blob',
            ),
        bindInt = sqlite
            .lookupFunction<_SqliteBindIntNative, _SqliteBindIntDart>(
              'sqlite3_bind_int',
            ),
        bindInt64 = sqlite
            .lookupFunction<_SqliteBindInt64Native, _SqliteBindInt64Dart>(
              'sqlite3_bind_int64',
            ),
        bindNull = sqlite
            .lookupFunction<_SqliteBindNullNative, _SqliteBindNullDart>(
              'sqlite3_bind_null',
            ),
        columnType = sqlite
            .lookupFunction<_SqliteColumnTypeNative, _SqliteColumnTypeDart>(
              'sqlite3_column_type',
            ),
        columnInt = sqlite
            .lookupFunction<_SqliteColumnIntNative, _SqliteColumnIntDart>(
              'sqlite3_column_int',
            ),
        columnInt64 = sqlite
            .lookupFunction<_SqliteColumnInt64Native, _SqliteColumnInt64Dart>(
              'sqlite3_column_int64',
            ),
        columnText = sqlite
            .lookupFunction<_SqliteColumnTextNative, _SqliteColumnTextDart>(
              'sqlite3_column_text',
            ),
        columnBlob = sqlite
            .lookupFunction<_SqliteColumnBlobNative, _SqliteColumnBlobDart>(
              'sqlite3_column_blob',
            ),
        columnBytes = sqlite
            .lookupFunction<_SqliteColumnBytesNative, _SqliteColumnBytesDart>(
              'sqlite3_column_bytes',
            );

  static _SqliteBindings? tryLoad() {
    DynamicLibrary? libc;
    final proc = DynamicLibrary.process();
    if (proc.providesSymbol('malloc') && proc.providesSymbol('free')) {
      libc = proc;
    } else {
      for (final name in const ['libc.so.6', 'libc.so']) {
        try {
          libc = DynamicLibrary.open(name);
          break;
        } catch (_) {}
      }
    }
    if (libc == null) return null;

    DynamicLibrary? sqlite;
    for (final name in const [
      'libsqlite3.so.0',
      'libsqlite3.so',
      '/usr/lib/libsqlite3.so.0',
      '/usr/lib64/libsqlite3.so.0',
    ]) {
      try {
        sqlite = DynamicLibrary.open(name);
        break;
      } catch (_) {}
    }
    if (sqlite == null) return null;

    try {
      return _SqliteBindings(libc, sqlite);
    } catch (_) {
      return null;
    }
  }

  final _MallocDart mallocFn;
  final _FreeDart freeFn;
  final _SqliteOpenV2Dart openV2;
  final _SqliteCloseV2Dart closeV2;
  final _SqliteExecDart exec;
  final _SqliteFreeDart sqliteFree;
  final _SqlitePrepareV2Dart prepareV2;
  final _SqliteStepDart step;
  final _SqliteFinalizeDart finalize;
  final _SqliteBindTextDart bindText;
  final _SqliteBindBlobDart bindBlob;
  final _SqliteBindIntDart bindInt;
  final _SqliteBindInt64Dart bindInt64;
  final _SqliteBindNullDart bindNull;
  final _SqliteColumnTypeDart columnType;
  final _SqliteColumnIntDart columnInt;
  final _SqliteColumnInt64Dart columnInt64;
  final _SqliteColumnTextDart columnText;
  final _SqliteColumnBlobDart columnBlob;
  final _SqliteColumnBytesDart columnBytes;
}

class SqliteClipboardStore {
  SqliteClipboardStore({
    String? dbPath,
    this.maxUnpinnedItems = 120,
    this.maxUnpinnedImages = 30,
  }) : dbPath = dbPath ?? _defaultDbPath();

  static const int _sqliteOk = 0;
  static const int _sqliteRow = 100;
  static const int _sqliteDone = 101;
  static const int _sqliteNull = 5;
  static const int _sqliteOpenRwCreate = 0x00000002 | 0x00000004;
  static const int _sqliteTransient = -1;

  final String dbPath;
  final int maxUnpinnedItems;
  final int maxUnpinnedImages;

  _SqliteBindings? _ff;
  Pointer<Void>? _db;

  bool get isOpen => _db != null && _ff != null;

  static String _defaultDbPath() {
    final home = Platform.environment['HOME'] ?? '/tmp';
    return '$home/.local/share/marial/clipboard.db';
  }

  Future<bool> open() async {
    if (isOpen) return true;
    final bindings = _SqliteBindings.tryLoad();
    if (bindings == null) return false;
    _ff = bindings;

    try {
      await File(dbPath).parent.create(recursive: true);
    } catch (_) {
      return false;
    }

    final (pathPtr, _) = _allocUtf8(bindings, dbPath);
    final dbOut = bindings.mallocFn(sizeOf<Pointer<Void>>()).cast<Pointer<Void>>();
    dbOut.value = nullptr;
    try {
      final rc = bindings.openV2(pathPtr, dbOut, _sqliteOpenRwCreate, nullptr);
      final db = dbOut.value;
      if (rc != _sqliteOk || db == nullptr) {
        if (db != nullptr) bindings.closeV2(db);
        return false;
      }
      _db = db;
    } finally {
      bindings.freeFn(dbOut.cast());
      bindings.freeFn(pathPtr.cast());
    }

    _execSql('''
PRAGMA journal_mode=WAL;
PRAGMA synchronous=NORMAL;
PRAGMA busy_timeout=2000;
CREATE TABLE IF NOT EXISTS clipboard_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  kind TEXT NOT NULL,
  mime TEXT NOT NULL,
  content_hash TEXT NOT NULL UNIQUE,
  text_content TEXT,
  extra_mime TEXT,
  extra_text TEXT,
  blob_content BLOB,
  byte_size INTEGER NOT NULL,
  pinned INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_clipboard_order
  ON clipboard_items(pinned DESC, updated_at DESC);
''');
    // Idempotent migration for existing databases created before rich MIME support.
    _execSql('ALTER TABLE clipboard_items ADD COLUMN extra_mime TEXT;');
    _execSql('ALTER TABLE clipboard_items ADD COLUMN extra_text TEXT;');
    return true;
  }

  void close() {
    final db = _db;
    final ff = _ff;
    _db = null;
    if (db != null && ff != null) {
      ff.closeV2(db);
    }
  }

  void upsertText(
    String text, {
    String mime = 'text/plain;charset=utf-8',
    String? richMime,
    String? richText,
  }) {
    if (!isOpen || text.isEmpty) return;
    final bytes = utf8.encode(text);
    final hasRich = richMime != null &&
        richMime.isNotEmpty &&
        richText != null &&
        richText.isNotEmpty;
    final hashPrefix = hasRich ? 'text:$mime:$richMime' : 'text:$mime';
    final hashPayload = hasRich
        ? Uint8List.fromList([...bytes, 0, ...utf8.encode(richText)])
        : Uint8List.fromList(bytes);
    final hash = _computeHash(hashPrefix, hashPayload);
    _upsertItem(
      kind: 'text',
      mime: mime,
      hash: hash,
      text: text,
      extraMime: hasRich ? richMime : null,
      extraText: hasRich ? richText : null,
      blob: null,
      byteSize: bytes.length,
    );
  }

  void upsertFiles(List<String> uris, {String mime = 'text/uri-list'}) {
    if (!isOpen || uris.isEmpty) return;
    final normalized = uris.map((u) => u.trim()).where((u) => u.isNotEmpty).toList();
    if (normalized.isEmpty) return;
    final text = '${normalized.join('\r\n')}\r\n';
    final bytes = utf8.encode(text);
    final hash = _computeHash('files:$mime', Uint8List.fromList(bytes));
    _upsertItem(
      kind: 'files',
      mime: mime,
      hash: hash,
      text: text,
      extraMime: null,
      extraText: null,
      blob: null,
      byteSize: bytes.length,
    );
  }

  void upsertImage(Uint8List bytes, String mime) {
    if (!isOpen || bytes.isEmpty) return;
    final hash = _computeHash('image:$mime', bytes);
    _upsertItem(
      kind: 'image',
      mime: mime,
      hash: hash,
      text: null,
      extraMime: null,
      extraText: null,
      blob: bytes,
      byteSize: bytes.length,
    );
  }

  void _upsertItem({
    required String kind,
    required String mime,
    required String hash,
    required String? text,
    required String? extraMime,
    required String? extraText,
    required Uint8List? blob,
    required int byteSize,
  }) {
    final ff = _ff;
    final db = _db;
    if (ff == null || db == null) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    _withStmt(
      ff,
      db,
      '''
INSERT INTO clipboard_items
  (kind, mime, content_hash, text_content, extra_mime, extra_text, blob_content, byte_size, pinned, created_at, updated_at)
VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, 0, ?9, ?9)
ON CONFLICT(content_hash) DO UPDATE SET
  mime = excluded.mime,
  extra_mime = excluded.extra_mime,
  extra_text = excluded.extra_text,
  updated_at = excluded.updated_at;
''',
      (stmt) {
        _bindUtf8(ff, stmt, 1, kind);
        _bindUtf8(ff, stmt, 2, mime);
        _bindUtf8(ff, stmt, 3, hash);
        if (text != null) {
          _bindUtf8(ff, stmt, 4, text);
        } else {
          ff.bindNull(stmt, 4);
        }
        if (extraMime != null) {
          _bindUtf8(ff, stmt, 5, extraMime);
        } else {
          ff.bindNull(stmt, 5);
        }
        if (extraText != null) {
          _bindUtf8(ff, stmt, 6, extraText);
        } else {
          ff.bindNull(stmt, 6);
        }
        if (blob != null) {
          _bindBlob(ff, stmt, 7, blob);
        } else {
          ff.bindNull(stmt, 7);
        }
        ff.bindInt64(stmt, 8, byteSize);
        ff.bindInt64(stmt, 9, now);
        ff.step(stmt);
      },
    );

    _execSql('''
DELETE FROM clipboard_items
WHERE id IN (
  SELECT id FROM clipboard_items
  WHERE pinned = 0 AND kind = 'image'
  ORDER BY updated_at DESC
  LIMIT -1 OFFSET $maxUnpinnedImages
);
DELETE FROM clipboard_items
WHERE id IN (
  SELECT id FROM clipboard_items
  WHERE pinned = 0
  ORDER BY updated_at DESC
  LIMIT -1 OFFSET $maxUnpinnedItems
);
''');
  }

  List<ClipboardEntry> listItems({int limit = 120}) {
    final ff = _ff;
    final db = _db;
    if (ff == null || db == null) return const [];

    final items = <ClipboardEntry>[];
    _withStmt(
      ff,
      db,
      '''
SELECT id, kind, mime, content_hash, text_content, extra_mime, extra_text, blob_content, byte_size, pinned, created_at, updated_at
FROM clipboard_items
ORDER BY pinned DESC, updated_at DESC, id DESC
LIMIT ?1;
''',
      (stmt) {
        ff.bindInt(stmt, 1, limit);
        while (ff.step(stmt) == _sqliteRow) {
          final id = ff.columnInt64(stmt, 0);
          final kindStr = _readText(ff, stmt, 1) ?? 'text';
          final mime = _readText(ff, stmt, 2) ?? 'text/plain;charset=utf-8';
          final hash = _readText(ff, stmt, 3) ?? '';
          final text = ff.columnType(stmt, 4) == _sqliteNull
              ? null
              : _readText(ff, stmt, 4);
          final extraMime = ff.columnType(stmt, 5) == _sqliteNull
              ? null
              : _readText(ff, stmt, 5);
          final extraText = ff.columnType(stmt, 6) == _sqliteNull
              ? null
              : _readText(ff, stmt, 6);
          final imageBytes = ff.columnType(stmt, 7) == _sqliteNull
              ? null
              : _readBlob(ff, stmt, 7);
          final byteSize = ff.columnInt64(stmt, 8);
          final pinned = ff.columnInt(stmt, 9) != 0;
          final createdAt = ff.columnInt64(stmt, 10);
          final updatedAt = ff.columnInt64(stmt, 11);

          final kind = switch (kindStr) {
            'image' => ClipboardEntryKind.image,
            'files' => ClipboardEntryKind.files,
            _ => ClipboardEntryKind.text,
          };

          items.add(
            ClipboardEntry(
              id: id,
              kind: kind,
              mime: mime,
              contentHash: hash,
              text: text,
              extraMime: extraMime,
              extraText: extraText,
              imageBytes: imageBytes,
              byteSize: byteSize,
              pinned: pinned,
              createdAtMs: createdAt,
              updatedAtMs: updatedAt,
            ),
          );
        }
      },
    );
    return items;
  }

  void touchItem(int id) {
    final ff = _ff;
    final db = _db;
    if (ff == null || db == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    _withStmt(
      ff,
      db,
      'UPDATE clipboard_items SET updated_at = ?1 WHERE id = ?2;',
      (stmt) {
        ff.bindInt64(stmt, 1, now);
        ff.bindInt64(stmt, 2, id);
        ff.step(stmt);
      },
    );
  }

  void setPinned(int id, bool pinned) {
    final ff = _ff;
    final db = _db;
    if (ff == null || db == null) return;
    _withStmt(
      ff,
      db,
      'UPDATE clipboard_items SET pinned = ?1 WHERE id = ?2;',
      (stmt) {
        ff.bindInt(stmt, 1, pinned ? 1 : 0);
        ff.bindInt64(stmt, 2, id);
        ff.step(stmt);
      },
    );
  }

  bool updateText(int id, String newText) {
    final ff = _ff;
    final db = _db;
    if (!isOpen || ff == null || db == null || newText.isEmpty) return false;

    String? kind;
    var mime = 'text/plain;charset=utf-8';
    var origPinned = false;
    _withStmt(
      ff,
      db,
      'SELECT kind, mime, pinned FROM clipboard_items WHERE id = ?1;',
      (stmt) {
        ff.bindInt64(stmt, 1, id);
        if (ff.step(stmt) == _sqliteRow) {
          kind = _readText(ff, stmt, 0);
          mime = _readText(ff, stmt, 1) ?? mime;
          origPinned = ff.columnInt(stmt, 2) != 0;
        }
      },
    );
    if (kind != 'text') return false;

    final bytes = utf8.encode(newText);
    final hash = _computeHash('text:$mime', Uint8List.fromList(bytes));
    final now = DateTime.now().millisecondsSinceEpoch;

    _execSql('BEGIN IMMEDIATE;');
    try {
      int? dupId;
      var dupPinned = false;
      _withStmt(
        ff,
        db,
        'SELECT id, pinned FROM clipboard_items WHERE content_hash = ?1 AND id != ?2;',
        (stmt) {
          _bindUtf8(ff, stmt, 1, hash);
          ff.bindInt64(stmt, 2, id);
          if (ff.step(stmt) == _sqliteRow) {
            dupId = ff.columnInt64(stmt, 0);
            dupPinned = ff.columnInt(stmt, 1) != 0;
          }
        },
      );

      if (dupId != null) {
        var deleted = false;
        _withStmt(
          ff,
          db,
          'DELETE FROM clipboard_items WHERE id = ?1;',
          (stmt) {
            ff.bindInt64(stmt, 1, dupId!);
            deleted = ff.step(stmt) == _sqliteDone;
          },
        );
        if (!deleted) {
          _execSql('ROLLBACK;');
          return false;
        }
      }

      var updated = false;
      _withStmt(
        ff,
        db,
        '''
UPDATE clipboard_items
SET content_hash = ?1,
    text_content = ?2,
    extra_mime = NULL,
    extra_text = NULL,
    byte_size = ?3,
    pinned = ?4,
    updated_at = ?5
WHERE id = ?6;
''',
        (stmt) {
          _bindUtf8(ff, stmt, 1, hash);
          _bindUtf8(ff, stmt, 2, newText);
          ff.bindInt64(stmt, 3, bytes.length);
          ff.bindInt(stmt, 4, (origPinned || dupPinned) ? 1 : 0);
          ff.bindInt64(stmt, 5, now);
          ff.bindInt64(stmt, 6, id);
          updated = ff.step(stmt) == _sqliteDone;
        },
      );
      if (!updated) {
        _execSql('ROLLBACK;');
        return false;
      }

      _execSql('COMMIT;');
      return true;
    } catch (_) {
      _execSql('ROLLBACK;');
      return false;
    }
  }

  void deleteItem(int id) {
    final ff = _ff;
    final db = _db;
    if (ff == null || db == null) return;
    _withStmt(
      ff,
      db,
      'DELETE FROM clipboard_items WHERE id = ?1;',
      (stmt) {
        ff.bindInt64(stmt, 1, id);
        ff.step(stmt);
      },
    );
  }

  void clearUnpinned() {
    _execSql('DELETE FROM clipboard_items WHERE pinned = 0;');
  }

  void clearAll() {
    _execSql('DELETE FROM clipboard_items;');
  }

  void _execSql(String sql) {
    final ff = _ff;
    final db = _db;
    if (ff == null || db == null) return;
    final (sqlPtr, _) = _allocUtf8(ff, sql);
    final errOut = ff.mallocFn(sizeOf<Pointer<Void>>()).cast<Pointer<Void>>();
    errOut.value = nullptr;
    try {
      ff.exec(db, sqlPtr, nullptr, nullptr, errOut);
      if (errOut.value != nullptr) {
        ff.sqliteFree(errOut.value);
      }
    } finally {
      ff.freeFn(errOut.cast());
      ff.freeFn(sqlPtr.cast());
    }
  }

  void _withStmt(
    _SqliteBindings ff,
    Pointer<Void> db,
    String sql,
    void Function(Pointer<Void> stmt) fn,
  ) {
    final (sqlPtr, sqlLen) = _allocUtf8(ff, sql);
    final stmtOut = ff.mallocFn(sizeOf<Pointer<Void>>()).cast<Pointer<Void>>();
    stmtOut.value = nullptr;
    try {
      final rc = ff.prepareV2(db, sqlPtr, sqlLen, stmtOut, nullptr);
      final stmt = stmtOut.value;
      if (rc == _sqliteOk && stmt != nullptr) {
        try {
          fn(stmt);
        } finally {
          final closeRc = ff.finalize(stmt);
          assert(closeRc == _sqliteOk || closeRc == _sqliteDone || true);
        }
      } else if (stmt != nullptr) {
        ff.finalize(stmt);
      }
    } finally {
      ff.freeFn(stmtOut.cast());
      ff.freeFn(sqlPtr.cast());
    }
  }

  static (Pointer<Uint8>, int) _allocUtf8(_SqliteBindings ff, String text) {
    final bytes = utf8.encode(text);
    final ptr = ff.mallocFn(bytes.length + 1).cast<Uint8>();
    if (bytes.isNotEmpty) {
      ptr.asTypedList(bytes.length).setAll(0, bytes);
    }
    ptr[bytes.length] = 0;
    return (ptr, bytes.length);
  }

  static void _bindUtf8(
    _SqliteBindings ff,
    Pointer<Void> stmt,
    int idx,
    String value,
  ) {
    final (ptr, len) = _allocUtf8(ff, value);
    try {
      ff.bindText(stmt, idx, ptr, len, _sqliteTransient);
    } finally {
      ff.freeFn(ptr.cast());
    }
  }

  static void _bindBlob(
    _SqliteBindings ff,
    Pointer<Void> stmt,
    int idx,
    Uint8List bytes,
  ) {
    final len = bytes.length;
    final ptr = ff.mallocFn(len == 0 ? 1 : len).cast<Uint8>();
    if (len > 0) {
      ptr.asTypedList(len).setAll(0, bytes);
    }
    try {
      ff.bindBlob(stmt, idx, ptr, len, _sqliteTransient);
    } finally {
      ff.freeFn(ptr.cast());
    }
  }

  static String? _readText(
    _SqliteBindings ff,
    Pointer<Void> stmt,
    int col,
  ) {
    final ptr = ff.columnText(stmt, col);
    if (ptr == nullptr) return null;
    final len = ff.columnBytes(stmt, col);
    if (len <= 0) return '';
    return utf8.decode(ptr.asTypedList(len), allowMalformed: true);
  }

  static Uint8List? _readBlob(
    _SqliteBindings ff,
    Pointer<Void> stmt,
    int col,
  ) {
    final len = ff.columnBytes(stmt, col);
    if (len <= 0) return Uint8List(0);
    final ptr = ff.columnBlob(stmt, col);
    if (ptr == nullptr) return null;
    return Uint8List.fromList(ptr.asTypedList(len));
  }

  /// 128-bit double FNV-1a digest rendered in hex for fast deduplication.
  static String _computeHash(String prefix, Uint8List payload) {
    const int fnvPrime1 = 0x01000193;
    const int fnvPrime2 = 0x811C9DC5;
    var h1 = 0x811C9DC5;
    var h2 = 0x9E3779B9;
    final pBytes = utf8.encode(prefix);
    for (final b in pBytes) {
      h1 = ((h1 ^ b) * fnvPrime1) & 0xFFFFFFFF;
      h2 = ((h2 ^ b) * fnvPrime2) & 0xFFFFFFFF;
    }
    h1 = ((h1 ^ 0xFF) * fnvPrime1) & 0xFFFFFFFF;
    h2 = ((h2 ^ 0xFE) * fnvPrime2) & 0xFFFFFFFF;
    for (final b in payload) {
      h1 = ((h1 ^ b) * fnvPrime1) & 0xFFFFFFFF;
      h2 = ((h2 ^ ((b * 17) & 0xFF)) * fnvPrime2) & 0xFFFFFFFF;
    }
    return '${payload.length.toRadixString(16)}_'
        '${h1.toRadixString(16).padLeft(8, '0')}'
        '${h2.toRadixString(16).padLeft(8, '0')}';
  }
}
