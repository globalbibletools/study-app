import 'dart:async';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:gbt/domains/resources/resource_unit_of_work.dart';

part 'resource_database.g.dart';

final Object _unitOfWorkZoneKey = Object();

@DataClassName('ResourceRow')
class ResourceTable extends Table {
  TextColumn get id => text()();
  TextColumn get resourceType => text()();
  TextColumn get serverState => text().nullable()();
  TextColumn get installState => text().nullable()();
  TextColumn get serverUpdatedAt => text().nullable()();
  TextColumn get localUpdatedAt => text().nullable()();
  TextColumn get sha256 => text().named('sha_256').nullable()();
  IntColumn get size => integer().nullable()();
  TextColumn get url => text().nullable()();
  TextColumn get resourceName => text().named('resource_name')();
  TextColumn get creatorName => text().named('creator_name').nullable()();
  IntColumn get depth => integer()();
  TextColumn get langCode => text().named('lang_code').nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  String get tableName => 'resource';
}

@DataClassName('LanguageRow')
class LanguageTable extends Table {
  TextColumn get code => text()();
  TextColumn get name => text()();
  TextColumn get textDirection => text().named('text_direction')();

  @override
  Set<Column> get primaryKey => {code};

  @override
  String get tableName => 'languages';
}

@DriftDatabase(tables: [ResourceTable, LanguageTable])
class ResourceDatabase extends _$ResourceDatabase {
  ResourceDatabase(super.executor);

  factory ResourceDatabase.open() {
    return ResourceDatabase(
      LazyDatabase(() async {
        final docDir = await getApplicationDocumentsDirectory();
        final path = join(docDir.path, 'resources.db');
        return driftDatabase(
          name: 'resources',
          native: DriftNativeOptions(databasePath: () async => path),
        ).executor;
      }),
    );
  }

  factory ResourceDatabase.inMemory() {
    return ResourceDatabase(NativeDatabase.memory());
  }

  @override
  int get schemaVersion => 2;

  Future<T> unitOfWork<T>(
    Future<T> Function(ResourceUnitOfWork uow) action,
  ) async {
    if (identical(Zone.current[_unitOfWorkZoneKey], this)) {
      throw StateError('Resource units of work cannot be nested');
    }

    return transaction(() async {
      final unitOfWork = await ResourceUnitOfWork.open();
      if (!identical(unitOfWork.database, this)) {
        throw StateError(
          'Resource unit of work must use the registered ResourceDatabase',
        );
      }
      return runZoned<Future<T>>(() async {
        try {
          return await action(unitOfWork);
        } finally {
          unitOfWork.close();
        }
      }, zoneValues: {_unitOfWorkZoneKey: this});
    });
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async {
      await customStatement('''
        create table languages (
          code text primary key,
          name text not null,
          text_direction text not null
        );
      ''');
      await customStatement('''
        create table resource (
          id text primary key,
          resource_type text not null,
          server_state text,
          install_state text,
          server_updated_at text,
          local_updated_at text,
          sha_256 text,
          size integer,
          url text,
          resource_name text not null,
          creator_name text,
          depth integer not null,
          lang_code text
        );
      ''');
    },
    onUpgrade: (_, from, to) async {
      if (from < 2) {
        await customStatement('''
          create table languages (
            code text primary key,
            name text not null,
            text_direction text not null
          );
        ''');
        await customStatement(
          'alter table resource add column lang_code text;',
        );
      }
    },
  );
}
