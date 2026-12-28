import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gbt/features/gloss_preview/gloss_preview.dart';

class GlossPopover {
  static OverlayEntry? _activeEntry;
  static Timer? _activeTimer;

  static void dismissActive() {
    _activeTimer?.cancel();
    _activeTimer = null;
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
    bool allowDismissOnTapOutside = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      allowDismissOnTapOutside = true;
    });

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  if (!allowDismissOnTapOutside) return;
                  dismissActive();
                  onDismiss?.call();
                },
              ),
            ),
            CustomSingleChildLayout(
              delegate: _GlossPopoverPositionDelegate(
                anchorPosition: anchorPosition,
                topPadding: topPadding,
              ),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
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
                    style: textStyle,
                    child: GlossPreview(
                      wordId: wordId,
                      acquire: acquire,
                      textStyle: textStyle,
                      onEmpty: () {
                        if (!identical(_activeEntry, entry)) return;
                        dismissActive();
                        onDismiss?.call();
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    _activeEntry = entry;
    overlayState.insert(entry);

    _activeTimer = Timer(const Duration(seconds: 3), () {
      dismissActive();
      onDismiss?.call();
    });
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
