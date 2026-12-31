// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'gloss_database.dart';

// ignore_for_file: type=lint
class $GlossVersesTableTable extends GlossVersesTable
    with TableInfo<$GlossVersesTableTable, GlossVerseRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GlossVersesTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _wordIdMeta = const VerificationMeta('wordId');
  @override
  late final GeneratedColumn<String> wordId = GeneratedColumn<String>(
    'word_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _textIdMeta = const VerificationMeta('textId');
  @override
  late final GeneratedColumn<int> textId = GeneratedColumn<int>(
    'text',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isAiMeta = const VerificationMeta('isAi');
  @override
  late final GeneratedColumn<int> isAi = GeneratedColumn<int>(
    'is_ai',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [wordId, textId, isAi];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'verses';
  @override
  VerificationContext validateIntegrity(
    Insertable<GlossVerseRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('word_id')) {
      context.handle(
        _wordIdMeta,
        wordId.isAcceptableOrUnknown(data['word_id']!, _wordIdMeta),
      );
    } else if (isInserting) {
      context.missing(_wordIdMeta);
    }
    if (data.containsKey('text')) {
      context.handle(
        _textIdMeta,
        textId.isAcceptableOrUnknown(data['text']!, _textIdMeta),
      );
    }
    if (data.containsKey('is_ai')) {
      context.handle(
        _isAiMeta,
        isAi.isAcceptableOrUnknown(data['is_ai']!, _isAiMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {wordId};
  @override
  GlossVerseRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GlossVerseRow(
      wordId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}word_id'],
      )!,
      textId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}text'],
      ),
      isAi: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}is_ai'],
      )!,
    );
  }

  @override
  $GlossVersesTableTable createAlias(String alias) {
    return $GlossVersesTableTable(attachedDatabase, alias);
  }
}

class GlossVerseRow extends DataClass implements Insertable<GlossVerseRow> {
  final String wordId;
  final int? textId;
  final int isAi;
  const GlossVerseRow({required this.wordId, this.textId, required this.isAi});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['word_id'] = Variable<String>(wordId);
    if (!nullToAbsent || textId != null) {
      map['text'] = Variable<int>(textId);
    }
    map['is_ai'] = Variable<int>(isAi);
    return map;
  }

  GlossVersesTableCompanion toCompanion(bool nullToAbsent) {
    return GlossVersesTableCompanion(
      wordId: Value(wordId),
      textId: textId == null && nullToAbsent
          ? const Value.absent()
          : Value(textId),
      isAi: Value(isAi),
    );
  }

  factory GlossVerseRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GlossVerseRow(
      wordId: serializer.fromJson<String>(json['wordId']),
      textId: serializer.fromJson<int?>(json['textId']),
      isAi: serializer.fromJson<int>(json['isAi']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'wordId': serializer.toJson<String>(wordId),
      'textId': serializer.toJson<int?>(textId),
      'isAi': serializer.toJson<int>(isAi),
    };
  }

  GlossVerseRow copyWith({
    String? wordId,
    Value<int?> textId = const Value.absent(),
    int? isAi,
  }) => GlossVerseRow(
    wordId: wordId ?? this.wordId,
    textId: textId.present ? textId.value : this.textId,
    isAi: isAi ?? this.isAi,
  );
  GlossVerseRow copyWithCompanion(GlossVersesTableCompanion data) {
    return GlossVerseRow(
      wordId: data.wordId.present ? data.wordId.value : this.wordId,
      textId: data.textId.present ? data.textId.value : this.textId,
      isAi: data.isAi.present ? data.isAi.value : this.isAi,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GlossVerseRow(')
          ..write('wordId: $wordId, ')
          ..write('textId: $textId, ')
          ..write('isAi: $isAi')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(wordId, textId, isAi);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GlossVerseRow &&
          other.wordId == this.wordId &&
          other.textId == this.textId &&
          other.isAi == this.isAi);
}

class GlossVersesTableCompanion extends UpdateCompanion<GlossVerseRow> {
  final Value<String> wordId;
  final Value<int?> textId;
  final Value<int> isAi;
  final Value<int> rowid;
  const GlossVersesTableCompanion({
    this.wordId = const Value.absent(),
    this.textId = const Value.absent(),
    this.isAi = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GlossVersesTableCompanion.insert({
    required String wordId,
    this.textId = const Value.absent(),
    this.isAi = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : wordId = Value(wordId);
  static Insertable<GlossVerseRow> custom({
    Expression<String>? wordId,
    Expression<int>? textId,
    Expression<int>? isAi,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (wordId != null) 'word_id': wordId,
      if (textId != null) 'text': textId,
      if (isAi != null) 'is_ai': isAi,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GlossVersesTableCompanion copyWith({
    Value<String>? wordId,
    Value<int?>? textId,
    Value<int>? isAi,
    Value<int>? rowid,
  }) {
    return GlossVersesTableCompanion(
      wordId: wordId ?? this.wordId,
      textId: textId ?? this.textId,
      isAi: isAi ?? this.isAi,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (wordId.present) {
      map['word_id'] = Variable<String>(wordId.value);
    }
    if (textId.present) {
      map['text'] = Variable<int>(textId.value);
    }
    if (isAi.present) {
      map['is_ai'] = Variable<int>(isAi.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GlossVersesTableCompanion(')
          ..write('wordId: $wordId, ')
          ..write('textId: $textId, ')
          ..write('isAi: $isAi, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $GlossTextTableTable extends GlossTextTable
    with TableInfo<$GlossTextTableTable, GlossTextRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GlossTextTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    '_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _glossTextMeta = const VerificationMeta(
    'glossText',
  );
  @override
  late final GeneratedColumn<String> glossText = GeneratedColumn<String>(
    'text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, glossText];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'text';
  @override
  VerificationContext validateIntegrity(
    Insertable<GlossTextRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('_id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['_id']!, _idMeta));
    }
    if (data.containsKey('text')) {
      context.handle(
        _glossTextMeta,
        glossText.isAcceptableOrUnknown(data['text']!, _glossTextMeta),
      );
    } else if (isInserting) {
      context.missing(_glossTextMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GlossTextRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GlossTextRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}_id'],
      )!,
      glossText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text'],
      )!,
    );
  }

  @override
  $GlossTextTableTable createAlias(String alias) {
    return $GlossTextTableTable(attachedDatabase, alias);
  }
}

class GlossTextRow extends DataClass implements Insertable<GlossTextRow> {
  final int id;
  final String glossText;
  const GlossTextRow({required this.id, required this.glossText});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['_id'] = Variable<int>(id);
    map['text'] = Variable<String>(glossText);
    return map;
  }

  GlossTextTableCompanion toCompanion(bool nullToAbsent) {
    return GlossTextTableCompanion(id: Value(id), glossText: Value(glossText));
  }

  factory GlossTextRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GlossTextRow(
      id: serializer.fromJson<int>(json['id']),
      glossText: serializer.fromJson<String>(json['glossText']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'glossText': serializer.toJson<String>(glossText),
    };
  }

  GlossTextRow copyWith({int? id, String? glossText}) =>
      GlossTextRow(id: id ?? this.id, glossText: glossText ?? this.glossText);
  GlossTextRow copyWithCompanion(GlossTextTableCompanion data) {
    return GlossTextRow(
      id: data.id.present ? data.id.value : this.id,
      glossText: data.glossText.present ? data.glossText.value : this.glossText,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GlossTextRow(')
          ..write('id: $id, ')
          ..write('glossText: $glossText')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, glossText);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GlossTextRow &&
          other.id == this.id &&
          other.glossText == this.glossText);
}

class GlossTextTableCompanion extends UpdateCompanion<GlossTextRow> {
  final Value<int> id;
  final Value<String> glossText;
  const GlossTextTableCompanion({
    this.id = const Value.absent(),
    this.glossText = const Value.absent(),
  });
  GlossTextTableCompanion.insert({
    this.id = const Value.absent(),
    required String glossText,
  }) : glossText = Value(glossText);
  static Insertable<GlossTextRow> custom({
    Expression<int>? id,
    Expression<String>? glossText,
  }) {
    return RawValuesInsertable({
      if (id != null) '_id': id,
      if (glossText != null) 'text': glossText,
    });
  }

  GlossTextTableCompanion copyWith({Value<int>? id, Value<String>? glossText}) {
    return GlossTextTableCompanion(
      id: id ?? this.id,
      glossText: glossText ?? this.glossText,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['_id'] = Variable<int>(id.value);
    }
    if (glossText.present) {
      map['text'] = Variable<String>(glossText.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GlossTextTableCompanion(')
          ..write('id: $id, ')
          ..write('glossText: $glossText')
          ..write(')'))
        .toString();
  }
}

abstract class _$GlossDatabase extends GeneratedDatabase {
  _$GlossDatabase(QueryExecutor e) : super(e);
  $GlossDatabaseManager get managers => $GlossDatabaseManager(this);
  late final $GlossVersesTableTable glossVersesTable = $GlossVersesTableTable(
    this,
  );
  late final $GlossTextTableTable glossTextTable = $GlossTextTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    glossVersesTable,
    glossTextTable,
  ];
}

typedef $$GlossVersesTableTableCreateCompanionBuilder =
    GlossVersesTableCompanion Function({
      required String wordId,
      Value<int?> textId,
      Value<int> isAi,
      Value<int> rowid,
    });
typedef $$GlossVersesTableTableUpdateCompanionBuilder =
    GlossVersesTableCompanion Function({
      Value<String> wordId,
      Value<int?> textId,
      Value<int> isAi,
      Value<int> rowid,
    });

class $$GlossVersesTableTableFilterComposer
    extends Composer<_$GlossDatabase, $GlossVersesTableTable> {
  $$GlossVersesTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get wordId => $composableBuilder(
    column: $table.wordId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get textId => $composableBuilder(
    column: $table.textId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isAi => $composableBuilder(
    column: $table.isAi,
    builder: (column) => ColumnFilters(column),
  );
}

class $$GlossVersesTableTableOrderingComposer
    extends Composer<_$GlossDatabase, $GlossVersesTableTable> {
  $$GlossVersesTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get wordId => $composableBuilder(
    column: $table.wordId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get textId => $composableBuilder(
    column: $table.textId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isAi => $composableBuilder(
    column: $table.isAi,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$GlossVersesTableTableAnnotationComposer
    extends Composer<_$GlossDatabase, $GlossVersesTableTable> {
  $$GlossVersesTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get wordId =>
      $composableBuilder(column: $table.wordId, builder: (column) => column);

  GeneratedColumn<int> get textId =>
      $composableBuilder(column: $table.textId, builder: (column) => column);

  GeneratedColumn<int> get isAi =>
      $composableBuilder(column: $table.isAi, builder: (column) => column);
}

class $$GlossVersesTableTableTableManager
    extends
        RootTableManager<
          _$GlossDatabase,
          $GlossVersesTableTable,
          GlossVerseRow,
          $$GlossVersesTableTableFilterComposer,
          $$GlossVersesTableTableOrderingComposer,
          $$GlossVersesTableTableAnnotationComposer,
          $$GlossVersesTableTableCreateCompanionBuilder,
          $$GlossVersesTableTableUpdateCompanionBuilder,
          (
            GlossVerseRow,
            BaseReferences<
              _$GlossDatabase,
              $GlossVersesTableTable,
              GlossVerseRow
            >,
          ),
          GlossVerseRow,
          PrefetchHooks Function()
        > {
  $$GlossVersesTableTableTableManager(
    _$GlossDatabase db,
    $GlossVersesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GlossVersesTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GlossVersesTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GlossVersesTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> wordId = const Value.absent(),
                Value<int?> textId = const Value.absent(),
                Value<int> isAi = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GlossVersesTableCompanion(
                wordId: wordId,
                textId: textId,
                isAi: isAi,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String wordId,
                Value<int?> textId = const Value.absent(),
                Value<int> isAi = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GlossVersesTableCompanion.insert(
                wordId: wordId,
                textId: textId,
                isAi: isAi,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$GlossVersesTableTable, GlossVerseRow>(table),
                  BaseReferences<
                    _$GlossDatabase,
                    $GlossVersesTableTable,
                    GlossVerseRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$GlossVersesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$GlossDatabase,
      $GlossVersesTableTable,
      GlossVerseRow,
      $$GlossVersesTableTableFilterComposer,
      $$GlossVersesTableTableOrderingComposer,
      $$GlossVersesTableTableAnnotationComposer,
      $$GlossVersesTableTableCreateCompanionBuilder,
      $$GlossVersesTableTableUpdateCompanionBuilder,
      (
        GlossVerseRow,
        BaseReferences<_$GlossDatabase, $GlossVersesTableTable, GlossVerseRow>,
      ),
      GlossVerseRow,
      PrefetchHooks Function()
    >;
typedef $$GlossTextTableTableCreateCompanionBuilder =
    GlossTextTableCompanion Function({
      Value<int> id,
      required String glossText,
    });
typedef $$GlossTextTableTableUpdateCompanionBuilder =
    GlossTextTableCompanion Function({Value<int> id, Value<String> glossText});

class $$GlossTextTableTableFilterComposer
    extends Composer<_$GlossDatabase, $GlossTextTableTable> {
  $$GlossTextTableTableFilterComposer({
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

  ColumnFilters<String> get glossText => $composableBuilder(
    column: $table.glossText,
    builder: (column) => ColumnFilters(column),
  );
}

class $$GlossTextTableTableOrderingComposer
    extends Composer<_$GlossDatabase, $GlossTextTableTable> {
  $$GlossTextTableTableOrderingComposer({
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

  ColumnOrderings<String> get glossText => $composableBuilder(
    column: $table.glossText,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$GlossTextTableTableAnnotationComposer
    extends Composer<_$GlossDatabase, $GlossTextTableTable> {
  $$GlossTextTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get glossText =>
      $composableBuilder(column: $table.glossText, builder: (column) => column);
}

class $$GlossTextTableTableTableManager
    extends
        RootTableManager<
          _$GlossDatabase,
          $GlossTextTableTable,
          GlossTextRow,
          $$GlossTextTableTableFilterComposer,
          $$GlossTextTableTableOrderingComposer,
          $$GlossTextTableTableAnnotationComposer,
          $$GlossTextTableTableCreateCompanionBuilder,
          $$GlossTextTableTableUpdateCompanionBuilder,
          (
            GlossTextRow,
            BaseReferences<_$GlossDatabase, $GlossTextTableTable, GlossTextRow>,
          ),
          GlossTextRow,
          PrefetchHooks Function()
        > {
  $$GlossTextTableTableTableManager(
    _$GlossDatabase db,
    $GlossTextTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GlossTextTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GlossTextTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GlossTextTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> glossText = const Value.absent(),
              }) => GlossTextTableCompanion(id: id, glossText: glossText),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String glossText,
              }) =>
                  GlossTextTableCompanion.insert(id: id, glossText: glossText),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$GlossTextTableTable, GlossTextRow>(table),
                  BaseReferences<
                    _$GlossDatabase,
                    $GlossTextTableTable,
                    GlossTextRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$GlossTextTableTableProcessedTableManager =
    ProcessedTableManager<
      _$GlossDatabase,
      $GlossTextTableTable,
      GlossTextRow,
      $$GlossTextTableTableFilterComposer,
      $$GlossTextTableTableOrderingComposer,
      $$GlossTextTableTableAnnotationComposer,
      $$GlossTextTableTableCreateCompanionBuilder,
      $$GlossTextTableTableUpdateCompanionBuilder,
      (
        GlossTextRow,
        BaseReferences<_$GlossDatabase, $GlossTextTableTable, GlossTextRow>,
      ),
      GlossTextRow,
      PrefetchHooks Function()
    >;

class $GlossDatabaseManager {
  final _$GlossDatabase _db;
  $GlossDatabaseManager(this._db);
  $$GlossVersesTableTableTableManager get glossVersesTable =>
      $$GlossVersesTableTableTableManager(_db, _db.glossVersesTable);
  $$GlossTextTableTableTableManager get glossTextTable =>
      $$GlossTextTableTableTableManager(_db, _db.glossTextTable);
}
