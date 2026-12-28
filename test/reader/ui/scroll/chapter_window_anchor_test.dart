import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/reader/ui/scroll/chapter_window_anchor.dart';

ChapterWindowKey _key(int chapter) =>
    ChapterWindowKey(sourceId: 'source', bookId: 1, chapter: chapter);

List<ChapterWindowKey> _keys(List<int> chapters) => [
  for (final chapter in chapters) _key(chapter),
];

Set<ChapterWindowKey> _set(List<int> chapters) => _keys(chapters).toSet();

void main() {
  group('removesPinnedOrEarlier', () {
    test('a null pin never moves pixels', () {
      final anchor = ChapterWindowAnchor();
      expect(
        anchor.removesPinnedOrEarlier(_keys([4, 5, 6]), _set([6])),
        isFalse,
      );
    });

    test('trailing-only removals keep offsets', () {
      final anchor = ChapterWindowAnchor()..pin = _key(4);
      expect(
        anchor.removesPinnedOrEarlier(_keys([4, 5, 6, 7]), _set([4, 5, 6])),
        isFalse,
      );
    });

    test('leading inserts keep offsets', () {
      final anchor = ChapterWindowAnchor()..pin = _key(5);
      expect(
        anchor.removesPinnedOrEarlier(_keys([5, 6]), _set([4, 5, 6])),
        isFalse,
      );
    });

    test('removing a chapter before the pin moves pixels', () {
      final anchor = ChapterWindowAnchor()..pin = _key(5);
      expect(
        anchor.removesPinnedOrEarlier(_keys([4, 5, 6]), _set([5, 6])),
        isTrue,
      );
    });

    test('removing the pin moves pixels', () {
      final anchor = ChapterWindowAnchor()..pin = _key(5);
      expect(
        anchor.removesPinnedOrEarlier(_keys([4, 5, 6]), _set([4, 6])),
        isTrue,
      );
    });

    test('a pin outside the old keys does not classify', () {
      final anchor = ChapterWindowAnchor()..pin = _key(9);
      expect(anchor.removesPinnedOrEarlier(_keys([4, 5]), _set([5])), isFalse);
    });
  });

  group('resolvePin', () {
    test('keeps a pin that is still loaded', () {
      final anchor = ChapterWindowAnchor()..pin = _key(5);
      final nextKeys = _keys([4, 5, 6]);
      expect(anchor.resolvePin(nextKeys, nextKeys.toSet()), _key(5));
    });

    test('repins to the leading chapter when the pin is gone', () {
      final anchor = ChapterWindowAnchor()..pin = _key(5);
      final nextKeys = _keys([6, 7]);
      expect(anchor.resolvePin(nextKeys, nextKeys.toSet()), _key(6));
    });

    test('resolves to null for an empty window', () {
      final anchor = ChapterWindowAnchor()..pin = _key(5);
      expect(anchor.resolvePin(const [], const {}), isNull);
    });

    test('pins the leading chapter from scratch', () {
      final anchor = ChapterWindowAnchor();
      final nextKeys = _keys([3, 4]);
      expect(anchor.resolvePin(nextKeys, nextKeys.toSet()), _key(3));
    });
  });
}
