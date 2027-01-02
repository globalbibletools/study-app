import 'package:gbt/design/elements/Button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/features/app_guides/global_rect_reporter.dart';
import 'package:gbt/domains/resources/resource.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/book_names.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/reader_settings_bottom_sheet.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/features/reading_plans/views/reading_plan_bottom_sheet.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/ui/home/appbar/reference_chooser/reference_chooser.dart';

class ReaderAppBar extends StatefulWidget implements PreferredSizeWidget {
  ReaderAppBar.root({
    super.key,
    required this.reader,
    this.onReadingSessionButtonRectChanged,
  }) : _isRoot = true,
       _initialReference = null,
       _readingSessionViewModel = getIt<ReadingSessionViewModel>();

  const ReaderAppBar.ephemeral({
    super.key,
    required this.reader,
    required Reference reference,
  }) : _isRoot = false,
       _initialReference = reference,
       onReadingSessionButtonRectChanged = null,
       _readingSessionViewModel = null;

  final ReaderViewModel reader;
  final ValueChanged<Rect?>? onReadingSessionButtonRectChanged;
  final bool _isRoot;
  final Reference? _initialReference;
  final ReadingSessionViewModel? _readingSessionViewModel;

  @override
  State<ReaderAppBar> createState() => _ReaderAppBarState();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _ReaderAppBarState extends State<ReaderAppBar> {
  late final Stream<OutdatedResourceCounts> _outdatedCounts;

  @override
  void initState() {
    super.initState();
    _outdatedCounts = getIt<ResourceQueryService>()
        .watchOutdatedResourceCounts();
  }

  @override
  Widget build(BuildContext context) {
    final reader = widget.reader;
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
            if (widget._isRoot)
              _buildReadingPlanAction(context, readingSessionStarted),
            Button.icon(
              icon: Icons.play_arrow,
              onPressed: () => reader.toggleAudio(),
            ),
            Button.icon(
              icon: Icons.tune,
              text: AppLocalizations.of(context)!.readerSettings,
              onPressed: () => ReaderSettingsBottomSheet.show(context),
            ),
          ],
        );
      },
    );
  }

  Widget _buildLeading(BuildContext context) {
    if (!widget._isRoot) {
      return Button.icon(
        icon: Icons.arrow_back,
        text: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: () => Navigator.maybePop(context),
      );
    }
    return StreamBuilder<OutdatedResourceCounts>(
      stream: _outdatedCounts,
      builder: (context, snapshot) {
        final total = snapshot.data?.total ?? 0;
        return Badge(
          isLabelVisible: total > 0,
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
    if (widget._isRoot) return _buildPicker(context, reference);
    final initial = widget._initialReference;
    if (initial == null) return const SizedBox.shrink();
    return Text(
      '${bookNameFromId(context, initial.bookId)} '
      '${initial.chapter}:${initial.verse}',
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildPicker(BuildContext context, Reference? reference) {
    return ReferenceChooser(
      currentBookName: bookNameFromId(context, reference?.bookId ?? 1),
      currentBookId: reference?.bookId ?? 1,
      currentChapter: reference?.chapter ?? 1,
      currentVerse: reference?.verse ?? 1,
      onChapterSelected: (bookId, chapter) => widget.reader.navigateTo(
        Reference(bookId: bookId, chapter: chapter, verse: 1),
      ),
      onVerseSelected: (verse) {
        widget.reader.seekTo(
          Reference(
            bookId: reference?.bookId ?? 1,
            chapter: reference?.chapter ?? 1,
            verse: verse,
          ),
        );
      },
    );
  }

  Widget _buildReadingPlanAction(
    BuildContext context,
    bool readingSessionStarted,
  ) {
    return GlobalRectReporter(
      onRectChanged: widget.onReadingSessionButtonRectChanged,
      child: Button.icon(
        icon: readingSessionStarted
            ? Icons.auto_stories_rounded
            : Icons.book_rounded,
        onPressed: () => _toggleReadingSession(context),
      ),
    );
  }

  Future<void> _toggleReadingSession(BuildContext context) async {
    final viewModel = widget._readingSessionViewModel!;
    if (viewModel.hasActiveSession) {
      try {
        await viewModel.endSession();
      } catch (error, stackTrace) {
        log.error(
          'Failed to end reading session ${viewModel.sessionId}',
          error: error,
          stackTrace: stackTrace,
        );
      }
    } else {
      ReadingPlanBottomSheet.show(context);
    }
  }
}
