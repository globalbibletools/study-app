import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/reader/ui/scroll/chapter_window_scroll_view.dart';
import 'package:gbt/design/components/zoom_wrapper.dart';
import 'package:gbt/design/typography.dart';
import 'package:gbt/reader/ui/hebrew_greek_panel/chapter.dart';

class HebrewGreekPanel extends StatefulWidget {
  const HebrewGreekPanel({
    super.key,
    required this.bookId,
    required this.chapter,
    required this.reader,
    required this.settings,
    required this.audioHighlightNotifier,
    required this.flashHighlightNotifier,
    required this.flashedWordId,
    this.scrollingEnabled = true,
    required this.showReadingCheckboxGuide,
    this.onReadingCheckboxGuideRectChanged,
    this.onReadingCheckboxGuideCompleted,
  });

  final int bookId;
  final int chapter;
  final ReaderViewModel reader;
  final ReaderSettingsViewModel settings;
  final ValueListenable<Reference?> audioHighlightNotifier;
  final ValueListenable<Reference?> flashHighlightNotifier;
  final ValueListenable<String?> flashedWordId;
  final bool scrollingEnabled;
  final bool showReadingCheckboxGuide;
  final ValueChanged<Rect?>? onReadingCheckboxGuideRectChanged;
  final VoidCallback? onReadingCheckboxGuideCompleted;

  @override
  State<HebrewGreekPanel> createState() => HebrewGreekPanelState();
}

class HebrewGreekPanelState extends State<HebrewGreekPanel> {
  late int _activeBookId;
  int _lockedZoomBookId = 1;
  final _scrollController = ChapterWindowScrollController();

  @override
  void initState() {
    super.initState();
    _activeBookId = widget.bookId;
    _lockedZoomBookId = widget.bookId;
  }

  @override
  void didUpdateWidget(covariant HebrewGreekPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.bookId != oldWidget.bookId) {
      _activeBookId = widget.bookId;
    }
  }

  void _onVisibleBookChanged(int bookId) {
    _activeBookId = bookId;
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.reader.session;
    if (session == null) return _buildPanel(context, null);
    return ListenableBuilder(
      listenable: session,
      builder: (context, child) => _buildPanel(context, session),
    );
  }

  Widget _buildPanel(BuildContext context, ReadingSessionViewModel? session) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.settings.verseLayout,
        widget.settings.hebrewFontScale,
        widget.settings.greekFontScale,
      ]),
      builder: (context, _) {
        final verseLayout = widget.settings.verseLayout.value;
        final hebrewScale = widget.settings.hebrewFontScale.value;
        final greekScale = widget.settings.greekFontScale.value;
        return ZoomWrapper(
          initialScale: ReaderSettingsViewModel.isHebrew(_activeBookId)
              ? hebrewScale
              : greekScale,
          getInitialScale: () =>
              ReaderSettingsViewModel.isHebrew(_lockedZoomBookId)
              ? hebrewScale
              : greekScale,
          minScale: SettingsRepository.minFontScale,
          maxScale: SettingsRepository.maxFontScale,
          onZoomStart: (focalPoint) {
            final touchedBookId = _scrollController.getBookIdAtViewportOffset(
              focalPoint.dy,
            );
            if (touchedBookId != null) {
              _lockedZoomBookId = touchedBookId;
            } else {
              _lockedZoomBookId = _activeBookId;
            }
          },
          onScaleChanged: (newScale) =>
              widget.settings.handleZoomForBook(_lockedZoomBookId, newScale),
          builder: (context, textTheme) {
            return ChapterWindowScrollView<List<HebrewGreekWord>>(
              window: widget.reader.hebrewGreekWindow,
              reader: widget.reader,
              controller: _scrollController,
              scrollingEnabled: widget.scrollingEnabled,
              onVisibleBookChanged: _onVisibleBookChanged,
              chapterBuilder: (context, chapter) {
                final key = chapter.key;
                final chapterIsHebrew = ReaderSettingsViewModel.isHebrew(
                  key.bookId,
                );
                final chapterScale = chapterIsHebrew ? hebrewScale : greekScale;
                final chapterTextTheme = TypeScale.scaledTextTheme(
                  Theme.of(context).textTheme,
                  chapterScale,
                );
                final fontSize = chapterTextTheme.headlineSmall!.fontSize!;

                return HebrewGreekChapter(
                  key: ValueKey(
                    'page-${key.sourceId}-${key.bookId}-${key.chapter}',
                  ),
                  bookId: key.bookId,
                  chapter: key.chapter,
                  audioHighlightNotifier: widget.audioHighlightNotifier,
                  flashHighlightNotifier: widget.flashHighlightNotifier,
                  flashedWordId: widget.flashedWordId,
                  fontSize: fontSize,
                  verseLayout: verseLayout,
                  reader: widget.reader,
                  windowEntry: chapter,
                  chapterViewModel: session?.chapterViewModel(
                    key.bookId,
                    key.chapter,
                  ),
                  onReadingCheckboxGuideRectChanged:
                      key.bookId == widget.bookId &&
                          key.chapter == widget.chapter &&
                          widget.showReadingCheckboxGuide
                      ? widget.onReadingCheckboxGuideRectChanged
                      : null,
                  onReadingCheckboxGuideCompleted:
                      key.bookId == widget.bookId &&
                          key.chapter == widget.chapter &&
                          widget.showReadingCheckboxGuide
                      ? widget.onReadingCheckboxGuideCompleted
                      : null,
                );
              },
            );
          },
        );
      },
    );
  }
}
