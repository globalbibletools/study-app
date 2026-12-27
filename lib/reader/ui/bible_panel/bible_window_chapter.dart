import 'package:material_ui/material_ui.dart';
import 'package:scripture/scripture.dart';
import 'package:gbt/common/book_name.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/services/logging/log.dart';
import 'package:gbt/reader/bible_window_view_model.dart';
import 'package:gbt/reader/chapter_window_view_model.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/domains/resources/resource_language.dart';
import 'package:gbt/ui/common/resource_language_text_direction.dart';
import 'package:gbt/reader/ui/scroll/chapter_geometry_measure.dart';
import 'package:gbt/reader/ui/scroll/verse_sync_layout.dart';
import 'bible_geometry.dart';

class BibleWindowChapter extends StatefulWidget {
  const BibleWindowChapter({
    super.key,
    required this.bookId,
    required this.chapter,
    required this.state,
    required this.verseLayout,
    this.textDirection = ResourceLanguageTextDirection.ltr,
    this.fontSize = 20.0,
  });

  final int bookId;
  final int chapter;
  final LoadedChapter<BibleChapterContent> state;
  final ResourceLanguageTextDirection textDirection;
  final double fontSize;
  final VerseLayout verseLayout;

  @override
  State<BibleWindowChapter> createState() => _BibleWindowChapterState();
}

class _BibleWindowChapterState extends State<BibleWindowChapter> {
  // Keyed so the chapter title can be measured and attributed to verse 1.
  final GlobalKey _titleKey = GlobalKey();

  ChapterGeometry? _geometry;
  List<UsfmLine> _verseLines = const [];

  @override
  void didUpdateWidget(covariant BibleWindowChapter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.bookId != oldWidget.bookId ||
        widget.chapter != oldWidget.chapter ||
        widget.verseLayout != oldWidget.verseLayout ||
        widget.state.key != oldWidget.state.key ||
        !identical(widget.state.content, oldWidget.state.content)) {
      _publishGeometry(null);
    }
  }

  void _publishGeometry(ChapterGeometry? geometry) {
    _geometry = geometry;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ChapterGeometryChangedNotification(
        bookId: widget.bookId,
        chapter: widget.chapter,
        geometry: _geometry,
      ).dispatch(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final content = widget.state.content;
    final textTheme = Theme.of(context).textTheme;
    final verseLines = content.lines;
    if (verseLines.isEmpty) {
      _publishGeometry(null);
      return const SizedBox(height: 200);
    }
    _verseLines = verseLines;

    final Widget verses;

    if (widget.verseLayout == VerseLayout.versePerLine) {
      final listVerses = <Widget>[];
      var lines = <UsfmLine>[];
      int? verseNumber;

      for (final line in verseLines) {
        if (verseNumber == null || verseNumber == line.verse) {
          lines.add(line);
        } else {
          listVerses.add(buildUsfm(lines));
          lines = [line];
        }
        verseNumber = line.verse;
      }

      listVerses.add(buildUsfm(lines));

      verses = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: listVerses,
      );
    } else {
      verses = buildUsfm(verseLines);
    }

    _scheduleGeometryMeasurement();

    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _scheduleGeometryMeasurement();
        return false;
      },
      child: SizeChangedLayoutNotifier(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Text(
                  key: _titleKey,
                  '${bookNameForId(context, widget.bookId)} ${widget.chapter}',
                  style: textTheme.displayMedium,
                ),
              ),
              const SizedBox(height: 10),
              Directionality(
                textDirection: widget.textDirection.toTextDirection,
                child: verses,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _scheduleGeometryMeasurement() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measureGeometry();
    });
  }

  void _measureGeometry() {
    final chapterBox = context.findRenderObject();
    if (chapterBox is! RenderBox || !chapterBox.hasSize) return;

    final spans = measureUsfmChapterSpans(
      chapterContext: context,
      chapterBox: chapterBox,
      verseLines: _verseLines,
      verseLayout: widget.verseLayout,
    );
    _geometry = measureChapterGeometry(
      chapterContext: context,
      titleKey: _titleKey,
      spans: spans,
    );
    ChapterGeometryChangedNotification(
      bookId: widget.bookId,
      chapter: widget.chapter,
      geometry: _geometry,
    ).dispatch(context);
  }

  Widget buildUsfm(List<UsfmLine> verseLines) {
    return UsfmWidget(
      verseLines: verseLines,
      selectionController: ScriptureSelectionController(),
      onFootnoteTapped: (footnote) {
        _showFootnoteDialog(footnote, widget.textDirection.toTextDirection);
      },
      onWordTapped: (id) => debug("Tapped word $id"),
      onSelectionRequested: (wordId) {},
      showHeadings: false,
      styleBuilder: (format) {
        final baseStyle = UsfmParagraphStyle.usfmDefaults(
          format: format,
          baseStyle: context.scriptureTypography.bible.headlineSmall!.copyWith(
            fontSize: widget.fontSize,
          ),
        );
        return baseStyle.copyWith(
          verseNumberStyle: baseStyle.textStyle.copyWith(
            color: Theme.of(context).colorScheme.primary,
          ),
        );
      },
    );
  }

  Future<void> _showFootnoteDialog(
    String footnote,
    TextDirection textDirection,
  ) async {
    return await showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: SingleChildScrollView(
              child: Text(
                footnote,
                textDirection: textDirection,
                style: context.scriptureTypography.bible.bodyLarge!.copyWith(
                  fontSize: widget.fontSize,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
