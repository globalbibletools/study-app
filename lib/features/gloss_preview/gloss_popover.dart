import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gbt/features/gloss_preview/gloss_binding.dart';
import 'package:gbt/features/gloss_preview/gloss_preview.dart';

class GlossPopover extends StatefulWidget {
  const GlossPopover({
    super.key,
    required this.wordId,
    required this.anchorPosition,
    required this.textStyle,
    required this.topPadding,
    this.acquire = false,
    this.onDismiss,
  });

  final String wordId;
  final Offset anchorPosition;
  final TextStyle textStyle;
  final double topPadding;
  final bool acquire;
  final VoidCallback? onDismiss;

  static OverlayEntry? _activeEntry;

  static void dismissActive() {
    _activeEntry?.remove();
    _activeEntry = null;
  }

  static void show({
    required BuildContext context,
    required String wordId,
    required Offset anchorPosition,
    bool acquire = false,
    VoidCallback? onDismiss,
  }) {
    dismissActive();

    final overlayState = Overlay.maybeOf(context);
    if (overlayState == null) return;

    final theme = Theme.of(context);
    final topPadding = MediaQuery.paddingOf(context).top;
    final textStyle = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontFamily: 'sbl',
        fontSize: 14.0,
        color: theme.colorScheme.onInverseSurface,
      ),
    );

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) {
        return GlossPopover(
          wordId: wordId,
          anchorPosition: anchorPosition,
          textStyle: textStyle,
          topPadding: topPadding,
          acquire: acquire,
          onDismiss: onDismiss,
        );
      },
    );

    _activeEntry = entry;
    overlayState.insert(entry);
  }

  @override
  State<GlossPopover> createState() => _GlossPopoverState();
}

class _GlossPopoverState extends State<GlossPopover> {
  late final GlossBinding _binding;
  Timer? _timer;
  bool _allowDismissOnTapOutside = false;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _binding = GlossBinding(wordId: widget.wordId, acquire: widget.acquire);
    _binding.addListener(_onBindingChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _allowDismissOnTapOutside = true;
    });
    _timer = Timer(const Duration(seconds: 3), _dismiss);
  }

  void _onBindingChanged() {
    if (!_binding.loaded || _binding.gloss != null) return;
    _dismiss();
  }

  void _dismiss() {
    if (_dismissed) return;
    _dismissed = true;
    GlossPopover.dismissActive();
    widget.onDismiss?.call();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _binding.removeListener(_onBindingChanged);
    _binding.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              if (!_allowDismissOnTapOutside) return;
              _dismiss();
            },
          ),
        ),
        CustomSingleChildLayout(
          delegate: _GlossPopoverPositionDelegate(
            anchorPosition: widget.anchorPosition,
            topPadding: widget.topPadding,
          ),
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.inverseSurface,
                borderRadius: BorderRadius.circular(8.0),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black38,
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: DefaultTextStyle(
                style: widget.textStyle,
                child: GlossPreview.bound(
                  binding: _binding,
                  textStyle: widget.textStyle,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GlossPopoverPositionDelegate extends SingleChildLayoutDelegate {
  const _GlossPopoverPositionDelegate({
    required this.anchorPosition,
    required this.topPadding,
  });

  final Offset anchorPosition;
  final double topPadding;

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    double x = anchorPosition.dx - childSize.width / 2;
    if (x < 16.0) x = 16.0;
    if (x + childSize.width > size.width - 16.0) {
      x = size.width - 16.0 - childSize.width;
    }

    double y = anchorPosition.dy - childSize.height - 8.0;
    if (y < topPadding + 16.0) {
      y = anchorPosition.dy + 24.0;
    }
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(covariant _GlossPopoverPositionDelegate oldDelegate) {
    return oldDelegate.anchorPosition != anchorPosition ||
        oldDelegate.topPadding != topPadding;
  }
}
