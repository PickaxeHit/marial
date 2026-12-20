import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../l10n/l10n.dart';
import '../../services/fcitx5_service.dart';
import '../../ui/widgets/marial_button_group.dart';
import '../../ui/widgets/marial_shortcut_recorder.dart';
import '../../ui/widgets/marial_slider.dart';
import '../settings_controller.dart';
import '../widgets/expressive_widgets.dart';

class ImeSettingsPage extends StatefulWidget {
  const ImeSettingsPage({
    super.key,
    required this.controller,
    this.onBackToSystem,
  });

  final SettingsController controller;
  final VoidCallback? onBackToSystem;

  @override
  State<ImeSettingsPage> createState() => _ImeSettingsPageState();
}

class _ImeSettingsPageState extends State<ImeSettingsPage> {
  static const _hiddenAddons = {
    'core',
    'dbus',
    'wayland',
    'waylandim',
    'xcb',
    'xim',
    'ibusfrontend',
    'fcitx4frontend',
    'dbusfrontend',
    'classicui',
    'marialui',
    'testui',
    'testim',
    'testfrontend',
    'notificationitem',
    'notifications',
    'keyboard',
  };

  Future<void> _openSchemaConfigDialog(String uri, String title) async {
    final svc = widget.controller.fcitx5Service;
    final doc = await svc.getConfig(uri);
    if (!mounted || doc == null) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => _FcitxConfigEditorDialog(
        title: title,
        doc: doc,
        onSave: (updated) => svc.setConfig(uri, updated),
      ),
    );
    await svc.refresh(loadAvailable: true);
  }

  Future<void> _showAddMethodDialog() async {
    final l10n = AppLocalizations.of(context);
    final svc = widget.controller.fcitx5Service;
    if (svc.current.availableMethods.isEmpty) {
      await svc.refresh(loadAvailable: true);
    }
    if (!mounted) return;
    final snap = svc.current;
    final existingIds = snap.groupItems.map((e) => e.uniqueName).toSet();
    final all = snap.availableMethods
        .where((m) => !existingIds.contains(m.uniqueName))
        .toList(growable: false);

    final queryCtrl = TextEditingController();
    final picked = await showDialog<FcitxInputMethodInfo>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final q = queryCtrl.text.trim().toLowerCase();
          final filtered = q.isEmpty
              ? all
              : all.where((m) {
                  return m.displayName.toLowerCase().contains(q) ||
                      m.name.toLowerCase().contains(q) ||
                      m.uniqueName.toLowerCase().contains(q) ||
                      m.langCode.toLowerCase().contains(q);
                }).toList(growable: false);
          return AlertDialog(
            title: Text(l10n.settingsImeAddMethod),
            content: SizedBox(
              width: 420,
              height: 400,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: queryCtrl,
                    autofocus: true,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      hintText: l10n.settingsImeSearchHint,
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              l10n.settingsNoSearchResults,
                              style: TextStyle(
                                color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (ctx, idx) {
                              final item = filtered[idx];
                              return ListTile(
                                dense: true,
                                leading: Container(
                                  width: 32,
                                  height: 32,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: Theme.of(ctx)
                                        .colorScheme
                                        .surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    item.shortBadge,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  item.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  [
                                    if (item.langCode.isNotEmpty) item.langCode,
                                    item.uniqueName,
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () => Navigator.of(ctx).pop(item),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(l10n.qsActionCancel),
              ),
            ],
          );
        },
      ),
    );
    queryCtrl.dispose();
    if (picked != null) {
      await svc.addInputMethod(picked.uniqueName);
    }
  }

  Future<void> _showEditLayoutDialog(
    FcitxGroupItem item,
    FcitxInputMethodInfo? info,
  ) async {
    final l10n = AppLocalizations.of(context);
    final ctrl = TextEditingController(text: item.layout);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(info?.displayName ?? item.uniqueName),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: l10n.settingsImeLayoutOverride,
            hintText: l10n.settingsImeLayoutHint,
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.qsActionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.settingsActionSave),
          ),
        ],
      ),
    );
    if (saved == true) {
      await widget.controller.fcitx5Service
          .updateInputMethodLayout(item.uniqueName, ctrl.text);
    }
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final c = widget.controller;
    final snap = c.fcitx5;
    final popupCfg = snap.popupConfig;
    final userAddons = snap.addons
        .where((a) =>
            !_hiddenAddons.contains(a.uniqueName) &&
            (a.category == 3 || a.category == 0))
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpressivePageHeader(
          title: l10n.settingsSystemIme,
          subtitle: l10n.settingsCatSystem,
          onBack: widget.onBackToSystem,
        ),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveHighlightPulse(
              targetId: 'ime',
              isDefault: true,
              child: ExpressiveSwitchTile(
                leadingIcon: Icons.keyboard_alt_rounded,
                title: l10n.settingsImeEnabled,
                subtitle: !snap.available
                    ? l10n.settingsImeUnavailable
                    : '${snap.currentImInfo?.displayName ?? snap.currentIm} (${snap.currentShortBadge})',
                value: snap.available && snap.isImeActive,
                enabled: snap.available,
                onChanged: (v) => unawaited(c.fcitx5Service.setActive(v)),
              ),
            ),
            ExpressivePreferenceTile(
              leadingIcon: Icons.tune_rounded,
              title: l10n.settingsImeGlobalConfig,
              subtitle: l10n.settingsImeGlobalConfigSub,
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
              onTap: snap.available
                  ? () => unawaited(
                        _openSchemaConfigDialog(
                          'fcitx://config/global',
                          l10n.settingsImeGlobalConfig,
                        ),
                      )
                  : null,
            ),
            ExpressivePreferenceTile(
              leadingIcon: Icons.refresh_rounded,
              title: l10n.settingsImeReload,
              subtitle: snap.available
                  ? '${snap.currentGroup} · ${snap.defaultLayout}'
                  : l10n.settingsImeUnavailable,
              onTap: snap.available
                  ? () => unawaited(c.fcitx5Service.reloadConfig())
                  : null,
            ),
          ],
        ),
        ExpressiveSectionLabel(
          label: l10n.settingsImeActiveGroup,
          trailing: snap.available
              ? IconButton.filledTonal(
                  tooltip: l10n.settingsImeAddMethod,
                  onPressed: () => unawaited(_showAddMethodDialog()),
                  icon: const Icon(Icons.add_rounded, size: 20),
                )
              : null,
        ),
        if (!snap.available)
          ExpressiveSettingsGroup(
            children: [
              ExpressivePreferenceTile(
                leadingIcon: Icons.info_outline_rounded,
                title: l10n.settingsImeUnavailable,
              ),
            ],
          )
        else if (snap.groupItems.isEmpty)
          ExpressiveSettingsGroup(
            children: [
              ExpressivePreferenceTile(
                leadingIcon: Icons.keyboard_rounded,
                title: l10n.settingsNoSearchResults,
              ),
            ],
          )
        else
          ExpressiveSettingsGroup(
            children: [
              for (var i = 0; i < snap.groupItems.length; i++)
                _buildMethodCard(
                  context,
                  scheme,
                  l10n,
                  snap,
                  snap.groupItems[i],
                  i,
                ),
            ],
          ),
        ExpressiveSectionLabel(label: l10n.settingsImePopupSection),
        ExpressiveSettingsGroup(
          children: [
            ExpressiveSwitchTile(
              leadingIcon: Icons.chat_bubble_outline_rounded,
              title: l10n.settingsImePopupEnabled,
              subtitle: l10n.settingsImePopupEnabledSub,
              value: popupCfg.enabled,
              onChanged: (v) => unawaited(
                c.fcitx5Service.savePopupConfig(popupCfg.copyWith(enabled: v)),
              ),
            ),
            ExpressiveSegmentCard(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.settingsImePopupDirection,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 10),
                    MarialButtonGroup<bool>(
                      options: [
                        MarialButtonGroupOption(
                          value: false,
                          label: l10n.settingsImePopupHorizontal,
                        ),
                        MarialButtonGroupOption(
                          value: true,
                          label: l10n.settingsImePopupVertical,
                        ),
                      ],
                      selected: popupCfg.vertical,
                      onChanged: (v) => unawaited(
                        c.fcitx5Service.savePopupConfig(
                          popupCfg.copyWith(vertical: v),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ExpressiveSegmentCard(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.settingsImePageSize,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          '${popupCfg.pageSize}',
                          style: TextStyle(
                            color: scheme.primary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    MarialSlider(
                      value: ((popupCfg.pageSize - 3) / 7.0).clamp(0.0, 1.0),
                      divisions: 7,
                      showValueIndicator: true,
                      inactiveColor: scheme.surfaceContainerHighest,
                      valueIndicatorFormatter: (v) =>
                          '${(3 + v * 7).round().clamp(3, 10)}',
                      onChanged: (v) {
                        final size = (3 + v * 7).round().clamp(3, 10);
                        if (size != popupCfg.pageSize) {
                          unawaited(
                            c.fcitx5Service.savePopupConfig(
                              popupCfg.copyWith(pageSize: size),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (snap.available && userAddons.isNotEmpty) ...[
          ExpressiveSectionLabel(label: l10n.settingsImeAddons),
          ExpressiveSettingsGroup(
            children: [
              for (final addon in userAddons)
                ExpressiveSegmentCard(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                addon.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              if (addon.comment.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  addon.comment,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (addon.configurable && addon.enabled)
                          IconButton(
                            tooltip: l10n.settingsImeConfigure,
                            onPressed: () => unawaited(
                              _openSchemaConfigDialog(
                                'fcitx://config/addon/${addon.uniqueName}',
                                addon.name,
                              ),
                            ),
                            icon: Icon(
                              Icons.tune_rounded,
                              size: 19,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        Switch(
                          value: addon.enabled,
                          onChanged: (v) => unawaited(
                            c.fcitx5Service
                                .setAddonEnabled(addon.uniqueName, v),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildMethodCard(
    BuildContext context,
    ColorScheme scheme,
    AppLocalizations l10n,
    Fcitx5Snapshot snap,
    FcitxGroupItem item,
    int index,
  ) {
    final svc = widget.controller.fcitx5Service;
    final info = snap.infoFor(item.uniqueName);
    final isCurrent = snap.currentIm == item.uniqueName;
    final badge = info?.shortBadge ??
        (item.uniqueName.length <= 2
            ? item.uniqueName.toUpperCase()
            : item.uniqueName.substring(0, 2).toUpperCase());
    final subtitleParts = <String>[
      if (info != null && info.langCode.isNotEmpty) info.langCode,
      if (item.layout.isNotEmpty) item.layout else snap.defaultLayout,
    ];

    return ExpressiveSegmentCard(
      selected: isCurrent,
      onTap: () => unawaited(svc.setCurrentIm(item.uniqueName)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isCurrent
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerHighest.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Text(
                badge,
                style: TextStyle(
                  color: isCurrent
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    info?.displayName ?? item.uniqueName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitleParts.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitleParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isCurrent
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (info != null && info.configurable && !info.isDirectKeyboard)
              IconButton(
                tooltip: l10n.settingsImeConfigure,
                onPressed: () => unawaited(
                  _openSchemaConfigDialog(
                    'fcitx://config/inputmethod/${item.uniqueName}',
                    info.displayName,
                  ),
                ),
                icon: Icon(
                  Icons.settings_outlined,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            IconButton(
              tooltip: l10n.settingsImeLayoutOverride,
              onPressed: () => unawaited(_showEditLayoutDialog(item, info)),
              icon: Icon(
                Icons.keyboard_outlined,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (index > 0)
              IconButton(
                onPressed: () =>
                    unawaited(svc.reorderInputMethod(index, index - 1)),
                icon: Icon(
                  Icons.arrow_upward_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            if (index < snap.groupItems.length - 1)
              IconButton(
                onPressed: () =>
                    unawaited(svc.reorderInputMethod(index, index + 1)),
                icon: Icon(
                  Icons.arrow_downward_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            if (snap.groupItems.length > 1)
              IconButton(
                onPressed: () =>
                    unawaited(svc.removeInputMethod(item.uniqueName)),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: scheme.error,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FcitxConfigEditorDialog extends StatefulWidget {
  const _FcitxConfigEditorDialog({
    required this.title,
    required this.doc,
    required this.onSave,
  });

  final String title;
  final FcitxConfigDocument doc;
  final Future<bool> Function(Map<String, dynamic> updated) onSave;

  @override
  State<_FcitxConfigEditorDialog> createState() =>
      _FcitxConfigEditorDialogState();
}

class _FcitxConfigEditorDialogState extends State<_FcitxConfigEditorDialog> {
  late Map<String, dynamic> _values;
  final Map<String, TextEditingController> _textCtrls = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _values = _deepCopyMap(widget.doc.values);
  }

  @override
  void dispose() {
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  static Map<String, dynamic> _deepCopyMap(Map<String, dynamic> src) {
    final out = <String, dynamic>{};
    for (final e in src.entries) {
      if (e.value is Map) {
        out[e.key] = _deepCopyMap(Map<String, dynamic>.from(e.value as Map));
      } else if (e.value is List) {
        out[e.key] = List<dynamic>.from(e.value as List);
      } else {
        out[e.key] = e.value;
      }
    }
    return out;
  }

  dynamic _readPath(List<String> path) {
    dynamic cur = _values;
    for (final seg in path) {
      if (cur is Map && cur.containsKey(seg)) {
        cur = cur[seg];
      } else {
        return null;
      }
    }
    return cur;
  }

  void _writePath(List<String> path, dynamic value) {
    Map<String, dynamic> cur = _values;
    for (var i = 0; i < path.length - 1; i++) {
      final seg = path[i];
      if (cur[seg] is! Map<String, dynamic>) {
        cur[seg] = <String, dynamic>{};
      }
      cur = cur[seg] as Map<String, dynamic>;
    }
    cur[path.last] = value;
  }

  TextEditingController _ctrlFor(String key, String initial) {
    return _textCtrls.putIfAbsent(
      key,
      () => TextEditingController(text: initial),
    );
  }

  String _formatListValue(dynamic val) {
    if (val is Map) {
      final keys = val.keys.map((k) => int.tryParse('$k') ?? 0).toList()..sort();
      return [
        for (final k in keys)
          if ('${val['$k'] ?? ''}'.isNotEmpty) '${val['$k']}',
      ].join(', ');
    }
    if (val is List) {
      return val.map((e) => '$e').where((e) => e.isNotEmpty).join(', ');
    }
    return '${val ?? ''}';
  }

  Map<String, dynamic> _parseListValue(String raw) {
    final parts = raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) return <String, dynamic>{};
    return {
      for (var i = 0; i < parts.length; i++) '$i': parts[i],
    };
  }

  List<Widget> _buildGroupWidgets(
    BuildContext context,
    String groupType,
    List<String> prefixPath,
  ) {
    final opts = widget.doc.groups[groupType];
    if (opts == null) return const [];
    final scheme = Theme.of(context).colorScheme;
    final widgets = <Widget>[];
    var hasRowInSection = false;

    void addRow(Widget row) {
      if (hasRowInSection) {
        widgets.add(
          Divider(
            height: 1,
            color: scheme.outlineVariant.withValues(alpha: 0.28),
          ),
        );
      }
      widgets.add(row);
      hasRowInSection = true;
    }

    for (final opt in opts) {
      final path = [...prefixPath, opt.name];
      final pathKey = path.join('/');

      // Nested config section (e.g. Hotkey$HotkeyConfig, Behavior$BehaviorConfig)
      if (widget.doc.groups.containsKey(opt.type)) {
        final subWidgets = _buildGroupWidgets(context, opt.type, path);
        if (subWidgets.isEmpty) continue;
        widgets.add(
          Padding(
            padding: EdgeInsets.only(
              top: widgets.isEmpty ? 4 : 18,
              bottom: 6,
            ),
            child: Text(
              opt.description,
              style: TextStyle(
                color: scheme.primary,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ),
        );
        widgets.addAll(subWidgets);
        hasRowInSection = false;
        continue;
      }

      final curVal = _readPath(path);
      if (opt.type == 'Boolean') {
        final boolVal = '$curVal'.toLowerCase() == 'true';
        addRow(
          SwitchListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 2),
            title: Text(opt.description, style: const TextStyle(fontSize: 13.5)),
            value: boolVal,
            onChanged: (v) {
              setState(() => _writePath(path, v ? 'True' : 'False'));
            },
          ),
        );
      } else if (opt.type == 'Enum' && opt.enumValues.isNotEmpty) {
        final strVal = opt.enumValues.contains('$curVal')
            ? '$curVal'
            : opt.enumValues.first;
        addRow(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: DropdownButtonFormField<String>(
              initialValue: strVal,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: opt.description,
                isDense: true,
              ),
              items: [
                for (final ev in opt.enumValues)
                  DropdownMenuItem(
                    value: ev,
                    child: Text(
                      opt.enumLabels[ev] ?? ev,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _writePath(path, v));
              },
            ),
          ),
        );
      } else if (opt.type == 'Integer') {
        final ctrl = _ctrlFor(pathKey, '${curVal ?? ''}');
        addRow(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: opt.description,
                helperText: (opt.intMin != null && opt.intMax != null)
                    ? '${opt.intMin} .. ${opt.intMax}'
                    : null,
                isDense: true,
              ),
              onChanged: (v) {
                final parsed = int.tryParse(v.trim());
                if (parsed != null) {
                  final clamped = (opt.intMin != null && opt.intMax != null)
                      ? parsed.clamp(opt.intMin!, opt.intMax!)
                      : parsed;
                  _writePath(path, '$clamped');
                }
              },
            ),
          ),
        );
      } else if (opt.type == 'Key' || opt.type == 'List|Key') {
        final l10n = AppLocalizations.of(context);
        final isMulti = opt.type == 'List|Key';
        final currentList = isMulti
            ? _formatListValue(curVal)
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList(growable: false)
            : ('${curVal ?? ''}'.trim().isEmpty
                ? const <String>[]
                : ['${curVal ?? ''}'.trim()]);
        addRow(
          MarialShortcutField(
            label: opt.description,
            shortcuts: currentList,
            multi: isMulti,
            captureLabel: l10n.settingsShortcutCapture,
            emptyLabel: l10n.settingsShortcutUnset,
            pressHint: l10n.settingsShortcutPressHint,
            capturedHint: l10n.settingsShortcutCapturedHint,
            cancelLabel: l10n.qsActionCancel,
            retryLabel: l10n.settingsShortcutRetry,
            confirmLabel: l10n.settingsShortcutConfirm,
            onChanged: (next) {
              setState(() {
                if (isMulti) {
                  _writePath(
                    path,
                    next.isEmpty
                        ? ''
                        : {for (var i = 0; i < next.length; i++) '$i': next[i]},
                  );
                } else {
                  _writePath(path, next.isEmpty ? '' : next.first);
                }
              });
            },
          ),
        );
      } else if (opt.type.startsWith('List|')) {
        final ctrl = _ctrlFor(pathKey, _formatListValue(curVal));
        addRow(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: TextField(
              controller: ctrl,
              decoration: InputDecoration(
                labelText: opt.description,
                isDense: true,
              ),
              onChanged: (v) {
                final parsed = _parseListValue(v);
                _writePath(path, parsed.isEmpty ? '' : parsed);
              },
            ),
          ),
        );
      } else if (opt.type == 'String') {
        final ctrl = _ctrlFor(pathKey, '${curVal ?? ''}');
        addRow(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: TextField(
              controller: ctrl,
              decoration: InputDecoration(
                labelText: opt.description,
                isDense: true,
              ),
              onChanged: (v) => _writePath(path, v.trim()),
            ),
          ),
        );
      }
    }

    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = _buildGroupWidgets(context, widget.doc.rootType, const []);

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 480,
        height: 460,
        child: items.isEmpty
            ? Center(child: Text(l10n.settingsNoSearchResults))
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: items,
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.qsActionCancel),
        ),
        FilledButton(
          onPressed: _saving
              ? null
              : () async {
                  setState(() => _saving = true);
                  await widget.onSave(_values);
                  if (context.mounted) Navigator.of(context).pop();
                },
          child: Text(l10n.settingsActionSave),
        ),
      ],
    );
  }
}
