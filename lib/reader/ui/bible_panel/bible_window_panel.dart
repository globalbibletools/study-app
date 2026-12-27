import 'package:material_ui/material_ui.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/design/components/zoom_wrapper.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/bible_window_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/scroll/chapter_window_scroll_view.dart';

import 'bible_window_chapter.dart';

class BibleWindowPanel extends StatefulWidget {
  const BibleWindowPanel({
    super.key,
    required this.reader,
    required this.settings,
    this.scrollingEnabled = true,
  });

  final ReaderViewModel reader;
  final ReaderSettingsViewModel settings;
  final bool scrollingEnabled;

  @override
  State<BibleWindowPanel> createState() => _BibleWindowPanelState();
}

class _BibleWindowPanelState extends State<BibleWindowPanel> {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.settings.verseLayout,
        widget.settings.bibleFontScale,
        widget.reader,
      ]),
      builder: (context, _) {
        final verseLayout = widget.settings.verseLayout.value;
        final currentScale = widget.settings.bibleFontScale.value;
        return ZoomWrapper(
          initialScale: currentScale,
          minScale: SettingsRepository.minFontScale,
          maxScale: SettingsRepository.maxFontScale,
          onScaleChanged: (newScale) =>
              widget.settings.bibleFontScale.set(newScale),
          builder: (context, textTheme) {
            final fontSize =
                textTheme.headlineSmall?.fontSize ??
                SettingsRepository.baseFontSize;
            return Container(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: ChapterWindowScrollView<BibleChapterContent>(
                window: widget.reader.bibleWindow,
                reader: widget.reader,
                scrollingEnabled: widget.scrollingEnabled,
                chapterBuilder: (context, chapter) {
                  return BibleWindowChapter(
                    key: ValueKey(
                      'bible-window-${chapter.key.sourceId}-'
                      '${chapter.key.bookId}-${chapter.key.chapter}',
                    ),
                    bookId: chapter.key.bookId,
                    chapter: chapter.key.chapter,
                    state: chapter,
                    textDirection: widget.reader.bibleTextDirection,
                    fontSize: fontSize,
                    verseLayout: verseLayout,
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}
