import 'package:material_ui/material_ui.dart';
import 'package:gbt/changelog/changelog_dialog.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/ui/home/appbar/reference_chooser/reference_chooser.dart';
import 'package:gbt/ui/home/appbar/drawer.dart';
import 'package:gbt/audio/audio_player.dart';
import 'package:gbt/ui/home/common/cutout_view.dart';
import 'package:gbt/ui/home/common/guide_bubble.dart';
import 'package:gbt/reader/ui/reader_body.dart';
import 'package:gbt/ui/home/keypad/keypad_layer.dart';
import 'package:gbt/reading_plan/ui/reading_sheet.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:wakelock_plus/wakelock_plus.dart';

import 'package:gbt/reader/ui/reader_app_bar.dart';
import 'word_details_dialog/floating_return_pill.dart';
import 'home_manager.dart';
import 'word_study_overlay_layer.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.routeObserver});

  final RouteObserver<Route<dynamic>> routeObserver;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with RouteAware {
  final manager = getIt<HomeManager>();
  final _guideOverlayKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      manager.checkOnboarding(context);
      ChangelogDialog.showOnStartup(context);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) widget.routeObserver.subscribe(this, route);
  }

  @override
  void didPushNext() {
    manager.reader.onCovered();
  }

  @override
  void dispose() {
    widget.routeObserver.unsubscribe(this);
    WakelockPlus.disable();
    manager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: manager.searchContextNotifier,
      builder: (context, _) {
        final hasActiveSearch = manager.searchContextNotifier.value != null;
        return PopScope(
          canPop: !hasActiveSearch,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            if (hasActiveSearch) {
              manager.setWordStudyOverlayVisible(true);
            }
          },
          child: Stack(
            key: _guideOverlayKey,
            children: [
              Scaffold(
                appBar: _buildAppBar(),
                drawer: AppDrawer(
                  onSettingsClosed: manager.notifySettingsChanged,
                ),
                body: _buildBody(),
              ),
              _buildGuideOverlay(),
              _buildWordStudyOverlay(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildWordStudyOverlay() {
    return ListenableBuilder(
      listenable: manager.wordStudySessionNotifier,
      builder: (context, _) {
        final session = manager.wordStudySessionNotifier.value;
        if (session == null) return const SizedBox.shrink();

        return Positioned.fill(
          child: ListenableBuilder(
            listenable: session.isOverlayVisibleNotifier,
            builder: (context, _) {
              final isVisible = session.isOverlayVisible;
              return Offstage(
                key: const Key('word_study_offstage'),
                offstage: !isVisible,
                child: TickerMode(
                  enabled: isVisible,
                  child: WordStudyOverlayLayer(
                    session: session,
                    manager: manager,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return PreferredSize(
      preferredSize: const Size.fromHeight(kToolbarHeight),
      child: ListenableBuilder(
        listenable: manager.readingSessionViewModel,
        builder: (context, child) {
          final readingSessionStarted =
              manager.readingSessionViewModel.hasActiveSession;
          return ListenableBuilder(
            listenable: manager.reader,
            builder: (context, _) {
              final ref = manager.reader.currentReference;
              return ReaderAppBar(
                referenceChooserKey: manager.chooserKey,
                displayBookId: ref?.bookId ?? 1,
                displayChapter: ref?.chapter ?? 1,
                displayVerse: ref?.verse ?? 1,
                readingSessionStarted: readingSessionStarted,
                onChapterSelected: (bookId, chapter) =>
                    manager.reader.navigateTo(
                      Reference(bookId: bookId, chapter: chapter, verse: 1),
                    ),
                onVerseSelected: (verse) {
                  manager.reader.seekTo(
                    Reference(
                      bookId: ref?.bookId ?? 1,
                      chapter: ref?.chapter ?? 1,
                      verse: verse,
                    ),
                  );
                },
                onInputModeChanged: manager.setInputMode,
                onTogglePanel: manager.togglePanelState,
                onPlayAudio: () => manager.reader.toggleAudio(),
                onAvailableDigitsChanged: manager.setEnabledDigits,
                onToggleReadingSession: () => toggleReadingSession(context),
                onReadingSessionButtonRectChanged: (rect) {
                  manager
                          .appGuideManager
                          .readingSessionButtonSpotlightRect
                          .value =
                      rect;
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildBody() {
    return Stack(
      children: [
        Listener(
          onPointerDown: _handlePointerDown,
          behavior: HitTestBehavior.translucent,
          child: ReaderBody(manager: manager),
        ),
        ListenableBuilder(
          listenable: Listenable.merge([
            manager.searchContextNotifier,
            manager.reader.audioPlayerViewModel,
          ]),
          builder: (context, _) {
            final searchContext = manager.searchContextNotifier.value;
            if (searchContext == null) return const SizedBox.shrink();
            final bottomPadding = manager.reader.audioPlayerViewModel.isVisible
                ? 180.0
                : 16.0;
            return Positioned(
              bottom: bottomPadding,
              left: 0,
              right: 0,
              child: SafeArea(
                top: false,
                child: Center(
                  child: FloatingReturnPill(contextData: searchContext),
                ),
              ),
            );
          },
        ),
        BottomAudioPlayer(viewModel: manager.reader.audioPlayerViewModel),
        KeypadLayer(manager: manager),
      ],
    );
  }

  Widget _buildGuideOverlay() {
    return ListenableBuilder(
      listenable: Listenable.merge([
        manager.appGuideManager.checkBoxSpotlightRect,
        manager.readingSessionViewModel,
        manager.appGuideManager.readingSessionButtonSpotlightRect,
        manager.appGuideManager.readingCheckboxGuideDismissedNotifier,
        manager.appGuideManager.readingSessionGuideDismissedNotifier,
      ]),
      builder: (context, _) {
        final shouldShowReadingCheckboxGuide =
            manager.appGuideManager.shouldShowReadingCheckboxGuide;
        final shouldShowReadingSessionGuide =
            manager.appGuideManager.shouldShowReadingSessionGuide;

        final checkboxRect = shouldShowReadingCheckboxGuide
            ? manager.appGuideManager.checkBoxSpotlightRect.value
            : null;
        final readingSessionButtonRect = shouldShowReadingSessionGuide
            ? manager.appGuideManager.readingSessionButtonSpotlightRect.value
            : null;

        final objects = <SpotlightObject>[];
        if (checkboxRect != null) {
          objects.add(SpotlightObject.fromGlobalRect(rect: checkboxRect));
        } else if (readingSessionButtonRect != null) {
          objects.add(
            SpotlightObject.fromGlobalRect(rect: readingSessionButtonRect),
          );
        }

        if (objects.isEmpty) return const SizedBox.shrink();

        final l10n = AppLocalizations.of(context)!;

        return Positioned.fill(
          child: Stack(
            children: [
              Positioned.fill(
                child: CutoutView(
                  content: const SizedBox.expand(),
                  objects: objects,
                  enabled: true,
                  touchState: TouchState.disableAll,
                ),
              ),
              if (checkboxRect != null)
                GuideBubble(
                  targetGlobalRect: checkboxRect,
                  panelAreaKey: _guideOverlayKey,
                  onDismiss:
                      manager.appGuideManager.dismissReadingCheckboxGuide,
                  text: l10n.readingCheckboxGuideMessage,
                  dismissText: l10n.gotIt,
                ),
              if (readingSessionButtonRect != null)
                GuideBubble(
                  targetGlobalRect: readingSessionButtonRect,
                  panelAreaKey: _guideOverlayKey,
                  onDismiss: manager.appGuideManager.dismissReadingSessionGuide,
                  text: l10n.readingSessionGuideMessage,
                  dismissText: l10n.gotIt,
                ),
            ],
          ),
        );
      },
    );
  }

  void _handlePointerDown(PointerDownEvent _) {
    FocusManager.instance.primaryFocus?.unfocus();

    if (manager.inputModeNotifier.value != ReferenceInputMode.none) {
      manager.resetKeypad();
    }
  }

  Future<void> toggleReadingSession(BuildContext context) async {
    if (manager.readingSessionViewModel.hasActiveSession) {
      try {
        await manager.readingSessionViewModel.endSession();
      } catch (error, stackTrace) {
        log.error(
          'Failed to end reading session '
          '${manager.readingSessionViewModel.sessionId}',
          error: error,
          stackTrace: stackTrace,
        );
      }
    } else {
      _openSheet(context);
    }
  }

  void _openSheet(BuildContext context) {
    ReadingSheet.navigateTo(context);
  }
}
