import 'dart:async';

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
    Future<VerseResultsPage> loader(int? cursor) async => VerseResultsPage(
      results: [_result(_ref(17)), _result(_ref(22))],
      nextCursor: null,
    );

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

  testWidgets('shows loading indicator until the first page arrives', (
    tester,
  ) async {
    final gate = Completer<VerseResultsPage>();
    Future<VerseResultsPage> loader(int? cursor) => gate.future;

    await tester.pumpWidget(
      _wrap(VerseResultsList(loader: loader, textDirection: TextDirection.rtl)),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    gate.complete(
      VerseResultsPage(results: [_result(_ref(17))], nextCursor: null),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('1 result'), findsOneWidget);
  });

  testWidgets('forwards reference tap and renders parallel verses', (
    tester,
  ) async {
    Future<VerseResultsPage> loader(int? cursor) async => VerseResultsPage(
      results: [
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
      ],
      nextCursor: null,
    );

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
    Future<VerseResultsPage> loader(int? cursor) async =>
        VerseResultsPage(results: results, nextCursor: null);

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
    final firstPage = [
      for (var verse = 1; verse <= 20; verse++) _result(_ref(verse)),
    ];
    final cursors = <int?>[];
    Future<VerseResultsPage> loader(int? cursor) async {
      cursors.add(cursor);
      if (cursor == null) {
        return VerseResultsPage(results: firstPage, nextCursor: 20);
      }
      return VerseResultsPage(results: [_result(_ref(21))], nextCursor: null);
    }

    await tester.pumpWidget(
      _wrap(VerseResultsList(loader: loader, textDirection: TextDirection.rtl)),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();

    expect(cursors, [null, 20]);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('Ruth 4:21'), findsOneWidget);
  });

  testWidgets('reloads when the loader changes', (tester) async {
    Future<VerseResultsPage> firstLoader(int? cursor) async =>
        VerseResultsPage(results: [_result(_ref(17))], nextCursor: null);
    Future<VerseResultsPage> secondLoader(int? cursor) async =>
        VerseResultsPage(
          results: [_result(_ref(1)), _result(_ref(2)), _result(_ref(3))],
          nextCursor: null,
        );

    await tester.pumpWidget(
      _wrap(
        VerseResultsList(loader: firstLoader, textDirection: TextDirection.rtl),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 result'), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        VerseResultsList(
          loader: secondLoader,
          textDirection: TextDirection.rtl,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3 results'), findsOneWidget);
    expect(find.byType(VerseListItem), findsNWidgets(3));
  });

  testWidgets('ignores stale pages when the loader changes mid-flight', (
    tester,
  ) async {
    final staleGate = Completer<VerseResultsPage>();
    Future<VerseResultsPage> firstLoader(int? cursor) => staleGate.future;
    Future<VerseResultsPage> secondLoader(int? cursor) async =>
        VerseResultsPage(results: [_result(_ref(8))], nextCursor: null);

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
      VerseResultsPage(results: [_result(_ref(17))], nextCursor: null),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ruth 4:8'), findsOneWidget);
    expect(find.text('Ruth 4:17'), findsNothing);
  });
}
