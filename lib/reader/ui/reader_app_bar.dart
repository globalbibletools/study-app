import 'package:gbt/design/elements/Button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/reading_plan/ui/reading_session_timer_view.dart';
import 'package:gbt/services/app_guide/global_rect.dart';
import 'package:gbt/services/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/reader_view_model.dart';

typedef ReaderTitleBuilder =
    Widget Function(BuildContext context, Reference? reference);

class ReaderAppBar extends StatelessWidget implements PreferredSizeWidget {
  final ReaderViewModel reader;
  final ReaderTitleBuilder title;
  final VoidCallback onToggleReadingSession;
  final ValueChanged<Rect?>? onReadingSessionButtonRectChanged;
  final _resourceService = getIt<ResourceService>();

  ReaderAppBar({
    super.key,
    required this.reader,
    required this.title,
    required this.onToggleReadingSession,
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
          leading: ValueListenableBuilder<OutdatedResourceCounts>(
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
          ),
          title: title(context, reference),
          actions: [
            //_readingSessionTimer(readingSessionStarted),
            GlobalRectReporter(
              onRectChanged: onReadingSessionButtonRectChanged,
              child: Button.icon(
                icon: readingSessionStarted
                    ? Icons.auto_stories_rounded
                    : Icons.book_rounded,
                onPressed: onToggleReadingSession,
              ),
            ),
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
