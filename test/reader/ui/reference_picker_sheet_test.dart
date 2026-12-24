import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/design/components/bottom_sheet_header.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/reader/ui/reference_picker_sheet.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:material_ui/material_ui.dart';

import '../../fixtures/bible_navigation_fixture.dart';

const _genesis1 = Reference(bookId: 1, chapter: 1, verse: 1);
const _john3_16 = Reference(bookId: 43, chapter: 3, verse: 16);

class _PickerHarness extends StatefulWidget {
  const _PickerHarness({required this.currentReference});

  final Reference currentReference;

  @override
  State<_PickerHarness> createState() => _PickerHarnessState();
}

class _PickerHarnessState extends State<_PickerHarness> {
  Reference? submitted;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () async {
                final result = await ReferencePickerSheet.show(
                  context,
                  currentReference: widget.currentReference,
                );
                if (!mounted) return;
                setState(() => submitted = result);
              },
              child: const Text('open picker'),
            ),
            if (submitted != null)
              Text(
                '${submitted!.bookId} ${submitted!.chapter}:'
                '${submitted!.verse}',
              ),
          ],
        ),
      ),
    );
  }
}

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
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

  Finder inSheet(Finder matching) {
    return find.descendant(
      of: find.byType(ReferencePickerSheet),
      matching: matching,
    );
  }

  Finder chapterButton(int chapter) =>
      find.byKey(ValueKey('referencePickerChapter-$chapter'));

  Finder verseButton(int verse) =>
      find.byKey(ValueKey('referencePickerVerse-$verse'));

  Future<void> openPicker(
    WidgetTester tester, {
    Reference currentReference = _genesis1,
  }) async {
    await tester.pumpWidget(
      _wrap(_PickerHarness(currentReference: currentReference)),
    );
    await tester.tap(find.text('open picker'));
    await tester.pumpAndSettle();
    expect(find.byType(ModalBottomSheet), findsOneWidget);
    expect(find.byType(ReferencePickerSheet), findsOneWidget);
  }

  Future<void> enterReference(WidgetTester tester, String text) async {
    await tester.enterText(inSheet(find.byType(TextField)), text);
    await tester.pumpAndSettle();
  }

  Future<void> submitFromKeyboard(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
  }

  Reference? submittedReference(WidgetTester tester) {
    final harness = tester.state<_PickerHarnessState>(
      find.byType(_PickerHarness),
    );
    return harness.submitted;
  }

  String inputText(WidgetTester tester) {
    final field = tester.widget<TextField>(inSheet(find.byType(TextField)));
    return field.controller!.text;
  }

  testWidgets('opens with empty input, placeholder, and no footer actions', (
    tester,
  ) async {
    await openPicker(tester);

    expect(find.byType(BottomSheetHeader), findsOneWidget);
    expect(inSheet(find.text('Genesis 1:1')), findsOneWidget);
    expect(inputText(tester), isEmpty);
    expect(
      tester.widget<TextField>(inSheet(find.byType(TextField))).autofocus,
      isTrue,
    );
    expect(inSheet(find.text('Cancel')), findsNothing);
    expect(inSheet(find.text('Go')), findsNothing);
    expect(inSheet(find.byIcon(Icons.close)), findsOneWidget);
  });

  testWidgets('typing filters books live and resolves a unique book', (
    tester,
  ) async {
    await openPicker(tester);

    await enterReference(tester, 'jo');
    expect(inSheet(find.text('John')), findsOneWidget);
    expect(inSheet(find.text('Joel')), findsOneWidget);
    expect(inSheet(find.text('Jonah')), findsOneWidget);
    expect(inSheet(find.text('Genesis')), findsNothing);

    await enterReference(tester, 'John');
    expect(chapterButton(21), findsOneWidget);
    expect(inSheet(find.text('John')), findsOneWidget);
    expect(inSheet(find.text('Joel')), findsNothing);
  });

  testWidgets('chooses book, chapter, and verse, then navigates immediately', (
    tester,
  ) async {
    await openPicker(tester);

    await tester.tap(inSheet(find.text('Exodus')));
    await tester.pumpAndSettle();
    expect(inputText(tester), 'Exodus ');
    expect(chapterButton(40), findsOneWidget);

    await tester.tap(chapterButton(3));
    await tester.pumpAndSettle();
    expect(inputText(tester), 'Exodus 3:');
    expect(verseButton(22), findsOneWidget);
    expect(chapterButton(3), findsNothing);

    await tester.tap(verseButton(5));
    await tester.pumpAndSettle();

    expect(find.byType(ReferencePickerSheet), findsNothing);
    expect(
      submittedReference(tester),
      const Reference(bookId: 2, chapter: 3, verse: 5),
    );
  });

  testWidgets('selecting the highlighted verse navigates immediately', (
    tester,
  ) async {
    await openPicker(tester);

    await enterReference(tester, 'John 3:16');
    expect(
      find.descendant(of: verseButton(16), matching: find.byType(FilledButton)),
      findsOneWidget,
    );

    await tester.tap(verseButton(16));
    await tester.pumpAndSettle();

    expect(find.byType(ReferencePickerSheet), findsNothing);
    expect(submittedReference(tester), _john3_16);
  });

  testWidgets('typing a full reference submits with the keyboard', (
    tester,
  ) async {
    await openPicker(tester);

    await enterReference(tester, 'John 3:16');
    expect(verseButton(36), findsOneWidget);
    expect(
      find.descendant(of: verseButton(16), matching: find.byType(FilledButton)),
      findsOneWidget,
    );

    await submitFromKeyboard(tester);

    expect(find.byType(ReferencePickerSheet), findsNothing);
    expect(submittedReference(tester), _john3_16);
  });

  testWidgets('typed chapter without verse submits verse 1 with keyboard', (
    tester,
  ) async {
    await openPicker(tester);

    await enterReference(tester, 'John 3');
    expect(chapterButton(3), findsOneWidget);
    expect(
      find.descendant(
        of: chapterButton(3),
        matching: find.byType(FilledButton),
      ),
      findsOneWidget,
    );

    await submitFromKeyboard(tester);

    expect(find.byType(ReferencePickerSheet), findsNothing);
    expect(
      submittedReference(tester),
      const Reference(bookId: 43, chapter: 3, verse: 1),
    );
  });

  testWidgets('trailing separator is treated as a chapter reference', (
    tester,
  ) async {
    await openPicker(tester);

    await enterReference(tester, 'John 3:');
    expect(inSheet(find.text('Enter a valid reference.')), findsNothing);
    expect(chapterButton(3), findsOneWidget);
    expect(
      find.descendant(
        of: chapterButton(3),
        matching: find.byType(FilledButton),
      ),
      findsOneWidget,
    );

    await submitFromKeyboard(tester);

    expect(
      submittedReference(tester),
      const Reference(bookId: 43, chapter: 3, verse: 1),
    );
  });

  testWidgets('single-chapter book skips the chapter grid and verse submits', (
    tester,
  ) async {
    await openPicker(tester);

    await enterReference(tester, 'Jude');
    expect(chapterButton(1), findsNothing);
    expect(verseButton(25), findsOneWidget);

    await tester.tap(verseButton(5));
    await tester.pumpAndSettle();

    expect(
      submittedReference(tester),
      const Reference(bookId: 65, chapter: 1, verse: 5),
    );
  });

  testWidgets('shows inline error and does not submit invalid input', (
    tester,
  ) async {
    await openPicker(tester);

    await enterReference(tester, 'zzz');
    expect(inSheet(find.text('Enter a valid reference.')), findsOneWidget);

    await enterReference(tester, 'John 99');
    expect(inSheet(find.text('Enter a valid reference.')), findsOneWidget);
    expect(chapterButton(3), findsOneWidget);

    await enterReference(tester, 'John 3:99');
    expect(inSheet(find.text('Enter a valid reference.')), findsOneWidget);
    expect(verseButton(36), findsOneWidget);

    await submitFromKeyboard(tester);
    expect(find.byType(ReferencePickerSheet), findsOneWidget);
    expect(submittedReference(tester), isNull);
  });

  testWidgets('back navigates verse -> chapter -> book stages', (tester) async {
    await openPicker(tester);

    await enterReference(tester, 'John 3:16');
    expect(verseButton(16), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('referencePickerBack')));
    await tester.pumpAndSettle();
    expect(inputText(tester), 'John 3');
    expect(chapterButton(3), findsOneWidget);
    expect(verseButton(16), findsNothing);

    await tester.tap(find.byKey(const ValueKey('referencePickerBack')));
    await tester.pumpAndSettle();
    expect(inputText(tester), isEmpty);
    expect(inSheet(find.text('Genesis')), findsOneWidget);
    expect(find.byKey(const ValueKey('referencePickerBack')), findsNothing);
  });

  testWidgets('highlights the current chapter and verse', (tester) async {
    await openPicker(tester, currentReference: _john3_16);

    await enterReference(tester, 'John');
    expect(
      find.descendant(
        of: chapterButton(3),
        matching: find.byType(FilledButton),
      ),
      findsOneWidget,
    );

    await tester.tap(chapterButton(3));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: verseButton(16), matching: find.byType(FilledButton)),
      findsOneWidget,
    );
  });

  testWidgets('header close button closes the sheet without submitting', (
    tester,
  ) async {
    await openPicker(tester);

    await tester.tap(inSheet(find.byIcon(Icons.close)));
    await tester.pumpAndSettle();

    expect(find.byType(ReferencePickerSheet), findsNothing);
    expect(submittedReference(tester), isNull);
  });
}
