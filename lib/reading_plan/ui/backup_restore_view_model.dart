import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:gbt/asyncutils/serial_queue.dart';
import 'package:gbt/reading_plan/reading_plan_backup_service.dart';
import 'package:gbt/reading_plan/ui/reading_session_view_model.dart';
import 'package:gbt/services/service_locator.dart';

typedef PickedBackupFile = ({String? path, Uint8List? bytes});

typedef PickBackupFile =
    Future<PickedBackupFile?> Function({required String dialogTitle});

typedef SaveBackupFile =
    Future<Uri?> Function({
      required String dialogTitle,
      required String fileName,
      required Uint8List bytes,
    });

enum BackupRestoreAction { create, import, restore, delete }

class BackupRestoreViewModel extends ChangeNotifier {
  final _backupService = getIt<ReadingPlanBackupService>();
  final _sessionViewModel = getIt<ReadingSessionViewModel>();

  BackupRestoreViewModel._({
    required PickBackupFile pickBackupFile,
    required SaveBackupFile saveBackupFile,
  }) : _pickBackupFile = pickBackupFile,
       _saveBackupFile = saveBackupFile;

  static Future<BackupRestoreViewModel> create({
    required PickBackupFile pickBackupFile,
    required SaveBackupFile saveBackupFile,
  }) async {
    final viewModel = BackupRestoreViewModel._(
      pickBackupFile: pickBackupFile,
      saveBackupFile: saveBackupFile,
    );

    try {
      await viewModel._loadBackups();
    } catch (_) {
      viewModel.dispose();
      rethrow;
    }

    return viewModel;
  }

  final PickBackupFile _pickBackupFile;
  final SaveBackupFile _saveBackupFile;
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

  Future<bool> exportBackup({required String dialogTitle}) {
    return _commands.run(() async {
      _beginOperation();

      try {
        final bytes = await _backupService.buildBackupBytes();
        final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
        final targetUri = await _saveBackupFile(
          dialogTitle: dialogTitle,
          fileName: 'reading_session_$timestamp.json',
          bytes: bytes,
        );
        return targetUri != null;
      } finally {
        _finishAction();
      }
    });
  }

  Future<bool> importBackup({
    required String dialogTitle,
    required Future<bool> Function() confirm,
  }) {
    return _commands.run(() async {
      _beginOperation();

      try {
        final file = await _pickBackupFile(dialogTitle: dialogTitle);
        if (file == null) return false;

        _startAction(BackupRestoreAction.import);
        if (!await confirm()) return false;

        await _restoreDatabase(() {
          final path = file.path;
          if (path != null) {
            return _backupService.restoreBackup(path);
          }
          return _backupService.restoreBackupBytes(file.bytes!);
        });
        await _loadBackups();
        return true;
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
