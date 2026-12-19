import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reading_plan/reading_plan_backup_service.dart';
import 'package:gbt/reading_plan/ui/backup_restore_view_model.dart';
import 'package:gbt/reading_plan/ui/reading_plan_app_bar.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';

typedef PickBackupFileDialog =
    Future<Uint8List?> Function({required String dialogTitle});

typedef SaveBackupFileDialog =
    Future<Uri?> Function({
      required String dialogTitle,
      required String fileName,
      required Uint8List bytes,
    });

class BackupRestorePanel extends StatefulWidget {
  const BackupRestorePanel({
    super.key,
    required this.viewModel,
    required this.pickBackupFile,
    required this.saveBackupFile,
  });

  final BackupRestoreViewModel viewModel;
  final PickBackupFileDialog pickBackupFile;
  final SaveBackupFileDialog saveBackupFile;

  static Future<void> navigateTo(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = getIt<MessengerViewModel>();
    BackupRestoreViewModel viewModel;
    try {
      viewModel = await BackupRestoreViewModel.create();
    } catch (error, stackTrace) {
      log.error(
        'Failed to load reading session backups',
        error: error,
        stackTrace: stackTrace,
      );
      if (!context.mounted) return;
      messenger.showError(l10n.errorLoadingContent);
      return;
    }

    if (!context.mounted) {
      viewModel.dispose();
      return;
    }

    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => BackupRestorePanel(
            viewModel: viewModel,
            pickBackupFile: _pickBackupFile,
            saveBackupFile: _saveBackupFile,
          ),
        ),
      );
    } catch (_) {
      viewModel.dispose();
      rethrow;
    }
  }

  @override
  State<BackupRestorePanel> createState() => _BackupRestorePanelState();
}

class _BackupRestorePanelState extends State<BackupRestorePanel> {
  late final BackupRestoreViewModel viewModel;
  final _messenger = getIt<MessengerViewModel>();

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

  Future<void> _createBackup() async {
    final l10n = AppLocalizations.of(context)!;

    try {
      await viewModel.createBackup();
      if (!mounted) return;
      _messenger.showSuccess(l10n.backupCreated);
    } catch (error, stackTrace) {
      log.error(
        'Failed to create reading session backup',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
    }
  }

  Future<void> _exportBackup() async {
    final l10n = AppLocalizations.of(context)!;

    try {
      final export = await viewModel.prepareExport();
      if (!mounted) return;

      final targetUri = await widget.saveBackupFile(
        dialogTitle: l10n.chooseBackupLocation,
        fileName: export.fileName,
        bytes: export.bytes,
      );
      if (targetUri == null || !mounted) return;

      log.info('Exported reading session backup to ${targetUri.path}');
      _messenger.showSuccess(l10n.backupExported);
    } catch (error, stackTrace) {
      log.error(
        'Failed to export reading session backup',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
    } finally {
      viewModel.completeExport();
    }
  }

  Future<void> _importBackup() async {
    final l10n = AppLocalizations.of(context)!;

    Uint8List? bytes;
    try {
      bytes = await widget.pickBackupFile(dialogTitle: l10n.selectBackupFile);
    } catch (error, stackTrace) {
      log.error(
        'Failed to pick reading session backup file',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
      return;
    }
    if (bytes == null || !mounted) return;

    final confirmed = await _confirmReplacement(
      title: l10n.importBackupQuestion,
      content: l10n.importBackupConfirmation,
      actionLabel: l10n.importBackup,
    );
    if (confirmed != true || !mounted) return;

    try {
      await viewModel.importBackup(bytes);
      if (!mounted) return;
      _messenger.showSuccess(l10n.backupImported);
    } catch (error, stackTrace) {
      log.error(
        'Failed to import reading session backup',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
    }
  }

  Future<void> _restoreBackup(ReadingSessionBackupInfo backup) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _confirmReplacement(
      title: l10n.restoreBackupQuestion,
      content: l10n.restoreBackupConfirmation,
      actionLabel: l10n.restore,
    );
    if (confirmed != true || !mounted) return;

    try {
      await viewModel.restoreBackup(backup);
      if (!mounted) return;
      _messenger.showSuccess(l10n.backupRestored);
    } catch (error, stackTrace) {
      log.error(
        'Failed to restore reading session backup ${backup.name}',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
    }
  }

  Future<void> _deleteBackup(ReadingSessionBackupInfo backup) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _confirmReplacement(
      title: l10n.deleteBackupQuestion,
      content: l10n.deleteBackupConfirmation,
      actionLabel: l10n.delete,
    );
    if (confirmed != true || !mounted) return;

    try {
      await viewModel.deleteBackup(backup);
    } catch (error, stackTrace) {
      log.error(
        'Failed to delete reading session backup ${backup.name}',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
    }
  }

  Future<bool?> _confirmReplacement({
    required String title,
    required String content,
    required String actionLabel,
  }) {
    final l10n = AppLocalizations.of(context)!;
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          Button.ghost(
            text: l10n.cancel,
            onPressed: () => Navigator.pop(context, false),
          ),
          Button.filled(
            text: actionLabel,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    final month = dateTime.month.toString().padLeft(2, '0');
    final day = dateTime.day.toString().padLeft(2, '0');
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '${dateTime.year}-$month-$day $hour:$minute';
  }

  String _formatKilobytes(int sizeBytes) {
    return (sizeBytes / 1024).toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        return Column(
          children: [
            ReadingPlanAppBar(
              title: Text(l10n.backups),
              centerTitle: false,
              onBack: () => Navigator.of(context).maybePop(),
              actions: [
                IconButton(
                  key: const ValueKey('importBackupButton'),
                  icon:
                      viewModel.pendingAction?.action ==
                          BackupRestoreAction.import
                      ? _loadingIndicator(color: IconTheme.of(context).color)
                      : const Icon(Icons.file_upload),
                  tooltip: l10n.importBackup,
                  onPressed: viewModel.isBusy ? null : _importBackup,
                ),
                IconButton(
                  key: const ValueKey('exportBackupButton'),
                  icon:
                      viewModel.pendingAction?.action ==
                          BackupRestoreAction.export
                      ? _loadingIndicator(color: IconTheme.of(context).color)
                      : const Icon(Icons.file_download),
                  tooltip: l10n.exportBackup,
                  onPressed: viewModel.isBusy ? null : _exportBackup,
                ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    Expanded(child: _backupList(l10n)),
                    _addBackupButton(l10n),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _addBackupButton(AppLocalizations l10n) {
    final creating =
        viewModel.pendingAction?.action == BackupRestoreAction.create;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        key: const ValueKey('addBackupButton'),
        onPressed: creating || !viewModel.isBusy ? _createBackup : null,
        child: creating
            ? _loadingIndicator(color: Theme.of(context).colorScheme.onPrimary)
            : Text(
                l10n.addBackup,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
      ),
    );
  }

  Widget _loadingIndicator({Color? color}) {
    return SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );
  }

  Widget _backupList(AppLocalizations l10n) {
    if (viewModel.backups.isEmpty) {
      return Center(
        child: Text(l10n.noBackupsCreatedYet, textAlign: TextAlign.center),
      );
    }

    return ListView(
      children: viewModel.backups
          .map(
            (backup) => Card(
              elevation: 0,
              child: ListTile(
                contentPadding: const EdgeInsetsDirectional.only(start: 16),
                title: Text(_formatDateTime(backup.modifiedAt)),
                subtitle: Text(
                  l10n.backupSizeKb(_formatKilobytes(backup.sizeBytes)),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _backupAction(
                      backup: backup,
                      action: BackupRestoreAction.restore,
                      icon: Icons.restore,
                      color: Theme.of(context).colorScheme.primary,
                      tooltip: l10n.restore,
                      onPressed: () => _restoreBackup(backup),
                    ),
                    _backupAction(
                      backup: backup,
                      action: BackupRestoreAction.delete,
                      icon: Icons.delete_outline,
                      color: Theme.of(context).colorScheme.error,
                      tooltip: l10n.delete,
                      onPressed: () => _deleteBackup(backup),
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _backupAction({
    required ReadingSessionBackupInfo backup,
    required BackupRestoreAction action,
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    final pending = viewModel.pendingAction;
    final active =
        pending?.action == action && pending?.backupPath == backup.path;

    return SizedBox(
      width: 40,
      height: 40,
      child: active
          ? Center(child: _loadingIndicator(color: color))
          : IconButton(
              key: ValueKey('${action.name}Backup-${backup.path}'),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 40, height: 40),
              visualDensity: VisualDensity.compact,
              color: color,
              icon: Icon(icon),
              tooltip: tooltip,
              onPressed: viewModel.isBusy ? null : onPressed,
            ),
    );
  }
}

Future<Uint8List?> _pickBackupFile({required String dialogTitle}) async {
  final files = await FilePicker.pickFiles(
    dialogTitle: dialogTitle,
    type: FileType.custom,
    allowedExtensions: ['json'],
  );
  if (files.isEmpty) return null;

  return files.single.readAsBytes();
}

Future<Uri?> _saveBackupFile({
  required String dialogTitle,
  required String fileName,
  required Uint8List bytes,
}) {
  return FilePicker.saveFile(
    dialogTitle: dialogTitle,
    fileName: fileName,
    bytes: bytes,
    mimeType: 'application/json',
  );
}
