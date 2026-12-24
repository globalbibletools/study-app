import 'package:flutter/gestures.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:material_ui/material_ui.dart';

class ZoomWrapper extends StatefulWidget {
  const ZoomWrapper({
    super.key,
    required this.initialScale,
    this.getInitialScale,
    this.onZoomStart,
    required this.onScaleChanged,
    required this.builder,
    this.minScale = UserSettings.minFontScale,
    this.maxScale = UserSettings.maxFontScale,
  });

  final double initialScale;
  final double Function()? getInitialScale;
  final void Function(Offset focalPoint)? onZoomStart;
  final ValueChanged<double> onScaleChanged;
  final Widget Function(BuildContext context, double scale) builder;
  final double minScale;
  final double maxScale;

  @override
  State<ZoomWrapper> createState() => _ZoomWrapperState();
}

class _ZoomWrapperState extends State<ZoomWrapper> {
  // The visual scale multiplier applied via Transform.scale during a pinch
  // gesture. Resets to 1.0 after each gesture ends.
  double _visualScale = 1.0;

  // The alignment for the Transform.scale, calculated from the gesture's focal point.
  Alignment _transformAlignment = Alignment.center;

  // The absolute scale at the start of the current gesture.
  double _gestureStartAbsoluteScale = 1.0;

  double get _currentInitialScale =>
      widget.getInitialScale?.call() ?? widget.initialScale;

  double _snapScale(double scale) {
    if (!scale.isFinite) return 1.0.clamp(widget.minScale, widget.maxScale);
    final clamped = scale.clamp(widget.minScale, widget.maxScale);
    final steps = ((clamped - widget.minScale) / UserSettings.fontScaleStep)
        .round();
    final snapped = widget.minScale + steps * UserSettings.fontScaleStep;
    return double.parse(
      snapped.clamp(widget.minScale, widget.maxScale).toStringAsFixed(2),
    );
  }

  Map<Type, GestureRecognizerFactory<GestureRecognizer>> get _zoomGesture {
    return {
      CustomScaleGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<CustomScaleGestureRecognizer>(
            () => CustomScaleGestureRecognizer(),
            (CustomScaleGestureRecognizer instance) {
              instance
                ..onStart = (details) {
                  widget.onZoomStart?.call(details.localFocalPoint);
                  _gestureStartAbsoluteScale = _snapScale(_currentInitialScale);
                  _updateTransformAlignment(details.localFocalPoint);
                }
                ..onUpdate = (details) {
                  setState(() {
                    _visualScale = details.scale.clamp(
                      widget.minScale / _gestureStartAbsoluteScale,
                      widget.maxScale / _gestureStartAbsoluteScale,
                    );
                  });
                }
                ..onEnd = (details) {
                  final newAbsoluteScale = _snapScale(
                    _gestureStartAbsoluteScale * _visualScale,
                  );
                  if ((_visualScale - 1.0).abs() > 0.01) {
                    widget.onScaleChanged(newAbsoluteScale);
                  }
                  setState(() {
                    _visualScale = 1.0;
                  });
                };
            },
          ),
    };
  }

  void _updateTransformAlignment(Offset localFocalPoint) {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    setState(() {
      _transformAlignment = _calculateAlignment(
        renderBox.size,
        localFocalPoint,
      );
    });
  }

  Alignment _calculateAlignment(Size widgetSize, Offset focalPoint) {
    final dx = focalPoint.dx.clamp(0.0, widgetSize.width);
    final dy = focalPoint.dy.clamp(0.0, widgetSize.height);
    return Alignment(
      (dx / widgetSize.width) * 2 - 1,
      (dy / widgetSize.height) * 2 - 1,
    );
  }

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
      gestures: _zoomGesture,
      behavior: HitTestBehavior.translucent,
      child: Transform.scale(
        scale: _visualScale,
        alignment: _transformAlignment,
        child: widget.builder(context, _currentInitialScale),
      ),
    );
  }
}

/// Custom recognizer that listens only for scaling (pinch) gestures.
class CustomScaleGestureRecognizer extends ScaleGestureRecognizer {
  CustomScaleGestureRecognizer({super.debugOwner});

  int _pointerCount = 0;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _pointerCount++;
  }

  @override
  void handleEvent(PointerEvent event) {
    super.handleEvent(event);
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _pointerCount--;
    }
  }

  @override
  void rejectGesture(int pointer) {
    if (_pointerCount >= 2) {
      acceptGesture(pointer);
    } else {
      super.rejectGesture(pointer);
    }
  }
}
