// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bible_database.dart';

// ignore_for_file: type=lint
class $BibleTextTableTable extends BibleTextTable
    with TableInfo<$BibleTextTableTable, BibleVerseRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BibleTextTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    '_id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _referenceMeta = const VerificationMeta(
    'reference',
  );
  @override
  late final GeneratedColumn<int> reference = GeneratedColumn<int>(
    'reference',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _verseTextMeta = const VerificationMeta(
    'verseText',
  );
  @override
  late final GeneratedColumn<String> verseText = GeneratedColumn<String>(
    'text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _formatMeta = const VerificationMeta('format');
  @override
  late final GeneratedColumn<String> format = GeneratedColumn<String>(
    'format',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, reference, verseText, format];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bible';
  @override
  VerificationContext validateIntegrity(
    Insertable<BibleVerseRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('_id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['_id']!, _idMeta));
    }
    if (data.containsKey('reference')) {
      context.handle(
        _referenceMeta,
        reference.isAcceptableOrUnknown(data['reference']!, _referenceMeta),
      );
    } else if (isInserting) {
      context.missing(_referenceMeta);
    }
    if (data.containsKey('text')) {
      context.handle(
        _verseTextMeta,
        verseText.isAcceptableOrUnknown(data['text']!, _verseTextMeta),
      );
    } else if (isInserting) {
      context.missing(_verseTextMeta);
    }
    if (data.containsKey('format')) {
      context.handle(
        _formatMeta,
        format.isAcceptableOrUnknown(data['format']!, _formatMeta),
      );
    } else if (isInserting) {
      context.missing(_formatMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BibleVerseRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BibleVerseRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}_id'],
      )!,
      reference: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reference'],
      )!,
      verseText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text'],
      )!,
      format: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}format'],
      )!,
    );
  }

  @override
  $BibleTextTableTable createAlias(String alias) {
    return $BibleTextTableTable(attachedDatabase, alias);
  }
}

class BibleVerseRow extends DataClass implements Insertable<BibleVerseRow> {
  final int id;
  final int reference;
  final String verseText;
  final String format;
  const BibleVerseRow({
    required this.id,
    required this.reference,
    required this.verseText,
    required this.format,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['_id'] = Variable<int>(id);
    map['reference'] = Variable<int>(reference);
    map['text'] = Variable<String>(verseText);
    map['format'] = Variable<String>(format);
    return map;
  }

  BibleTextTableCompanion toCompanion(bool nullToAbsent) {
    return BibleTextTableCompanion(
      id: Value(id),
      reference: Value(reference),
      verseText: Value(verseText),
      format: Value(format),
    );
  }

  factory BibleVerseRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BibleVerseRow(
      id: serializer.fromJson<int>(json['id']),
      reference: serializer.fromJson<int>(json['reference']),
      verseText: serializer.fromJson<String>(json['verseText']),
      format: serializer.fromJson<String>(json['format']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'reference': serializer.toJson<int>(reference),
      'verseText': serializer.toJson<String>(verseText),
      'format': serializer.toJson<String>(format),
    };
  }

  BibleVerseRow copyWith({
    int? id,
    int? reference,
    String? verseText,
    String? format,
  }) => BibleVerseRow(
    id: id ?? this.id,
    reference: reference ?? this.reference,
    verseText: verseText ?? this.verseText,
    format: format ?? this.format,
  );
  BibleVerseRow copyWithCompanion(BibleTextTableCompanion data) {
    return BibleVerseRow(
      id: data.id.present ? data.id.value : this.id,
      reference: data.reference.present ? data.reference.value : this.reference,
      verseText: data.verseText.present ? data.verseText.value : this.verseText,
      format: data.format.present ? data.format.value : this.format,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BibleVerseRow(')
          ..write('id: $id, ')
          ..write('reference: $reference, ')
          ..write('verseText: $verseText, ')
          ..write('format: $format')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, reference, verseText, format);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BibleVerseRow &&
          other.id == this.id &&
          other.reference == this.reference &&
          other.verseText == this.verseText &&
          other.format == this.format);
}

class BibleTextTableCompanion extends UpdateCompanion<BibleVerseRow> {
  final Value<int> id;
  final Value<int> reference;
  final Value<String> verseText;
  final Value<String> format;
  const BibleTextTableCompanion({
    this.id = const Value.absent(),
    this.reference = const Value.absent(),
    this.verseText = const Value.absent(),
    this.format = const Value.absent(),
  });
  BibleTextTableCompanion.insert({
    this.id = const Value.absent(),
    required int reference,
    required String verseText,
    required String format,
  }) : reference = Value(reference),
       verseText = Value(verseText),
       format = Value(format);
  static Insertable<BibleVerseRow> custom({
    Expression<int>? id,
    Expression<int>? reference,
    Expression<String>? verseText,
    Expression<String>? format,
  }) {
    return RawValuesInsertable({
      if (id != null) '_id': id,
      if (reference != null) 'reference': reference,
      if (verseText != null) 'text': verseText,
      if (format != null) 'format': format,
    });
  }

  BibleTextTableCompanion copyWith({
    Value<int>? id,
    Value<int>? reference,
    Value<String>? verseText,
    Value<String>? format,
  }) {
    return BibleTextTableCompanion(
      id: id ?? this.id,
      reference: reference ?? this.reference,
      verseText: verseText ?? this.verseText,
      format: format ?? this.format,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['_id'] = Variable<int>(id.value);
    }
    if (reference.present) {
      map['reference'] = Variable<int>(reference.value);
    }
    if (verseText.present) {
      map['text'] = Variable<String>(verseText.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(format.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BibleTextTableCompanion(')
          ..write('id: $id, ')
          ..write('reference: $reference, ')
          ..write('verseText: $verseText, ')
          ..write('format: $format')
          ..write(')'))
        .toString();
  }
}

abstract class _$BibleDatabase extends GeneratedDatabase {
  _$BibleDatabase(QueryExecutor e) : super(e);
  $BibleDatabaseManager get managers => $BibleDatabaseManager(this);
  late final $BibleTextTableTable bibleTextTable = $BibleTextTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [bibleTextTable];
}

typedef $$BibleTextTableTableCreateCompanionBuilder =
    BibleTextTableCompanion Function({
      Value<int> id,
      required int reference,
      required String verseText,
      required String format,
    });
typedef $$BibleTextTableTableUpdateCompanionBuilder =
    BibleTextTableCompanion Function({
      Value<int> id,
      Value<int> reference,
      Value<String> verseText,
      Value<String> format,
    });

class $$BibleTextTableTableFilterComposer
    extends Composer<_$BibleDatabase, $BibleTextTableTable> {
  $$BibleTextTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reference => $composableBuilder(
    column: $table.reference,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get verseText => $composableBuilder(
    column: $table.verseText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BibleTextTableTableOrderingComposer
    extends Composer<_$BibleDatabase, $BibleTextTableTable> {
  $$BibleTextTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reference => $composableBuilder(
    column: $table.reference,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get verseText => $composableBuilder(
    column: $table.verseText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BibleTextTableTableAnnotationComposer
    extends Composer<_$BibleDatabase, $BibleTextTableTable> {
  $$BibleTextTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get reference =>
      $composableBuilder(column: $table.reference, builder: (column) => column);

  GeneratedColumn<String> get verseText =>
      $composableBuilder(column: $table.verseText, builder: (column) => column);

  GeneratedColumn<String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);
}

class $$BibleTextTableTableTableManager
    extends
        RootTableManager<
          _$BibleDatabase,
          $BibleTextTableTable,
          BibleVerseRow,
          $$BibleTextTableTableFilterComposer,
          $$BibleTextTableTableOrderingComposer,
          $$BibleTextTableTableAnnotationComposer,
          $$BibleTextTableTableCreateCompanionBuilder,
          $$BibleTextTableTableUpdateCompanionBuilder,
          (
            BibleVerseRow,
            BaseReferences<
              _$BibleDatabase,
              $BibleTextTableTable,
              BibleVerseRow
            >,
          ),
          BibleVerseRow,
          PrefetchHooks Function()
        > {
  $$BibleTextTableTableTableManager(
    _$BibleDatabase db,
    $BibleTextTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BibleTextTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BibleTextTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BibleTextTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> reference = const Value.absent(),
                Value<String> verseText = const Value.absent(),
                Value<String> format = const Value.absent(),
              }) => BibleTextTableCompanion(
                id: id,
                reference: reference,
                verseText: verseText,
                format: format,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int reference,
                required String verseText,
                required String format,
              }) => BibleTextTableCompanion.insert(
                id: id,
                reference: reference,
                verseText: verseText,
                format: format,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BibleTextTableTable, BibleVerseRow>(table),
                  BaseReferences<
                    _$BibleDatabase,
                    $BibleTextTableTable,
                    BibleVerseRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BibleTextTableTableProcessedTableManager =
    ProcessedTableManager<
      _$BibleDatabase,
      $BibleTextTableTable,
      BibleVerseRow,
      $$BibleTextTableTableFilterComposer,
      $$BibleTextTableTableOrderingComposer,
      $$BibleTextTableTableAnnotationComposer,
      $$BibleTextTableTableCreateCompanionBuilder,
      $$BibleTextTableTableUpdateCompanionBuilder,
      (
        BibleVerseRow,
        BaseReferences<_$BibleDatabase, $BibleTextTableTable, BibleVerseRow>,
      ),
      BibleVerseRow,
      PrefetchHooks Function()
    >;

class $BibleDatabaseManager {
  final _$BibleDatabase _db;
  $BibleDatabaseManager(this._db);
  $$BibleTextTableTableTableManager get bibleTextTable =>
      $$BibleTextTableTableTableManager(_db, _db.bibleTextTable);
}
