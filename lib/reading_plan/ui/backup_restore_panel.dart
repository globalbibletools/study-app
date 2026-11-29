import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reading_plan/reading_plan_backup_service.dart';
import 'package:gbt/reading_plan/ui/reading_plan_app_bar.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';

typedef PickedBackupFile = ({String? path, Uint8List? bytes});

typedef PickBackupFile =
    Future<PickedBackupFile?> Function({required String dialogTitle});

typedef SaveBackupFile =
    Future<Uri?> Function({
      required String dialogTitle,
      required String fileName,
      required Uint8List bytes,
    });

enum _BackupAction { create, import, export, restore, delete }

class BackupRestorePanel extends StatefulWidget {
  const BackupRestorePanel({
    super.key,
    this.backupService,
    this.sessionViewModel,
    this.messenger,
    this.pickBackupFile,
    this.saveBackupFile,
  });

  final ReadingPlanBackupService? backupService;
  final ReadingSessionViewModel? sessionViewModel;
  final MessengerViewModel? messenger;
  final PickBackupFile? pickBackupFile;
  final SaveBackupFile? saveBackupFile;

  static Future<void> navigateTo(BuildContext context) {
    return Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const BackupRestorePanel()));
  }

  @override
  State<BackupRestorePanel> createState() => _BackupRestorePanelState();
}

class _BackupRestorePanelState extends State<BackupRestorePanel> {
  late final ReadingPlanBackupService _backupService;
  late final ReadingSessionViewModel _sessionViewModel;
  late final MessengerViewModel _messenger;
  late final PickBackupFile _pickBackupFile;
  late final SaveBackupFile _saveBackupFile;

  List<ReadingSessionBackupInfo> _backups = [];
  bool _operationInFlight = false;
  _BackupAction? _pendingAction;
  String? _pendingBackupPath;

  bool get _isBusy => _operationInFlight;

  @override
  void initState() {
    super.initState();
    _backupService = widget.backupService ?? getIt<ReadingPlanBackupService>();
    _sessionViewModel =
        widget.sessionViewModel ?? getIt<ReadingSessionViewModel>();
    _messenger = widget.messenger ?? getIt<MessengerViewModel>();
    _pickBackupFile = widget.pickBackupFile ?? _defaultPickBackupFile;
    _saveBackupFile = widget.saveBackupFile ?? _defaultSaveBackupFile;
    _loadBackups();
  }

  Future<void> _loadBackups() async {
    try {
      final backups = await _backupService.listBackups();
      if (!mounted) return;
      setState(() {
        _backups = backups;
      });
    } catch (error) {
      if (!mounted) return;
      _messenger.showError(
        AppLocalizations.of(context)!.errorMessage(error.toString()),
      );
    }
  }

  void _beginOperation() {
    setState(() {
      _operationInFlight = true;
    });
  }

  void _startAction(_BackupAction action, {String? backupPath}) {
    setState(() {
      _operationInFlight = true;
      _pendingAction = action;
      _pendingBackupPath = backupPath;
    });
  }

  void _finishAction() {
    if (!mounted) return;
    setState(() {
      _operationInFlight = false;
      _pendingAction = null;
      _pendingBackupPath = null;
    });
  }

  Future<void> _createBackup() async {
    if (_isBusy) return;

    final l10n = AppLocalizations.of(context)!;
    _startAction(_BackupAction.create);

    try {
      await _backupService.createBackup();
      await _loadBackups();
      _messenger.showSuccess(l10n.backupCreated);
    } catch (error) {
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
    } finally {
      _finishAction();
    }
  }

  Future<void> _exportBackup() async {
    if (_isBusy) return;

    final l10n = AppLocalizations.of(context)!;
    _beginOperation();

    try {
      final backupPath = await _backupService.createBackup();
      final bytes = await _backupService.readBackupBytes(backupPath);
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final targetUri = await _saveBackupFile(
        dialogTitle: l10n.chooseBackupLocation,
        fileName: 'reading_session_$timestamp.json',
        bytes: bytes,
      );

      if (targetUri == null) {
        await _loadBackups();
        return;
      }

      if (!mounted) return;
      _startAction(_BackupAction.export);
      await _loadBackups();
      _messenger.showSuccess(l10n.backupExported);
    } catch (error) {
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
    } finally {
      _finishAction();
    }
  }

  Future<void> _importBackup() async {
    if (_isBusy) return;

    final l10n = AppLocalizations.of(context)!;
    _beginOperation();

    try {
      final file = await _pickBackupFile(dialogTitle: l10n.selectBackupFile);
      if (file == null || !mounted) return;

      _startAction(_BackupAction.import);

      final confirmed = await _confirmReplacement(
        title: l10n.importBackupQuestion,
        content: l10n.importBackupConfirmation,
        actionLabel: l10n.importBackup,
      );
      if (confirmed != true) return;

      await _restoreDatabase(() {
        final path = file.path;
        if (path != null) {
          return _backupService.restoreBackup(path);
        }
        return _backupService.restoreBackupBytes(file.bytes!);
      });

      await _loadBackups();
      _messenger.showSuccess(l10n.backupImported);
    } catch (error) {
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
    } finally {
      _finishAction();
    }
  }

  Future<void> _restoreBackup(ReadingSessionBackupInfo backup) async {
    if (_isBusy) return;

    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _confirmReplacement(
      title: l10n.restoreBackupQuestion,
      content: l10n.restoreBackupConfirmation,
      actionLabel: l10n.restore,
    );
    if (confirmed != true || !mounted) return;

    _startAction(_BackupAction.restore, backupPath: backup.path);

    try {
      await _restoreDatabase(() => _backupService.restoreBackup(backup.path));
      await _loadBackups();
      _messenger.showSuccess(l10n.backupRestored);
    } catch (error) {
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
    } finally {
      _finishAction();
    }
  }

  Future<void> _deleteBackup(ReadingSessionBackupInfo backup) async {
    if (_isBusy) return;

    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _confirmReplacement(
      title: l10n.deleteBackupQuestion,
      content: l10n.deleteBackupConfirmation,
      actionLabel: l10n.delete,
    );
    if (confirmed != true || !mounted) return;

    _startAction(_BackupAction.delete, backupPath: backup.path);

    try {
      await _backupService.deleteBackup(backup.path);
      await _loadBackups();
    } catch (error) {
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
    } finally {
      _finishAction();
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
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _restoreDatabase(Future<void> Function() restore) async {
    await _sessionViewModel.resetForDatabaseRestore();
    await restore();
  }

  Future<PickedBackupFile?> _defaultPickBackupFile({
    required String dialogTitle,
  }) async {
    final files = await FilePicker.pickFiles(
      dialogTitle: dialogTitle,
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (files.isEmpty) return null;

    final file = files.single;
    final path = file.path;
    if (path != null) {
      return (path: path, bytes: null);
    }
    return (path: null, bytes: await file.readAsBytes());
  }

  Future<Uri?> _defaultSaveBackupFile({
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
    return Column(
      children: [
        ReadingPlanAppBar(
          title: Text(l10n.backups),
          centerTitle: false,
          onBack: () => Navigator.of(context).maybePop(),
          actions: [
            IconButton(
              key: const ValueKey('importBackupButton'),
              icon: _pendingAction == _BackupAction.import
                  ? _loadingIndicator(color: IconTheme.of(context).color)
                  : const Icon(Icons.file_upload),
              tooltip: l10n.importBackup,
              onPressed: _isBusy ? null : _importBackup,
            ),
            IconButton(
              key: const ValueKey('exportBackupButton'),
              icon: _pendingAction == _BackupAction.export
                  ? _loadingIndicator(color: IconTheme.of(context).color)
                  : const Icon(Icons.file_download),
              tooltip: l10n.exportBackup,
              onPressed: _isBusy ? null : _exportBackup,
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
  }

  Widget _addBackupButton(AppLocalizations l10n) {
    final creating = _pendingAction == _BackupAction.create;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        key: const ValueKey('addBackupButton'),
        onPressed: creating || !_isBusy ? _createBackup : null,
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
    if (_backups.isEmpty) {
      return Center(
        child: Text(l10n.noBackupsCreatedYet, textAlign: TextAlign.center),
      );
    }

    return ListView(
      children: _backups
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
                      action: _BackupAction.restore,
                      icon: Icons.restore,
                      color: Theme.of(context).colorScheme.primary,
                      tooltip: l10n.restore,
                      onPressed: () => _restoreBackup(backup),
                    ),
                    _backupAction(
                      backup: backup,
                      action: _BackupAction.delete,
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
    required _BackupAction action,
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    final pending =
        _pendingAction == action && _pendingBackupPath == backup.path;

    return SizedBox(
      width: 40,
      height: 40,
      child: pending
          ? Center(child: _loadingIndicator(color: color))
          : IconButton(
              key: ValueKey('${action.name}Backup-${backup.path}'),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 40, height: 40),
              visualDensity: VisualDensity.compact,
              color: color,
              icon: Icon(icon),
              tooltip: tooltip,
              onPressed: _isBusy ? null : onPressed,
            ),
    );
  }
}
