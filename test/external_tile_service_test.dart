import 'package:flutter_test/flutter_test.dart';
import 'package:marial/services/external_tile_service.dart';

void main() {
  test('parses action tile manifest with alt_exec', () {
    final spec = ExternalTileSpec.fromJson({
      'id': 'marial.screenshot',
      'label': '截图',
      'subtitle': '选区 / 窗口 / 全屏',
      'icon': 'screenshot',
      'kind': 'action',
      'default_span': 2,
      'close_panel': true,
      'exec': ['marial-screenshot'],
      'alt_exec': ['marial-screenshot', '--mode=fullscreen', '--immediate'],
    });

    expect(spec, isNotNull);
    expect(spec!.id, 'marial.screenshot');
    expect(spec.label, '截图');
    expect(spec.subtitle, '选区 / 窗口 / 全屏');
    expect(spec.kind, ExternalTileKind.action);
    expect(spec.defaultSpan, 2);
    expect(spec.closePanel, isTrue);
    expect(spec.exec, ['marial-screenshot']);
    expect(spec.altExec, ['marial-screenshot', '--mode=fullscreen', '--immediate']);
  });

  test('parses toggle tile manifest defaults', () {
    final spec = ExternalTileSpec.fromJson({
      'id': 'custom.caffeine',
      'label': '防休眠',
      'icon': 'coffee',
      'kind': 'toggle',
      'default_span': 1,
      'exec': ['caffeine-toggle'],
      'status_exec': ['caffeine-status'],
    });

    expect(spec, isNotNull);
    expect(spec!.kind, ExternalTileKind.toggle);
    expect(spec.defaultSpan, 1);
    expect(spec.closePanel, isFalse);
    expect(spec.statusExec, ['caffeine-status']);
  });
}
