import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/gloss/gloss_database.dart';
import 'package:gbt/services/gloss/gloss_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/common/verse_list_item.dart';
import 'package:gbt/ui/common/word_popup.dart';
import 'package:gbt/word_details/ui/components/verse_results_list.dart';
import 'package:gbt/word_details/verse_results_loader.dart';
import 'package:material_ui/material_ui.dart';

class _FakeGlossService implements GlossService {
  @override
  Future<GlossResult?> glossForId({
    required String wordId,
    bool acquire = true,
  }) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

typedef _Request = ({int? cursor, int limit, VerseResultsDirection direction});

Reference _ref(int verse) => Reference(bookId: 8, chapter: 4, verse: verse);

VerseResult _result(Reference reference, {List<ParallelVerseData>? parallel}) {
  return VerseResult(
    reference: reference,
    words: [
      HebrewGreekWord(
        id: 'w-${reference.verse}',
        reference: reference,
        text: 'דָּוִד',
        strongsCode: 'H1732',
      ),
    ],
    highlightedWordIds: {'w-${reference.verse}'},
    parallelVerses: parallel ?? const [],
  );
}

VerseResultsPage _page(
  List<VerseResult> all, {
  required int? cursor,
  required int limit,
  required VerseResultsDirection direction,
}) {
  final total = all.length;
  final int start;
  final int end;
  if (direction == VerseResultsDirection.backward) {
    end = (cursor ?? total).clamp(0, total);
    start = math.max(0, end - limit);
  } else {
    start = (cursor ?? 0).clamp(0, total);
    end = math.min(start + limit, total);
  }
  return VerseResultsPage(
    results: start >= end
        ? const []
        : List.unmodifiable(all.sublist(start, end)),
    previousCursor: start > 0 ? start : null,
    nextCursor: end < total ? end : null,
    totalCount: total,
  );
}

VerseResultsLoader _loader(List<VerseResult> all, {List<_Request>? requests}) {
  return ({
    required int? cursor,
    required int limit,
    required VerseResultsDirection direction,
  }) async {
    requests?.add((cursor: cursor, limit: limit, direction: direction));
    return _page(all, cursor: cursor, limit: limit, direction: direction);
  };
}

Widget _wrap(Widget home) {
  return MaterialApp(
    theme: lightTheme,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en')],
    home: Scaffold(body: home),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await getIt.reset();
    getIt.registerSingleton<GlossService>(_FakeGlossService());
  });

  tearDown(() {
    WordPopup.dismissActive();
  });

  testWidgets('renders results count header, rows, and text direction', (
    tester,
  ) async {
    final loader = _loader([_result(_ref(17)), _result(_ref(22))]);

    await tester.pumpWidget(
      _wrap(VerseResultsList(loader: loader, textDirection: TextDirection.rtl)),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 results'), findsOneWidget);
    expect(find.byType(VerseListItem), findsNWidgets(2));
    expect(find.text('Ruth 4:17'), findsOneWidget);
    expect(find.text('Ruth 4:22'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(VerseListItem).first)),
      TextDirection.rtl,
    );
    final item = tester.widget<VerseListItem>(find.byType(VerseListItem).first);
    expect(item.parallelVerses, isEmpty);
  });

  testWidgets('renders initial page without calling the loader', (
    tester,
  ) async {
    var loaderCalls = 0;
    Future<VerseResultsPage> loader({
      required int? cursor,
      required int limit,
      required VerseResultsDirection direction,
    }) async {
      loaderCalls++;
      return _page(
        [_result(_ref(17))],
        cursor: cursor,
        limit: limit,
        direction: direction,
      );
    }

    await tester.pumpWidget(
      _wrap(
        VerseResultsList(
          loader: loader,
          textDirection: TextDirection.rtl,
          initialPage: VerseResultsPage(
            results: [_result(_ref(17))],
            previousCursor: null,
            nextCursor: null,
            totalCount: 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(loaderCalls, 0);
    expect(find.text('1 result'), findsOneWidget);
    expect(find.text('Ruth 4:17'), findsOneWidget);
  });

  testWidgets('shows loading indicator until the first page arrives', (
    tester,
  ) async {
    final gate = Completer<VerseResultsPage>();
    Future<VerseResultsPage> loader({
      required int? cursor,
      required int limit,
      required VerseResultsDirection direction,
    }) => gate.future;

    await tester.pumpWidget(
      _wrap(VerseResultsList(loader: loader, textDirection: TextDirection.rtl)),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    gate.complete(
      VerseResultsPage(
        results: [_result(_ref(17))],
        previousCursor: null,
        nextCursor: null,
        totalCount: 1,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('1 result'), findsOneWidget);
  });

  testWidgets('forwards reference tap and renders parallel verses', (
    tester,
  ) async {
    final loader = _loader([
      _result(
        _ref(17),
        parallel: const [
          ParallelVerseData(
            bibleId: 'eng_ult',
            badge: 'ULT',
            text: 'Parallel 17',
          ),
        ],
      ),
    ]);

    Reference? tapped;
    await tester.pumpWidget(
      _wrap(
        VerseResultsList(
          loader: loader,
          textDirection: TextDirection.rtl,
          onReferenceTapped: (reference) => tapped = reference,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ULT'), findsOneWidget);
    expect(find.text('Parallel 17'), findsOneWidget);

    await tester.tap(find.text('Ruth 4:17'));
    expect(tapped, _ref(17));
  });

  testWidgets('scrolling dismisses the active word popup', (tester) async {
    final results = [
      for (var verse = 1; verse <= 30; verse++) _result(_ref(verse)),
    ];
    final loader = _loader(results);

    await tester.pumpWidget(
      _wrap(VerseResultsList(loader: loader, textDirection: TextDirection.rtl)),
    );
    await tester.pumpAndSettle();

    WordPopup.show(
      context: tester.element(find.byType(VerseResultsList)),
      anchorPosition: const Offset(100, 100),
      popup: const WordPopup(text: 'active popup'),
    );
    await tester.pump();
    expect(find.text('active popup'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pump();

    expect(find.text('active popup'), findsNothing);
  });

  testWidgets('scrolling near the end loads the next page', (tester) async {
    final results = [
      for (var verse = 1; verse <= 25; verse++) _result(_ref(verse)),
    ];
    final requests = <_Request>[];
    final loader = _loader(results, requests: requests);

    await tester.pumpWidget(
      _wrap(
        VerseResultsList(
          loader: loader,
          textDirection: TextDirection.rtl,
          pageSize: 5,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(requests.first.cursor, isNull);
    expect(requests.first.direction, VerseResultsDirection.forward);
    expect(find.text('Ruth 4:1'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();

    expect(requests.any((request) => request.cursor == 5), isTrue);
  });

  testWidgets('loads forward and backward pages around the visible window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 300);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final results = [
      for (var verse = 1; verse <= 25; verse++) _result(_ref(verse)),
    ];
    final requests = <_Request>[];
    final loader = _loader(results, requests: requests);

    await tester.pumpWidget(
      _wrap(
        VerseResultsList(
          loader: loader,
          textDirection: TextDirection.rtl,
          pageSize: 5,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;

    for (var i = 0; i < 5; i++) {
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
    }

    final forwardCursors = requests
        .where((request) => request.direction == VerseResultsDirection.forward)
        .map((request) => request.cursor)
        .toList();
    expect(forwardCursors, containsAll([null, 5, 10]));

    for (var i = 0; i < 5; i++) {
      position.jumpTo(0);
      await tester.pumpAndSettle();
    }

    final backwardCursors = requests
        .where((request) => request.direction == VerseResultsDirection.backward)
        .map((request) => request.cursor)
        .toList();
    expect(backwardCursors, isNotEmpty);
    expect(backwardCursors.first, isNotNull);
  });

  testWidgets('reloads the current window when the loader changes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 300);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final results = [
      for (var verse = 1; verse <= 20; verse++) _result(_ref(verse)),
    ];
    final firstRequests = <_Request>[];
    final secondRequests = <_Request>[];
    final firstLoader = _loader(results, requests: firstRequests);
    final secondLoader = _loader(results, requests: secondRequests);

    await tester.pumpWidget(
      _wrap(
        VerseResultsList(
          loader: firstLoader,
          textDirection: TextDirection.rtl,
          pageSize: 5,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    for (var i = 0; i < 3; i++) {
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
    }

    final listTop = tester.getTopLeft(find.byType(ListView)).dy;
    position.jumpTo(position.pixels - 10);
    await tester.pumpAndSettle();

    RenderBox itemBox(String reference) {
      final finder = find.byWidgetPredicate(
        (widget) =>
            widget is VerseListItem && widget.formattedReference == reference,
      );
      return tester.element(finder).renderObject! as RenderBox;
    }

    Element? anchorElement;
    for (final element in find.byType(VerseListItem).evaluate()) {
      final box = element.renderObject! as RenderBox;
      final top = box.localToGlobal(Offset.zero).dy;
      final bottom = top + box.size.height;
      if (top <= listTop && bottom > listTop) {
        anchorElement = element;
        break;
      }
    }
    expect(anchorElement, isNotNull);
    final visibleReference =
        (anchorElement!.widget as VerseListItem).formattedReference;
    final clippedTop = itemBox(visibleReference).localToGlobal(Offset.zero).dy;
    expect(clippedTop, lessThan(listTop));

    await tester.pumpWidget(
      _wrap(
        VerseResultsList(
          loader: secondLoader,
          textDirection: TextDirection.rtl,
          pageSize: 5,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(secondRequests, isNotEmpty);
    expect(
      secondRequests.where(
        (request) =>
            request.direction == VerseResultsDirection.forward &&
            request.cursor != null,
      ),
      isNotEmpty,
    );
    final topAfter = itemBox(visibleReference).localToGlobal(Offset.zero).dy;
    expect(topAfter, closeTo(listTop, 1.0));
  });

  testWidgets('resets to the first page when given a new initial page', (
    tester,
  ) async {
    final results = [
      for (var verse = 1; verse <= 20; verse++) _result(_ref(verse)),
    ];
    final requests = <_Request>[];
    final firstLoader = _loader(results, requests: requests);
    final secondLoader = _loader(results, requests: requests);

    await tester.pumpWidget(
      _wrap(
        VerseResultsList(
          loader: firstLoader,
          textDirection: TextDirection.rtl,
          pageSize: 5,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));

    await tester.pumpWidget(
      _wrap(
        VerseResultsList(
          loader: secondLoader,
          textDirection: TextDirection.rtl,
          pageSize: 5,
          initialPage: _page(
            results,
            cursor: null,
            limit: 5,
            direction: VerseResultsDirection.forward,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(position.pixels, 0);
    expect(find.text('Ruth 4:1'), findsOneWidget);
  });

  testWidgets('ignores stale pages when the loader changes mid-flight', (
    tester,
  ) async {
    final staleGate = Completer<VerseResultsPage>();
    Future<VerseResultsPage> firstLoader({
      required int? cursor,
      required int limit,
      required VerseResultsDirection direction,
    }) => staleGate.future;
    final secondLoader = _loader([_result(_ref(8))]);

    await tester.pumpWidget(
      _wrap(
        VerseResultsList(loader: firstLoader, textDirection: TextDirection.rtl),
      ),
    );

    await tester.pumpWidget(
      _wrap(
        VerseResultsList(
          loader: secondLoader,
          textDirection: TextDirection.rtl,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 result'), findsOneWidget);

    staleGate.complete(
      VerseResultsPage(
        results: [_result(_ref(17))],
        previousCursor: null,
        nextCursor: null,
        totalCount: 1,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ruth 4:8'), findsOneWidget);
    expect(find.text('Ruth 4:17'), findsNothing);
  });
}
