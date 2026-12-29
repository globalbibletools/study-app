import 'package:gbt/design/components/bottom_sheet_header.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/domains/reading_plans/reading_plan_read_models.dart';
import 'package:gbt/features/reading_plans/views/backup_restore_view.dart';
import 'package:gbt/features/reading_plans/views/edit_reading_plan_view.dart';
import 'package:gbt/features/reading_plans/components/reading_plan_card.dart';
import 'package:gbt/features/reading_plans/views/reading_plan_detail_view.dart';
import 'package:gbt/features/reading_plans/reading_plan_sheet_view_model.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:material_ui/material_ui.dart';

class ReadingPlanBottomSheet extends StatefulWidget {
  const ReadingPlanBottomSheet({super.key, required this.viewModel});

  final ReadingPlanSheetViewModel viewModel;

  static Future<void> show(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final messengerViewModel = getIt<MessengerViewModel>();
    ReadingPlanSheetViewModel viewModel;
    try {
      viewModel = await ReadingPlanSheetViewModel.create();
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
        builder: (sheetContext) => ReadingPlanBottomSheet(viewModel: viewModel),
      );
    } catch (_) {
      viewModel.dispose();
      rethrow;
    }
  }

  @override
  State<ReadingPlanBottomSheet> createState() => _ReadingPlanBottomSheetState();
}

class _ReadingPlanBottomSheetState extends State<ReadingPlanBottomSheet> {
  late final ReadingPlanSheetViewModel viewModel;

  @override
  void initState() {
    super.initState();
    viewModel = widget.viewModel;
  }

  @override
  void dispose() {
    viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final l10n = AppLocalizations.of(context)!;
        return Column(
          children: [
            BottomSheetHeader(
              title: Text(l10n.readingPlans),
              actions: [
                Button.icon(
                  key: const ValueKey('openBackupRestoreButton'),
                  icon: Icons.save_alt,
                  text: l10n.backupRestore,
                  onPressed: _openBackupRestore,
                ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  spacing: 16,
                  children: [
                    Expanded(child: _planList()),
                    _createNewPlanButton(),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _planList() {
    final l10n = AppLocalizations.of(context)!;
    if (viewModel.plans.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.noReadingPlans, textAlign: TextAlign.center),
            Text(l10n.createYourFirstPlanBelow, textAlign: TextAlign.center),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(top: 16),
      children: viewModel.plans
          .map(
            (plan) => ReadingPlanCard(
              plan: plan,
              onOpenDetails: () => _openPlanDetails(plan),
              onEdit: () => _editPlan(plan),
              onStartSession: () => _startReadingSession(plan),
            ),
          )
          .toList(),
    );
  }

  Widget _createNewPlanButton() {
    final l10n = AppLocalizations.of(context)!;
    return Button.filled(
      text: l10n.createNewPlan,
      isExpanded: true,
      onPressed: () => _createNewPlan(l10n.defaultReadingPlanName),
    );
  }

  Future<void> _createNewPlan(String defaultName) async {
    await EditReadingPlanView.navigateToNew(context, defaultName);

    if (!mounted) return;
    await viewModel.refresh();
  }

  Future<void> _openPlanDetails(ReadingPlanSummary plan) async {
    final planId = plan.planId;

    await ReadingPlanDetailView.navigateTo(context, planId);

    if (!mounted) return;
    await viewModel.refresh();
  }

  Future<void> _editPlan(ReadingPlanSummary plan) async {
    final planId = plan.planId;

    await EditReadingPlanView.navigateToExisting(
      context,
      planId,
      fullscreenDialog: true,
    );

    if (!mounted) return;
    await viewModel.refresh();
  }

  Future<void> _startReadingSession(ReadingPlanSummary plan) async {
    try {
      await viewModel.startReadingSession(plan);
    } catch (error, stackTrace) {
      log.error(
        'Failed to start reading session for plan ${plan.planId}',
        error: error,
        stackTrace: stackTrace,
      );
      return;
    }

    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _openBackupRestore() async {
    await BackupRestoreView.navigateTo(context);

    if (!mounted) return;
    await viewModel.refresh();
  }
}
