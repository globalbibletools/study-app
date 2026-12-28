import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/reader/ui/scroll/chapter_window_layout.dart';

ChapterWindowKey _key(int chapter, {String sourceId = 'source'}) =>
    ChapterWindowKey(sourceId: sourceId, bookId: 1, chapter: chapter);

List<ChapterWindowKey> _keys(
  List<int> chapters, {
  String sourceId = 'source',
}) => [for (final chapter in chapters) _key(chapter, sourceId: sourceId)];

void main() {
  test('syncKeys reports key changes and tracks the displayed keys', () {
    final layout = ChapterWindowLayout(sourceId: 'source');

    expect(layout.syncKeys(_keys([5])), isTrue);
    expect(layout.displayedKeys, _keys([5]));

    expect(layout.syncKeys(_keys([4, 5])), isTrue);
    expect(layout.displayedKeys, _keys([4, 5]));

    expect(layout.syncKeys(_keys([4, 5])), isFalse);
    expect(layout.displayedKeys, _keys([4, 5]));
  });

  test('sliver keys stay stable across syncs and drop with their chapters', () {
    final layout = ChapterWindowLayout(sourceId: 'source');
    layout.syncKeys(_keys([4, 5, 6]));

    final keyFive = layout.keyFor(_key(5));
    final keySix = layout.keyFor(_key(6));
    expect(keySix, isNotNull);

    layout.syncKeys(_keys([4, 5]));
    expect(identical(layout.keyFor(_key(5)), keyFive), isTrue);
    expect(layout.keyFor(_key(6)), isNull);
  });

  test('containsChapter matches the window source id', () {
    final layout = ChapterWindowLayout(sourceId: 'source');
    layout.syncKeys(_keys([4, 5]));

    const reference = Reference(bookId: 1, chapter: 5, verse: 1);
    expect(layout.containsChapter(reference), isTrue);
    expect(
      layout.containsChapter(const Reference(bookId: 1, chapter: 6, verse: 1)),
      isFalse,
    );
    expect(
      layout.containsChapter(const Reference(bookId: 1, chapter: 5, verse: 1)),
      isTrue,
    );
  });

  test('keyForReference embeds the source id', () {
    final layout = ChapterWindowLayout(sourceId: 'source');
    expect(
      layout.keyForReference(const Reference(bookId: 2, chapter: 3, verse: 4)),
      const ChapterWindowKey(sourceId: 'source', bookId: 2, chapter: 3),
    );
  });
}
