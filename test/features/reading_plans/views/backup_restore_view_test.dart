import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:gbt/domains/reading_plans/reading_plan_database.dart';
import 'package:gbt/domains/reading_plans/model.dart';
import 'package:gbt/domains/reading_plans/reading_plan_backup_service.dart';
import 'package:gbt/domains/reading_plans/reading_plan_service.dart';
import 'package:gbt/features/reading_plans/views/backup_restore_view.dart';
import 'package:gbt/features/reading_plans/backup_restore_view_model.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/messaging/messenger_host.dart';
import 'package:gbt/domains/reading_plans/reading_plan_unit_of_work.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../fixtures/fake_messenger_view_model.dart';
import '../../../fixtures/reading_plan_test_stack.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ReadingPlanTestStack stack;
  late ReadingPlanDatabase database;
  late ReadingPlanService planService;
  late FakeMessengerViewModel messenger;
  late Directory tempDir;
  late Directory backupDir;
  late ReadingPlanBackupService backupService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    stack = await ReadingPlanTestStack.create();
    database = stack.database;
    planService = stack.planService;
    messenger = stack.messenger;

    tempDir = await Directory.systemTemp.createTemp(
      'backup_restore_view_test_',
    );
    backupDir = Directory(p.join(tempDir.path, 'backups'));
    backupService = ReadingPlanBackupService(backupDirectory: backupDir);
    getIt.registerSingleton<ReadingPlanBackupService>(backupService);
  });

  tearDown(() async {
    await stack.dispose();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<int> createPlan(String name) {
    return planService.saveReadingPlan(
      planName: name,
      goalType: GoalType.verses,
      goalValue: 10,
      bookIds: const [8],
    );
  }

  Widget buildApp(Widget child) {
    return MaterialApp(
      locale: const Locale('en'),
      theme: lightTheme,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => Material(
        color: Theme.of(context).colorScheme.surface,
        child: MessengerHost(
          messenger: messenger,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      home: Scaffold(body: child),
    );
  }

  Future<void> waitFor(WidgetTester tester, bool Function() condition) async {
    for (var attempt = 0; attempt < 300; attempt++) {
      if (condition()) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    fail('Timed out waiting for the widget to update.');
  }

  Future<BackupRestoreViewModel> pumpPanel(
    WidgetTester tester, {
    PickBackupFileDialog? pickBackupFile,
    SaveBackupFileDialog? saveBackupFile,
  }) async {
    final viewModel = (await tester.runAsync(BackupRestoreViewModel.create))!;

    await tester.pumpWidget(
      buildApp(
        BackupRestoreView(
          viewModel: viewModel,
          pickBackupFile:
              pickBackupFile ?? ({required dialogTitle}) async => null,
          saveBackupFile:
              saveBackupFile ??
              ({
                required dialogTitle,
                required fileName,
                required bytes,
              }) async => null,
        ),
      ),
    );

    return viewModel;
  }

  group('rendering', () {
    testWidgets('shows the backup time and size without the filename', (
      tester,
    ) async {
      late File backupFile;
      await tester.runAsync(() async {
        await backupDir.create(recursive: true);
        backupFile = File(
          p.join(backupDir.path, 'reading_session_secret_20260102.json'),
        );
        await backupFile.writeAsBytes(Uint8List(2048));
        await backupFile.setLastModified(DateTime(2026, 1, 2, 9, 5));
      });

      await pumpPanel(tester);
      await waitFor(tester, () => find.byType(ListTile).evaluate().isNotEmpty);

      expect(find.text('Backups'), findsOneWidget);
      expect(find.text('Saved backups'), findsNothing);
      expect(find.byIcon(Icons.file_upload), findsOneWidget);
      expect(find.byIcon(Icons.file_download), findsOneWidget);
      expect(find.text('2026-01-02 09:05'), findsOneWidget);
      expect(find.text('2.0 KB'), findsOneWidget);
      expect(find.textContaining('reading_session_'), findsNothing);
      expect(find.textContaining(backupFile.path), findsNothing);

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.centerTitle, isFalse);

      final card = tester.widget<Card>(find.byType(Card));
      expect(card.elevation, 0);

      final restoreButton = tester.widget<Button>(
        find.byKey(ValueKey('restoreBackup-${backupFile.path}')),
      );
      final deleteButton = tester.widget<Button>(
        find.byKey(ValueKey('deleteBackup-${backupFile.path}')),
      );
      expect(restoreButton.isDestructive, isFalse);
      expect(deleteButton.isDestructive, isTrue);
    });

    testWidgets('adds a backup from the bottom button', (tester) async {
      await pumpPanel(tester);
      await waitFor(
        tester,
        () => find.text('No backups created yet.').evaluate().isNotEmpty,
      );

      expect(find.byKey(const ValueKey('addBackupButton')), findsOneWidget);
      expect(find.text('Add Backup'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('addBackupButton')));
      await tester.pump();

      await waitFor(tester, () => find.byType(ListTile).evaluate().isNotEmpty);
      await waitFor(
        tester,
        () => find.text('Add Backup').evaluate().isNotEmpty,
      );

      expect(find.text('Add Backup'), findsOneWidget);
      expect(await tester.runAsync(backupService.listBackups), hasLength(1));
      expect(
        messenger.messages.any((message) => message.text == 'Backup created'),
        isTrue,
      );

      await tester.pump(const Duration(seconds: 8));
    });
  });

  group('import', () {
    testWidgets('does not show a spinner while the picker is open', (
      tester,
    ) async {
      final picker = Completer<Uint8List?>();
      await pumpPanel(
        tester,
        pickBackupFile: ({required dialogTitle}) => picker.future,
      );
      await waitFor(
        tester,
        () => find.text('No backups created yet.').evaluate().isNotEmpty,
      );

      await tester.tap(find.byKey(const ValueKey('importBackupButton')));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);

      picker.complete(null);
      await tester.pumpAndSettle();
    });
  });

  group('restore', () {
    testWidgets('asks for confirmation before restoring', (tester) async {
      late int originalId;
      late int extraId;
      await tester.runAsync(() async {
        originalId = await createPlan('Original');
        await backupService.createBackup();
        extraId = await createPlan('Extra');
      });

      await pumpPanel(tester);
      await waitFor(
        tester,
        () => find.byIcon(Icons.restore).evaluate().isNotEmpty,
      );

      await tester.tap(find.byIcon(Icons.restore));
      await tester.pumpAndSettle();
      expect(find.text('Restore backup?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(
        await tester.runAsync(
          () => ReadingPlanUnitOfWork.run(
            database,
            (uow) => uow.readingPlans.getById(extraId),
          ),
        ),
        isNotNull,
      );
      expect(
        messenger.messages.where(
          (message) => message.text == 'Backup restored',
        ),
        isEmpty,
      );

      await tester.tap(find.byIcon(Icons.restore));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore'));
      await tester.pump();

      await waitFor(
        tester,
        () => messenger.messages.any(
          (message) => message.text == 'Backup restored',
        ),
      );

      expect(
        await tester.runAsync(
          () => ReadingPlanUnitOfWork.run(
            database,
            (uow) => uow.readingPlans.getById(extraId),
          ),
        ),
        isNull,
      );
      expect(
        await tester.runAsync(
          () => ReadingPlanUnitOfWork.run(
            database,
            (uow) => uow.readingPlans.getById(originalId),
          ),
        ),
        isNotNull,
      );

      await tester.pump(const Duration(seconds: 8));
    });
  });

  group('delete', () {
    testWidgets('confirms before removing a backup', (tester) async {
      late File backupFile;
      await tester.runAsync(() async {
        await backupService.createBackup();
        final backups = await backupService.listBackups();
        backupFile = File(backups.single.path);
      });

      await pumpPanel(tester);
      await waitFor(
        tester,
        () => find.byIcon(Icons.delete_outline).evaluate().isNotEmpty,
      );

      await tester.tap(find.byKey(ValueKey('deleteBackup-${backupFile.path}')));
      await tester.pumpAndSettle();
      expect(find.text('Delete backup?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(await tester.runAsync(backupFile.exists), isTrue);
      expect(find.byType(ListTile), findsOneWidget);
      expect(messenger.messages, isEmpty);

      await tester.tap(find.byKey(ValueKey('deleteBackup-${backupFile.path}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pump();

      await waitFor(
        tester,
        () => find.text('No backups created yet.').evaluate().isNotEmpty,
      );

      expect(await tester.runAsync(backupFile.exists), isFalse);
      expect(messenger.messages, isEmpty);
    });
  });

  group('import', () {
    testWidgets('asks for confirmation before importing', (tester) async {
      late int originalId;
      late Uint8List bytes;
      late int extraId;
      await tester.runAsync(() async {
        originalId = await createPlan('Original');
        bytes = await backupService.buildBackupBytes();
        extraId = await createPlan('Extra');
      });

      await pumpPanel(
        tester,
        pickBackupFile: ({required dialogTitle}) async {
          return bytes;
        },
      );
      await waitFor(
        tester,
        () => find.text('No backups created yet.').evaluate().isNotEmpty,
      );

      await tester.tap(find.byKey(const ValueKey('importBackupButton')));
      await waitFor(
        tester,
        () => find.text('Import backup?').evaluate().isNotEmpty,
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);

      await tester.tap(find.text('Cancel'));
      await waitFor(
        tester,
        () => find.text('Import backup?').evaluate().isEmpty,
      );

      expect(
        await tester.runAsync(
          () => ReadingPlanUnitOfWork.run(
            database,
            (uow) => uow.readingPlans.getById(extraId),
          ),
        ),
        isNotNull,
      );
      expect(
        messenger.messages.where(
          (message) => message.text == 'Backup imported',
        ),
        isEmpty,
      );

      await tester.tap(find.byKey(const ValueKey('importBackupButton')));
      await waitFor(
        tester,
        () => find.text('Import backup?').evaluate().isNotEmpty,
      );
      await tester.tap(find.text('Import backup'));
      await tester.pump();

      await waitFor(
        tester,
        () => messenger.messages.any(
          (message) => message.text == 'Backup imported',
        ),
      );

      expect(
        await tester.runAsync(
          () => ReadingPlanUnitOfWork.run(
            database,
            (uow) => uow.readingPlans.getById(extraId),
          ),
        ),
        isNull,
      );
      expect(
        await tester.runAsync(
          () => ReadingPlanUnitOfWork.run(
            database,
            (uow) => uow.readingPlans.getById(originalId),
          ),
        ),
        isNotNull,
      );

      await tester.pump(const Duration(seconds: 8));
    });
  });

  group('export', () {
    testWidgets('exports without creating a local backup', (tester) async {
      Uint8List? exportedBytes;

      final viewModel = await pumpPanel(
        tester,
        saveBackupFile:
            ({required dialogTitle, required fileName, required bytes}) async {
              exportedBytes = bytes;
              return Uri.file(p.join(tempDir.path, fileName));
            },
      );
      await waitFor(
        tester,
        () => find.text('No backups created yet.').evaluate().isNotEmpty,
      );

      await tester.tap(find.byKey(const ValueKey('exportBackupButton')));
      await waitFor(
        tester,
        () =>
            exportedBytes != null &&
            messenger.messages.any(
              (message) => message.text == 'Backup exported',
            ),
      );

      expect(exportedBytes, isNotNull);
      expect(await tester.runAsync(backupService.listBackups), isEmpty);
      expect(find.text('No backups created yet.'), findsOneWidget);
      expect(
        messenger.messages.any((message) => message.text == 'Backup exported'),
        isTrue,
      );
      expect(viewModel.isBusy, isFalse);
      expect(viewModel.pendingAction, isNull);

      await tester.pump(const Duration(seconds: 8));
    });
  });

  group('errors', () {
    testWidgets('shows create errors from the panel', (tester) async {
      final blockedPath = p.join(tempDir.path, 'blocked');
      await tester.runAsync(() async {
        await File(blockedPath).writeAsString('not a directory');
        await getIt.unregister<ReadingPlanBackupService>();
        getIt.registerSingleton<ReadingPlanBackupService>(
          ReadingPlanBackupService(backupDirectory: Directory(blockedPath)),
        );
      });

      await pumpPanel(tester);
      await waitFor(
        tester,
        () => find.text('No backups created yet.').evaluate().isNotEmpty,
      );

      await tester.tap(find.byKey(const ValueKey('addBackupButton')));
      await tester.pump();

      await waitFor(tester, () => messenger.messages.isNotEmpty);

      expect(messenger.messages.single.severity.name, 'error');
      expect(messenger.messages.single.text, startsWith('Error: '));
      expect(find.text('No backups created yet.'), findsOneWidget);

      await tester.pump(const Duration(seconds: 8));
    });

    testWidgets('shows picker errors from the panel', (tester) async {
      await pumpPanel(
        tester,
        pickBackupFile: ({required dialogTitle}) async {
          throw StateError('picker failed');
        },
      );
      await waitFor(
        tester,
        () => find.text('No backups created yet.').evaluate().isNotEmpty,
      );

      await tester.tap(find.byKey(const ValueKey('importBackupButton')));
      await tester.pump();

      await waitFor(tester, () => messenger.messages.isNotEmpty);

      expect(messenger.messages.single.severity.name, 'error');
      expect(messenger.messages.single.text, startsWith('Error: '));

      await tester.pump(const Duration(seconds: 8));
    });

    testWidgets('shows export errors and releases the queue', (tester) async {
      var saveAttempts = 0;
      final viewModel = await pumpPanel(
        tester,
        saveBackupFile:
            ({required dialogTitle, required fileName, required bytes}) async {
              saveAttempts++;
              throw StateError('save failed');
            },
      );
      await waitFor(
        tester,
        () => find.text('No backups created yet.').evaluate().isNotEmpty,
      );

      await tester.tap(find.byKey(const ValueKey('exportBackupButton')));
      await waitFor(tester, () => messenger.messages.isNotEmpty);

      expect(messenger.messages.single.severity.name, 'error');
      expect(messenger.messages.single.text, startsWith('Error: '));
      expect(viewModel.isBusy, isFalse);
      expect(viewModel.pendingAction, isNull);

      await tester.tap(find.byKey(const ValueKey('exportBackupButton')));
      await waitFor(tester, () => saveAttempts == 2);

      await tester.pump(const Duration(seconds: 8));
    });
  });
}
