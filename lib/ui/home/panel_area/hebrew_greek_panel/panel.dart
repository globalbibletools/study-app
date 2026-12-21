import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/home/panel_area/common/infinite_scroll_view.dart';
import 'package:gbt/ui/home/common/zoom_wrapper.dart';
import 'package:gbt/ui/home/panel_area/hebrew_greek_panel/chapter.dart';

class HebrewGreekPanel extends StatefulWidget {
  const HebrewGreekPanel({
    super.key,
    required this.bookId,
    required this.chapter,
    required this.reader,
    required this.audioHighlightNotifier,
    required this.flashHighlightNotifier,
    required this.flashedWordId,
    required this.settingsVersion,
    this.scrollingEnabled = true,
    required this.showReadingCheckboxGuide,
    this.onReadingCheckboxGuideRectChanged,
    this.onReadingCheckboxGuideCompleted,
  });

  final int bookId;
  final int chapter;
  final ReaderViewModel reader;
  final ValueListenable<Reference?> audioHighlightNotifier;
  final ValueListenable<Reference?> flashHighlightNotifier;
  final ValueListenable<String?> flashedWordId;
  final int settingsVersion;
  final bool scrollingEnabled;
  final bool showReadingCheckboxGuide;
  final ValueChanged<Rect?>? onReadingCheckboxGuideRectChanged;
  final VoidCallback? onReadingCheckboxGuideCompleted;

  @override
  State<HebrewGreekPanel> createState() => HebrewGreekPanelState();
}

class HebrewGreekPanelState extends State<HebrewGreekPanel> {
  final _settingsViewModel = getIt<ReaderSettingsViewModel>();
  final _sessionViewModel = getIt<ReadingSessionViewModel>();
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
    if (widget.settingsVersion != oldWidget.settingsVersion) {
      refreshFromSettings();
    }
  }

  void refreshFromSettings() {
    _settingsViewModel.refreshFromSettings();
  }

  void _onVisibleBookChanged(int bookId) {
    _activeBookId = bookId;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _sessionViewModel,
      builder: (context, child) {
        return ValueListenableBuilder<VerseLayout>(
          valueListenable: _settingsViewModel.verseLayout,
          builder: (context, verseLayout, child) {
            return ValueListenableBuilder<double>(
              valueListenable: _settingsViewModel.hebrewFontScale,
              builder: (context, hebrewScale, child) {
                return ValueListenableBuilder<double>(
                  valueListenable: _settingsViewModel.greekFontScale,
                  builder: (context, greekScale, child) {
                    return ZoomWrapper(
                      initialScale:
                          ReaderSettingsViewModel.isHebrew(_activeBookId)
                          ? hebrewScale
                          : greekScale,
                      getInitialScale: () =>
                          ReaderSettingsViewModel.isHebrew(_lockedZoomBookId)
                          ? hebrewScale
                          : greekScale,
                      onZoomStart: (focalPoint) {
                        final touchedBookId = _scrollKey.currentState
                            ?.getBookIdAtViewportOffset(focalPoint.dy);
                        if (touchedBookId != null) {
                          _lockedZoomBookId = touchedBookId;
                        } else {
                          _lockedZoomBookId = _activeBookId;
                        }
                      },
                      onScaleChanged: (newScale) => _settingsViewModel
                          .handleZoomForBook(_lockedZoomBookId, newScale),
                      builder: (context, scale) {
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
                            final fontSize =
                                _settingsViewModel.baseFontSize * chapterScale;

                            return HebrewGreekChapter(
                              key: ValueKey('page-$bookId-$chapter'),
                              bookId: bookId,
                              chapter: chapter,
                              audioHighlightNotifier:
                                  widget.audioHighlightNotifier,
                              flashHighlightNotifier:
                                  widget.flashHighlightNotifier,
                              flashedWordId: widget.flashedWordId,
                              fontSize: fontSize,
                              verseLayout: verseLayout,
                              readerChapterViewModel: widget.reader
                                  .chapterViewModel(bookId, chapter),
                              chapterViewModel: _sessionViewModel
                                  .chapterViewModel(bookId, chapter),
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
      },
    );
  }
}
