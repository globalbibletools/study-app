import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/reading_plan/reading_plan_backup_service.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';

typedef BackupExport = ({String fileName, Uint8List bytes});
typedef PendingBackupAction = ({
  BackupRestoreAction action,
  String? backupPath,
});

enum BackupRestoreAction { create, import, export, restore, delete }

class BackupRestoreViewModel extends ChangeNotifier {
  final _backupService = getIt<ReadingPlanBackupService>();
  final _sessionViewModel = getIt<ReadingSessionViewModel>();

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
  BackupRestoreAction? get pendingAction => _pendingAction?.action;
  String? get pendingBackupPath => _pendingAction?.backupPath;

  Future<void> createBackup() {
    return _commands.run(() async {
      _setPending(BackupRestoreAction.create);

      try {
        await _backupService.createBackup();
        await _loadBackups();
      } finally {
        _clearPending();
      }
    });
  }

  Future<BackupExport> prepareExport() {
    return _commands.run(() async {
      _setPending(BackupRestoreAction.export);

      try {
        final bytes = await _backupService.buildBackupBytes();
        final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
        return (fileName: 'reading_session_$timestamp.json', bytes: bytes);
      } catch (_) {
        _clearPending();
        rethrow;
      }
    });
  }

  void completeExport() {
    if (_pendingAction?.action != BackupRestoreAction.export) return;
    _clearPending();
  }

  Future<void> importBackup(Uint8List bytes) {
    return _commands.run(() async {
      _setPending(BackupRestoreAction.import);

      try {
        await _sessionViewModel.resetForDatabaseRestore();
        await _backupService.restoreBackupBytes(bytes);
        await _loadBackups();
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
      } finally {
        _clearPending();
      }
    });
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
