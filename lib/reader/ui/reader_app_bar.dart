import 'package:gbt/design/elements/Button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/services/app_guide/global_rect.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/l10n/book_names.dart';
import 'package:gbt/reader/reader_view_model.dart';
import 'package:gbt/reader/ui/reference_picker_sheet.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/reading_plan/ui/reading_plan_bottom_sheet.dart';
import 'package:gbt/services/logging/log.dart' as log;

class ReaderAppBar extends StatelessWidget implements PreferredSizeWidget {
  ReaderAppBar.root({
    super.key,
    required this.reader,
    this.onReadingSessionButtonRectChanged,
  }) : _isRoot = true,
       _initialReference = null,
       _readingSessionViewModel = getIt<ReadingSessionViewModel>();

  ReaderAppBar.ephemeral({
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
    final currentReference =
        reference ?? const Reference(bookId: 1, chapter: 1, verse: 1);
    final label =
        '${bookNameFromId(context, currentReference.bookId)} '
        '${currentReference.chapter}:${currentReference.verse}';
    final theme = Theme.of(context);
    final titleStyle =
        theme.appBarTheme.titleTextStyle ?? theme.textTheme.titleLarge;
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.copyWith(
          labelLarge: theme.textTheme.labelLarge?.copyWith(
            fontSize: titleStyle?.fontSize,
          ),
        ),
      ),
      child: Button.ghost(
        text: label,
        onPressed: () => _openReferencePicker(context, currentReference),
      ),
    );
  }

  Future<void> _openReferencePicker(
    BuildContext context,
    Reference currentReference,
  ) async {
    final selected = await ReferencePickerSheet.show(
      context,
      currentReference: currentReference,
    );
    if (selected == null) return;
    if (selected.bookId == currentReference.bookId &&
        selected.chapter == currentReference.chapter) {
      reader.seekTo(selected);
    } else {
      reader.navigateTo(selected);
    }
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
    final viewModel = _readingSessionViewModel!;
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

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
