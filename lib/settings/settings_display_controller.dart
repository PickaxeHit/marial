part of 'settings_controller.dart';

extension SettingsDisplayActions on SettingsController {
  // ---- Niri Display Controls ----

  Future<void> refreshDisplayOutputs() async {
    try {
      final res = await Process.run('niri', const ['msg', '-j', 'outputs'])
          .timeout(const Duration(milliseconds: 900));
      if (res.exitCode != 0) return;
      final decoded = jsonDecode(res.stdout as String);
      if (decoded is! Map) return;
      final list = <DisplayOutputInfo>[];
      for (final entry in decoded.entries) {
        final raw = entry.value;
        if (raw is! Map) continue;
        final name = (raw['name'] as String?) ?? '${entry.key}';
        final make = (raw['make'] as String?) ?? '';
        final model = (raw['model'] as String?) ?? '';
        final curIdx = (raw['current_mode'] as num?)?.toInt();
        final rawModes = raw['modes'] as List? ?? const [];
        final modes = <DisplayModeInfo>[];
        for (var i = 0; i < rawModes.length; i++) {
          final m = rawModes[i];
          if (m is! Map) continue;
          modes.add(DisplayModeInfo(
            index: i,
            width: (m['width'] as num?)?.toInt() ?? 0,
            height: (m['height'] as num?)?.toInt() ?? 0,
            refreshMhz: (m['refresh_rate'] as num?)?.toInt() ?? 60000,
            isPreferred: m['is_preferred'] as bool? ?? false,
          ));
        }
        final logical = raw['logical'];
        final enabled = logical is Map;
        final logicalMap = enabled ? logical : const {};
        list.add(DisplayOutputInfo(
          name: name,
          make: make,
          model: model,
          currentModeIndex: curIdx,
          modes: modes,
          isEnabled: enabled,
          scale: (logicalMap['scale'] as num?)?.toDouble() ?? 1.0,
          transform: (logicalMap['transform'] as String?) ?? 'Normal',
          logicalX: (logicalMap['x'] as num?)?.toInt() ?? 0,
          logicalY: (logicalMap['y'] as num?)?.toInt() ?? 0,
          logicalWidth: (logicalMap['width'] as num?)?.toInt() ?? 0,
          logicalHeight: (logicalMap['height'] as num?)?.toInt() ?? 0,
        ));
      }
      list.sort((a, b) {
        if (a.isInternal != b.isInternal) return a.isInternal ? -1 : 1;
        return a.name.compareTo(b.name);
      });
      var mirrorRunning = false;
      try {
        final pg = await Process.run('pgrep', const ['-x', 'wl-mirror'])
            .timeout(const Duration(milliseconds: 500));
        mirrorRunning = pg.exitCode == 0;
      } catch (_) {}
      _displayOutputs = list;
      _mirrorActive = mirrorRunning;
      _notify();
    } catch (_) {}
  }

  Future<void> _stopMirror() async {
    try {
      await Process.run('pkill', const ['-x', 'wl-mirror'])
          .timeout(const Duration(seconds: 2));
    } catch (_) {}
    _mirrorActive = false;
  }

  Future<void> setOutputEnabled(String outputName, bool enabled) async {
    try {
      await Process.run('niri', [
        'msg',
        'output',
        outputName,
        enabled ? 'on' : 'off',
      ]).timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  Future<void> setOutputPosition(String outputName, int x, int y) async {
    try {
      await Process.run('niri', [
        'msg',
        'output',
        outputName,
        'position',
        'set',
        '--',
        '$x',
        '$y',
      ]).timeout(const Duration(seconds: 2));
      await refreshDisplayOutputs();
    } catch (_) {}
  }

  /// Applies relative output positions normalized to origin `(0, 0)` so all
  /// coordinates are non-negative with `minX == 0` and `minY == 0`.
  Future<void> setOutputPositionsNormalized(
    Map<String, ({int x, int y})> positions,
  ) async {
    if (positions.isEmpty) return;

    final minX = positions.values.map((p) => p.x).reduce(math.min);
    final minY = positions.values.map((p) => p.y).reduce(math.min);
    final normalized = <String, ({int x, int y})>{
      for (final e in positions.entries)
        e.key: (x: e.value.x - minX, y: e.value.y - minY),
    };
    final currentByName = {for (final o in _displayOutputs) o.name: o};

    final changed = <MapEntry<String, ({int x, int y})>>[
      for (final entry in normalized.entries)
        if (currentByName[entry.key] == null ||
            currentByName[entry.key]!.logicalX != entry.value.x ||
            currentByName[entry.key]!.logicalY != entry.value.y)
          entry,
    ];
    if (changed.isEmpty) return;

    bool rectsOverlap(
      int ax,
      int ay,
      int aw,
      int ah,
      int bx,
      int by,
      int bw,
      int bh,
    ) =>
        ax < bx + bw && ax + aw > bx && ay < by + bh && ay + ah > by;

    try {
      // If moving 2+ outputs where a target position overlaps another output's
      // current rect (e.g. swapping left/right), park changed outputs at
      // disjoint temporary coordinates first so Niri never auto-pushes them.
      if (changed.length > 1) {
        var needsStage = false;
        for (final entry in changed) {
          final moving = currentByName[entry.key];
          if (moving == null) continue;
          for (final other in _displayOutputs) {
            if (other.name == entry.key || !other.isEnabled) continue;
            if (rectsOverlap(
              entry.value.x,
              entry.value.y,
              moving.layoutWidth,
              moving.layoutHeight,
              other.logicalX,
              other.logicalY,
              other.layoutWidth,
              other.layoutHeight,
            )) {
              needsStage = true;
              break;
            }
          }
          if (needsStage) break;
        }
        if (needsStage) {
          for (var i = 0; i < changed.length; i++) {
            await Process.run('niri', [
              'msg',
              'output',
              changed[i].key,
              'position',
              'set',
              '--',
              '${100000 + i * 10000}',
              '0',
            ]).timeout(const Duration(seconds: 2));
          }
        }
      }

      for (final entry in changed) {
        await Process.run('niri', [
          'msg',
          'output',
          entry.key,
          'position',
          'set',
          '--',
          '${entry.value.x}',
          '${entry.value.y}',
        ]).timeout(const Duration(seconds: 2));
      }
      await refreshDisplayOutputs();
    } catch (_) {}
  }

  Future<void> arrangeExternalRelative(
    DisplayPlacement placement, {
    DisplayCrossAlign align = DisplayCrossAlign.center,
  }) async {
    final internal = internalDisplay;
    final external = externalDisplay;
    if (internal == null || external == null) return;
    if (!internal.isEnabled || !external.isEnabled) return;

    final iw = internal.layoutWidth;
    final ih = internal.layoutHeight;
    final ew = external.layoutWidth;
    final eh = external.layoutHeight;
    if (iw <= 0 || ih <= 0 || ew <= 0 || eh <= 0) return;

    int alignOffset(int baseSpan, int otherSpan) => switch (align) {
          DisplayCrossAlign.start => 0,
          DisplayCrossAlign.center => ((baseSpan - otherSpan) / 2).round(),
          DisplayCrossAlign.end => baseSpan - otherSpan,
        };

    final Map<String, ({int x, int y})> next;
    switch (placement) {
      case DisplayPlacement.left:
        next = {
          external.name: (x: 0, y: alignOffset(ih, eh)),
          internal.name: (x: ew, y: 0),
        };
      case DisplayPlacement.right:
        next = {
          internal.name: (x: 0, y: 0),
          external.name: (x: iw, y: alignOffset(ih, eh)),
        };
      case DisplayPlacement.above:
        next = {
          external.name: (x: alignOffset(iw, ew), y: 0),
          internal.name: (x: 0, y: eh),
        };
      case DisplayPlacement.below:
        next = {
          internal.name: (x: 0, y: 0),
          external.name: (x: alignOffset(iw, ew), y: ih),
        };
    }
    await setOutputPositionsNormalized(next);
  }

  Future<void> setDisplayTopology(DisplayTopologyMode mode) async {
    final internal = internalDisplay;
    final external = externalDisplay;
    if (internal == null || external == null) return;

    await _stopMirror();

    switch (mode) {
      case DisplayTopologyMode.extend:
        for (final d in _displayOutputs) {
          if (!d.isEnabled) {
            await setOutputEnabled(d.name, true);
          }
        }
        await refreshDisplayOutputs();
        break;
      case DisplayTopologyMode.internalOnly:
        await setOutputEnabled(internal.name, true);
        for (final d in _displayOutputs) {
          if (d.name != internal.name) {
            await setOutputEnabled(d.name, false);
          }
        }
        await refreshDisplayOutputs();
        break;
      case DisplayTopologyMode.externalOnly:
        await setOutputEnabled(external.name, true);
        await setOutputEnabled(internal.name, false);
        await refreshDisplayOutputs();
        break;
      case DisplayTopologyMode.mirror:
        for (final d in _displayOutputs) {
          if (!d.isEnabled) {
            await setOutputEnabled(d.name, true);
          }
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
        try {
          final localMirror = File('/usr/local/bin/wl-mirror');
          final mirrorBin =
              localMirror.existsSync() ? localMirror.path : 'wl-mirror';
          await Process.start(
            mirrorBin,
            ['-b', 'auto', '--fullscreen-output', external.name, internal.name],
            mode: ProcessStartMode.detached,
          );
          _mirrorActive = true;
          try {
            await Process.run('niri', [
              'msg',
              'action',
              'focus-monitor',
              internal.name,
            ]).timeout(const Duration(seconds: 2));
          } catch (_) {}
        } catch (_) {
          _mirrorActive = false;
        }
        await Future<void>.delayed(const Duration(milliseconds: 250));
        await refreshDisplayOutputs();
        break;
    }
  }

  Future<void> setOutputMode(String outputName, DisplayModeInfo mode) async {
    try {
      await Process.run('niri', [
        'msg',
        'output',
        outputName,
        'mode',
        mode.modeArg,
      ]).timeout(const Duration(seconds: 2));
      await refreshDisplayOutputs();
    } catch (_) {}
  }

  Future<void> setOutputScale(String outputName, double scale) async {
    try {
      await Process.run('niri', [
        'msg',
        'output',
        outputName,
        'scale',
        scale.toStringAsFixed(2),
      ]).timeout(const Duration(seconds: 2));
      await refreshDisplayOutputs();
    } catch (_) {}
  }

  Future<void> setOutputTransform(String outputName, String transform) async {
    try {
      await Process.run('niri', [
        'msg',
        'output',
        outputName,
        'transform',
        transform.toLowerCase(),
      ]).timeout(const Duration(seconds: 2));
      await refreshDisplayOutputs();
    } catch (_) {}
  }

  static String _kdlTransform(String raw) {
    final lower = raw.trim().toLowerCase();
    return switch (lower) {
      'flipped90' || 'flipped-90' => 'flipped-90',
      'flipped180' || 'flipped-180' => 'flipped-180',
      'flipped270' || 'flipped-270' => 'flipped-270',
      '90' || '180' || '270' || 'flipped' || 'normal' => lower,
      _ => 'normal',
    };
  }

  static String _escapeKdlString(String value) =>
      value.replaceAll(r'\', r'\\').replaceAll('"', r'\"');

  /// Persists currently active display output settings into Niri's config
  /// (`~/.config/niri/marial-outputs.kdl`, included from `config.kdl`) while
  /// preserving previously saved entries for disconnected monitors.
  Future<void> persistDisplayOutputs() async {
    try {
      await refreshDisplayOutputs();
      if (_displayOutputs.isEmpty) return;

      final home = Platform.environment['HOME'];
      if (home == null || home.isEmpty) return;

      final marialDir = Directory('$home/.config/marial');
      if (!marialDir.existsSync()) {
        marialDir.createSync(recursive: true);
      }
      final stateFile = File('${marialDir.path}/niri_outputs.json');
      final saved = <String, Map<String, dynamic>>{};
      if (stateFile.existsSync()) {
        try {
          final decoded = jsonDecode(stateFile.readAsStringSync());
          if (decoded is Map) {
            for (final entry in decoded.entries) {
              if (entry.key is String && entry.value is Map) {
                saved[entry.key as String] =
                    Map<String, dynamic>.from(entry.value as Map);
              }
            }
          }
        } catch (_) {}
      }

      final enabledOutputs = _displayOutputs.where((o) => o.isEnabled).toList();
      final minX = enabledOutputs.isNotEmpty
          ? enabledOutputs.map((o) => o.logicalX).reduce(math.min)
          : 0;
      final minY = enabledOutputs.isNotEmpty
          ? enabledOutputs.map((o) => o.logicalY).reduce(math.min)
          : 0;

      for (final o in _displayOutputs) {
        final prev = saved[o.name] ?? <String, dynamic>{};
        final next = <String, dynamic>{
          ...prev,
          'enabled': o.isEnabled,
        };
        if (o.currentMode != null) {
          next['mode'] = o.currentMode!.modeArg;
        }
        if (o.isEnabled) {
          next['scale'] = double.parse(o.scale.toStringAsFixed(2));
          next['transform'] = _kdlTransform(o.transform);
          next['x'] = o.logicalX - minX;
          next['y'] = o.logicalY - minY;
        }
        saved[o.name] = next;
      }

      final tmpState = File('${stateFile.path}.tmp');
      tmpState.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(saved),
      );
      tmpState.renameSync(stateFile.path);

      final niriDir = Directory('$home/.config/niri');
      if (!niriDir.existsSync()) {
        niriDir.createSync(recursive: true);
      }

      final buf = StringBuffer()
        ..writeln('// Managed by Marial display settings. Changes here may be overwritten.');
      final names = saved.keys.toList()..sort();
      for (final name in names) {
        final cfg = saved[name]!;
        final enabled = cfg['enabled'] != false;
        final mode = cfg['mode'] as String?;
        final scaleNum = cfg['scale'] as num?;
        final transform = cfg['transform'] as String?;
        final xNum = cfg['x'] as num?;
        final yNum = cfg['y'] as num?;

        buf.writeln();
        buf.writeln('output "${_escapeKdlString(name)}" {');
        if (!enabled) {
          buf.writeln('    off');
        }
        if (mode != null && mode.isNotEmpty) {
          buf.writeln('    mode "${_escapeKdlString(mode)}"');
        }
        if (scaleNum != null && scaleNum > 0) {
          final s = scaleNum.toDouble();
          final scaleStr = s == s.roundToDouble()
              ? s.toStringAsFixed(1)
              : s.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
          buf.writeln('    scale $scaleStr');
        }
        if (transform != null && transform.isNotEmpty) {
          buf.writeln('    transform "${_kdlTransform(transform)}"');
        }
        if (xNum != null && yNum != null) {
          buf.writeln('    position x=${xNum.round()} y=${yNum.round()}');
        }
        buf.writeln('}');
      }

      final outputsFile = File('${niriDir.path}/marial-outputs.kdl');
      final tmpOutputs = File('${outputsFile.path}.tmp');
      tmpOutputs.writeAsStringSync(buf.toString());
      tmpOutputs.renameSync(outputsFile.path);

      final configFile = File('${niriDir.path}/config.kdl');
      if (configFile.existsSync()) {
        final content = configFile.readAsStringSync();
        final hasInclude = RegExp(
          r'^\s*include\s+"marial-outputs\.kdl"',
          multiLine: true,
        ).hasMatch(content);
        if (!hasInclude) {
          final sep = content.endsWith('\n') ? '\n' : '\n\n';
          configFile.writeAsStringSync(
            '$content$sep// Persisted display output settings managed by Marial.\ninclude "marial-outputs.kdl"\n',
          );
        }
      }
    } catch (_) {}
  }
}
