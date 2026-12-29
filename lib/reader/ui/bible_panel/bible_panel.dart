import 'package:gbt/design/components/zoom_wrapper.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/scroll/infinite_scroll_view.dart';
import 'package:material_ui/material_ui.dart';

import 'bible_chapter.dart';

class BiblePanel extends StatefulWidget {
  const BiblePanel({
    super.key,
    required this.bookId,
    required this.chapter,
    required this.reader,
    required this.settings,
    this.scrollingEnabled = true,
  });

  final int bookId;
  final int chapter;
  final ReaderViewModel reader;
  final ReaderSettingsViewModel settings;
  final bool scrollingEnabled;

  @override
  State<BiblePanel> createState() => BiblePanelState();
}

class BiblePanelState extends State<BiblePanel> {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.settings.verseLayout,
        widget.settings.bibleFontScale,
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
              child: InfiniteScrollView(
                bookId: widget.bookId,
                chapter: widget.chapter,
                reader: widget.reader,
                scrollingEnabled: widget.scrollingEnabled,
                chapterBuilder: (context, bId, ch) {
                  return BibleChapter(
                    key: ValueKey('bible-$bId-$ch'),
                    bookId: bId,
                    chapter: ch,
                    fontSize: fontSize,
                    verseLayout: verseLayout,
                    reader: widget.reader,
                    readerChapterViewModel: widget.reader.chapterViewModel(
                      bId,
                      ch,
                    ),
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
