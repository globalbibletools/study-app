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
import 'package:gbt/word_details/verse_results_view_model.dart';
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

Future<List<HebrewGreekWord>> _words(Reference reference) async => [
  HebrewGreekWord(
    id: 'w-${reference.verse}',
    reference: reference,
    text: 'דָּוִד',
    strongsCode: 'H1732',
  ),
];

VerseResultsViewModel _viewModel(VerseResultsLoader loader) {
  return VerseResultsViewModel(
    loader: loader,
    wordsForReference: _words,
    highlightPredicate: (word) => word.strongsCode == 'H1732',
    textDirection: TextDirection.rtl,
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
    final viewModel = _viewModel(
      (cursor) async =>
          VerseResultsPage(references: [_ref(17), _ref(22)], nextCursor: null),
    );
    addTearDown(viewModel.dispose);
    await viewModel.loadFirstPage();

    await tester.pumpWidget(_wrap(VerseResultsList(viewModel: viewModel)));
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
    expect(item.highlightPredicate, same(viewModel.highlightPredicate));
  });

  testWidgets('forwards reference tap and parallel verses', (tester) async {
    final viewModel = _viewModel(
      (cursor) async =>
          VerseResultsPage(references: [_ref(17)], nextCursor: null),
    );
    addTearDown(viewModel.dispose);
    await viewModel.loadFirstPage();

    Reference? tapped;
    await tester.pumpWidget(
      _wrap(
        VerseResultsList(
          viewModel: viewModel,
          onReferenceTapped: (reference) => tapped = reference,
          parallelVersesFor: (reference) => [
            ParallelVerseData(
              bibleId: 'eng_ult',
              badge: 'ULT',
              text: 'Parallel ${reference.verse}',
            ),
          ],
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
    final references = [for (var verse = 1; verse <= 30; verse++) _ref(verse)];
    final viewModel = _viewModel(
      (cursor) async =>
          VerseResultsPage(references: references, nextCursor: null),
    );
    addTearDown(viewModel.dispose);
    await viewModel.loadFirstPage();

    await tester.pumpWidget(_wrap(VerseResultsList(viewModel: viewModel)));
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
    final firstPage = [for (var verse = 1; verse <= 20; verse++) _ref(verse)];
    final cursors = <int?>[];
    final viewModel = _viewModel((cursor) async {
      cursors.add(cursor);
      if (cursor == null) {
        return VerseResultsPage(references: firstPage, nextCursor: 20);
      }
      return VerseResultsPage(references: [_ref(21)], nextCursor: null);
    });
    addTearDown(viewModel.dispose);
    await viewModel.loadFirstPage();

    await tester.pumpWidget(_wrap(VerseResultsList(viewModel: viewModel)));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();

    expect(cursors, [null, 20]);
    expect(viewModel.references, hasLength(21));
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text('21 results'), findsOneWidget);
  });

  testWidgets('updates when the view model reloads results', (tester) async {
    final viewModel = _viewModel(
      (cursor) async =>
          VerseResultsPage(references: [_ref(17)], nextCursor: null),
    );
    addTearDown(viewModel.dispose);
    await viewModel.loadFirstPage();

    await tester.pumpWidget(_wrap(VerseResultsList(viewModel: viewModel)));
    await tester.pumpAndSettle();
    expect(find.text('1 result'), findsOneWidget);

    await viewModel.reloadWith(
      (cursor) async => VerseResultsPage(
        references: [_ref(1), _ref(2), _ref(3)],
        nextCursor: null,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3 results'), findsOneWidget);
    expect(find.byType(VerseListItem), findsNWidgets(3));
  });
}
