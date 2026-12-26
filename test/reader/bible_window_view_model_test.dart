import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/bible_window_view_model.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/resources/resource_service.dart';
import 'package:gbt/services/bible/bible_service.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart';

class _FakeBibleService implements BibleService {
  final requested = <String>[];
  final gates = <(String, int, int), List<Completer<List<UsfmLine>>>>{};
  final missingBibles = <String>{};

  @override
  ResourceLanguageTextDirection get currentTextDirection =>
      ResourceLanguageTextDirection.ltr;

  @override
  void addBibleResourceChangeListener(BibleResourceChangeListener listener) {}

  @override
  void removeBibleResourceChangeListener(
    BibleResourceChangeListener listener,
  ) {}

  @override
  Future<bool> bibleExists(String bibleId) async =>
      !missingBibles.contains(bibleId);

  @override
  Future<List<UsfmLine>> getChapter(
    int bookId,
    int chapter, {
    required String bibleId,
    bool acquire = true,
  }) async {
    final key = (bibleId, bookId, chapter);
    requested.add('$bibleId:$bookId:$chapter');
    final pending = gates[key];
    if (pending != null && pending.isNotEmpty) {
      return pending.removeAt(0).future;
    }
    if (missingBibles.contains(bibleId)) {
      throw ResourceAcquisitionFailedException(ResourceType.bible, bibleId);
    }
    return [_line('$bibleId $bookId:$chapter')];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

UsfmLine _line(String text) =>
    UsfmLine(bookChapterVerse: 1001001, text: text, format: ParagraphFormat.p);

BibleNavigation _navigation() => BibleNavigation.withCounts({
  for (var chapter = 1; chapter <= 20; chapter++) (1, chapter): 3,
});

BibleWindowViewModel _createWindow(
  _FakeBibleService service,
  ValueNotifier<String> currentBible, {
  int windowRadius = 2,
  String initialBible = 'first',
}) {
  currentBible.value = initialBible;
  return BibleWindowViewModel(
    bibleService: service,
    bibleNavigation: _navigation(),
    currentBible: currentBible,
    initialReference: const Reference(bookId: 1, chapter: 5, verse: 1),
    windowRadius: windowRadius,
  );
}

List<int> _chapters(BibleWindowViewModel vm) => [
  for (final key in vm.windowChapters) key.chapter,
];

ChapterWindowKey _key(int chapter, {String bibleId = 'first'}) =>
    ChapterWindowKey(sourceId: bibleId, bookId: 1, chapter: chapter);

void main() {
  late _FakeBibleService service;
  late ValueNotifier<String> currentBible;

  setUp(() {
    service = _FakeBibleService();
    currentBible = ValueNotifier('first');
  });

  tearDown(() {
    currentBible.dispose();
  });

  test('window slides as the scroll state advances', () async {
    final vm = _createWindow(service, currentBible);
    addTearDown(vm.dispose);
    await vm.idle;

    expect(_chapters(vm), [3, 4, 5, 6, 7]);

    vm.updateScrollState(
      const Reference(bookId: 1, chapter: 6, verse: 4),
      fraction: 0.4,
    );

    expect(_chapters(vm), [4, 5, 6, 7, 8]);
    expect(vm.scrollState.reference.chapter, 6);
    expect(vm.scrollState.reference.verse, 4);
    expect(vm.scrollState.fraction, closeTo(0.4, 0.0001));
    await vm.idle;
  });

  test('evicts chapters outside the window', () async {
    final vm = _createWindow(service, currentBible);
    addTearDown(vm.dispose);
    await vm.idle;

    expect(vm.chapters.keys, contains(_key(3)));

    vm.updateScrollState(const Reference(bookId: 1, chapter: 6, verse: 1));

    expect(vm.chapters.keys, isNot(contains(_key(3))));
    expect(
      vm.chapters.keys,
      containsAll([_key(4), _key(5), _key(6), _key(7), _key(8)]),
    );
    await vm.idle;
  });

  test('prefetches ahead of the scroll direction', () async {
    final vm = _createWindow(service, currentBible);
    addTearDown(vm.dispose);
    await vm.idle;

    expect(vm.chapters[_key(7)]!.content?.lines, isNotNull);

    vm.updateScrollState(const Reference(bookId: 1, chapter: 6, verse: 1));
    await vm.idle;

    expect(service.requested, contains('first:1:8'));
    expect(vm.chapters[_key(8)]!.content?.lines, isNotNull);

    vm.updateScrollState(const Reference(bookId: 1, chapter: 4, verse: 1));
    await vm.idle;

    expect(service.requested, contains('first:1:2'));
    expect(vm.chapters[_key(2)]!.content?.lines, isNotNull);
  });

  test('bible switch reloads the window for the new bible', () async {
    final vm = _createWindow(service, currentBible);
    addTearDown(vm.dispose);
    await vm.idle;

    expect(vm.chapters[_key(5)]!.content!.lines.first.text, 'first 1:5');

    currentBible.value = 'second';

    expect(vm.sourceId, 'second');
    expect(vm.windowChapters.every((key) => key.sourceId == 'second'), isTrue);
    expect(vm.chapters.keys.where((key) => key.sourceId == 'first'), isEmpty);
    expect(vm.chapters.values.every((state) => state.loading), isTrue);

    await vm.idle;

    expect(_chapters(vm), [3, 4, 5, 6, 7]);
    expect(
      vm.chapters.values.every(
        (state) => !state.loading && !state.hasError && state.content != null,
      ),
      isTrue,
    );
    expect(
      vm.chapters[_key(5, bibleId: 'second')]!.content!.lines.first.text,
      'second 1:5',
    );
    expect(
      service.requested.where((entry) => entry.startsWith('second:')),
      hasLength(5),
    );
  });

  test(
    'stale loads from an abandoned window do not overwrite fresh state',
    () async {
      final gate = Completer<List<UsfmLine>>();
      service.gates[('first', 1, 5)] = [gate];
      final vm = _createWindow(service, currentBible);
      addTearDown(vm.dispose);
      await pumpEventQueue();

      vm.updateScrollState(const Reference(bookId: 1, chapter: 9, verse: 1));
      vm.updateScrollState(const Reference(bookId: 1, chapter: 5, verse: 1));

      gate.complete([_line('stale')]);
      await vm.idle;

      final entry = vm.chapters[_key(5)]!;
      expect(entry.loading, isFalse);
      expect(entry.hasError, isFalse);
      expect(entry.content, isNotNull);
      expect(entry.content!.lines.first.text, 'first 1:5');
      expect(
        vm.chapters.values
            .expand((entry) => entry.content?.lines ?? const [])
            .map((line) => line.text),
        isNot(contains('stale')),
      );
      expect(_chapters(vm), [3, 4, 5, 6, 7]);
    },
  );

  test('acquisition failure surfaces as an error state', () async {
    service.missingBibles.add('missing');
    final vm = _createWindow(service, currentBible, initialBible: 'missing');
    addTearDown(vm.dispose);
    await vm.idle;

    expect(_chapters(vm), [3, 4, 5, 6, 7]);
    for (final entry in vm.chapters.values) {
      expect(entry.loading, isFalse);
      expect(entry.content, isNull);
      expect(entry.hasError, isTrue);
      expect(entry.error, isA<ResourceAcquisitionFailedException>());
    }
  });
}
