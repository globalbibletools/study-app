import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/design/elements/Spinner.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/reader/scroll_sync_model.dart';
import 'package:gbt/reader/ui/scroll/chapter_window_scroll_view.dart';
import 'package:gbt/reader/ui/scroll/verse_sync_layout.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:material_ui/material_ui.dart';

class _FakeReader implements ReaderScrollSync {
  final _position = ValueNotifier<ReaderPositionUpdate?>(null);

  @override
  ValueListenable<ReaderPositionUpdate?> get positionListenable => _position;

  @override
  bool isSourceActive(Object source) => false;

  @override
  void setActiveSource(Object source) {}

  @override
  void clearActiveSource() {}

  @override
  void reportPosition(
    Object panelId,
    SyncPosition position, {
    Reference? display,
  }) {}

  void dispose() => _position.dispose();
}

class _TestWindow extends ChapterWindowViewModel<String> {
  _TestWindow({
    required super.initialReference,
    super.evictionRadius = 3,
    this.loader,
  }) : super(sourceId: 'test');

  final Future<String> Function(ChapterWindowKey key)? loader;
  bool allowExtensions = true;
  bool allowEnsure = true;

  @override
  Future<String> loadChapter(ChapterWindowKey key) =>
      loader?.call(key) ?? Future.value('chapter ${key.chapter}');

  @override
  void ensure(Reference reference) {
    if (!allowEnsure) return;
    super.ensure(reference);
  }

  @override
  void extendLeading() {
    if (!allowExtensions) return;
    super.extendLeading();
  }

  @override
  void extendTrailing() {
    if (!allowExtensions) return;
    super.extendTrailing();
  }

  void forceExtendLeading() => super.extendLeading();
  void forceExtendTrailing() => super.extendTrailing();
}

class _TestChapter extends StatefulWidget {
  const _TestChapter({
    super.key,
    required this.bookId,
    required this.chapter,
    required this.height,
  });

  final int bookId;
  final int chapter;
  final double height;

  @override
  State<_TestChapter> createState() => _TestChapterState();
}

class _TestChapterState extends State<_TestChapter> {
  @override
  void initState() {
    super.initState();
    _publishGeometry();
  }

  void _publishGeometry() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ChapterGeometryChangedNotification(
        bookId: widget.bookId,
        chapter: widget.chapter,
        geometry: ChapterGeometry(
          spans: {1: VerseSpan(verse: 1, start: 0, end: widget.height)},
        ),
      ).dispatch(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: Align(
        alignment: Alignment.topLeft,
        child: Text('Chapter ${widget.chapter}'),
      ),
    );
  }
}

Widget _chapterBuilder(BuildContext context, LoadedChapter<String> chapter) {
  return _TestChapter(
    key: ValueKey('${chapter.key.bookId}-${chapter.key.chapter}'),
    bookId: chapter.key.bookId,
    chapter: chapter.key.chapter,
    height: _chapterHeight,
  );
}

double _chapterHeight = 200;

Widget _wrap(
  ChapterWindowViewModel<String> window,
  ReaderScrollSync reader, {
  required double viewportHeight,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: double.infinity,
          height: viewportHeight,
          child: ChapterWindowScrollView<String>(
            window: window,
            reader: reader,
            chapterBuilder: _chapterBuilder,
          ),
        ),
      ),
    ),
  );
}

List<int> _chapters(ChapterWindowViewModel<String> vm) => [
  for (final chapter in vm.chapters) chapter.key.chapter,
];

BibleNavigation _navigation() => BibleNavigation.withCounts({
  for (var chapter = 1; chapter <= 20; chapter++) (1, chapter): 3,
});

ScrollPosition _scrollPosition(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeReader reader;

  setUp(() {
    reader = _FakeReader();
    getIt.registerSingleton<BibleNavigation>(_navigation());
  });

  tearDown(() async {
    reader.dispose();
    await getIt.reset();
  });

  testWidgets('scrolling near the trailing edge extends trailing', (
    tester,
  ) async {
    _chapterHeight = 250;
    final window = _TestWindow(
      initialReference: const Reference(bookId: 1, chapter: 1, verse: 1),
    );
    addTearDown(window.dispose);
    await window.idle;
    window.allowExtensions = false;
    for (var i = 0; i < 3; i++) {
      window.forceExtendTrailing();
      await window.idle;
    }
    expect(_chapters(window), [1, 2, 3, 4]);
    window.allowExtensions = true;

    await tester.pumpWidget(_wrap(window, reader, viewportHeight: 300));
    await tester.pumpAndSettle();
    expect(_chapters(window), [1, 2, 3, 4]);

    _scrollPosition(tester).jumpTo(200);
    await tester.pump();
    await window.idle;
    await tester.pumpAndSettle();

    expect(_chapters(window), [1, 2, 3, 4, 5]);
  });

  testWidgets('scrolling near the leading edge extends leading', (
    tester,
  ) async {
    _chapterHeight = 250;
    final window = _TestWindow(
      initialReference: const Reference(bookId: 1, chapter: 20, verse: 1),
    );
    addTearDown(window.dispose);
    await window.idle;
    window.allowExtensions = false;

    await tester.pumpWidget(_wrap(window, reader, viewportHeight: 300));
    await tester.pumpAndSettle();

    for (var i = 0; i < 3; i++) {
      window.forceExtendLeading();
      await window.idle;
    }
    await tester.pumpAndSettle();
    expect(_chapters(window), [17, 18, 19, 20]);
    window.allowExtensions = true;

    await tester.pumpAndSettle();
    expect(_chapters(window), [17, 18, 19, 20]);

    _scrollPosition(tester).jumpTo(-200);
    await tester.pump();
    await window.idle;
    await tester.pumpAndSettle();

    expect(_chapters(window), [16, 17, 18, 19, 20]);
  });

  testWidgets('trailing inserts and evictions preserve offset', (tester) async {
    _chapterHeight = 200;
    final window = _TestWindow(
      initialReference: const Reference(bookId: 1, chapter: 5, verse: 1),
      evictionRadius: 1,
    );
    addTearDown(window.dispose);
    await window.idle;
    window.allowExtensions = false;

    await tester.pumpWidget(_wrap(window, reader, viewportHeight: 300));
    await tester.pumpAndSettle();

    window.forceExtendLeading();
    await window.idle;
    window.forceExtendTrailing();
    await window.idle;
    await tester.pumpAndSettle();
    expect(_chapters(window), [4, 5, 6]);

    _scrollPosition(tester).jumpTo(50);
    await tester.pumpAndSettle();

    final initialOffset = _scrollPosition(tester).pixels;
    final initialTop = tester.getTopLeft(find.text('Chapter 5')).dy;

    window.forceExtendTrailing();
    await window.idle;
    await tester.pumpAndSettle();
    expect(_chapters(window), [4, 5, 6, 7]);
    expect(_scrollPosition(tester).pixels, initialOffset);
    expect(tester.getTopLeft(find.text('Chapter 5')).dy, initialTop);

    window.ensure(const Reference(bookId: 1, chapter: 5, verse: 1));
    await tester.pumpAndSettle();
    expect(_chapters(window), [4, 5, 6]);
    expect(_scrollPosition(tester).pixels, initialOffset);
    expect(tester.getTopLeft(find.text('Chapter 5')).dy, initialTop);
  });

  testWidgets('leading inserts preserve offset', (tester) async {
    _chapterHeight = 200;
    final window = _TestWindow(
      initialReference: const Reference(bookId: 1, chapter: 5, verse: 1),
    );
    addTearDown(window.dispose);
    await window.idle;
    window.allowExtensions = false;

    await tester.pumpWidget(_wrap(window, reader, viewportHeight: 300));
    await tester.pumpAndSettle();

    window.forceExtendTrailing();
    await window.idle;
    await tester.pumpAndSettle();

    _scrollPosition(tester).jumpTo(50);
    await tester.pumpAndSettle();

    final initialOffset = _scrollPosition(tester).pixels;
    final initialTop = tester.getTopLeft(find.text('Chapter 5')).dy;

    window.forceExtendLeading();
    await window.idle;
    await tester.pumpAndSettle();

    expect(_chapters(window), [4, 5, 6]);
    expect(_scrollPosition(tester).pixels, initialOffset);
    expect(tester.getTopLeft(find.text('Chapter 5')).dy, initialTop);
  });

  testWidgets('leading eviction removing the pin keeps content fixed', (
    tester,
  ) async {
    _chapterHeight = 200;
    final window = _TestWindow(
      initialReference: const Reference(bookId: 1, chapter: 5, verse: 1),
      evictionRadius: 1,
    );
    addTearDown(window.dispose);
    await window.idle;
    window.allowExtensions = false;

    await tester.pumpWidget(_wrap(window, reader, viewportHeight: 200));
    await tester.pumpAndSettle();

    window.forceExtendLeading();
    await window.idle;
    window.forceExtendTrailing();
    await window.idle;
    window.forceExtendTrailing();
    await window.idle;
    await tester.pumpAndSettle();
    expect(_chapters(window), [4, 5, 6, 7]);

    window.allowEnsure = false;
    _scrollPosition(tester).jumpTo(400);
    await tester.pumpAndSettle();
    window.allowEnsure = true;

    final initialTop = tester.getTopLeft(find.text('Chapter 7')).dy;
    expect(initialTop, closeTo(0, 0.5));

    window.ensure(const Reference(bookId: 1, chapter: 7, verse: 1));
    await tester.pumpAndSettle();

    expect(_chapters(window), [6, 7]);
    expect(
      tester.getTopLeft(find.text('Chapter 7')).dy,
      closeTo(initialTop, 0.5),
    );
  });

  testWidgets('empty window shows the seed spinner', (tester) async {
    final gate = Completer<String>();
    final window = _TestWindow(
      initialReference: const Reference(bookId: 1, chapter: 5, verse: 1),
      loader: (_) => gate.future,
    );
    addTearDown(window.dispose);

    await tester.pumpWidget(_wrap(window, reader, viewportHeight: 300));
    await tester.pump();

    expect(find.byType(Spinner), findsOneWidget);

    gate.complete('chapter 5');
    await window.idle;
    await tester.pumpAndSettle();
    expect(find.text('Chapter 5'), findsOneWidget);
  });

  testWidgets('failed seed shows a retryable error', (tester) async {
    var fail = true;
    final gate = Completer<void>();
    final window = _TestWindow(
      initialReference: const Reference(bookId: 1, chapter: 5, verse: 1),
      loader: (key) async {
        if (fail) throw StateError('seed failed');
        await gate.future;
        return 'chapter ${key.chapter}';
      },
    );
    addTearDown(window.dispose);

    await tester.pumpWidget(_wrap(window, reader, viewportHeight: 300));
    await tester.pumpAndSettle();

    expect(find.text('Error loading content.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    fail = false;
    gate.complete();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(window.seedState.isIdle, isTrue);
    expect(find.text('Error loading content.'), findsNothing);
    expect(find.text('Chapter 5'), findsOneWidget);
  });
}
