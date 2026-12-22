import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Tracks per-view dirty state so [RendererBinding.drawFrame] only calls
/// [RenderView.compositeFrame] on views whose render tree actually changed.
///
/// In a multi-view Wayland desktop shell (top bar + 2560x1440 static wallpaper
/// + transient popovers), Flutter's default [RendererBinding.drawFrame]
/// composites every attached [RenderView] on every frame even when only one
/// popover is animating. Skipping unchanged views eliminates wasted Vulkan
/// swapchain acquires, Skia rasterization, and Wayland commits while keeping
/// the animating view at full native refresh rate.
mixin SelectiveCompositeBinding on RendererBinding {
  final Set<int> _trackedViewIds = <int>{};
  final Set<int> _dirtyViewIds = <int>{};
  final Set<int> _compositedViewIds = <int>{};
  final Map<int, (ui.Size, double)> _lastViewMetrics = <int, (ui.Size, double)>{};
  bool _forceCompositeAll = true;

  void registerTrackedView(int viewId) {
    _trackedViewIds.add(viewId);
    _dirtyViewIds.add(viewId);
  }

  void unregisterTrackedView(int viewId) {
    _trackedViewIds.remove(viewId);
    _dirtyViewIds.remove(viewId);
  }

  void markViewDirty(int viewId) {
    _dirtyViewIds.add(viewId);
  }

  void markAllViewsDirty() {
    _forceCompositeAll = true;
  }

  @override
  void addRenderView(RenderView view) {
    super.addRenderView(view);
    _dirtyViewIds.add(view.flutterView.viewId);
  }

  @override
  void removeRenderView(RenderView view) {
    final id = view.flutterView.viewId;
    _dirtyViewIds.remove(id);
    _compositedViewIds.remove(id);
    _lastViewMetrics.remove(id);
    super.removeRenderView(view);
  }

  @override
  void handleMetricsChanged() {
    for (final RenderView renderView in renderViews) {
      final fv = renderView.flutterView;
      final current = (fv.physicalSize, fv.devicePixelRatio);
      if (_lastViewMetrics[fv.viewId] != current) {
        _dirtyViewIds.add(fv.viewId);
      }
    }
    super.handleMetricsChanged();
  }

  @override
  Future<void> performReassemble() {
    _forceCompositeAll = true;
    return super.performReassemble();
  }

  @override
  void drawFrame() {
    rootPipelineOwner.flushLayout();
    rootPipelineOwner.flushCompositingBits();
    rootPipelineOwner.flushPaint();
    if (sendFramesToEngine) {
      final forceAll = _forceCompositeAll;
      _forceCompositeAll = false;
      for (final RenderView renderView in renderViews) {
        final fv = renderView.flutterView;
        final viewId = fv.viewId;
        final currentMetrics = (fv.physicalSize, fv.devicePixelRatio);
        final isFirst = !_compositedViewIds.contains(viewId);
        final metricsChanged = _lastViewMetrics[viewId] != currentMetrics;
        final isTracked = _trackedViewIds.contains(viewId);
        final isDirty = !isTracked ||
            forceAll ||
            isFirst ||
            metricsChanged ||
            _dirtyViewIds.remove(viewId);
        if (isDirty) {
          _dirtyViewIds.remove(viewId);
          renderView.compositeFrame();
          _compositedViewIds.add(viewId);
          _lastViewMetrics[viewId] = currentMetrics;
        }
      }
      rootPipelineOwner.flushSemantics();
    }
  }
}

/// Custom [WidgetsBinding] that linearizes [SelectiveCompositeBinding] between
/// [RendererBinding] and [WidgetsBinding], preserving all standard
/// [WidgetsBinding.drawFrame] build/first-frame/finalize behavior while
/// replacing only the multi-view composite loop.
class MarialWidgetsBinding extends BindingBase
    with
        GestureBinding,
        SchedulerBinding,
        ServicesBinding,
        PaintingBinding,
        SemanticsBinding,
        RendererBinding,
        SelectiveCompositeBinding,
        WidgetsBinding {
  static MarialWidgetsBinding? _instance;

  static MarialWidgetsBinding? get maybeInstance => _instance;

  static WidgetsBinding ensureInitialized() {
    if (_instance == null) {
      MarialWidgetsBinding();
    }
    return WidgetsBinding.instance;
  }

  @override
  void initInstances() {
    super.initInstances();
    _instance = this;
  }
}

/// Holds a dedicated [PipelineOwner] and [RenderView] for a [ui.FlutterView]
/// so any layout, paint, or composited-layer update inside that view marks
/// only its own `viewId` dirty on [MarialWidgetsBinding].
class TrackedViewHandle {
  TrackedViewHandle(this.view) : renderView = RenderView(view: view) {
    MarialWidgetsBinding.maybeInstance?.registerTrackedView(view.viewId);
    pipelineOwner = PipelineOwner(
      onNeedVisualUpdate: _onNeedVisualUpdate,
      onSemanticsOwnerCreated: () => renderView.scheduleInitialSemantics(),
      onSemanticsUpdate: (ui.SemanticsUpdate update) =>
          view.updateSemantics(update),
      onSemanticsOwnerDisposed: () => renderView.clearSemantics(),
    );
  }

  final ui.FlutterView view;
  final RenderView renderView;
  late final PipelineOwner pipelineOwner;

  void _onNeedVisualUpdate() {
    final binding = MarialWidgetsBinding.maybeInstance;
    if (binding != null) {
      binding.markViewDirty(view.viewId);
      binding.ensureVisualUpdate();
    } else {
      RendererBinding.instance.ensureVisualUpdate();
    }
  }

  void dispose() {
    MarialWidgetsBinding.maybeInstance?.unregisterTrackedView(view.viewId);
    pipelineOwner.dispose();
  }
}
