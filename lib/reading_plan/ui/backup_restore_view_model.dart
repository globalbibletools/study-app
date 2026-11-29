import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reading_plan/reading_plan_backup_service.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';

typedef BackupExport = ({String fileName, Uint8List bytes});
typedef PendingBackupAction = ({
  BackupRestoreAction action,
  String? backupPath,
});

enum BackupRestoreAction { create, import, export, restore, delete }

class BackupRestoreViewModel extends ChangeNotifier {
  final _backupService = getIt<ReadingPlanBackupService>();
  final _sessionViewModel = getIt<ReadingSessionViewModel>();
  final _messenger = getIt<MessengerViewModel>();

  BackupRestoreViewModel._();

  static Future<BackupRestoreViewModel> create() async {
    final viewModel = BackupRestoreViewModel._();

    try {
      await viewModel._loadBackups();
    } catch (_) {
      viewModel.dispose();
      rethrow;
    }

    return viewModel;
  }

  final _commands = SerialQueue();

  List<ReadingSessionBackupInfo> _backups = const [];
  List<ReadingSessionBackupInfo> get backups => UnmodifiableListView(_backups);

  bool get isBusy => _pendingAction != null;

  PendingBackupAction? _pendingAction;
  PendingBackupAction? get pendingAction => _pendingAction;

  DeferredQueueCommand<BackupExport>? _exportCommand;

  AppLocalizations? _localizations;
  void setLocalizations(AppLocalizations localizations) {
    _localizations = localizations;
  }

  Future<void> createBackup() {
    return _commands.run(() async {
      _setPending(BackupRestoreAction.create);

      try {
        await _backupService.createBackup();
        await _loadBackups();
        final l10n = _localizations;
        if (l10n != null) _messenger.showSuccess(l10n.backupCreated);
      } catch (error) {
        _showError(error);
      } finally {
        _clearPending();
      }
    });
  }

  Future<BackupExport?> prepareExport() async {
    final command = _commands.runDeferred(() async {
      _setPending(BackupRestoreAction.export);

      final bytes = await _backupService.buildBackupBytes();
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      return (fileName: 'reading_session_$timestamp.json', bytes: bytes);
    });
    _exportCommand = command;

    try {
      return await command.result;
    } catch (error) {
      _exportCommand = null;
      _clearPending();
      _showError(error);
      return null;
    }
  }

  void completeExport({required bool saved, Object? error}) {
    final command = _exportCommand;
    if (command == null) return;

    _exportCommand = null;
    command.complete();
    _clearPending();

    if (error != null) {
      _showError(error);
      return;
    }

    final l10n = _localizations;
    if (saved && l10n != null) {
      _messenger.showSuccess(l10n.backupExported);
    }
  }

  Future<void> importBackup(Uint8List bytes) {
    return _commands.run(() async {
      _setPending(BackupRestoreAction.import);

      try {
        await _sessionViewModel.resetForDatabaseRestore();
        await _backupService.restoreBackupBytes(bytes);
        await _loadBackups();
        final l10n = _localizations;
        if (l10n != null) _messenger.showSuccess(l10n.backupImported);
      } catch (error) {
        _showError(error);
      } finally {
        _clearPending();
      }
    });
  }

  Future<void> restoreBackup(ReadingSessionBackupInfo backup) {
    return _commands.run(() async {
      _setPending(BackupRestoreAction.restore, backupPath: backup.path);

      try {
        await _sessionViewModel.resetForDatabaseRestore();
        await _backupService.restoreBackup(backup.path);
        await _loadBackups();
        final l10n = _localizations;
        if (l10n != null) _messenger.showSuccess(l10n.backupRestored);
      } catch (error) {
        _showError(error);
      } finally {
        _clearPending();
      }
    });
  }

  Future<void> deleteBackup(ReadingSessionBackupInfo backup) {
    return _commands.run(() async {
      _setPending(BackupRestoreAction.delete, backupPath: backup.path);

      try {
        await _backupService.deleteBackup(backup.path);
        await _loadBackups();
      } catch (error) {
        _showError(error);
      } finally {
        _clearPending();
      }
    });
  }

  void reportError(Object error) {
    _showError(error);
  }

  Future<void> _loadBackups() async {
    final backups = await _backupService.listBackups();
    _setState(() {
      _backups = backups;
    });
  }

  void _setPending(BackupRestoreAction action, {String? backupPath}) {
    _setState(() {
      _pendingAction = (action: action, backupPath: backupPath);
    });
  }

  void _clearPending() {
    _setState(() {
      _pendingAction = null;
    });
  }

  void _showError(Object error) {
    final l10n = _localizations;
    _messenger.showError(
      l10n == null ? error.toString() : l10n.errorMessage(error.toString()),
    );
  }

  bool _disposed = false;

  void _setState(VoidCallback fn) {
    if (_disposed) return;
    fn();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(() async {
      await _commands.close();

      super.dispose();
    }());
  }
}
