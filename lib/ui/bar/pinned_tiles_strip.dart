import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import '../../services/interaction_preferences.dart';
import '../../state/quick_settings_controller.dart';
import '../theme/marial_theme.dart';
import '../widgets/marial_animated_icons.dart';
import '../widgets/marial_interaction.dart';

class PinnedTilesStrip extends StatelessWidget {
  const PinnedTilesStrip({
    super.key,
    required this.controller,
    required this.compact,
  });

  final QuickSettingsController controller;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final pillSize = compact ? 28.0 : 32.0;
    final hitHeight = compact ? 34.0 : 38.0;
    final gap = compact ? 4.0 : 5.0;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final tiles = controller.pinnedBarTiles;
        final stride = pillSize + gap;
        final stripWidth = tiles.isEmpty
            ? 0.0
            : tiles.length * pillSize + (tiles.length - 1) * gap;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: MarialTheme.motionCurve,
          width: stripWidth,
          height: hitHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < tiles.length; i++)
                AnimatedPositioned(
                  key: ValueKey('bar-tile-pos-${tiles[i].key}'),
                  duration: const Duration(milliseconds: 180),
                  curve: MarialTheme.motionCurve,
                  left: i * stride,
                  top: 0,
                  width: pillSize,
                  height: hitHeight,
                  child: DragTarget<String>(
                    onWillAcceptWithDetails: (details) =>
                        details.data != tiles[i].key &&
                        tiles.any((t) => t.key == details.data),
                    onMove: (details) =>
                        controller.reorderTile(details.data, tiles[i].key),
                    onAcceptWithDetails: (details) =>
                        controller.reorderTile(details.data, tiles[i].key),
                    builder: (context, _, _) => _PinnedTileBarButton(
                      key: ValueKey('bar-tile-${tiles[i].key}'),
                      controller: controller,
                      config: tiles[i],
                      compact: compact,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _PinnedTileBarButton extends StatefulWidget {
  const _PinnedTileBarButton({
    super.key,
    required this.controller,
    required this.config,
    required this.compact,
  });

  final QuickSettingsController controller;
  final QsTileConfig config;
  final bool compact;

  @override
  State<_PinnedTileBarButton> createState() => _PinnedTileBarButtonState();
}

class _PinnedTileBarButtonState extends State<_PinnedTileBarButton> {
  PointerDeviceKind _lastPointerKind = PointerDeviceKind.mouse;
  Offset? _touchDragOrigin;
  bool _touchDragged = false;
  bool _hovered = false;
  bool _pressed = false;

  void _trigger({bool alt = false}) {
    unawaited(
      widget.controller.triggerPinnedBarTile(widget.config.key, alt: alt),
    );
  }

  Widget _buildTileIcon(Color color, double size) {
    final c = widget.controller;
    final builtin = widget.config.builtinId;
    if (builtin == null) {
      return Icon(c.barTileIcon(widget.config), size: size, color: color);
    }
    switch (builtin) {
      case QuickTileId.internet:
        final activeNet = c.activeInternet;
        final isEth = activeNet != null &&
            (activeNet.id.startsWith('eth:') ||
                activeNet.id.startsWith('eth-'));
        if (isEth) {
          return Icon(
            Icons.settings_ethernet_rounded,
            size: size,
            color: color,
          );
        }
        return AnimatedWifiIcon(
          enabled: c.wifiEnabled,
          scanning: c.isScanning(QuickTileId.internet) &&
              c.connectedInternets.isEmpty,
          connected: c.connectedInternets.isNotEmpty,
          size: size,
          color: color,
        );
      case QuickTileId.bluetooth:
        return AnimatedBluetoothIcon(
          enabled: c.bluetoothEnabled,
          scanning: c.isScanning(QuickTileId.bluetooth) &&
              c.connectedBluetooths.isEmpty,
          connected: c.connectedBluetooths.isNotEmpty,
          size: size,
          color: color,
        );
      case QuickTileId.proxy:
        return Icon(Icons.public_rounded, size: size, color: color);
      case QuickTileId.dnd:
        return AnimatedDndIcon(
          enabled: c.dndEnabled,
          size: size,
          color: color,
        );
      case QuickTileId.darkTheme:
        return AnimatedDarkModeIcon(
          enabled: c.darkThemeEnabled,
          size: size,
          color: color,
        );
      case QuickTileId.autoRotate:
        return AnimatedAutoRotateIcon(
          enabled: c.hasAccelerometer && c.autoRotateEnabled,
          size: size,
          color: color,
        );
      case QuickTileId.nightLight:
        return AnimatedNightLightIcon(
          enabled: c.hasNightLight && c.nightLightEnabled,
          size: size,
          color: color,
        );
      case QuickTileId.battery:
        return VerticalBatterySymbolIcon(
          percent: c.batteryPercent ?? 100,
          charging: c.batteryCharging,
          powerProfile: c.activePowerProfile,
          size: size,
          color: color,
        );
      case QuickTileId.audio:
        return AnimatedVolumeIcon(
          volume: c.volume,
          muted: c.muted || c.volume <= 0.01,
          size: size,
          color: color,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pillSize = widget.compact ? 28.0 : 32.0;
    final hitHeight = widget.compact ? 34.0 : 38.0;
    final iconSize = widget.compact ? 16.0 : 18.0;
    final unavailable = widget.controller.isBarTileUnavailable(widget.config);
    final active =
        !unavailable && widget.controller.isBarTileActive(widget.config);
    final iconColor = unavailable
        ? scheme.onSurface.withValues(alpha: 0.38)
        : (active ? scheme.onPrimaryContainer : scheme.onSurface);

    final Color bg;
    if (active) {
      bg = scheme.primaryContainer;
    } else if (_pressed && !unavailable) {
      bg = scheme.primary.withValues(alpha: 0.16);
    } else if (_hovered && !unavailable) {
      bg = scheme.primary.withValues(alpha: 0.10);
    } else {
      bg = Colors.transparent;
    }

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        setState(() {
          _lastPointerKind = e.kind;
          if (!unavailable) _pressed = true;
        });
      },
      onPointerUp: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      onPointerCancel: (_) {
        if (_pressed) setState(() => _pressed = false);
      },
      child: ListenableBuilder(
        listenable: MarialInteractionPreferences.instance,
        builder: (context, _) {
          final cfg = MarialInteractionPreferences.instance.config;
          final mouseSecondary =
              cfg.rightClickSecondary ? () => _trigger(alt: true) : null;

          final buttonCore = MouseRegion(
            cursor: unavailable
                ? SystemMouseCursors.basic
                : SystemMouseCursors.click,
            onEnter: (_) {
              if (!_hovered) setState(() => _hovered = true);
            },
            onExit: (_) {
              if (_hovered || _pressed) {
                setState(() {
                  _hovered = false;
                  _pressed = false;
                });
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: unavailable ? null : () => _trigger(),
              onSecondaryTap: mouseSecondary,
              child: SizedBox(
                width: pillSize,
                height: hitHeight,
                child: Center(
                  child: AnimatedScale(
                    scale: (_pressed && !unavailable) ? 0.92 : 1.0,
                    duration: const Duration(milliseconds: 80),
                    curve: Curves.easeOut,
                    child: AnimatedContainer(
                      duration: MarialTheme.shortMotion,
                      curve: MarialTheme.motionCurve,
                      width: pillSize,
                      height: pillSize,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(pillSize / 2),
                      ),
                      child: Center(
                        child: _buildTileIcon(iconColor, iconSize),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

          final feedback = Material(
            color: scheme.surfaceContainerHighest,
            elevation: 6,
            borderRadius: BorderRadius.circular(pillSize / 2),
            child: SizedBox(
              width: pillSize,
              height: pillSize,
              child: Center(
                child: _buildTileIcon(scheme.primary, iconSize),
              ),
            ),
          );

          if (isMarialTouchOrStylus(_lastPointerKind)) {
            return LongPressDraggable<String>(
              data: widget.config.key,
              delay: cfg.longPressDuration,
              onDragStarted: () {
                _touchDragOrigin = null;
                _touchDragged = false;
                if (_pressed) setState(() => _pressed = false);
              },
              onDragUpdate: (details) {
                _touchDragOrigin ??= details.globalPosition;
                if ((details.globalPosition - _touchDragOrigin!).distance > 8) {
                  _touchDragged = true;
                }
              },
              onDraggableCanceled: (_, _) {
                final wasDragged = _touchDragged;
                _touchDragOrigin = null;
                _touchDragged = false;
                if (!wasDragged && cfg.touchLongPressSecondary) {
                  _trigger(alt: true);
                }
              },
              onDragEnd: (_) {
                _touchDragOrigin = null;
                _touchDragged = false;
              },
              feedback: feedback,
              childWhenDragging: Opacity(opacity: 0.3, child: buttonCore),
              child: buttonCore,
            );
          }

          return Draggable<String>(
            data: widget.config.key,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            onDragStarted: () {
              if (_pressed) setState(() => _pressed = false);
            },
            feedback: feedback,
            childWhenDragging: Opacity(opacity: 0.3, child: buttonCore),
            child: buttonCore,
          );
        },
      ),
    );
  }
}
