import 'package:gbt/design/elements/Button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/services/app_guide/global_rect.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/l10n/book_names.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reading_plan/ui/reading_sheet.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/ui/home/appbar/reference_chooser/reference_chooser.dart';
import 'package:gbt/ui/home/home_manager.dart';

class ReaderAppBar extends StatelessWidget implements PreferredSizeWidget {
  ReaderAppBar.root({
    super.key,
    required this.reader,
    this.onReadingSessionButtonRectChanged,
  }) : _isRoot = true,
       _initialReference = null,
       _homeManager = getIt<HomeManager>();

  ReaderAppBar.ephemeral({
    super.key,
    required this.reader,
    required Reference reference,
  }) : _isRoot = false,
       _initialReference = reference,
       onReadingSessionButtonRectChanged = null,
       _homeManager = null;

  final ReaderViewModel reader;
  final ValueChanged<Rect?>? onReadingSessionButtonRectChanged;
  final bool _isRoot;
  final Reference? _initialReference;
  final HomeManager? _homeManager;
  final _resourceService = getIt<ResourceService>();

  @override
  Widget build(BuildContext context) {
    final session = reader.session;
    return ListenableBuilder(
      listenable: Listenable.merge([reader, ?session]),
      builder: (context, _) {
        final readingSessionStarted = session?.hasActiveSession ?? false;
        final reference = reader.currentReference;
        return AppBar(
          centerTitle: false,
          titleSpacing: 0,
          leading: _buildLeading(context),
          title: _buildTitle(context, reference),
          actions: [
            if (_isRoot)
              _buildReadingPlanAction(context, readingSessionStarted),
            Button.icon(
              icon: Icons.play_arrow,
              onPressed: () => reader.toggleAudio(),
            ),
            Button.icon(
              icon: Icons.splitscreen,
              onPressed: reader.togglePanelState,
            ),
          ],
        );
      },
    );
  }

  Widget _buildLeading(BuildContext context) {
    if (!_isRoot) {
      return Button.icon(
        icon: Icons.arrow_back,
        text: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: () => Navigator.maybePop(context),
      );
    }
    return ValueListenableBuilder<OutdatedResourceCounts>(
      valueListenable: _resourceService.outdatedResourceCounts,
      builder: (context, counts, _) {
        return Badge(
          isLabelVisible: counts.total > 0,
          backgroundColor: Colors.orange,
          alignment: const Alignment(0.2, -0.5),
          child: Button.icon(
            icon: Icons.menu,
            text: MaterialLocalizations.of(context).openAppDrawerTooltip,
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        );
      },
    );
  }

  Widget _buildTitle(BuildContext context, Reference? reference) {
    if (_isRoot) return _buildPicker(context, reference);
    final initial = _initialReference;
    if (initial == null) return const SizedBox.shrink();
    return Text(
      '${bookNameFromId(context, initial.bookId)} '
      '${initial.chapter}:${initial.verse}',
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildPicker(BuildContext context, Reference? reference) {
    final manager = _homeManager!;
    return ReferenceChooser(
      key: manager.chooserKey,
      currentBookName: bookNameFromId(context, reference?.bookId ?? 1),
      currentBookId: reference?.bookId ?? 1,
      currentChapter: reference?.chapter ?? 1,
      currentVerse: reference?.verse ?? 1,
      onChapterSelected: (bookId, chapter) => reader.navigateTo(
        Reference(bookId: bookId, chapter: chapter, verse: 1),
      ),
      onVerseSelected: (verse) {
        reader.seekTo(
          Reference(
            bookId: reference?.bookId ?? 1,
            chapter: reference?.chapter ?? 1,
            verse: verse,
          ),
        );
      },
      onInputModeChanged: manager.setInputMode,
      onAvailableDigitsChanged: manager.setEnabledDigits,
    );
  }

  Widget _buildReadingPlanAction(
    BuildContext context,
    bool readingSessionStarted,
  ) {
    return GlobalRectReporter(
      onRectChanged: onReadingSessionButtonRectChanged,
      child: Button.icon(
        icon: readingSessionStarted
            ? Icons.auto_stories_rounded
            : Icons.book_rounded,
        onPressed: () => _toggleReadingSession(context),
      ),
    );
  }

  Future<void> _toggleReadingSession(BuildContext context) async {
    final manager = _homeManager!;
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
      ReadingSheet.navigateTo(context);
    }
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
