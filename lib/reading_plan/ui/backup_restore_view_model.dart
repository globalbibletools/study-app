import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/reading_plan/reading_plan_backup_service.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';

typedef PickedBackupFile = ({String? path, Uint8List? bytes});
typedef BackupExport = ({String fileName, Uint8List bytes});

enum BackupRestoreAction { create, import, restore, delete }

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

  bool _operationInFlight = false;
  bool get isBusy => _operationInFlight;

  BackupRestoreAction? _pendingAction;
  BackupRestoreAction? get pendingAction => _pendingAction;

  String? _pendingBackupPath;
  String? get pendingBackupPath => _pendingBackupPath;

  Future<void> createBackup() {
    return _commands.run(() async {
      _startAction(BackupRestoreAction.create);

      try {
        await _backupService.createBackup();
        await _loadBackups();
      } finally {
        _finishAction();
      }
    });
  }

  Future<BackupExport> buildExport() {
    return _commands.run(() async {
      _beginOperation();

      try {
        final bytes = await _backupService.buildBackupBytes();
        final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
        return (fileName: 'reading_session_$timestamp.json', bytes: bytes);
      } finally {
        _finishAction();
      }
    });
  }

  Future<void> importBackup(PickedBackupFile file) {
    return _commands.run(() async {
      _startAction(BackupRestoreAction.import);

      try {
        await _restoreDatabase(() {
          final path = file.path;
          if (path != null) {
            return _backupService.restoreBackup(path);
          }
          return _backupService.restoreBackupBytes(file.bytes!);
        });
        await _loadBackups();
      } finally {
        _finishAction();
      }
    });
  }

  Future<void> restoreBackup(ReadingSessionBackupInfo backup) {
    return _commands.run(() async {
      _startAction(BackupRestoreAction.restore, backupPath: backup.path);

      try {
        await _restoreDatabase(() => _backupService.restoreBackup(backup.path));
        await _loadBackups();
      } finally {
        _finishAction();
      }
    });
  }

  Future<void> deleteBackup(ReadingSessionBackupInfo backup) {
    return _commands.run(() async {
      _startAction(BackupRestoreAction.delete, backupPath: backup.path);

      try {
        await _backupService.deleteBackup(backup.path);
        await _loadBackups();
      } finally {
        _finishAction();
      }
    });
  }

  Future<void> _loadBackups() async {
    final backups = await _backupService.listBackups();
    _setState(() {
      _backups = backups;
    });
  }

  Future<void> _restoreDatabase(Future<void> Function() restore) async {
    await _sessionViewModel.resetForDatabaseRestore();
    await restore();
  }

  void _beginOperation() {
    _setState(() {
      _operationInFlight = true;
    });
  }

  void _startAction(BackupRestoreAction action, {String? backupPath}) {
    _setState(() {
      _operationInFlight = true;
      _pendingAction = action;
      _pendingBackupPath = backupPath;
    });
  }

  void _finishAction() {
    _setState(() {
      _operationInFlight = false;
      _pendingAction = null;
      _pendingBackupPath = null;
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
