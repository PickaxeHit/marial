import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:marial/services/sqlite_clipboard_store.dart';

void main() {
  late Directory tempDir;
  late SqliteClipboardStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('marial_clip_test_');
    store = SqliteClipboardStore(dbPath: '${tempDir.path}/clipboard.db');
    final opened = await store.open();
    expect(opened, isTrue, reason: 'libsqlite3.so.0 must load for SQLite tests');
  });

  tearDown(() async {
    store.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('updateText updates content, byteSize, contentHash, and updatedAtMs',
      () async {
    store.upsertText('hello');
    final initial = store.listItems();
    expect(initial, hasLength(1));
    final orig = initial.first;

    await Future<void>.delayed(const Duration(milliseconds: 5));
    final ok = store.updateText(orig.id, 'hello 世界');
    expect(ok, isTrue);

    final after = store.listItems();
    expect(after, hasLength(1));
    final updated = after.first;
    expect(updated.id, orig.id);
    expect(updated.text, 'hello 世界');
    expect(updated.byteSize, utf8.encode('hello 世界').length);
    expect(updated.contentHash, isNot(orig.contentHash));
    expect(updated.updatedAtMs, greaterThan(orig.updatedAtMs));
  });

  test('updateText deduplicates colliding contentHash and preserves pinned',
      () {
    store.upsertText('first');
    store.upsertText('second');
    final rows = store.listItems();
    final firstRow = rows.firstWhere((e) => e.text == 'first');
    final secondRow = rows.firstWhere((e) => e.text == 'second');

    store.setPinned(firstRow.id, true);
    expect(store.updateText(secondRow.id, 'first'), isTrue);

    var after = store.listItems();
    expect(after, hasLength(1));
    expect(after.first.id, secondRow.id);
    expect(after.first.text, 'first');
    expect(after.first.pinned, isTrue);

    store.clearAll();
    store.upsertText('alpha');
    store.upsertText('beta');
    final rows2 = store.listItems();
    final betaRow = rows2.firstWhere((e) => e.text == 'beta');
    store.setPinned(betaRow.id, true);

    expect(store.updateText(betaRow.id, 'alpha'), isTrue);
    after = store.listItems();
    expect(after, hasLength(1));
    expect(after.first.id, betaRow.id);
    expect(after.first.text, 'alpha');
    expect(after.first.pinned, isTrue);
  });

  test('updateText returns false for image entries and empty text', () {
    store.upsertImage(Uint8List.fromList([1, 2, 3, 4]), 'image/png');
    store.upsertText('keep me');
    final rows = store.listItems();
    final imgRow = rows.firstWhere((e) => e.kind == ClipboardEntryKind.image);
    final txtRow = rows.firstWhere((e) => e.kind == ClipboardEntryKind.text);

    expect(store.updateText(imgRow.id, 'not an image'), isFalse);
    expect(store.updateText(txtRow.id, ''), isFalse);

    final after = store.listItems();
    expect(after, hasLength(2));
    expect(after.firstWhere((e) => e.id == txtRow.id).text, 'keep me');
    expect(after.firstWhere((e) => e.id == imgRow.id).byteSize, 4);
  });

  test('upsertFiles persists URI list and parses local file paths', () {
    store.upsertFiles([
      'file:///home/user/My%20Photo.png',
      'file:///home/user/report.pdf',
    ]);
    final items = store.listItems();
    expect(items, hasLength(1));
    final entry = items.first;
    expect(entry.kind, ClipboardEntryKind.files);
    expect(entry.mime, 'text/uri-list');
    expect(entry.fileUris, [
      'file:///home/user/My%20Photo.png',
      'file:///home/user/report.pdf',
    ]);
    expect(entry.filePaths, [
      '/home/user/My Photo.png',
      '/home/user/report.pdf',
    ]);
    expect(store.updateText(entry.id, 'cannot edit files'), isFalse);
  });

  test('upsertText stores companion rich MIME and updateText clears it', () {
    store.upsertText(
      'A\tB\n1\t2',
      richMime: 'text/html',
      richText: '<table><tr><td>A</td><td>B</td></tr></table>',
    );
    final items = store.listItems();
    expect(items, hasLength(1));
    final entry = items.first;
    expect(entry.kind, ClipboardEntryKind.text);
    expect(entry.hasRichFormat, isTrue);
    expect(entry.isTable, isTrue);
    expect(entry.richFormatTag, 'TABLE');
    expect(entry.extraMime, 'text/html');
    expect(entry.extraText, contains('<table>'));

    expect(store.updateText(entry.id, 'edited plain'), isTrue);
    final updated = store.listItems().first;
    expect(updated.text, 'edited plain');
    expect(updated.hasRichFormat, isFalse);
    expect(updated.extraMime, isNull);
    expect(updated.extraText, isNull);
  });
}
