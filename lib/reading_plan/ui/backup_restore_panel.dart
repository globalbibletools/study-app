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
  bool _busy = false;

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

  Future<void> _exportBackup() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
    });

    try {
      final backupPath = await _backupService.createBackup();
      final bytes = await _backupService.readBackupBytes(backupPath);
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final targetUri = await _saveBackupFile(
        dialogTitle: l10n.chooseBackupLocation,
        fileName: 'reading_session_$timestamp.json',
        bytes: bytes,
      );

      await _loadBackups();
      if (targetUri == null) return;

      _messenger.showSuccess(l10n.backupExported);
    } catch (error) {
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _importBackup() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
    });

    PickedBackupFile? file;
    try {
      file = await _pickBackupFile(dialogTitle: l10n.selectBackupFile);
    } catch (error) {
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
      return;
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }

    final pickedFile = file;
    if (pickedFile == null || !mounted) return;

    final confirmed = await _confirmReplacement(
      title: l10n.importBackupQuestion,
      content: l10n.importBackupConfirmation,
      actionLabel: l10n.importBackup,
    );
    if (confirmed != true) return;

    setState(() {
      _busy = true;
    });

    try {
      await _restoreDatabase(() {
        final path = pickedFile.path;
        if (path != null) {
          return _backupService.restoreBackup(path);
        }
        return _backupService.restoreBackupBytes(pickedFile.bytes!);
      });

      await _loadBackups();
      _messenger.showSuccess(l10n.backupImported);
    } catch (error) {
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _restoreBackup(ReadingSessionBackupInfo backup) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _confirmReplacement(
      title: l10n.restoreBackupQuestion,
      content: l10n.restoreBackupConfirmation,
      actionLabel: l10n.restore,
    );
    if (confirmed != true) return;

    setState(() {
      _busy = true;
    });

    try {
      await _restoreDatabase(() => _backupService.restoreBackup(backup.path));
      await _loadBackups();
      _messenger.showSuccess(l10n.backupRestored);
    } catch (error) {
      if (!mounted) return;
      _messenger.showError(l10n.errorMessage(error.toString()));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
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
          title: Text(l10n.backupRestore),
          onBack: () => Navigator.of(context).maybePop(),
          actions: [
            IconButton(
              key: const ValueKey('importBackupButton'),
              icon: const Icon(Icons.download_for_offline_outlined),
              tooltip: l10n.importBackup,
              onPressed: _busy ? null : _importBackup,
            ),
            IconButton(
              key: const ValueKey('exportBackupButton'),
              icon: const Icon(Icons.upload_file),
              tooltip: l10n.exportBackup,
              onPressed: _busy ? null : _exportBackup,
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
                if (_busy) const LinearProgressIndicator(),
                Text(
                  l10n.savedBackups,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Expanded(child: _backupList(l10n)),
              ],
            ),
          ),
        ),
      ],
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
              child: ListTile(
                title: Text(_formatDateTime(backup.modifiedAt)),
                subtitle: Text(
                  l10n.backupSizeKb(_formatKilobytes(backup.sizeBytes)),
                ),
                trailing: IconButton(
                  key: ValueKey('restoreBackup-${backup.path}'),
                  icon: const Icon(Icons.restore),
                  tooltip: l10n.restore,
                  onPressed: _busy ? null : () => _restoreBackup(backup),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}
