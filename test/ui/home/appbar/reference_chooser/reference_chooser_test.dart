import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/domains/original_text/bible_navigation.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/home/appbar/reference_chooser/numeric_keypad.dart';
import 'package:gbt/ui/home/appbar/reference_chooser/reference_chooser.dart';
import 'package:gbt/ui/home/appbar/reference_chooser/swipeable_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../fixtures/bible_navigation_fixture.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await getIt.reset();
    getIt.registerSingleton<BibleNavigation>(createTestBibleNavigation());
  });

  tearDown(() async {
    await getIt.reset();
  });

  Offset keypadOffset(WidgetTester tester) {
    final slide = tester.widget<AnimatedSlide>(find.byType(AnimatedSlide));
    return slide.offset;
  }

  Future<void> finishSlide(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> tapDigit(WidgetTester tester, int digit) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NumericKeypad),
        matching: find.text(digit.toString()),
      ),
    );
    await tester.pump();
  }

  testWidgets('chapter→verse transition keeps the keypad open', (tester) async {
    int? selectedChapter;
    int? selectedVerse;
    await tester.pumpWidget(
      _wrap(
        ReferenceChooser(
          currentBookName: 'Genesis',
          currentBookId: 1,
          currentChapter: 1,
          currentVerse: 1,
          onChapterSelected: (_, chapter) => selectedChapter = chapter,
          onVerseSelected: (verse) => selectedVerse = verse,
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(NumericKeypad), findsOneWidget);
    expect(keypadOffset(tester), const Offset(0, 1));

    final selectors = find.byType(SwipeableSelectorButton);
    await tester.tap(selectors.at(1));
    await finishSlide(tester);
    expect(keypadOffset(tester), Offset.zero);

    await tapDigit(tester, 3);
    await tapDigit(tester, 0);
    await finishSlide(tester);

    expect(selectedChapter, 30);
    expect(keypadOffset(tester), Offset.zero);

    await tapDigit(tester, 3);
    await tapDigit(tester, 1);
    await finishSlide(tester);

    expect(selectedVerse, 31);
    expect(keypadOffset(tester), const Offset(0, 1));
  });

  testWidgets('losing focus closes the keypad', (tester) async {
    await tester.pumpWidget(
      _wrap(
        ReferenceChooser(
          currentBookName: 'Genesis',
          currentBookId: 1,
          currentChapter: 1,
          currentVerse: 1,
          onChapterSelected: (_, _) {},
          onVerseSelected: (_) {},
        ),
      ),
    );
    await tester.pump();

    final selectors = find.byType(SwipeableSelectorButton);
    await tester.tap(selectors.at(1));
    await finishSlide(tester);
    expect(keypadOffset(tester), Offset.zero);

    FocusManager.instance.primaryFocus?.unfocus();
    await finishSlide(tester);

    expect(keypadOffset(tester), const Offset(0, 1));
  });
}
