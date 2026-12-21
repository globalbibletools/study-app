import 'package:material_ui/material_ui.dart';
import 'package:gbt/changelog/changelog_dialog.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reader/ui/reader_view.dart';
import 'package:gbt/ui/home/appbar/reference_chooser/reference_chooser.dart';
import 'package:gbt/ui/home/appbar/drawer.dart';
import 'package:gbt/ui/home/common/cutout_view.dart';
import 'package:gbt/ui/home/common/guide_bubble.dart';
import 'package:gbt/ui/home/keypad/keypad_layer.dart';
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
  void dispose() {
    WakelockPlus.disable();
    manager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        manager.readingSessionViewModel,
        manager.appGuideManager.readingCheckboxGuideDismissedNotifier,
        manager.appGuideManager.readingSessionGuideDismissedNotifier,
      ]),
      builder: (context, _) {
        return Stack(
          key: _guideOverlayKey,
          children: [
            ReaderView.root(
              reader: manager.reader,
              drawer: AppDrawer(
                onSettingsClosed: manager.notifySettingsChanged,
              ),
              bodyOverlays: _buildBodyOverlays(),
              settingsVersion: manager.settingsVersionNotifier,
              onReadingSessionButtonRectChanged: (rect) {
                manager
                        .appGuideManager
                        .readingSessionButtonSpotlightRect
                        .value =
                    rect;
              },
              showReadingCheckboxGuide:
                  manager.appGuideManager.shouldShowReadingCheckboxGuide,
              scrollingEnabled: !manager.appGuideManager.anyGuideShown(),
              onReadingCheckboxGuideRectChanged: (rect) {
                manager.appGuideManager.checkBoxSpotlightRect.value = rect;
              },
              onReadingCheckboxGuideCompleted:
                  manager.appGuideManager.dismissReadingCheckboxGuide,
              onKeypadReset: () {
                if (manager.inputModeNotifier.value !=
                    ReferenceInputMode.none) {
                  manager.resetKeypad();
                }
              },
              routeObserver: widget.routeObserver,
            ),
            _buildGuideOverlay(),
          ],
        );
      },
    );
  }

  List<Widget> _buildBodyOverlays() {
    return [KeypadLayer(manager: manager)];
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
}
