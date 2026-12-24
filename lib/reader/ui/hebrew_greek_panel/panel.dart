import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/reader/ui/scroll/infinite_scroll_view.dart';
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
  final GlobalKey<InfiniteScrollViewState> _scrollKey = GlobalKey();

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
    return ValueListenableBuilder<VerseLayout>(
      valueListenable: widget.settings.verseLayout,
      builder: (context, verseLayout, child) {
        return ValueListenableBuilder<double>(
          valueListenable: widget.settings.hebrewFontScale,
          builder: (context, hebrewScale, child) {
            return ValueListenableBuilder<double>(
              valueListenable: widget.settings.greekFontScale,
              builder: (context, greekScale, child) {
                return ZoomWrapper(
                  initialScale: ReaderSettingsViewModel.isHebrew(_activeBookId)
                      ? hebrewScale
                      : greekScale,
                  getInitialScale: () =>
                      ReaderSettingsViewModel.isHebrew(_lockedZoomBookId)
                      ? hebrewScale
                      : greekScale,
                  minScale: UserSettings.minFontScale,
                  maxScale: UserSettings.maxFontScale,
                  onZoomStart: (focalPoint) {
                    final touchedBookId = _scrollKey.currentState
                        ?.getBookIdAtViewportOffset(focalPoint.dy);
                    if (touchedBookId != null) {
                      _lockedZoomBookId = touchedBookId;
                    } else {
                      _lockedZoomBookId = _activeBookId;
                    }
                  },
                  onScaleChanged: (newScale) => widget.settings
                      .handleZoomForBook(_lockedZoomBookId, newScale),
                  builder: (context, textTheme) {
                    return InfiniteScrollView(
                      key: _scrollKey,
                      bookId: widget.bookId,
                      chapter: widget.chapter,
                      reader: widget.reader,
                      scrollingEnabled: widget.scrollingEnabled,
                      onVisibleBookChanged: _onVisibleBookChanged,
                      chapterBuilder: (context, bookId, chapter) {
                        final chapterIsHebrew =
                            ReaderSettingsViewModel.isHebrew(bookId);
                        final chapterScale = chapterIsHebrew
                            ? hebrewScale
                            : greekScale;
                        final chapterTextTheme = TypeScale.scaledTextTheme(
                          Theme.of(context).textTheme,
                          chapterScale,
                        );
                        final fontSize =
                            chapterTextTheme.headlineSmall!.fontSize!;

                        return HebrewGreekChapter(
                          key: ValueKey('page-$bookId-$chapter'),
                          bookId: bookId,
                          chapter: chapter,
                          audioHighlightNotifier: widget.audioHighlightNotifier,
                          flashHighlightNotifier: widget.flashHighlightNotifier,
                          flashedWordId: widget.flashedWordId,
                          fontSize: fontSize,
                          verseLayout: verseLayout,
                          reader: widget.reader,
                          readerChapterViewModel: widget.reader
                              .chapterViewModel(bookId, chapter),
                          chapterViewModel: session?.chapterViewModel(
                            bookId,
                            chapter,
                          ),
                          onReadingCheckboxGuideRectChanged:
                              bookId == widget.bookId &&
                                  chapter == widget.chapter &&
                                  widget.showReadingCheckboxGuide
                              ? widget.onReadingCheckboxGuideRectChanged
                              : null,
                          onReadingCheckboxGuideCompleted:
                              bookId == widget.bookId &&
                                  chapter == widget.chapter &&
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
          },
        );
      },
    );
  }
}
