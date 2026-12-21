import 'package:gbt/design/elements/Button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/reading_plan/ui/reading_session_timer_view.dart';
import 'package:gbt/services/app_guide/global_rect.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/l10n/book_names.dart';
import 'package:gbt/reader/reader_view_model.dart';

typedef ReaderTitleBuilder =
    Widget Function(BuildContext context, Reference? reference);

enum ReaderAppBarLeading { drawer, back }

enum ReaderAppBarTitleMode { chooser, reference }

@immutable
class ReaderAppBarConfig {
  const ReaderAppBarConfig({
    required this.leading,
    required this.titleMode,
    required this.showReadingPlanButton,
    required this.reportsReadingSessionButtonRect,
  });

  const ReaderAppBarConfig.root()
    : leading = ReaderAppBarLeading.drawer,
      titleMode = ReaderAppBarTitleMode.chooser,
      showReadingPlanButton = true,
      reportsReadingSessionButtonRect = true;

  const ReaderAppBarConfig.ephemeral()
    : leading = ReaderAppBarLeading.back,
      titleMode = ReaderAppBarTitleMode.reference,
      showReadingPlanButton = false,
      reportsReadingSessionButtonRect = false;

  final ReaderAppBarLeading leading;
  final ReaderAppBarTitleMode titleMode;
  final bool showReadingPlanButton;
  final bool reportsReadingSessionButtonRect;

  ReaderAppBarConfig copyWith({
    ReaderAppBarLeading? leading,
    ReaderAppBarTitleMode? titleMode,
    bool? showReadingPlanButton,
    bool? reportsReadingSessionButtonRect,
  }) {
    return ReaderAppBarConfig(
      leading: leading ?? this.leading,
      titleMode: titleMode ?? this.titleMode,
      showReadingPlanButton:
          showReadingPlanButton ?? this.showReadingPlanButton,
      reportsReadingSessionButtonRect:
          reportsReadingSessionButtonRect ??
          this.reportsReadingSessionButtonRect,
    );
  }
}

class ReaderAppBar extends StatelessWidget implements PreferredSizeWidget {
  final ReaderViewModel reader;
  final ReaderAppBarConfig config;
  final ReaderTitleBuilder? title;
  final VoidCallback? onToggleReadingSession;
  final ValueChanged<Rect?>? onReadingSessionButtonRectChanged;
  late final _resourceService = getIt<ResourceService>();

  ReaderAppBar({
    super.key,
    required this.reader,
    required this.config,
    this.title,
    this.onToggleReadingSession,
    this.onReadingSessionButtonRectChanged,
  });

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
            //_readingSessionTimer(readingSessionStarted),
            if (config.showReadingPlanButton)
              _buildReadingPlanAction(readingSessionStarted),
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
    switch (config.leading) {
      case ReaderAppBarLeading.drawer:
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
      case ReaderAppBarLeading.back:
        return Button.icon(
          icon: Icons.arrow_back,
          text: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => Navigator.maybePop(context),
        );
    }
  }

  Widget _buildTitle(BuildContext context, Reference? reference) {
    switch (config.titleMode) {
      case ReaderAppBarTitleMode.chooser:
        return title?.call(context, reference) ?? const SizedBox.shrink();
      case ReaderAppBarTitleMode.reference:
        return ListenableBuilder(
          listenable: reader,
          builder: (context, _) {
            final current = reader.displayReference ?? reader.currentReference;
            if (current == null) return const SizedBox.shrink();
            return Text(
              '${bookNameFromId(context, current.bookId)} '
              '${current.chapter}:${current.verse}',
              overflow: TextOverflow.ellipsis,
            );
          },
        );
    }
  }

  Widget _buildReadingPlanAction(bool readingSessionStarted) {
    final button = Button.icon(
      icon: readingSessionStarted
          ? Icons.auto_stories_rounded
          : Icons.book_rounded,
      onPressed: onToggleReadingSession,
    );
    if (!config.reportsReadingSessionButtonRect) return button;
    return GlobalRectReporter(
      onRectChanged: onReadingSessionButtonRectChanged,
      child: button,
    );
  }

  // ignore: unused_element
  Widget _readingSessionTimer(bool readingSessionStarted) {
    if (readingSessionStarted) {
      return ReadingSessionTimerView();
    } else {
      return const SizedBox.shrink();
    }
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
