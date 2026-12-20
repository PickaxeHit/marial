import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/host_window_service.dart';
import '../services/notification_service.dart';
import 'bar_mode_controller.dart';
import 'popover_controller.dart';

/// Controls the top-center Clock Island popover (Notification Center +
/// Interactive Month Calendar).
class ClockPanelController extends ChangeNotifier {
  ClockPanelController(
    HostWindowService windowService,
    BarModeController barModeController, {
    required this.notificationService,
  }) : popover = PopoverController(
          appId: 'marial-clock-panel',
          windowService: windowService,
          barModeController: barModeController,
          usePopup: true,
          layer: 'overlay',
          fullScreen: false,
          keepWarm: false,
          anchors: const ['top'],
          marginLeft: 0,
          marginRight: 0,
          gap: 8,
          animDuration: const Duration(milliseconds: 160),
          initialWidth: panelWidth.round(),
          initialHeight: panelHeight.round(),
        );

  static const double panelWidth = 668;
  static const double panelHeight = 446;

  final PopoverController popover;
  final NotificationService notificationService;

  bool get isOpen => popover.isVisible;
  bool isOpenOn(String? output) => popover.isOpenOn(output);
  int? get viewId => popover.viewId;

  void start() {
    popover.addListener(_forward);
    notificationService.addListener(_forward);
  }

  void _forward() => notifyListeners();

  Future<void> togglePanel({String? output, int parentView = 0}) async {
    if (popover.isOpen && output != null && !popover.isOpenOn(output)) {
      await popover.close();
    }
    if (!popover.isOpen) {
      notificationService.markAllRead();
    }
    await popover.toggle(
      width: panelWidth.round(),
      height: panelHeight.round(),
      output: output,
      parentView: parentView,
    );
  }

  Future<void> openPanel() async {
    if (popover.isOpen) return;
    await togglePanel();
  }

  Future<void> closePanel() => popover.close();

  void handleViewClosed(int viewId) => popover.handleViewClosed(viewId);

  Future<void> applyBlur() async {
    popover.setBlurRegion(
      x: 0,
      y: popover.surfaceTopInset,
      width: panelWidth.round(),
      height: panelHeight.round(),
      radius: 26,
    );
  }

  @override
  void dispose() {
    popover.removeListener(_forward);
    notificationService.removeListener(_forward);
    popover.dispose();
    super.dispose();
  }
}
