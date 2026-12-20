import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

class InteractionConfig {
  InteractionConfig({
    this.rightClickSecondary = true,
    this.touchLongPressSecondary = true,
    int longPressDelayMs = 450,
    this.wheelAdjustsControls = true,
    this.reverseWheelDirection = false,
    double wheelStepScale = 1.0,
    this.edgeSwipeBack = true,
    this.virtualKeyboardEnabled = true,
  })  : longPressDelayMs = longPressDelayMs.clamp(100, 1000),
        wheelStepScale = wheelStepScale.clamp(0.5, 2.0);

  factory InteractionConfig.fromJson(Map<String, dynamic> map) {
    return InteractionConfig(
      rightClickSecondary: map['rightClickSecondary'] as bool? ?? true,
      touchLongPressSecondary: map['touchLongPressSecondary'] as bool? ?? true,
      longPressDelayMs: (map['longPressDelayMs'] as num?)?.round() ?? 450,
      wheelAdjustsControls: map['wheelAdjustsControls'] as bool? ?? true,
      reverseWheelDirection: map['reverseWheelDirection'] as bool? ?? false,
      wheelStepScale: (map['wheelStepScale'] as num?)?.toDouble() ?? 1.0,
      edgeSwipeBack: map['edgeSwipeBack'] as bool? ?? true,
      virtualKeyboardEnabled: map['virtualKeyboardEnabled'] as bool? ?? true,
    );
  }

  final bool rightClickSecondary;
  final bool touchLongPressSecondary;
  final int longPressDelayMs;
  final bool wheelAdjustsControls;
  final bool reverseWheelDirection;
  final double wheelStepScale;
  final bool edgeSwipeBack;
  final bool virtualKeyboardEnabled;

  Duration get longPressDuration => Duration(milliseconds: longPressDelayMs);

  /// Returns `1`, `-1`, or `0` for discrete wheel stepping (e.g. workspaces).
  int wheelStepSign(double delta) {
    if (!wheelAdjustsControls || delta.abs() < 1.0) return 0;
    final dir = delta > 0 ? 1 : -1;
    return reverseWheelDirection ? -dir : dir;
  }

  /// Returns signed continuous delta for slider wheel adjustments.
  double sliderWheelDelta(double delta, {double baseStep = 0.05}) {
    if (!wheelAdjustsControls || delta.abs() < 1.0) return 0.0;
    final raw = delta < 0 ? baseStep : -baseStep;
    return (reverseWheelDirection ? -raw : raw) * wheelStepScale;
  }

  InteractionConfig copyWith({
    bool? rightClickSecondary,
    bool? touchLongPressSecondary,
    int? longPressDelayMs,
    bool? wheelAdjustsControls,
    bool? reverseWheelDirection,
    double? wheelStepScale,
    bool? edgeSwipeBack,
    bool? virtualKeyboardEnabled,
  }) {
    return InteractionConfig(
      rightClickSecondary: rightClickSecondary ?? this.rightClickSecondary,
      touchLongPressSecondary:
          touchLongPressSecondary ?? this.touchLongPressSecondary,
      longPressDelayMs: longPressDelayMs ?? this.longPressDelayMs,
      wheelAdjustsControls: wheelAdjustsControls ?? this.wheelAdjustsControls,
      reverseWheelDirection:
          reverseWheelDirection ?? this.reverseWheelDirection,
      wheelStepScale: wheelStepScale ?? this.wheelStepScale,
      edgeSwipeBack: edgeSwipeBack ?? this.edgeSwipeBack,
      virtualKeyboardEnabled:
          virtualKeyboardEnabled ?? this.virtualKeyboardEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'rightClickSecondary': rightClickSecondary,
        'touchLongPressSecondary': touchLongPressSecondary,
        'longPressDelayMs': longPressDelayMs,
        'wheelAdjustsControls': wheelAdjustsControls,
        'reverseWheelDirection': reverseWheelDirection,
        'wheelStepScale': wheelStepScale,
        'edgeSwipeBack': edgeSwipeBack,
        'virtualKeyboardEnabled': virtualKeyboardEnabled,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InteractionConfig &&
          rightClickSecondary == other.rightClickSecondary &&
          touchLongPressSecondary == other.touchLongPressSecondary &&
          longPressDelayMs == other.longPressDelayMs &&
          wheelAdjustsControls == other.wheelAdjustsControls &&
          reverseWheelDirection == other.reverseWheelDirection &&
          wheelStepScale == other.wheelStepScale &&
          edgeSwipeBack == other.edgeSwipeBack &&
          virtualKeyboardEnabled == other.virtualKeyboardEnabled;

  @override
  int get hashCode => Object.hash(
        rightClickSecondary,
        touchLongPressSecondary,
        longPressDelayMs,
        wheelAdjustsControls,
        reverseWheelDirection,
        wheelStepScale,
        edgeSwipeBack,
        virtualKeyboardEnabled,
      );
}

class MarialInteractionPreferences extends ChangeNotifier {
  MarialInteractionPreferences._();

  static final MarialInteractionPreferences instance =
      MarialInteractionPreferences._();

  InteractionConfig _config = InteractionConfig();
  bool _loaded = false;

  InteractionConfig get config => _config;
  bool get isLoaded => _loaded;

  String get _configPath {
    final home = Platform.environment['HOME'] ?? '';
    return '$home/.config/marial/interaction.json';
  }

  Future<void> load() async {
    _loaded = true;
    try {
      final home = Platform.environment['HOME'] ?? '';
      if (home.isEmpty) return;
      final file = File(_configPath);
      if (!await file.exists()) return;
      final raw = jsonDecode(await file.readAsString());
      if (raw is Map<String, dynamic>) {
        final next = InteractionConfig.fromJson(raw);
        if (next != _config) {
          _config = next;
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  Future<void> update(InteractionConfig next, {bool persist = true}) async {
    if (_config != next) {
      _config = next;
      notifyListeners();
    }
    if (persist) {
      await _writeDisk(next);
    }
  }

  void applyFromRemoteJson(Map<String, dynamic> map) {
    final next = InteractionConfig.fromJson(map);
    if (next != _config) {
      _config = next;
      notifyListeners();
    }
  }

  Future<void> resetToDefaults() => update(InteractionConfig());

  Future<void> _writeDisk(InteractionConfig cfg) async {
    try {
      final home = Platform.environment['HOME'] ?? '';
      if (home.isEmpty) return;
      final target = File(_configPath);
      await target.parent.create(recursive: true);
      final tmp = File('$_configPath.tmp');
      await tmp.writeAsString(
        const JsonEncoder.withIndent('  ').convert(cfg.toJson()),
      );
      await tmp.rename(target.path);
    } catch (_) {}
  }
}
