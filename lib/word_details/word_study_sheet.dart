import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/design/components/nested_navigator.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:gbt/word_details/views/word_study_view.dart';
import 'package:gbt/word_details/word_study_view_model.dart';
import 'package:material_ui/material_ui.dart';

class WordStudySheet {
  static Future<void> navigateTo(BuildContext context, String wordId) async {
    final l10n = AppLocalizations.of(context)!;
    final messengerViewModel = getIt<MessengerViewModel>();
    WordStudyViewModel viewModel;
    try {
      viewModel = await WordStudyViewModel.create(wordId);
    } catch (error, stackTrace) {
      log.error(
        'Failed to load word details for $wordId',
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
            NestedNavigator(child: WordStudyView(viewModel: viewModel)),
      );
    } catch (_) {
      viewModel.dispose();
      rethrow;
    }
  }
}
