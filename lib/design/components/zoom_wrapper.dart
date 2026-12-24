import 'package:flutter/gestures.dart';
import 'package:gbt/design/typography.dart';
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
  final Widget Function(BuildContext context, TextTheme textTheme) builder;
  final double minScale;
  final double maxScale;

  @override
  State<ZoomWrapper> createState() => _ZoomWrapperState();
}

class _ZoomWrapperState extends State<ZoomWrapper> {
  double _gestureStartAbsoluteScale = 1.0;
  double _lastEmittedScale = 1.0;

  double get _currentInitialScale =>
      widget.getInitialScale?.call() ?? widget.initialScale;

  double _normalizeScale(double value) {
    return UserSettings.normalizeFontScale(
      value,
      min: widget.minScale,
      max: widget.maxScale,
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
                  _gestureStartAbsoluteScale = _normalizeScale(
                    _currentInitialScale,
                  );
                  _lastEmittedScale = _gestureStartAbsoluteScale;
                }
                ..onUpdate = (details) {
                  final scale = _normalizeScale(
                    _gestureStartAbsoluteScale * details.scale,
                  );
                  if (scale != _lastEmittedScale) {
                    _lastEmittedScale = scale;
                    widget.onScaleChanged(scale);
                  }
                };
            },
          ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = TypeScale.scaledTextTheme(
      Theme.of(context).textTheme,
      _currentInitialScale,
    );
    return RawGestureDetector(
      gestures: _zoomGesture,
      behavior: HitTestBehavior.translucent,
      child: widget.builder(context, textTheme),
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
