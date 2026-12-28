import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/reader/scroll_sync_model.dart';

/// Owns the `center:` pin and the pending anchor for a chapter window scroll
/// view.
///
/// The pin is the sliver the viewport anchors its offsets to: it starts at
/// the seeded chapter and survives every change that does not evict it. When
/// the pin is evicted, the pin moves to the leading loaded chapter.
///
/// [pending] holds the leader position captured before a pixel-moving change
/// so it can be restored after the change settles.
class ChapterWindowAnchor {
  ChapterWindowKey? pin;

  SyncPosition? pending;

  /// Whether [nextKeys] removes the pinned chapter or any chapter before it.
  ///
  /// These are the only structural changes that can move pixels under
  /// `center:` anchoring: trailing inserts and evictions, and leading
  /// inserts, are offset-neutral because everything after the center shifts
  /// together with the scroll position.
  bool removesPinnedOrEarlier(
    List<ChapterWindowKey> oldKeys,
    Set<ChapterWindowKey> nextKeys,
  ) {
    final currentPin = pin;
    if (currentPin == null) return false;
    final pinIndex = oldKeys.indexOf(currentPin);
    if (pinIndex < 0) return false;
    for (var i = 0; i <= pinIndex; i++) {
      if (!nextKeys.contains(oldKeys[i])) return true;
    }
    return false;
  }

  /// Resolves the pin after the displayed keys changed, keeping the current
  /// pin when it is still loaded and otherwise pinning the leading chapter.
  ChapterWindowKey? resolvePin(
    List<ChapterWindowKey> nextKeys,
    Set<ChapterWindowKey> nextSet,
  ) {
    final currentPin = pin;
    if (currentPin != null && nextSet.contains(currentPin)) return currentPin;
    if (nextKeys.isEmpty) return null;
    return nextKeys.first;
  }
}
