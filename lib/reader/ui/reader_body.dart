import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/audio/audio_player.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/reader_settings_view_model.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/bible_panel/bible_panel.dart';
import 'package:gbt/reader/ui/hebrew_greek_panel/chapter.dart';
import 'package:gbt/reader/ui/hebrew_greek_panel/panel.dart';
import 'package:gbt/reading_plan/ui/book_completed_overlay.dart';
import 'package:gbt/reading_plan/ui/goal_reached_overlay.dart';
import 'package:gbt/reading_plan/ui/reading_session_hud.dart';

class ReaderBody extends StatefulWidget {
  const ReaderBody({
    super.key,
    required this.reader,
    required this.settings,
    this.routeObserver,
    this.settingsVersion,
    this.showReadingCheckboxGuide = false,
    this.scrollingEnabled = true,
    this.onReadingCheckboxGuideRectChanged,
    this.onReadingCheckboxGuideCompleted,
  });

  final ReaderViewModel reader;
  final ReaderSettingsViewModel settings;
  final RouteObserver<Route<dynamic>>? routeObserver;
  final ValueListenable<int>? settingsVersion;
  final bool showReadingCheckboxGuide;
  final bool scrollingEnabled;
  final ValueChanged<Rect?>? onReadingCheckboxGuideRectChanged;
  final VoidCallback? onReadingCheckboxGuideCompleted;

  @override
  State<ReaderBody> createState() => _ReaderBodyState();
}

class _ReaderBodyState extends State<ReaderBody> with RouteAware {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final observer = widget.routeObserver;
    if (observer != null) {
      final route = ModalRoute.of(context);
      if (route != null) observer.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    widget.reader.onCovered();
  }

  @override
  void dispose() {
    widget.routeObserver?.unsubscribe(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reader = widget.reader;
    final session = reader.session;
    return NotificationListener<VerseNumberTapNotification>(
      onNotification: (notification) {
        final audio = reader.audioPlayerViewModel;
        if (audio.isVisible) {
          audio
              .jumpTo(
                Reference(
                  bookId: notification.bookId,
                  chapter: notification.chapter,
                  verse: notification.verse,
                ),
              )
              .then((_) => audio.play());
        }
        return true;
      },
      child: ListenableBuilder(
        listenable: Listenable.merge([
          reader.anchor,
          reader,
          ?widget.settingsVersion,
          ?session,
        ]),
        builder: (context, _) {
          final anchor = reader.anchor.value;
          final isSinglePanel = reader.isSinglePanel;
          final settingsVersion = widget.settingsVersion?.value ?? 0;
          final shouldOffsetForProgress =
              session != null && session.hasActiveSession && session.hudVisible;

          final content = AnimatedPadding(
            duration: Duration(
              milliseconds: widget.showReadingCheckboxGuide ? 0 : 220,
            ),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.only(top: shouldOffsetForProgress ? 44 : 0),
            child: Column(
              children: [
                Expanded(
                  child: HebrewGreekPanel(
                    key: ValueKey('hg-${anchor.bookId}-${anchor.chapter}'),
                    bookId: anchor.bookId,
                    chapter: anchor.chapter,
                    reader: reader,
                    settings: widget.settings,
                    audioHighlightNotifier:
                        reader.audioPlayerViewModel.reference,
                    flashHighlightNotifier: reader.flashedReference,
                    flashedWordId: reader.flashedWordId,
                    settingsVersion: settingsVersion,
                    scrollingEnabled: widget.scrollingEnabled,
                    showReadingCheckboxGuide: widget.showReadingCheckboxGuide,
                    onReadingCheckboxGuideRectChanged:
                        widget.onReadingCheckboxGuideRectChanged,
                    onReadingCheckboxGuideCompleted:
                        widget.onReadingCheckboxGuideCompleted,
                  ),
                ),
                if (!isSinglePanel) ...[
                  const Divider(height: 0, indent: 8, endIndent: 8),
                  Expanded(
                    child: BiblePanel(
                      key: ValueKey('bi-${anchor.bookId}-${anchor.chapter}'),
                      bookId: anchor.bookId,
                      chapter: anchor.chapter,
                      reader: reader,
                      settings: widget.settings,
                      settingsVersion: settingsVersion,
                      scrollingEnabled: widget.scrollingEnabled,
                    ),
                  ),
                ],
              ],
            ),
          );

          return Stack(
            children: [
              content,
              if (session != null)
                PositionedDirectional(
                  top: 0,
                  start: 0,
                  end: 0,
                  child: ReadingSessionHud(viewModel: session),
                ),
              if (session != null && session.hasActiveSession) ...[
                GoalReachedOverlay(viewModel: session),
                BookCompletedOverlay(
                  viewModel: session,
                  onNextBook: (bookId) => _onNextBook(context, bookId),
                ),
              ],
              BottomAudioPlayer(viewModel: reader.audioPlayerViewModel),
            ],
          );
        },
      ),
    );
  }

  void _onNextBook(BuildContext context, int _) {
    final resume = widget.reader.session?.nextResumePosition;
    if (resume == null) return;
    widget.reader.navigateTo(resume);
  }
}
