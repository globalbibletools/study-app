import 'package:material_ui/material_ui.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/reader/ui/scroll/infinite_scroll_view.dart';
import 'package:gbt/design/components/zoom_wrapper.dart';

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
    return ValueListenableBuilder<VerseLayout>(
      valueListenable: widget.settings.verseLayout,
      builder: (context, verseLayout, child) {
        return ValueListenableBuilder<double>(
          valueListenable: widget.settings.bibleFontScale,
          builder: (context, currentScale, child) {
            return ZoomWrapper(
              initialScale: UserSettings.normalizeFontScale(currentScale),
              minScale: UserSettings.minFontScale,
              maxScale: UserSettings.maxFontScale,
              onScaleChanged: (newScale) =>
                  widget.settings.saveFontScale(newScale),
              builder: (context, scale) {
                final fontSize =
                    widget.settings.baseFontSize *
                    UserSettings.normalizeFontScale(scale);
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
      },
    );
  }
}
