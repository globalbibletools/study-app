import 'package:material_ui/material_ui.dart';
import 'package:gbt/features/app_guides/app_guides_view_model.dart';
import 'package:gbt/features/app_guides/cutout_view.dart';
import 'package:gbt/features/app_guides/guide_bubble.dart';
import 'package:gbt/features/reading_session/reading_session_view_model.dart';
import 'package:gbt/l10n/app_localizations.dart';

class AppGuidesOverlay extends StatelessWidget {
  const AppGuidesOverlay({
    super.key,
    required this.viewModel,
    required this.panelAreaKey,
    required this.readingSession,
  });

  final AppGuidesViewModel viewModel;
  final GlobalKey panelAreaKey;
  final ReadingSessionViewModel readingSession;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        viewModel.checkBoxSpotlightRect,
        readingSession,
        viewModel.readingSessionButtonSpotlightRect,
        viewModel.readingCheckboxGuideDismissedNotifier,
        viewModel.readingSessionGuideDismissedNotifier,
      ]),
      builder: (context, _) {
        final shouldShowReadingCheckboxGuide =
            viewModel.shouldShowReadingCheckboxGuide;
        final shouldShowReadingSessionGuide =
            viewModel.shouldShowReadingSessionGuide;

        final checkboxRect = shouldShowReadingCheckboxGuide
            ? viewModel.checkBoxSpotlightRect.value
            : null;
        final readingSessionButtonRect = shouldShowReadingSessionGuide
            ? viewModel.readingSessionButtonSpotlightRect.value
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
                  panelAreaKey: panelAreaKey,
                  onDismiss: viewModel.dismissReadingCheckboxGuide,
                  text: l10n.readingCheckboxGuideMessage,
                  dismissText: l10n.gotIt,
                ),
              if (readingSessionButtonRect != null)
                GuideBubble(
                  targetGlobalRect: readingSessionButtonRect,
                  panelAreaKey: panelAreaKey,
                  onDismiss: viewModel.dismissReadingSessionGuide,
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
