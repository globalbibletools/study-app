import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/original_text/word.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/reader/ui/hebrew_greek_panel/text.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('read state changes repaint without relayout', (tester) async {
    final words = [
      HebrewGreekWord(
        id: 'w1',
        reference: const Reference(bookId: 63, chapter: 1, verse: 1),
        text: 'first',
      ),
      HebrewGreekWord(
        id: 'w2',
        reference: const Reference(bookId: 63, chapter: 1, verse: 2),
        text: 'second',
      ),
    ];
    final checkedVerses = <int, VerseReadState>{};

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: HebrewGreekText(
              words: words,
              verseLayout: VerseLayout.paragraph,
              readingModeEnabled: true,
              checkedVerses: checkedVerses,
              checkedVersesRevision: 0,
              textStyle: const TextStyle(fontSize: 18),
              verseNumberStyle: const TextStyle(fontSize: 12),
            ),
          ),
        ),
      ),
    );

    final renderObject = tester.renderObject<RenderHebrewGreekText>(
      find.byType(HebrewGreekText),
    );
    expect(renderObject.debugNeedsLayout, isFalse);
    expect(renderObject.debugNeedsPaint, isFalse);

    final updated = <int, VerseReadState>{
      1: const VerseReadState(readCount: 1, readThisSession: true),
    };
    renderObject.updateCheckedVerses(updated, revision: 1);

    expect(renderObject.debugNeedsLayout, isFalse);
    expect(renderObject.debugNeedsPaint, isTrue);
    expect(renderObject.checkedVerses?[1]?.readThisSession, isTrue);

    await tester.pump();
    expect(renderObject.debugNeedsPaint, isFalse);

    renderObject.updateCheckedVerses(updated, revision: 1);
    expect(renderObject.debugNeedsPaint, isFalse);
  });
}
