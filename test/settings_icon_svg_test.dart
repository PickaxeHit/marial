import 'dart:io';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('marial-settings.svg parses cleanly into a non-empty picture', () async {
    final file = File('assets/icons/marial-settings.svg');
    expect(await file.exists(), isTrue);
    final bytes = await file.readAsBytes();
    final picture = await vg.loadPicture(SvgBytesLoader(bytes), null);
    expect(picture.size.isEmpty, isFalse);
    expect(picture.size.width, 128);
    expect(picture.size.height, 128);
    picture.picture.dispose();
  });
}
