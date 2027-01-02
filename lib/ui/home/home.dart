import 'package:material_ui/material_ui.dart';
import 'package:gbt/features/app_guides/app_guides_overlay.dart';
import 'package:gbt/features/app_guides/app_guides_view_model.dart';
import 'package:gbt/features/changelog/views/changelog_dialog.dart';
import 'package:gbt/reader/ui/reader_view.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/ui/home/appbar/drawer.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'home_manager.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.routeObserver});

  final RouteObserver<Route<dynamic>> routeObserver;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final manager = HomeManager();
  final _readingSession = getIt<ReadingSessionViewModel>();
  final _appGuides = getIt<AppGuidesViewModel>();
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
  void dispose() {
    WakelockPlus.disable();
    manager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _readingSession,
        _appGuides.readingCheckboxGuideDismissedNotifier,
        _appGuides.readingSessionGuideDismissedNotifier,
      ]),
      builder: (context, _) {
        return Stack(
          key: _guideOverlayKey,
          children: [
            ReaderView.root(
              drawer: AppDrawer(),
              onReadingSessionButtonRectChanged: (rect) {
                _appGuides.readingSessionButtonSpotlightRect.value = rect;
              },
              showReadingCheckboxGuide:
                  _appGuides.shouldShowReadingCheckboxGuide,
              scrollingEnabled: !_appGuides.anyGuideShown(),
              onReadingCheckboxGuideRectChanged: (rect) {
                _appGuides.checkBoxSpotlightRect.value = rect;
              },
              onReadingCheckboxGuideCompleted:
                  _appGuides.dismissReadingCheckboxGuide,
              routeObserver: widget.routeObserver,
            ),
            AppGuidesOverlay(
              viewModel: _appGuides,
              panelAreaKey: _guideOverlayKey,
              readingSession: _readingSession,
            ),
          ],
        );
      },
    );
  }
}
