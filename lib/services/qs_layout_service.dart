import 'dart:convert';
import 'dart:io';

class QsTileLayoutEntry {
  const QsTileLayoutEntry({
    required this.id,
    required this.span,
    required this.visible,
  });

  final String id;
  final int span; // 1 (1x1 compact), 2 (2x1 pill)
  final bool visible;

  QsTileLayoutEntry copyWith({int? span, bool? visible}) => QsTileLayoutEntry(
        id: id,
        span: span ?? this.span,
        visible: visible ?? this.visible,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'span': span,
        'visible': visible,
      };

  static QsTileLayoutEntry? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = raw['id'];
    final span = raw['span'];
    final visible = raw['visible'];
    if (id is! String) return null;
    final parsedSpan = (span is int && span == 1) ? 1 : 2;
    return QsTileLayoutEntry(
      id: id,
      span: parsedSpan,
      visible: visible is bool ? visible : true,
    );
  }
}

class QsLayoutService {
  String get _filePath {
    final home = Platform.environment['HOME'] ?? '/tmp';
    return '$home/.config/marial/qs_tiles.json';
  }

  List<QsTileLayoutEntry>? load() {
    try {
      final f = File(_filePath);
      if (!f.existsSync()) return null;
      final decoded = jsonDecode(f.readAsStringSync());
      if (decoded is! Map<String, dynamic>) return null;
      final tiles = decoded['tiles'];
      if (tiles is! List) return null;
      final result = <QsTileLayoutEntry>[];
      for (final item in tiles) {
        final parsed = QsTileLayoutEntry.fromJson(item);
        if (parsed != null) result.add(parsed);
      }
      return result.isEmpty ? null : result;
    } catch (_) {
      return null;
    }
  }

  void save(List<QsTileLayoutEntry> entries) {
    try {
      final f = File(_filePath);
      f.parent.createSync(recursive: true);
      final payload = jsonEncode({
        'version': 1,
        'tiles': entries.map((e) => e.toJson()).toList(growable: false),
      });
      final tmp = File('${f.path}.tmp');
      tmp.writeAsStringSync('$payload\n');
      tmp.renameSync(f.path);
    } catch (_) {}
  }
}
