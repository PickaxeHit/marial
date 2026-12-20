import 'package:flutter_test/flutter_test.dart';
import 'package:marial/services/lock_profile_service.dart';

void main() {
  test('LockProfileConfig uses username initial when displayName is empty', () {
    const cfg = LockProfileConfig();
    expect(cfg.effectiveNameFor('pickaxehit'), 'pickaxehit');
    expect(cfg.placeholderInitialFor('pickaxehit'), 'P');
  });

  test('LockProfileConfig prefers displayName for name and initial (CJK & ASCII)', () {
    const asciiCfg = LockProfileConfig(displayName: '  alice smith  ');
    expect(asciiCfg.effectiveNameFor('pickaxehit'), 'alice smith');
    expect(asciiCfg.placeholderInitialFor('pickaxehit'), 'A');

    const cjkCfg = LockProfileConfig(displayName: '林小明');
    expect(cjkCfg.effectiveNameFor('pickaxehit'), '林小明');
    expect(cjkCfg.placeholderInitialFor('pickaxehit'), '林');
  });

  test('LockProfileConfig serializes and deserializes cleanly', () {
    const orig = LockProfileConfig(
      requirePassword: false,
      displayName: '测试用户',
      avatarPath: '/home/pickaxehit/Pictures/me.png',
    );
    final roundTrip = LockProfileConfig.fromJson(orig.toJson());
    expect(roundTrip.requirePassword, isFalse);
    expect(roundTrip.displayName, '测试用户');
    expect(roundTrip.avatarPath, '/home/pickaxehit/Pictures/me.png');
  });
}
