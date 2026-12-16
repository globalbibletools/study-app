import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/design/components/nested_navigator.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reading_plan/ui/reading_plan_panel.dart';
import 'package:gbt/reading_plan/ui/reading_plan_panel_view_model.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:material_ui/material_ui.dart';

class ReadingSheet {
  static Future<void> navigateTo(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final messengerViewModel = getIt<MessengerViewModel>();
    ReadingPlanPanelViewModel viewModel;
    try {
      viewModel = await ReadingPlanPanelViewModel.create();
    } catch (error, stackTrace) {
      log.error(
        'Failed to load reading plans',
        error: error,
        stackTrace: stackTrace,
      );
      messengerViewModel.showError(l10n.errorLoadingContent);
      return;
    }

    if (!context.mounted) {
      viewModel.dispose();
      return;
    }

    try {
      await ModalBottomSheet.show<void>(
        context,
        builder: (sheetContext) =>
            NestedNavigator(child: ReadingPlanPanel(viewModel: viewModel)),
      );
    } catch (_) {
      viewModel.dispose();
      rethrow;
    }
  }
}
