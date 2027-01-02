// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reading_plan_database.dart';

// ignore_for_file: type=lint
class $ReadingPlanTableTable extends ReadingPlanTable
    with TableInfo<$ReadingPlanTableTable, ReadingPlanRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReadingPlanTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _planNameMeta = const VerificationMeta(
    'planName',
  );
  @override
  late final GeneratedColumn<String> planName = GeneratedColumn<String>(
    'plan_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _goalTypeMeta = const VerificationMeta(
    'goalType',
  );
  @override
  late final GeneratedColumn<String> goalType = GeneratedColumn<String>(
    'goal_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goalValueMeta = const VerificationMeta(
    'goalValue',
  );
  @override
  late final GeneratedColumn<int> goalValue = GeneratedColumn<int>(
    'goal_value',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isBookmarkedMeta = const VerificationMeta(
    'isBookmarked',
  );
  @override
  late final GeneratedColumn<int> isBookmarked = GeneratedColumn<int>(
    'is_bookmarked',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    planName,
    createdAt,
    goalType,
    goalValue,
    isBookmarked,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reading_plan';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadingPlanRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('plan_name')) {
      context.handle(
        _planNameMeta,
        planName.isAcceptableOrUnknown(data['plan_name']!, _planNameMeta),
      );
    } else if (isInserting) {
      context.missing(_planNameMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('goal_type')) {
      context.handle(
        _goalTypeMeta,
        goalType.isAcceptableOrUnknown(data['goal_type']!, _goalTypeMeta),
      );
    }
    if (data.containsKey('goal_value')) {
      context.handle(
        _goalValueMeta,
        goalValue.isAcceptableOrUnknown(data['goal_value']!, _goalValueMeta),
      );
    } else if (isInserting) {
      context.missing(_goalValueMeta);
    }
    if (data.containsKey('is_bookmarked')) {
      context.handle(
        _isBookmarkedMeta,
        isBookmarked.isAcceptableOrUnknown(
          data['is_bookmarked']!,
          _isBookmarkedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_isBookmarkedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReadingPlanRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadingPlanRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      planName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plan_name'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_at'],
      )!,
      goalType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}goal_type'],
      ),
      goalValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}goal_value'],
      )!,
      isBookmarked: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}is_bookmarked'],
      )!,
    );
  }

  @override
  $ReadingPlanTableTable createAlias(String alias) {
    return $ReadingPlanTableTable(attachedDatabase, alias);
  }
}

class ReadingPlanRow extends DataClass implements Insertable<ReadingPlanRow> {
  final int id;
  final String planName;
  final String createdAt;
  final String? goalType;
  final int goalValue;
  final int isBookmarked;
  const ReadingPlanRow({
    required this.id,
    required this.planName,
    required this.createdAt,
    this.goalType,
    required this.goalValue,
    required this.isBookmarked,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['plan_name'] = Variable<String>(planName);
    map['created_at'] = Variable<String>(createdAt);
    if (!nullToAbsent || goalType != null) {
      map['goal_type'] = Variable<String>(goalType);
    }
    map['goal_value'] = Variable<int>(goalValue);
    map['is_bookmarked'] = Variable<int>(isBookmarked);
    return map;
  }

  ReadingPlanTableCompanion toCompanion(bool nullToAbsent) {
    return ReadingPlanTableCompanion(
      id: Value(id),
      planName: Value(planName),
      createdAt: Value(createdAt),
      goalType: goalType == null && nullToAbsent
          ? const Value.absent()
          : Value(goalType),
      goalValue: Value(goalValue),
      isBookmarked: Value(isBookmarked),
    );
  }

  factory ReadingPlanRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadingPlanRow(
      id: serializer.fromJson<int>(json['id']),
      planName: serializer.fromJson<String>(json['planName']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      goalType: serializer.fromJson<String?>(json['goalType']),
      goalValue: serializer.fromJson<int>(json['goalValue']),
      isBookmarked: serializer.fromJson<int>(json['isBookmarked']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'planName': serializer.toJson<String>(planName),
      'createdAt': serializer.toJson<String>(createdAt),
      'goalType': serializer.toJson<String?>(goalType),
      'goalValue': serializer.toJson<int>(goalValue),
      'isBookmarked': serializer.toJson<int>(isBookmarked),
    };
  }

  ReadingPlanRow copyWith({
    int? id,
    String? planName,
    String? createdAt,
    Value<String?> goalType = const Value.absent(),
    int? goalValue,
    int? isBookmarked,
  }) => ReadingPlanRow(
    id: id ?? this.id,
    planName: planName ?? this.planName,
    createdAt: createdAt ?? this.createdAt,
    goalType: goalType.present ? goalType.value : this.goalType,
    goalValue: goalValue ?? this.goalValue,
    isBookmarked: isBookmarked ?? this.isBookmarked,
  );
  ReadingPlanRow copyWithCompanion(ReadingPlanTableCompanion data) {
    return ReadingPlanRow(
      id: data.id.present ? data.id.value : this.id,
      planName: data.planName.present ? data.planName.value : this.planName,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      goalType: data.goalType.present ? data.goalType.value : this.goalType,
      goalValue: data.goalValue.present ? data.goalValue.value : this.goalValue,
      isBookmarked: data.isBookmarked.present
          ? data.isBookmarked.value
          : this.isBookmarked,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadingPlanRow(')
          ..write('id: $id, ')
          ..write('planName: $planName, ')
          ..write('createdAt: $createdAt, ')
          ..write('goalType: $goalType, ')
          ..write('goalValue: $goalValue, ')
          ..write('isBookmarked: $isBookmarked')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, planName, createdAt, goalType, goalValue, isBookmarked);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadingPlanRow &&
          other.id == this.id &&
          other.planName == this.planName &&
          other.createdAt == this.createdAt &&
          other.goalType == this.goalType &&
          other.goalValue == this.goalValue &&
          other.isBookmarked == this.isBookmarked);
}

class ReadingPlanTableCompanion extends UpdateCompanion<ReadingPlanRow> {
  final Value<int> id;
  final Value<String> planName;
  final Value<String> createdAt;
  final Value<String?> goalType;
  final Value<int> goalValue;
  final Value<int> isBookmarked;
  const ReadingPlanTableCompanion({
    this.id = const Value.absent(),
    this.planName = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.goalType = const Value.absent(),
    this.goalValue = const Value.absent(),
    this.isBookmarked = const Value.absent(),
  });
  ReadingPlanTableCompanion.insert({
    this.id = const Value.absent(),
    required String planName,
    required String createdAt,
    this.goalType = const Value.absent(),
    required int goalValue,
    required int isBookmarked,
  }) : planName = Value(planName),
       createdAt = Value(createdAt),
       goalValue = Value(goalValue),
       isBookmarked = Value(isBookmarked);
  static Insertable<ReadingPlanRow> custom({
    Expression<int>? id,
    Expression<String>? planName,
    Expression<String>? createdAt,
    Expression<String>? goalType,
    Expression<int>? goalValue,
    Expression<int>? isBookmarked,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (planName != null) 'plan_name': planName,
      if (createdAt != null) 'created_at': createdAt,
      if (goalType != null) 'goal_type': goalType,
      if (goalValue != null) 'goal_value': goalValue,
      if (isBookmarked != null) 'is_bookmarked': isBookmarked,
    });
  }

  ReadingPlanTableCompanion copyWith({
    Value<int>? id,
    Value<String>? planName,
    Value<String>? createdAt,
    Value<String?>? goalType,
    Value<int>? goalValue,
    Value<int>? isBookmarked,
  }) {
    return ReadingPlanTableCompanion(
      id: id ?? this.id,
      planName: planName ?? this.planName,
      createdAt: createdAt ?? this.createdAt,
      goalType: goalType ?? this.goalType,
      goalValue: goalValue ?? this.goalValue,
      isBookmarked: isBookmarked ?? this.isBookmarked,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (planName.present) {
      map['plan_name'] = Variable<String>(planName.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (goalType.present) {
      map['goal_type'] = Variable<String>(goalType.value);
    }
    if (goalValue.present) {
      map['goal_value'] = Variable<int>(goalValue.value);
    }
    if (isBookmarked.present) {
      map['is_bookmarked'] = Variable<int>(isBookmarked.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadingPlanTableCompanion(')
          ..write('id: $id, ')
          ..write('planName: $planName, ')
          ..write('createdAt: $createdAt, ')
          ..write('goalType: $goalType, ')
          ..write('goalValue: $goalValue, ')
          ..write('isBookmarked: $isBookmarked')
          ..write(')'))
        .toString();
  }
}

class $ReadingPlanBookTableTable extends ReadingPlanBookTable
    with TableInfo<$ReadingPlanBookTableTable, ReadingPlanBookRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReadingPlanBookTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _readingPlanIdMeta = const VerificationMeta(
    'readingPlanId',
  );
  @override
  late final GeneratedColumn<int> readingPlanId = GeneratedColumn<int>(
    'reading_plan_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<int> bookId = GeneratedColumn<int>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ordMeta = const VerificationMeta('ord');
  @override
  late final GeneratedColumn<int> ord = GeneratedColumn<int>(
    'ord',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [readingPlanId, bookId, ord];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reading_plan_book';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadingPlanBookRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('reading_plan_id')) {
      context.handle(
        _readingPlanIdMeta,
        readingPlanId.isAcceptableOrUnknown(
          data['reading_plan_id']!,
          _readingPlanIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_readingPlanIdMeta);
    }
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('ord')) {
      context.handle(
        _ordMeta,
        ord.isAcceptableOrUnknown(data['ord']!, _ordMeta),
      );
    } else if (isInserting) {
      context.missing(_ordMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {readingPlanId, bookId};
  @override
  ReadingPlanBookRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadingPlanBookRow(
      readingPlanId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reading_plan_id'],
      )!,
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_id'],
      )!,
      ord: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ord'],
      )!,
    );
  }

  @override
  $ReadingPlanBookTableTable createAlias(String alias) {
    return $ReadingPlanBookTableTable(attachedDatabase, alias);
  }
}

class ReadingPlanBookRow extends DataClass
    implements Insertable<ReadingPlanBookRow> {
  final int readingPlanId;
  final int bookId;
  final int ord;
  const ReadingPlanBookRow({
    required this.readingPlanId,
    required this.bookId,
    required this.ord,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['reading_plan_id'] = Variable<int>(readingPlanId);
    map['book_id'] = Variable<int>(bookId);
    map['ord'] = Variable<int>(ord);
    return map;
  }

  ReadingPlanBookTableCompanion toCompanion(bool nullToAbsent) {
    return ReadingPlanBookTableCompanion(
      readingPlanId: Value(readingPlanId),
      bookId: Value(bookId),
      ord: Value(ord),
    );
  }

  factory ReadingPlanBookRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadingPlanBookRow(
      readingPlanId: serializer.fromJson<int>(json['readingPlanId']),
      bookId: serializer.fromJson<int>(json['bookId']),
      ord: serializer.fromJson<int>(json['ord']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'readingPlanId': serializer.toJson<int>(readingPlanId),
      'bookId': serializer.toJson<int>(bookId),
      'ord': serializer.toJson<int>(ord),
    };
  }

  ReadingPlanBookRow copyWith({int? readingPlanId, int? bookId, int? ord}) =>
      ReadingPlanBookRow(
        readingPlanId: readingPlanId ?? this.readingPlanId,
        bookId: bookId ?? this.bookId,
        ord: ord ?? this.ord,
      );
  ReadingPlanBookRow copyWithCompanion(ReadingPlanBookTableCompanion data) {
    return ReadingPlanBookRow(
      readingPlanId: data.readingPlanId.present
          ? data.readingPlanId.value
          : this.readingPlanId,
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      ord: data.ord.present ? data.ord.value : this.ord,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadingPlanBookRow(')
          ..write('readingPlanId: $readingPlanId, ')
          ..write('bookId: $bookId, ')
          ..write('ord: $ord')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(readingPlanId, bookId, ord);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadingPlanBookRow &&
          other.readingPlanId == this.readingPlanId &&
          other.bookId == this.bookId &&
          other.ord == this.ord);
}

class ReadingPlanBookTableCompanion
    extends UpdateCompanion<ReadingPlanBookRow> {
  final Value<int> readingPlanId;
  final Value<int> bookId;
  final Value<int> ord;
  final Value<int> rowid;
  const ReadingPlanBookTableCompanion({
    this.readingPlanId = const Value.absent(),
    this.bookId = const Value.absent(),
    this.ord = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReadingPlanBookTableCompanion.insert({
    required int readingPlanId,
    required int bookId,
    required int ord,
    this.rowid = const Value.absent(),
  }) : readingPlanId = Value(readingPlanId),
       bookId = Value(bookId),
       ord = Value(ord);
  static Insertable<ReadingPlanBookRow> custom({
    Expression<int>? readingPlanId,
    Expression<int>? bookId,
    Expression<int>? ord,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (readingPlanId != null) 'reading_plan_id': readingPlanId,
      if (bookId != null) 'book_id': bookId,
      if (ord != null) 'ord': ord,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReadingPlanBookTableCompanion copyWith({
    Value<int>? readingPlanId,
    Value<int>? bookId,
    Value<int>? ord,
    Value<int>? rowid,
  }) {
    return ReadingPlanBookTableCompanion(
      readingPlanId: readingPlanId ?? this.readingPlanId,
      bookId: bookId ?? this.bookId,
      ord: ord ?? this.ord,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (readingPlanId.present) {
      map['reading_plan_id'] = Variable<int>(readingPlanId.value);
    }
    if (bookId.present) {
      map['book_id'] = Variable<int>(bookId.value);
    }
    if (ord.present) {
      map['ord'] = Variable<int>(ord.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadingPlanBookTableCompanion(')
          ..write('readingPlanId: $readingPlanId, ')
          ..write('bookId: $bookId, ')
          ..write('ord: $ord, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReadingSessionTableTable extends ReadingSessionTable
    with TableInfo<$ReadingSessionTableTable, ReadingSessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReadingSessionTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _rsDateMeta = const VerificationMeta('rsDate');
  @override
  late final GeneratedColumn<String> rsDate = GeneratedColumn<String>(
    'rs_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startTimeMeta = const VerificationMeta(
    'startTime',
  );
  @override
  late final GeneratedColumn<String> startTime = GeneratedColumn<String>(
    'start_time',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endTimeMeta = const VerificationMeta(
    'endTime',
  );
  @override
  late final GeneratedColumn<String> endTime = GeneratedColumn<String>(
    'end_time',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _readSecondsMeta = const VerificationMeta(
    'readSeconds',
  );
  @override
  late final GeneratedColumn<int> readSeconds = GeneratedColumn<int>(
    'read_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _versesMeta = const VerificationMeta('verses');
  @override
  late final GeneratedColumn<int> verses = GeneratedColumn<int>(
    'verses',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _readingPlanIdMeta = const VerificationMeta(
    'readingPlanId',
  );
  @override
  late final GeneratedColumn<int> readingPlanId = GeneratedColumn<int>(
    'reading_plan_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isManualMeta = const VerificationMeta(
    'isManual',
  );
  @override
  late final GeneratedColumn<int> isManual = GeneratedColumn<int>(
    'is_manual',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    rsDate,
    startTime,
    endTime,
    readSeconds,
    verses,
    readingPlanId,
    isManual,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rs_session';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadingSessionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('rs_date')) {
      context.handle(
        _rsDateMeta,
        rsDate.isAcceptableOrUnknown(data['rs_date']!, _rsDateMeta),
      );
    } else if (isInserting) {
      context.missing(_rsDateMeta);
    }
    if (data.containsKey('start_time')) {
      context.handle(
        _startTimeMeta,
        startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_startTimeMeta);
    }
    if (data.containsKey('end_time')) {
      context.handle(
        _endTimeMeta,
        endTime.isAcceptableOrUnknown(data['end_time']!, _endTimeMeta),
      );
    }
    if (data.containsKey('read_seconds')) {
      context.handle(
        _readSecondsMeta,
        readSeconds.isAcceptableOrUnknown(
          data['read_seconds']!,
          _readSecondsMeta,
        ),
      );
    }
    if (data.containsKey('verses')) {
      context.handle(
        _versesMeta,
        verses.isAcceptableOrUnknown(data['verses']!, _versesMeta),
      );
    } else if (isInserting) {
      context.missing(_versesMeta);
    }
    if (data.containsKey('reading_plan_id')) {
      context.handle(
        _readingPlanIdMeta,
        readingPlanId.isAcceptableOrUnknown(
          data['reading_plan_id']!,
          _readingPlanIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_readingPlanIdMeta);
    }
    if (data.containsKey('is_manual')) {
      context.handle(
        _isManualMeta,
        isManual.isAcceptableOrUnknown(data['is_manual']!, _isManualMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReadingSessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadingSessionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      rsDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rs_date'],
      )!,
      startTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_time'],
      )!,
      endTime: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_time'],
      ),
      readSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read_seconds'],
      )!,
      verses: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}verses'],
      )!,
      readingPlanId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reading_plan_id'],
      )!,
      isManual: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}is_manual'],
      )!,
    );
  }

  @override
  $ReadingSessionTableTable createAlias(String alias) {
    return $ReadingSessionTableTable(attachedDatabase, alias);
  }
}

class ReadingSessionRow extends DataClass
    implements Insertable<ReadingSessionRow> {
  final int id;
  final String rsDate;
  final String startTime;
  final String? endTime;
  final int readSeconds;
  final int verses;
  final int readingPlanId;
  final int isManual;
  const ReadingSessionRow({
    required this.id,
    required this.rsDate,
    required this.startTime,
    this.endTime,
    required this.readSeconds,
    required this.verses,
    required this.readingPlanId,
    required this.isManual,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['rs_date'] = Variable<String>(rsDate);
    map['start_time'] = Variable<String>(startTime);
    if (!nullToAbsent || endTime != null) {
      map['end_time'] = Variable<String>(endTime);
    }
    map['read_seconds'] = Variable<int>(readSeconds);
    map['verses'] = Variable<int>(verses);
    map['reading_plan_id'] = Variable<int>(readingPlanId);
    map['is_manual'] = Variable<int>(isManual);
    return map;
  }

  ReadingSessionTableCompanion toCompanion(bool nullToAbsent) {
    return ReadingSessionTableCompanion(
      id: Value(id),
      rsDate: Value(rsDate),
      startTime: Value(startTime),
      endTime: endTime == null && nullToAbsent
          ? const Value.absent()
          : Value(endTime),
      readSeconds: Value(readSeconds),
      verses: Value(verses),
      readingPlanId: Value(readingPlanId),
      isManual: Value(isManual),
    );
  }

  factory ReadingSessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadingSessionRow(
      id: serializer.fromJson<int>(json['id']),
      rsDate: serializer.fromJson<String>(json['rsDate']),
      startTime: serializer.fromJson<String>(json['startTime']),
      endTime: serializer.fromJson<String?>(json['endTime']),
      readSeconds: serializer.fromJson<int>(json['readSeconds']),
      verses: serializer.fromJson<int>(json['verses']),
      readingPlanId: serializer.fromJson<int>(json['readingPlanId']),
      isManual: serializer.fromJson<int>(json['isManual']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'rsDate': serializer.toJson<String>(rsDate),
      'startTime': serializer.toJson<String>(startTime),
      'endTime': serializer.toJson<String?>(endTime),
      'readSeconds': serializer.toJson<int>(readSeconds),
      'verses': serializer.toJson<int>(verses),
      'readingPlanId': serializer.toJson<int>(readingPlanId),
      'isManual': serializer.toJson<int>(isManual),
    };
  }

  ReadingSessionRow copyWith({
    int? id,
    String? rsDate,
    String? startTime,
    Value<String?> endTime = const Value.absent(),
    int? readSeconds,
    int? verses,
    int? readingPlanId,
    int? isManual,
  }) => ReadingSessionRow(
    id: id ?? this.id,
    rsDate: rsDate ?? this.rsDate,
    startTime: startTime ?? this.startTime,
    endTime: endTime.present ? endTime.value : this.endTime,
    readSeconds: readSeconds ?? this.readSeconds,
    verses: verses ?? this.verses,
    readingPlanId: readingPlanId ?? this.readingPlanId,
    isManual: isManual ?? this.isManual,
  );
  ReadingSessionRow copyWithCompanion(ReadingSessionTableCompanion data) {
    return ReadingSessionRow(
      id: data.id.present ? data.id.value : this.id,
      rsDate: data.rsDate.present ? data.rsDate.value : this.rsDate,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      readSeconds: data.readSeconds.present
          ? data.readSeconds.value
          : this.readSeconds,
      verses: data.verses.present ? data.verses.value : this.verses,
      readingPlanId: data.readingPlanId.present
          ? data.readingPlanId.value
          : this.readingPlanId,
      isManual: data.isManual.present ? data.isManual.value : this.isManual,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadingSessionRow(')
          ..write('id: $id, ')
          ..write('rsDate: $rsDate, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('readSeconds: $readSeconds, ')
          ..write('verses: $verses, ')
          ..write('readingPlanId: $readingPlanId, ')
          ..write('isManual: $isManual')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    rsDate,
    startTime,
    endTime,
    readSeconds,
    verses,
    readingPlanId,
    isManual,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadingSessionRow &&
          other.id == this.id &&
          other.rsDate == this.rsDate &&
          other.startTime == this.startTime &&
          other.endTime == this.endTime &&
          other.readSeconds == this.readSeconds &&
          other.verses == this.verses &&
          other.readingPlanId == this.readingPlanId &&
          other.isManual == this.isManual);
}

class ReadingSessionTableCompanion extends UpdateCompanion<ReadingSessionRow> {
  final Value<int> id;
  final Value<String> rsDate;
  final Value<String> startTime;
  final Value<String?> endTime;
  final Value<int> readSeconds;
  final Value<int> verses;
  final Value<int> readingPlanId;
  final Value<int> isManual;
  const ReadingSessionTableCompanion({
    this.id = const Value.absent(),
    this.rsDate = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.readSeconds = const Value.absent(),
    this.verses = const Value.absent(),
    this.readingPlanId = const Value.absent(),
    this.isManual = const Value.absent(),
  });
  ReadingSessionTableCompanion.insert({
    this.id = const Value.absent(),
    required String rsDate,
    required String startTime,
    this.endTime = const Value.absent(),
    this.readSeconds = const Value.absent(),
    required int verses,
    required int readingPlanId,
    this.isManual = const Value.absent(),
  }) : rsDate = Value(rsDate),
       startTime = Value(startTime),
       verses = Value(verses),
       readingPlanId = Value(readingPlanId);
  static Insertable<ReadingSessionRow> custom({
    Expression<int>? id,
    Expression<String>? rsDate,
    Expression<String>? startTime,
    Expression<String>? endTime,
    Expression<int>? readSeconds,
    Expression<int>? verses,
    Expression<int>? readingPlanId,
    Expression<int>? isManual,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (rsDate != null) 'rs_date': rsDate,
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
      if (readSeconds != null) 'read_seconds': readSeconds,
      if (verses != null) 'verses': verses,
      if (readingPlanId != null) 'reading_plan_id': readingPlanId,
      if (isManual != null) 'is_manual': isManual,
    });
  }

  ReadingSessionTableCompanion copyWith({
    Value<int>? id,
    Value<String>? rsDate,
    Value<String>? startTime,
    Value<String?>? endTime,
    Value<int>? readSeconds,
    Value<int>? verses,
    Value<int>? readingPlanId,
    Value<int>? isManual,
  }) {
    return ReadingSessionTableCompanion(
      id: id ?? this.id,
      rsDate: rsDate ?? this.rsDate,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      readSeconds: readSeconds ?? this.readSeconds,
      verses: verses ?? this.verses,
      readingPlanId: readingPlanId ?? this.readingPlanId,
      isManual: isManual ?? this.isManual,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (rsDate.present) {
      map['rs_date'] = Variable<String>(rsDate.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<String>(startTime.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<String>(endTime.value);
    }
    if (readSeconds.present) {
      map['read_seconds'] = Variable<int>(readSeconds.value);
    }
    if (verses.present) {
      map['verses'] = Variable<int>(verses.value);
    }
    if (readingPlanId.present) {
      map['reading_plan_id'] = Variable<int>(readingPlanId.value);
    }
    if (isManual.present) {
      map['is_manual'] = Variable<int>(isManual.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadingSessionTableCompanion(')
          ..write('id: $id, ')
          ..write('rsDate: $rsDate, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('readSeconds: $readSeconds, ')
          ..write('verses: $verses, ')
          ..write('readingPlanId: $readingPlanId, ')
          ..write('isManual: $isManual')
          ..write(')'))
        .toString();
  }
}

class $SessionLogTableTable extends SessionLogTable
    with TableInfo<$SessionLogTableTable, SessionLogRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionLogTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _rsSessionIdMeta = const VerificationMeta(
    'rsSessionId',
  );
  @override
  late final GeneratedColumn<int> rsSessionId = GeneratedColumn<int>(
    'rs_session_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<int> bookId = GeneratedColumn<int>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chapterMeta = const VerificationMeta(
    'chapter',
  );
  @override
  late final GeneratedColumn<int> chapter = GeneratedColumn<int>(
    'chapter',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _verseMeta = const VerificationMeta('verse');
  @override
  late final GeneratedColumn<int> verse = GeneratedColumn<int>(
    'verse',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<String> timestamp = GeneratedColumn<String>(
    'date_time',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _readingPlanIdMeta = const VerificationMeta(
    'readingPlanId',
  );
  @override
  late final GeneratedColumn<int> readingPlanId = GeneratedColumn<int>(
    'reading_plan_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    rsSessionId,
    bookId,
    chapter,
    verse,
    timestamp,
    readingPlanId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rs_log';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionLogRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('rs_session_id')) {
      context.handle(
        _rsSessionIdMeta,
        rsSessionId.isAcceptableOrUnknown(
          data['rs_session_id']!,
          _rsSessionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_rsSessionIdMeta);
    }
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('chapter')) {
      context.handle(
        _chapterMeta,
        chapter.isAcceptableOrUnknown(data['chapter']!, _chapterMeta),
      );
    } else if (isInserting) {
      context.missing(_chapterMeta);
    }
    if (data.containsKey('verse')) {
      context.handle(
        _verseMeta,
        verse.isAcceptableOrUnknown(data['verse']!, _verseMeta),
      );
    } else if (isInserting) {
      context.missing(_verseMeta);
    }
    if (data.containsKey('date_time')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['date_time']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('reading_plan_id')) {
      context.handle(
        _readingPlanIdMeta,
        readingPlanId.isAcceptableOrUnknown(
          data['reading_plan_id']!,
          _readingPlanIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_readingPlanIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SessionLogRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionLogRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      rsSessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rs_session_id'],
      )!,
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_id'],
      )!,
      chapter: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter'],
      )!,
      verse: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}verse'],
      )!,
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_time'],
      )!,
      readingPlanId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reading_plan_id'],
      )!,
    );
  }

  @override
  $SessionLogTableTable createAlias(String alias) {
    return $SessionLogTableTable(attachedDatabase, alias);
  }
}

class SessionLogRow extends DataClass implements Insertable<SessionLogRow> {
  final int id;
  final int rsSessionId;
  final int bookId;
  final int chapter;
  final int verse;
  final String timestamp;
  final int readingPlanId;
  const SessionLogRow({
    required this.id,
    required this.rsSessionId,
    required this.bookId,
    required this.chapter,
    required this.verse,
    required this.timestamp,
    required this.readingPlanId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['rs_session_id'] = Variable<int>(rsSessionId);
    map['book_id'] = Variable<int>(bookId);
    map['chapter'] = Variable<int>(chapter);
    map['verse'] = Variable<int>(verse);
    map['date_time'] = Variable<String>(timestamp);
    map['reading_plan_id'] = Variable<int>(readingPlanId);
    return map;
  }

  SessionLogTableCompanion toCompanion(bool nullToAbsent) {
    return SessionLogTableCompanion(
      id: Value(id),
      rsSessionId: Value(rsSessionId),
      bookId: Value(bookId),
      chapter: Value(chapter),
      verse: Value(verse),
      timestamp: Value(timestamp),
      readingPlanId: Value(readingPlanId),
    );
  }

  factory SessionLogRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionLogRow(
      id: serializer.fromJson<int>(json['id']),
      rsSessionId: serializer.fromJson<int>(json['rsSessionId']),
      bookId: serializer.fromJson<int>(json['bookId']),
      chapter: serializer.fromJson<int>(json['chapter']),
      verse: serializer.fromJson<int>(json['verse']),
      timestamp: serializer.fromJson<String>(json['timestamp']),
      readingPlanId: serializer.fromJson<int>(json['readingPlanId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'rsSessionId': serializer.toJson<int>(rsSessionId),
      'bookId': serializer.toJson<int>(bookId),
      'chapter': serializer.toJson<int>(chapter),
      'verse': serializer.toJson<int>(verse),
      'timestamp': serializer.toJson<String>(timestamp),
      'readingPlanId': serializer.toJson<int>(readingPlanId),
    };
  }

  SessionLogRow copyWith({
    int? id,
    int? rsSessionId,
    int? bookId,
    int? chapter,
    int? verse,
    String? timestamp,
    int? readingPlanId,
  }) => SessionLogRow(
    id: id ?? this.id,
    rsSessionId: rsSessionId ?? this.rsSessionId,
    bookId: bookId ?? this.bookId,
    chapter: chapter ?? this.chapter,
    verse: verse ?? this.verse,
    timestamp: timestamp ?? this.timestamp,
    readingPlanId: readingPlanId ?? this.readingPlanId,
  );
  SessionLogRow copyWithCompanion(SessionLogTableCompanion data) {
    return SessionLogRow(
      id: data.id.present ? data.id.value : this.id,
      rsSessionId: data.rsSessionId.present
          ? data.rsSessionId.value
          : this.rsSessionId,
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      chapter: data.chapter.present ? data.chapter.value : this.chapter,
      verse: data.verse.present ? data.verse.value : this.verse,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      readingPlanId: data.readingPlanId.present
          ? data.readingPlanId.value
          : this.readingPlanId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionLogRow(')
          ..write('id: $id, ')
          ..write('rsSessionId: $rsSessionId, ')
          ..write('bookId: $bookId, ')
          ..write('chapter: $chapter, ')
          ..write('verse: $verse, ')
          ..write('timestamp: $timestamp, ')
          ..write('readingPlanId: $readingPlanId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    rsSessionId,
    bookId,
    chapter,
    verse,
    timestamp,
    readingPlanId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionLogRow &&
          other.id == this.id &&
          other.rsSessionId == this.rsSessionId &&
          other.bookId == this.bookId &&
          other.chapter == this.chapter &&
          other.verse == this.verse &&
          other.timestamp == this.timestamp &&
          other.readingPlanId == this.readingPlanId);
}

class SessionLogTableCompanion extends UpdateCompanion<SessionLogRow> {
  final Value<int> id;
  final Value<int> rsSessionId;
  final Value<int> bookId;
  final Value<int> chapter;
  final Value<int> verse;
  final Value<String> timestamp;
  final Value<int> readingPlanId;
  const SessionLogTableCompanion({
    this.id = const Value.absent(),
    this.rsSessionId = const Value.absent(),
    this.bookId = const Value.absent(),
    this.chapter = const Value.absent(),
    this.verse = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.readingPlanId = const Value.absent(),
  });
  SessionLogTableCompanion.insert({
    this.id = const Value.absent(),
    required int rsSessionId,
    required int bookId,
    required int chapter,
    required int verse,
    required String timestamp,
    required int readingPlanId,
  }) : rsSessionId = Value(rsSessionId),
       bookId = Value(bookId),
       chapter = Value(chapter),
       verse = Value(verse),
       timestamp = Value(timestamp),
       readingPlanId = Value(readingPlanId);
  static Insertable<SessionLogRow> custom({
    Expression<int>? id,
    Expression<int>? rsSessionId,
    Expression<int>? bookId,
    Expression<int>? chapter,
    Expression<int>? verse,
    Expression<String>? timestamp,
    Expression<int>? readingPlanId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (rsSessionId != null) 'rs_session_id': rsSessionId,
      if (bookId != null) 'book_id': bookId,
      if (chapter != null) 'chapter': chapter,
      if (verse != null) 'verse': verse,
      if (timestamp != null) 'date_time': timestamp,
      if (readingPlanId != null) 'reading_plan_id': readingPlanId,
    });
  }

  SessionLogTableCompanion copyWith({
    Value<int>? id,
    Value<int>? rsSessionId,
    Value<int>? bookId,
    Value<int>? chapter,
    Value<int>? verse,
    Value<String>? timestamp,
    Value<int>? readingPlanId,
  }) {
    return SessionLogTableCompanion(
      id: id ?? this.id,
      rsSessionId: rsSessionId ?? this.rsSessionId,
      bookId: bookId ?? this.bookId,
      chapter: chapter ?? this.chapter,
      verse: verse ?? this.verse,
      timestamp: timestamp ?? this.timestamp,
      readingPlanId: readingPlanId ?? this.readingPlanId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (rsSessionId.present) {
      map['rs_session_id'] = Variable<int>(rsSessionId.value);
    }
    if (bookId.present) {
      map['book_id'] = Variable<int>(bookId.value);
    }
    if (chapter.present) {
      map['chapter'] = Variable<int>(chapter.value);
    }
    if (verse.present) {
      map['verse'] = Variable<int>(verse.value);
    }
    if (timestamp.present) {
      map['date_time'] = Variable<String>(timestamp.value);
    }
    if (readingPlanId.present) {
      map['reading_plan_id'] = Variable<int>(readingPlanId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionLogTableCompanion(')
          ..write('id: $id, ')
          ..write('rsSessionId: $rsSessionId, ')
          ..write('bookId: $bookId, ')
          ..write('chapter: $chapter, ')
          ..write('verse: $verse, ')
          ..write('timestamp: $timestamp, ')
          ..write('readingPlanId: $readingPlanId')
          ..write(')'))
        .toString();
  }
}

class $VerseStateTableTable extends VerseStateTable
    with TableInfo<$VerseStateTableTable, VerseStateRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VerseStateTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _readingPlanIdMeta = const VerificationMeta(
    'readingPlanId',
  );
  @override
  late final GeneratedColumn<int> readingPlanId = GeneratedColumn<int>(
    'reading_plan_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<int> bookId = GeneratedColumn<int>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _chapterMeta = const VerificationMeta(
    'chapter',
  );
  @override
  late final GeneratedColumn<int> chapter = GeneratedColumn<int>(
    'chapter',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _verseMeta = const VerificationMeta('verse');
  @override
  late final GeneratedColumn<int> verse = GeneratedColumn<int>(
    'verse',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _readCountMeta = const VerificationMeta(
    'readCount',
  );
  @override
  late final GeneratedColumn<int> readCount = GeneratedColumn<int>(
    'read_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastReadMeta = const VerificationMeta(
    'lastRead',
  );
  @override
  late final GeneratedColumn<String> lastRead = GeneratedColumn<String>(
    'last_read',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    readingPlanId,
    bookId,
    chapter,
    verse,
    readCount,
    lastRead,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rs_verse_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<VerseStateRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('reading_plan_id')) {
      context.handle(
        _readingPlanIdMeta,
        readingPlanId.isAcceptableOrUnknown(
          data['reading_plan_id']!,
          _readingPlanIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_readingPlanIdMeta);
    }
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('chapter')) {
      context.handle(
        _chapterMeta,
        chapter.isAcceptableOrUnknown(data['chapter']!, _chapterMeta),
      );
    } else if (isInserting) {
      context.missing(_chapterMeta);
    }
    if (data.containsKey('verse')) {
      context.handle(
        _verseMeta,
        verse.isAcceptableOrUnknown(data['verse']!, _verseMeta),
      );
    } else if (isInserting) {
      context.missing(_verseMeta);
    }
    if (data.containsKey('read_count')) {
      context.handle(
        _readCountMeta,
        readCount.isAcceptableOrUnknown(data['read_count']!, _readCountMeta),
      );
    }
    if (data.containsKey('last_read')) {
      context.handle(
        _lastReadMeta,
        lastRead.isAcceptableOrUnknown(data['last_read']!, _lastReadMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {
    readingPlanId,
    bookId,
    chapter,
    verse,
  };
  @override
  VerseStateRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VerseStateRow(
      readingPlanId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reading_plan_id'],
      )!,
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_id'],
      )!,
      chapter: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter'],
      )!,
      verse: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}verse'],
      )!,
      readCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read_count'],
      )!,
      lastRead: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_read'],
      ),
    );
  }

  @override
  $VerseStateTableTable createAlias(String alias) {
    return $VerseStateTableTable(attachedDatabase, alias);
  }
}

class VerseStateRow extends DataClass implements Insertable<VerseStateRow> {
  final int readingPlanId;
  final int bookId;
  final int chapter;
  final int verse;
  final int readCount;
  final String? lastRead;
  const VerseStateRow({
    required this.readingPlanId,
    required this.bookId,
    required this.chapter,
    required this.verse,
    required this.readCount,
    this.lastRead,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['reading_plan_id'] = Variable<int>(readingPlanId);
    map['book_id'] = Variable<int>(bookId);
    map['chapter'] = Variable<int>(chapter);
    map['verse'] = Variable<int>(verse);
    map['read_count'] = Variable<int>(readCount);
    if (!nullToAbsent || lastRead != null) {
      map['last_read'] = Variable<String>(lastRead);
    }
    return map;
  }

  VerseStateTableCompanion toCompanion(bool nullToAbsent) {
    return VerseStateTableCompanion(
      readingPlanId: Value(readingPlanId),
      bookId: Value(bookId),
      chapter: Value(chapter),
      verse: Value(verse),
      readCount: Value(readCount),
      lastRead: lastRead == null && nullToAbsent
          ? const Value.absent()
          : Value(lastRead),
    );
  }

  factory VerseStateRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VerseStateRow(
      readingPlanId: serializer.fromJson<int>(json['readingPlanId']),
      bookId: serializer.fromJson<int>(json['bookId']),
      chapter: serializer.fromJson<int>(json['chapter']),
      verse: serializer.fromJson<int>(json['verse']),
      readCount: serializer.fromJson<int>(json['readCount']),
      lastRead: serializer.fromJson<String?>(json['lastRead']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'readingPlanId': serializer.toJson<int>(readingPlanId),
      'bookId': serializer.toJson<int>(bookId),
      'chapter': serializer.toJson<int>(chapter),
      'verse': serializer.toJson<int>(verse),
      'readCount': serializer.toJson<int>(readCount),
      'lastRead': serializer.toJson<String?>(lastRead),
    };
  }

  VerseStateRow copyWith({
    int? readingPlanId,
    int? bookId,
    int? chapter,
    int? verse,
    int? readCount,
    Value<String?> lastRead = const Value.absent(),
  }) => VerseStateRow(
    readingPlanId: readingPlanId ?? this.readingPlanId,
    bookId: bookId ?? this.bookId,
    chapter: chapter ?? this.chapter,
    verse: verse ?? this.verse,
    readCount: readCount ?? this.readCount,
    lastRead: lastRead.present ? lastRead.value : this.lastRead,
  );
  VerseStateRow copyWithCompanion(VerseStateTableCompanion data) {
    return VerseStateRow(
      readingPlanId: data.readingPlanId.present
          ? data.readingPlanId.value
          : this.readingPlanId,
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      chapter: data.chapter.present ? data.chapter.value : this.chapter,
      verse: data.verse.present ? data.verse.value : this.verse,
      readCount: data.readCount.present ? data.readCount.value : this.readCount,
      lastRead: data.lastRead.present ? data.lastRead.value : this.lastRead,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VerseStateRow(')
          ..write('readingPlanId: $readingPlanId, ')
          ..write('bookId: $bookId, ')
          ..write('chapter: $chapter, ')
          ..write('verse: $verse, ')
          ..write('readCount: $readCount, ')
          ..write('lastRead: $lastRead')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(readingPlanId, bookId, chapter, verse, readCount, lastRead);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VerseStateRow &&
          other.readingPlanId == this.readingPlanId &&
          other.bookId == this.bookId &&
          other.chapter == this.chapter &&
          other.verse == this.verse &&
          other.readCount == this.readCount &&
          other.lastRead == this.lastRead);
}

class VerseStateTableCompanion extends UpdateCompanion<VerseStateRow> {
  final Value<int> readingPlanId;
  final Value<int> bookId;
  final Value<int> chapter;
  final Value<int> verse;
  final Value<int> readCount;
  final Value<String?> lastRead;
  final Value<int> rowid;
  const VerseStateTableCompanion({
    this.readingPlanId = const Value.absent(),
    this.bookId = const Value.absent(),
    this.chapter = const Value.absent(),
    this.verse = const Value.absent(),
    this.readCount = const Value.absent(),
    this.lastRead = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VerseStateTableCompanion.insert({
    required int readingPlanId,
    required int bookId,
    required int chapter,
    required int verse,
    this.readCount = const Value.absent(),
    this.lastRead = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : readingPlanId = Value(readingPlanId),
       bookId = Value(bookId),
       chapter = Value(chapter),
       verse = Value(verse);
  static Insertable<VerseStateRow> custom({
    Expression<int>? readingPlanId,
    Expression<int>? bookId,
    Expression<int>? chapter,
    Expression<int>? verse,
    Expression<int>? readCount,
    Expression<String>? lastRead,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (readingPlanId != null) 'reading_plan_id': readingPlanId,
      if (bookId != null) 'book_id': bookId,
      if (chapter != null) 'chapter': chapter,
      if (verse != null) 'verse': verse,
      if (readCount != null) 'read_count': readCount,
      if (lastRead != null) 'last_read': lastRead,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VerseStateTableCompanion copyWith({
    Value<int>? readingPlanId,
    Value<int>? bookId,
    Value<int>? chapter,
    Value<int>? verse,
    Value<int>? readCount,
    Value<String?>? lastRead,
    Value<int>? rowid,
  }) {
    return VerseStateTableCompanion(
      readingPlanId: readingPlanId ?? this.readingPlanId,
      bookId: bookId ?? this.bookId,
      chapter: chapter ?? this.chapter,
      verse: verse ?? this.verse,
      readCount: readCount ?? this.readCount,
      lastRead: lastRead ?? this.lastRead,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (readingPlanId.present) {
      map['reading_plan_id'] = Variable<int>(readingPlanId.value);
    }
    if (bookId.present) {
      map['book_id'] = Variable<int>(bookId.value);
    }
    if (chapter.present) {
      map['chapter'] = Variable<int>(chapter.value);
    }
    if (verse.present) {
      map['verse'] = Variable<int>(verse.value);
    }
    if (readCount.present) {
      map['read_count'] = Variable<int>(readCount.value);
    }
    if (lastRead.present) {
      map['last_read'] = Variable<String>(lastRead.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VerseStateTableCompanion(')
          ..write('readingPlanId: $readingPlanId, ')
          ..write('bookId: $bookId, ')
          ..write('chapter: $chapter, ')
          ..write('verse: $verse, ')
          ..write('readCount: $readCount, ')
          ..write('lastRead: $lastRead, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DaySummaryTableTable extends DaySummaryTable
    with TableInfo<$DaySummaryTableTable, DaySummaryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DaySummaryTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _readingPlanIdMeta = const VerificationMeta(
    'readingPlanId',
  );
  @override
  late final GeneratedColumn<int> readingPlanId = GeneratedColumn<int>(
    'reading_plan_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rsDateMeta = const VerificationMeta('rsDate');
  @override
  late final GeneratedColumn<String> rsDate = GeneratedColumn<String>(
    'rs_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rsSecondsMeta = const VerificationMeta(
    'rsSeconds',
  );
  @override
  late final GeneratedColumn<int> rsSeconds = GeneratedColumn<int>(
    'rs_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rsVersesMeta = const VerificationMeta(
    'rsVerses',
  );
  @override
  late final GeneratedColumn<int> rsVerses = GeneratedColumn<int>(
    'rs_verses',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _goalTypeMeta = const VerificationMeta(
    'goalType',
  );
  @override
  late final GeneratedColumn<String> goalType = GeneratedColumn<String>(
    'goal_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goalValueMeta = const VerificationMeta(
    'goalValue',
  );
  @override
  late final GeneratedColumn<int> goalValue = GeneratedColumn<int>(
    'goal_value',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _goalReachedMeta = const VerificationMeta(
    'goalReached',
  );
  @override
  late final GeneratedColumn<int> goalReached = GeneratedColumn<int>(
    'goal_reached',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    readingPlanId,
    rsDate,
    rsSeconds,
    rsVerses,
    goalType,
    goalValue,
    goalReached,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rs_day_summary';
  @override
  VerificationContext validateIntegrity(
    Insertable<DaySummaryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('reading_plan_id')) {
      context.handle(
        _readingPlanIdMeta,
        readingPlanId.isAcceptableOrUnknown(
          data['reading_plan_id']!,
          _readingPlanIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_readingPlanIdMeta);
    }
    if (data.containsKey('rs_date')) {
      context.handle(
        _rsDateMeta,
        rsDate.isAcceptableOrUnknown(data['rs_date']!, _rsDateMeta),
      );
    } else if (isInserting) {
      context.missing(_rsDateMeta);
    }
    if (data.containsKey('rs_seconds')) {
      context.handle(
        _rsSecondsMeta,
        rsSeconds.isAcceptableOrUnknown(data['rs_seconds']!, _rsSecondsMeta),
      );
    } else if (isInserting) {
      context.missing(_rsSecondsMeta);
    }
    if (data.containsKey('rs_verses')) {
      context.handle(
        _rsVersesMeta,
        rsVerses.isAcceptableOrUnknown(data['rs_verses']!, _rsVersesMeta),
      );
    } else if (isInserting) {
      context.missing(_rsVersesMeta);
    }
    if (data.containsKey('goal_type')) {
      context.handle(
        _goalTypeMeta,
        goalType.isAcceptableOrUnknown(data['goal_type']!, _goalTypeMeta),
      );
    }
    if (data.containsKey('goal_value')) {
      context.handle(
        _goalValueMeta,
        goalValue.isAcceptableOrUnknown(data['goal_value']!, _goalValueMeta),
      );
    }
    if (data.containsKey('goal_reached')) {
      context.handle(
        _goalReachedMeta,
        goalReached.isAcceptableOrUnknown(
          data['goal_reached']!,
          _goalReachedMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {readingPlanId, rsDate};
  @override
  DaySummaryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DaySummaryRow(
      readingPlanId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reading_plan_id'],
      )!,
      rsDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rs_date'],
      )!,
      rsSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rs_seconds'],
      )!,
      rsVerses: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rs_verses'],
      )!,
      goalType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}goal_type'],
      ),
      goalValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}goal_value'],
      ),
      goalReached: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}goal_reached'],
      )!,
    );
  }

  @override
  $DaySummaryTableTable createAlias(String alias) {
    return $DaySummaryTableTable(attachedDatabase, alias);
  }
}

class DaySummaryRow extends DataClass implements Insertable<DaySummaryRow> {
  final int readingPlanId;
  final String rsDate;
  final int rsSeconds;
  final int rsVerses;
  final String? goalType;
  final int? goalValue;
  final int goalReached;
  const DaySummaryRow({
    required this.readingPlanId,
    required this.rsDate,
    required this.rsSeconds,
    required this.rsVerses,
    this.goalType,
    this.goalValue,
    required this.goalReached,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['reading_plan_id'] = Variable<int>(readingPlanId);
    map['rs_date'] = Variable<String>(rsDate);
    map['rs_seconds'] = Variable<int>(rsSeconds);
    map['rs_verses'] = Variable<int>(rsVerses);
    if (!nullToAbsent || goalType != null) {
      map['goal_type'] = Variable<String>(goalType);
    }
    if (!nullToAbsent || goalValue != null) {
      map['goal_value'] = Variable<int>(goalValue);
    }
    map['goal_reached'] = Variable<int>(goalReached);
    return map;
  }

  DaySummaryTableCompanion toCompanion(bool nullToAbsent) {
    return DaySummaryTableCompanion(
      readingPlanId: Value(readingPlanId),
      rsDate: Value(rsDate),
      rsSeconds: Value(rsSeconds),
      rsVerses: Value(rsVerses),
      goalType: goalType == null && nullToAbsent
          ? const Value.absent()
          : Value(goalType),
      goalValue: goalValue == null && nullToAbsent
          ? const Value.absent()
          : Value(goalValue),
      goalReached: Value(goalReached),
    );
  }

  factory DaySummaryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DaySummaryRow(
      readingPlanId: serializer.fromJson<int>(json['readingPlanId']),
      rsDate: serializer.fromJson<String>(json['rsDate']),
      rsSeconds: serializer.fromJson<int>(json['rsSeconds']),
      rsVerses: serializer.fromJson<int>(json['rsVerses']),
      goalType: serializer.fromJson<String?>(json['goalType']),
      goalValue: serializer.fromJson<int?>(json['goalValue']),
      goalReached: serializer.fromJson<int>(json['goalReached']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'readingPlanId': serializer.toJson<int>(readingPlanId),
      'rsDate': serializer.toJson<String>(rsDate),
      'rsSeconds': serializer.toJson<int>(rsSeconds),
      'rsVerses': serializer.toJson<int>(rsVerses),
      'goalType': serializer.toJson<String?>(goalType),
      'goalValue': serializer.toJson<int?>(goalValue),
      'goalReached': serializer.toJson<int>(goalReached),
    };
  }

  DaySummaryRow copyWith({
    int? readingPlanId,
    String? rsDate,
    int? rsSeconds,
    int? rsVerses,
    Value<String?> goalType = const Value.absent(),
    Value<int?> goalValue = const Value.absent(),
    int? goalReached,
  }) => DaySummaryRow(
    readingPlanId: readingPlanId ?? this.readingPlanId,
    rsDate: rsDate ?? this.rsDate,
    rsSeconds: rsSeconds ?? this.rsSeconds,
    rsVerses: rsVerses ?? this.rsVerses,
    goalType: goalType.present ? goalType.value : this.goalType,
    goalValue: goalValue.present ? goalValue.value : this.goalValue,
    goalReached: goalReached ?? this.goalReached,
  );
  DaySummaryRow copyWithCompanion(DaySummaryTableCompanion data) {
    return DaySummaryRow(
      readingPlanId: data.readingPlanId.present
          ? data.readingPlanId.value
          : this.readingPlanId,
      rsDate: data.rsDate.present ? data.rsDate.value : this.rsDate,
      rsSeconds: data.rsSeconds.present ? data.rsSeconds.value : this.rsSeconds,
      rsVerses: data.rsVerses.present ? data.rsVerses.value : this.rsVerses,
      goalType: data.goalType.present ? data.goalType.value : this.goalType,
      goalValue: data.goalValue.present ? data.goalValue.value : this.goalValue,
      goalReached: data.goalReached.present
          ? data.goalReached.value
          : this.goalReached,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DaySummaryRow(')
          ..write('readingPlanId: $readingPlanId, ')
          ..write('rsDate: $rsDate, ')
          ..write('rsSeconds: $rsSeconds, ')
          ..write('rsVerses: $rsVerses, ')
          ..write('goalType: $goalType, ')
          ..write('goalValue: $goalValue, ')
          ..write('goalReached: $goalReached')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    readingPlanId,
    rsDate,
    rsSeconds,
    rsVerses,
    goalType,
    goalValue,
    goalReached,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DaySummaryRow &&
          other.readingPlanId == this.readingPlanId &&
          other.rsDate == this.rsDate &&
          other.rsSeconds == this.rsSeconds &&
          other.rsVerses == this.rsVerses &&
          other.goalType == this.goalType &&
          other.goalValue == this.goalValue &&
          other.goalReached == this.goalReached);
}

class DaySummaryTableCompanion extends UpdateCompanion<DaySummaryRow> {
  final Value<int> readingPlanId;
  final Value<String> rsDate;
  final Value<int> rsSeconds;
  final Value<int> rsVerses;
  final Value<String?> goalType;
  final Value<int?> goalValue;
  final Value<int> goalReached;
  final Value<int> rowid;
  const DaySummaryTableCompanion({
    this.readingPlanId = const Value.absent(),
    this.rsDate = const Value.absent(),
    this.rsSeconds = const Value.absent(),
    this.rsVerses = const Value.absent(),
    this.goalType = const Value.absent(),
    this.goalValue = const Value.absent(),
    this.goalReached = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DaySummaryTableCompanion.insert({
    required int readingPlanId,
    required String rsDate,
    required int rsSeconds,
    required int rsVerses,
    this.goalType = const Value.absent(),
    this.goalValue = const Value.absent(),
    this.goalReached = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : readingPlanId = Value(readingPlanId),
       rsDate = Value(rsDate),
       rsSeconds = Value(rsSeconds),
       rsVerses = Value(rsVerses);
  static Insertable<DaySummaryRow> custom({
    Expression<int>? readingPlanId,
    Expression<String>? rsDate,
    Expression<int>? rsSeconds,
    Expression<int>? rsVerses,
    Expression<String>? goalType,
    Expression<int>? goalValue,
    Expression<int>? goalReached,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (readingPlanId != null) 'reading_plan_id': readingPlanId,
      if (rsDate != null) 'rs_date': rsDate,
      if (rsSeconds != null) 'rs_seconds': rsSeconds,
      if (rsVerses != null) 'rs_verses': rsVerses,
      if (goalType != null) 'goal_type': goalType,
      if (goalValue != null) 'goal_value': goalValue,
      if (goalReached != null) 'goal_reached': goalReached,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DaySummaryTableCompanion copyWith({
    Value<int>? readingPlanId,
    Value<String>? rsDate,
    Value<int>? rsSeconds,
    Value<int>? rsVerses,
    Value<String?>? goalType,
    Value<int?>? goalValue,
    Value<int>? goalReached,
    Value<int>? rowid,
  }) {
    return DaySummaryTableCompanion(
      readingPlanId: readingPlanId ?? this.readingPlanId,
      rsDate: rsDate ?? this.rsDate,
      rsSeconds: rsSeconds ?? this.rsSeconds,
      rsVerses: rsVerses ?? this.rsVerses,
      goalType: goalType ?? this.goalType,
      goalValue: goalValue ?? this.goalValue,
      goalReached: goalReached ?? this.goalReached,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (readingPlanId.present) {
      map['reading_plan_id'] = Variable<int>(readingPlanId.value);
    }
    if (rsDate.present) {
      map['rs_date'] = Variable<String>(rsDate.value);
    }
    if (rsSeconds.present) {
      map['rs_seconds'] = Variable<int>(rsSeconds.value);
    }
    if (rsVerses.present) {
      map['rs_verses'] = Variable<int>(rsVerses.value);
    }
    if (goalType.present) {
      map['goal_type'] = Variable<String>(goalType.value);
    }
    if (goalValue.present) {
      map['goal_value'] = Variable<int>(goalValue.value);
    }
    if (goalReached.present) {
      map['goal_reached'] = Variable<int>(goalReached.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DaySummaryTableCompanion(')
          ..write('readingPlanId: $readingPlanId, ')
          ..write('rsDate: $rsDate, ')
          ..write('rsSeconds: $rsSeconds, ')
          ..write('rsVerses: $rsVerses, ')
          ..write('goalType: $goalType, ')
          ..write('goalValue: $goalValue, ')
          ..write('goalReached: $goalReached, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$ReadingPlanDatabase extends GeneratedDatabase {
  _$ReadingPlanDatabase(QueryExecutor e) : super(e);
  $ReadingPlanDatabaseManager get managers => $ReadingPlanDatabaseManager(this);
  late final $ReadingPlanTableTable readingPlanTable = $ReadingPlanTableTable(
    this,
  );
  late final $ReadingPlanBookTableTable readingPlanBookTable =
      $ReadingPlanBookTableTable(this);
  late final $ReadingSessionTableTable readingSessionTable =
      $ReadingSessionTableTable(this);
  late final $SessionLogTableTable sessionLogTable = $SessionLogTableTable(
    this,
  );
  late final $VerseStateTableTable verseStateTable = $VerseStateTableTable(
    this,
  );
  late final $DaySummaryTableTable daySummaryTable = $DaySummaryTableTable(
    this,
  );
  late final Index idxRsVerseStatePlanBook = Index(
    'idx_rs_verse_state_plan_book',
    'CREATE INDEX idx_rs_verse_state_plan_book ON rs_verse_state (reading_plan_id, book_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    readingPlanTable,
    readingPlanBookTable,
    readingSessionTable,
    sessionLogTable,
    verseStateTable,
    daySummaryTable,
    idxRsVerseStatePlanBook,
  ];
}

typedef $$ReadingPlanTableTableCreateCompanionBuilder =
    ReadingPlanTableCompanion Function({
      Value<int> id,
      required String planName,
      required String createdAt,
      Value<String?> goalType,
      required int goalValue,
      required int isBookmarked,
    });
typedef $$ReadingPlanTableTableUpdateCompanionBuilder =
    ReadingPlanTableCompanion Function({
      Value<int> id,
      Value<String> planName,
      Value<String> createdAt,
      Value<String?> goalType,
      Value<int> goalValue,
      Value<int> isBookmarked,
    });

class $$ReadingPlanTableTableFilterComposer
    extends Composer<_$ReadingPlanDatabase, $ReadingPlanTableTable> {
  $$ReadingPlanTableTableFilterComposer({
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

  ColumnFilters<String> get planName => $composableBuilder(
    column: $table.planName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goalType => $composableBuilder(
    column: $table.goalType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get goalValue => $composableBuilder(
    column: $table.goalValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isBookmarked => $composableBuilder(
    column: $table.isBookmarked,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReadingPlanTableTableOrderingComposer
    extends Composer<_$ReadingPlanDatabase, $ReadingPlanTableTable> {
  $$ReadingPlanTableTableOrderingComposer({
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

  ColumnOrderings<String> get planName => $composableBuilder(
    column: $table.planName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goalType => $composableBuilder(
    column: $table.goalType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get goalValue => $composableBuilder(
    column: $table.goalValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isBookmarked => $composableBuilder(
    column: $table.isBookmarked,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReadingPlanTableTableAnnotationComposer
    extends Composer<_$ReadingPlanDatabase, $ReadingPlanTableTable> {
  $$ReadingPlanTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get planName =>
      $composableBuilder(column: $table.planName, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get goalType =>
      $composableBuilder(column: $table.goalType, builder: (column) => column);

  GeneratedColumn<int> get goalValue =>
      $composableBuilder(column: $table.goalValue, builder: (column) => column);

  GeneratedColumn<int> get isBookmarked => $composableBuilder(
    column: $table.isBookmarked,
    builder: (column) => column,
  );
}

class $$ReadingPlanTableTableTableManager
    extends
        RootTableManager<
          _$ReadingPlanDatabase,
          $ReadingPlanTableTable,
          ReadingPlanRow,
          $$ReadingPlanTableTableFilterComposer,
          $$ReadingPlanTableTableOrderingComposer,
          $$ReadingPlanTableTableAnnotationComposer,
          $$ReadingPlanTableTableCreateCompanionBuilder,
          $$ReadingPlanTableTableUpdateCompanionBuilder,
          (
            ReadingPlanRow,
            BaseReferences<
              _$ReadingPlanDatabase,
              $ReadingPlanTableTable,
              ReadingPlanRow
            >,
          ),
          ReadingPlanRow,
          PrefetchHooks Function()
        > {
  $$ReadingPlanTableTableTableManager(
    _$ReadingPlanDatabase db,
    $ReadingPlanTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReadingPlanTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReadingPlanTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReadingPlanTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> planName = const Value.absent(),
                Value<String> createdAt = const Value.absent(),
                Value<String?> goalType = const Value.absent(),
                Value<int> goalValue = const Value.absent(),
                Value<int> isBookmarked = const Value.absent(),
              }) => ReadingPlanTableCompanion(
                id: id,
                planName: planName,
                createdAt: createdAt,
                goalType: goalType,
                goalValue: goalValue,
                isBookmarked: isBookmarked,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String planName,
                required String createdAt,
                Value<String?> goalType = const Value.absent(),
                required int goalValue,
                required int isBookmarked,
              }) => ReadingPlanTableCompanion.insert(
                id: id,
                planName: planName,
                createdAt: createdAt,
                goalType: goalType,
                goalValue: goalValue,
                isBookmarked: isBookmarked,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReadingPlanTableTable, ReadingPlanRow>(table),
                  BaseReferences<
                    _$ReadingPlanDatabase,
                    $ReadingPlanTableTable,
                    ReadingPlanRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReadingPlanTableTableProcessedTableManager =
    ProcessedTableManager<
      _$ReadingPlanDatabase,
      $ReadingPlanTableTable,
      ReadingPlanRow,
      $$ReadingPlanTableTableFilterComposer,
      $$ReadingPlanTableTableOrderingComposer,
      $$ReadingPlanTableTableAnnotationComposer,
      $$ReadingPlanTableTableCreateCompanionBuilder,
      $$ReadingPlanTableTableUpdateCompanionBuilder,
      (
        ReadingPlanRow,
        BaseReferences<
          _$ReadingPlanDatabase,
          $ReadingPlanTableTable,
          ReadingPlanRow
        >,
      ),
      ReadingPlanRow,
      PrefetchHooks Function()
    >;
typedef $$ReadingPlanBookTableTableCreateCompanionBuilder =
    ReadingPlanBookTableCompanion Function({
      required int readingPlanId,
      required int bookId,
      required int ord,
      Value<int> rowid,
    });
typedef $$ReadingPlanBookTableTableUpdateCompanionBuilder =
    ReadingPlanBookTableCompanion Function({
      Value<int> readingPlanId,
      Value<int> bookId,
      Value<int> ord,
      Value<int> rowid,
    });

class $$ReadingPlanBookTableTableFilterComposer
    extends Composer<_$ReadingPlanDatabase, $ReadingPlanBookTableTable> {
  $$ReadingPlanBookTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bookId => $composableBuilder(
    column: $table.bookId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ord => $composableBuilder(
    column: $table.ord,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReadingPlanBookTableTableOrderingComposer
    extends Composer<_$ReadingPlanDatabase, $ReadingPlanBookTableTable> {
  $$ReadingPlanBookTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bookId => $composableBuilder(
    column: $table.bookId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ord => $composableBuilder(
    column: $table.ord,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReadingPlanBookTableTableAnnotationComposer
    extends Composer<_$ReadingPlanDatabase, $ReadingPlanBookTableTable> {
  $$ReadingPlanBookTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bookId =>
      $composableBuilder(column: $table.bookId, builder: (column) => column);

  GeneratedColumn<int> get ord =>
      $composableBuilder(column: $table.ord, builder: (column) => column);
}

class $$ReadingPlanBookTableTableTableManager
    extends
        RootTableManager<
          _$ReadingPlanDatabase,
          $ReadingPlanBookTableTable,
          ReadingPlanBookRow,
          $$ReadingPlanBookTableTableFilterComposer,
          $$ReadingPlanBookTableTableOrderingComposer,
          $$ReadingPlanBookTableTableAnnotationComposer,
          $$ReadingPlanBookTableTableCreateCompanionBuilder,
          $$ReadingPlanBookTableTableUpdateCompanionBuilder,
          (
            ReadingPlanBookRow,
            BaseReferences<
              _$ReadingPlanDatabase,
              $ReadingPlanBookTableTable,
              ReadingPlanBookRow
            >,
          ),
          ReadingPlanBookRow,
          PrefetchHooks Function()
        > {
  $$ReadingPlanBookTableTableTableManager(
    _$ReadingPlanDatabase db,
    $ReadingPlanBookTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReadingPlanBookTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReadingPlanBookTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ReadingPlanBookTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> readingPlanId = const Value.absent(),
                Value<int> bookId = const Value.absent(),
                Value<int> ord = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReadingPlanBookTableCompanion(
                readingPlanId: readingPlanId,
                bookId: bookId,
                ord: ord,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int readingPlanId,
                required int bookId,
                required int ord,
                Value<int> rowid = const Value.absent(),
              }) => ReadingPlanBookTableCompanion.insert(
                readingPlanId: readingPlanId,
                bookId: bookId,
                ord: ord,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReadingPlanBookTableTable, ReadingPlanBookRow>(
                    table,
                  ),
                  BaseReferences<
                    _$ReadingPlanDatabase,
                    $ReadingPlanBookTableTable,
                    ReadingPlanBookRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReadingPlanBookTableTableProcessedTableManager =
    ProcessedTableManager<
      _$ReadingPlanDatabase,
      $ReadingPlanBookTableTable,
      ReadingPlanBookRow,
      $$ReadingPlanBookTableTableFilterComposer,
      $$ReadingPlanBookTableTableOrderingComposer,
      $$ReadingPlanBookTableTableAnnotationComposer,
      $$ReadingPlanBookTableTableCreateCompanionBuilder,
      $$ReadingPlanBookTableTableUpdateCompanionBuilder,
      (
        ReadingPlanBookRow,
        BaseReferences<
          _$ReadingPlanDatabase,
          $ReadingPlanBookTableTable,
          ReadingPlanBookRow
        >,
      ),
      ReadingPlanBookRow,
      PrefetchHooks Function()
    >;
typedef $$ReadingSessionTableTableCreateCompanionBuilder =
    ReadingSessionTableCompanion Function({
      Value<int> id,
      required String rsDate,
      required String startTime,
      Value<String?> endTime,
      Value<int> readSeconds,
      required int verses,
      required int readingPlanId,
      Value<int> isManual,
    });
typedef $$ReadingSessionTableTableUpdateCompanionBuilder =
    ReadingSessionTableCompanion Function({
      Value<int> id,
      Value<String> rsDate,
      Value<String> startTime,
      Value<String?> endTime,
      Value<int> readSeconds,
      Value<int> verses,
      Value<int> readingPlanId,
      Value<int> isManual,
    });

class $$ReadingSessionTableTableFilterComposer
    extends Composer<_$ReadingPlanDatabase, $ReadingSessionTableTable> {
  $$ReadingSessionTableTableFilterComposer({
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

  ColumnFilters<String> get rsDate => $composableBuilder(
    column: $table.rsDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readSeconds => $composableBuilder(
    column: $table.readSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get verses => $composableBuilder(
    column: $table.verses,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isManual => $composableBuilder(
    column: $table.isManual,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReadingSessionTableTableOrderingComposer
    extends Composer<_$ReadingPlanDatabase, $ReadingSessionTableTable> {
  $$ReadingSessionTableTableOrderingComposer({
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

  ColumnOrderings<String> get rsDate => $composableBuilder(
    column: $table.rsDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readSeconds => $composableBuilder(
    column: $table.readSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get verses => $composableBuilder(
    column: $table.verses,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isManual => $composableBuilder(
    column: $table.isManual,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReadingSessionTableTableAnnotationComposer
    extends Composer<_$ReadingPlanDatabase, $ReadingSessionTableTable> {
  $$ReadingSessionTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get rsDate =>
      $composableBuilder(column: $table.rsDate, builder: (column) => column);

  GeneratedColumn<String> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<String> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<int> get readSeconds => $composableBuilder(
    column: $table.readSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<int> get verses =>
      $composableBuilder(column: $table.verses, builder: (column) => column);

  GeneratedColumn<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get isManual =>
      $composableBuilder(column: $table.isManual, builder: (column) => column);
}

class $$ReadingSessionTableTableTableManager
    extends
        RootTableManager<
          _$ReadingPlanDatabase,
          $ReadingSessionTableTable,
          ReadingSessionRow,
          $$ReadingSessionTableTableFilterComposer,
          $$ReadingSessionTableTableOrderingComposer,
          $$ReadingSessionTableTableAnnotationComposer,
          $$ReadingSessionTableTableCreateCompanionBuilder,
          $$ReadingSessionTableTableUpdateCompanionBuilder,
          (
            ReadingSessionRow,
            BaseReferences<
              _$ReadingPlanDatabase,
              $ReadingSessionTableTable,
              ReadingSessionRow
            >,
          ),
          ReadingSessionRow,
          PrefetchHooks Function()
        > {
  $$ReadingSessionTableTableTableManager(
    _$ReadingPlanDatabase db,
    $ReadingSessionTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReadingSessionTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReadingSessionTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ReadingSessionTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> rsDate = const Value.absent(),
                Value<String> startTime = const Value.absent(),
                Value<String?> endTime = const Value.absent(),
                Value<int> readSeconds = const Value.absent(),
                Value<int> verses = const Value.absent(),
                Value<int> readingPlanId = const Value.absent(),
                Value<int> isManual = const Value.absent(),
              }) => ReadingSessionTableCompanion(
                id: id,
                rsDate: rsDate,
                startTime: startTime,
                endTime: endTime,
                readSeconds: readSeconds,
                verses: verses,
                readingPlanId: readingPlanId,
                isManual: isManual,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String rsDate,
                required String startTime,
                Value<String?> endTime = const Value.absent(),
                Value<int> readSeconds = const Value.absent(),
                required int verses,
                required int readingPlanId,
                Value<int> isManual = const Value.absent(),
              }) => ReadingSessionTableCompanion.insert(
                id: id,
                rsDate: rsDate,
                startTime: startTime,
                endTime: endTime,
                readSeconds: readSeconds,
                verses: verses,
                readingPlanId: readingPlanId,
                isManual: isManual,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReadingSessionTableTable, ReadingSessionRow>(
                    table,
                  ),
                  BaseReferences<
                    _$ReadingPlanDatabase,
                    $ReadingSessionTableTable,
                    ReadingSessionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReadingSessionTableTableProcessedTableManager =
    ProcessedTableManager<
      _$ReadingPlanDatabase,
      $ReadingSessionTableTable,
      ReadingSessionRow,
      $$ReadingSessionTableTableFilterComposer,
      $$ReadingSessionTableTableOrderingComposer,
      $$ReadingSessionTableTableAnnotationComposer,
      $$ReadingSessionTableTableCreateCompanionBuilder,
      $$ReadingSessionTableTableUpdateCompanionBuilder,
      (
        ReadingSessionRow,
        BaseReferences<
          _$ReadingPlanDatabase,
          $ReadingSessionTableTable,
          ReadingSessionRow
        >,
      ),
      ReadingSessionRow,
      PrefetchHooks Function()
    >;
typedef $$SessionLogTableTableCreateCompanionBuilder =
    SessionLogTableCompanion Function({
      Value<int> id,
      required int rsSessionId,
      required int bookId,
      required int chapter,
      required int verse,
      required String timestamp,
      required int readingPlanId,
    });
typedef $$SessionLogTableTableUpdateCompanionBuilder =
    SessionLogTableCompanion Function({
      Value<int> id,
      Value<int> rsSessionId,
      Value<int> bookId,
      Value<int> chapter,
      Value<int> verse,
      Value<String> timestamp,
      Value<int> readingPlanId,
    });

class $$SessionLogTableTableFilterComposer
    extends Composer<_$ReadingPlanDatabase, $SessionLogTableTable> {
  $$SessionLogTableTableFilterComposer({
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

  ColumnFilters<int> get rsSessionId => $composableBuilder(
    column: $table.rsSessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bookId => $composableBuilder(
    column: $table.bookId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chapter => $composableBuilder(
    column: $table.chapter,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get verse => $composableBuilder(
    column: $table.verse,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SessionLogTableTableOrderingComposer
    extends Composer<_$ReadingPlanDatabase, $SessionLogTableTable> {
  $$SessionLogTableTableOrderingComposer({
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

  ColumnOrderings<int> get rsSessionId => $composableBuilder(
    column: $table.rsSessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bookId => $composableBuilder(
    column: $table.bookId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chapter => $composableBuilder(
    column: $table.chapter,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get verse => $composableBuilder(
    column: $table.verse,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionLogTableTableAnnotationComposer
    extends Composer<_$ReadingPlanDatabase, $SessionLogTableTable> {
  $$SessionLogTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get rsSessionId => $composableBuilder(
    column: $table.rsSessionId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bookId =>
      $composableBuilder(column: $table.bookId, builder: (column) => column);

  GeneratedColumn<int> get chapter =>
      $composableBuilder(column: $table.chapter, builder: (column) => column);

  GeneratedColumn<int> get verse =>
      $composableBuilder(column: $table.verse, builder: (column) => column);

  GeneratedColumn<String> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => column,
  );
}

class $$SessionLogTableTableTableManager
    extends
        RootTableManager<
          _$ReadingPlanDatabase,
          $SessionLogTableTable,
          SessionLogRow,
          $$SessionLogTableTableFilterComposer,
          $$SessionLogTableTableOrderingComposer,
          $$SessionLogTableTableAnnotationComposer,
          $$SessionLogTableTableCreateCompanionBuilder,
          $$SessionLogTableTableUpdateCompanionBuilder,
          (
            SessionLogRow,
            BaseReferences<
              _$ReadingPlanDatabase,
              $SessionLogTableTable,
              SessionLogRow
            >,
          ),
          SessionLogRow,
          PrefetchHooks Function()
        > {
  $$SessionLogTableTableTableManager(
    _$ReadingPlanDatabase db,
    $SessionLogTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionLogTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionLogTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionLogTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> rsSessionId = const Value.absent(),
                Value<int> bookId = const Value.absent(),
                Value<int> chapter = const Value.absent(),
                Value<int> verse = const Value.absent(),
                Value<String> timestamp = const Value.absent(),
                Value<int> readingPlanId = const Value.absent(),
              }) => SessionLogTableCompanion(
                id: id,
                rsSessionId: rsSessionId,
                bookId: bookId,
                chapter: chapter,
                verse: verse,
                timestamp: timestamp,
                readingPlanId: readingPlanId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int rsSessionId,
                required int bookId,
                required int chapter,
                required int verse,
                required String timestamp,
                required int readingPlanId,
              }) => SessionLogTableCompanion.insert(
                id: id,
                rsSessionId: rsSessionId,
                bookId: bookId,
                chapter: chapter,
                verse: verse,
                timestamp: timestamp,
                readingPlanId: readingPlanId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SessionLogTableTable, SessionLogRow>(table),
                  BaseReferences<
                    _$ReadingPlanDatabase,
                    $SessionLogTableTable,
                    SessionLogRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SessionLogTableTableProcessedTableManager =
    ProcessedTableManager<
      _$ReadingPlanDatabase,
      $SessionLogTableTable,
      SessionLogRow,
      $$SessionLogTableTableFilterComposer,
      $$SessionLogTableTableOrderingComposer,
      $$SessionLogTableTableAnnotationComposer,
      $$SessionLogTableTableCreateCompanionBuilder,
      $$SessionLogTableTableUpdateCompanionBuilder,
      (
        SessionLogRow,
        BaseReferences<
          _$ReadingPlanDatabase,
          $SessionLogTableTable,
          SessionLogRow
        >,
      ),
      SessionLogRow,
      PrefetchHooks Function()
    >;
typedef $$VerseStateTableTableCreateCompanionBuilder =
    VerseStateTableCompanion Function({
      required int readingPlanId,
      required int bookId,
      required int chapter,
      required int verse,
      Value<int> readCount,
      Value<String?> lastRead,
      Value<int> rowid,
    });
typedef $$VerseStateTableTableUpdateCompanionBuilder =
    VerseStateTableCompanion Function({
      Value<int> readingPlanId,
      Value<int> bookId,
      Value<int> chapter,
      Value<int> verse,
      Value<int> readCount,
      Value<String?> lastRead,
      Value<int> rowid,
    });

class $$VerseStateTableTableFilterComposer
    extends Composer<_$ReadingPlanDatabase, $VerseStateTableTable> {
  $$VerseStateTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bookId => $composableBuilder(
    column: $table.bookId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get chapter => $composableBuilder(
    column: $table.chapter,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get verse => $composableBuilder(
    column: $table.verse,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readCount => $composableBuilder(
    column: $table.readCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastRead => $composableBuilder(
    column: $table.lastRead,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VerseStateTableTableOrderingComposer
    extends Composer<_$ReadingPlanDatabase, $VerseStateTableTable> {
  $$VerseStateTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bookId => $composableBuilder(
    column: $table.bookId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get chapter => $composableBuilder(
    column: $table.chapter,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get verse => $composableBuilder(
    column: $table.verse,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readCount => $composableBuilder(
    column: $table.readCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastRead => $composableBuilder(
    column: $table.lastRead,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VerseStateTableTableAnnotationComposer
    extends Composer<_$ReadingPlanDatabase, $VerseStateTableTable> {
  $$VerseStateTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bookId =>
      $composableBuilder(column: $table.bookId, builder: (column) => column);

  GeneratedColumn<int> get chapter =>
      $composableBuilder(column: $table.chapter, builder: (column) => column);

  GeneratedColumn<int> get verse =>
      $composableBuilder(column: $table.verse, builder: (column) => column);

  GeneratedColumn<int> get readCount =>
      $composableBuilder(column: $table.readCount, builder: (column) => column);

  GeneratedColumn<String> get lastRead =>
      $composableBuilder(column: $table.lastRead, builder: (column) => column);
}

class $$VerseStateTableTableTableManager
    extends
        RootTableManager<
          _$ReadingPlanDatabase,
          $VerseStateTableTable,
          VerseStateRow,
          $$VerseStateTableTableFilterComposer,
          $$VerseStateTableTableOrderingComposer,
          $$VerseStateTableTableAnnotationComposer,
          $$VerseStateTableTableCreateCompanionBuilder,
          $$VerseStateTableTableUpdateCompanionBuilder,
          (
            VerseStateRow,
            BaseReferences<
              _$ReadingPlanDatabase,
              $VerseStateTableTable,
              VerseStateRow
            >,
          ),
          VerseStateRow,
          PrefetchHooks Function()
        > {
  $$VerseStateTableTableTableManager(
    _$ReadingPlanDatabase db,
    $VerseStateTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VerseStateTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VerseStateTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VerseStateTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> readingPlanId = const Value.absent(),
                Value<int> bookId = const Value.absent(),
                Value<int> chapter = const Value.absent(),
                Value<int> verse = const Value.absent(),
                Value<int> readCount = const Value.absent(),
                Value<String?> lastRead = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VerseStateTableCompanion(
                readingPlanId: readingPlanId,
                bookId: bookId,
                chapter: chapter,
                verse: verse,
                readCount: readCount,
                lastRead: lastRead,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int readingPlanId,
                required int bookId,
                required int chapter,
                required int verse,
                Value<int> readCount = const Value.absent(),
                Value<String?> lastRead = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VerseStateTableCompanion.insert(
                readingPlanId: readingPlanId,
                bookId: bookId,
                chapter: chapter,
                verse: verse,
                readCount: readCount,
                lastRead: lastRead,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$VerseStateTableTable, VerseStateRow>(table),
                  BaseReferences<
                    _$ReadingPlanDatabase,
                    $VerseStateTableTable,
                    VerseStateRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VerseStateTableTableProcessedTableManager =
    ProcessedTableManager<
      _$ReadingPlanDatabase,
      $VerseStateTableTable,
      VerseStateRow,
      $$VerseStateTableTableFilterComposer,
      $$VerseStateTableTableOrderingComposer,
      $$VerseStateTableTableAnnotationComposer,
      $$VerseStateTableTableCreateCompanionBuilder,
      $$VerseStateTableTableUpdateCompanionBuilder,
      (
        VerseStateRow,
        BaseReferences<
          _$ReadingPlanDatabase,
          $VerseStateTableTable,
          VerseStateRow
        >,
      ),
      VerseStateRow,
      PrefetchHooks Function()
    >;
typedef $$DaySummaryTableTableCreateCompanionBuilder =
    DaySummaryTableCompanion Function({
      required int readingPlanId,
      required String rsDate,
      required int rsSeconds,
      required int rsVerses,
      Value<String?> goalType,
      Value<int?> goalValue,
      Value<int> goalReached,
      Value<int> rowid,
    });
typedef $$DaySummaryTableTableUpdateCompanionBuilder =
    DaySummaryTableCompanion Function({
      Value<int> readingPlanId,
      Value<String> rsDate,
      Value<int> rsSeconds,
      Value<int> rsVerses,
      Value<String?> goalType,
      Value<int?> goalValue,
      Value<int> goalReached,
      Value<int> rowid,
    });

class $$DaySummaryTableTableFilterComposer
    extends Composer<_$ReadingPlanDatabase, $DaySummaryTableTable> {
  $$DaySummaryTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rsDate => $composableBuilder(
    column: $table.rsDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rsSeconds => $composableBuilder(
    column: $table.rsSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get rsVerses => $composableBuilder(
    column: $table.rsVerses,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get goalType => $composableBuilder(
    column: $table.goalType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get goalValue => $composableBuilder(
    column: $table.goalValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get goalReached => $composableBuilder(
    column: $table.goalReached,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DaySummaryTableTableOrderingComposer
    extends Composer<_$ReadingPlanDatabase, $DaySummaryTableTable> {
  $$DaySummaryTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rsDate => $composableBuilder(
    column: $table.rsDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rsSeconds => $composableBuilder(
    column: $table.rsSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get rsVerses => $composableBuilder(
    column: $table.rsVerses,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get goalType => $composableBuilder(
    column: $table.goalType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get goalValue => $composableBuilder(
    column: $table.goalValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get goalReached => $composableBuilder(
    column: $table.goalReached,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DaySummaryTableTableAnnotationComposer
    extends Composer<_$ReadingPlanDatabase, $DaySummaryTableTable> {
  $$DaySummaryTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get readingPlanId => $composableBuilder(
    column: $table.readingPlanId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rsDate =>
      $composableBuilder(column: $table.rsDate, builder: (column) => column);

  GeneratedColumn<int> get rsSeconds =>
      $composableBuilder(column: $table.rsSeconds, builder: (column) => column);

  GeneratedColumn<int> get rsVerses =>
      $composableBuilder(column: $table.rsVerses, builder: (column) => column);

  GeneratedColumn<String> get goalType =>
      $composableBuilder(column: $table.goalType, builder: (column) => column);

  GeneratedColumn<int> get goalValue =>
      $composableBuilder(column: $table.goalValue, builder: (column) => column);

  GeneratedColumn<int> get goalReached => $composableBuilder(
    column: $table.goalReached,
    builder: (column) => column,
  );
}

class $$DaySummaryTableTableTableManager
    extends
        RootTableManager<
          _$ReadingPlanDatabase,
          $DaySummaryTableTable,
          DaySummaryRow,
          $$DaySummaryTableTableFilterComposer,
          $$DaySummaryTableTableOrderingComposer,
          $$DaySummaryTableTableAnnotationComposer,
          $$DaySummaryTableTableCreateCompanionBuilder,
          $$DaySummaryTableTableUpdateCompanionBuilder,
          (
            DaySummaryRow,
            BaseReferences<
              _$ReadingPlanDatabase,
              $DaySummaryTableTable,
              DaySummaryRow
            >,
          ),
          DaySummaryRow,
          PrefetchHooks Function()
        > {
  $$DaySummaryTableTableTableManager(
    _$ReadingPlanDatabase db,
    $DaySummaryTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DaySummaryTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DaySummaryTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DaySummaryTableTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> readingPlanId = const Value.absent(),
                Value<String> rsDate = const Value.absent(),
                Value<int> rsSeconds = const Value.absent(),
                Value<int> rsVerses = const Value.absent(),
                Value<String?> goalType = const Value.absent(),
                Value<int?> goalValue = const Value.absent(),
                Value<int> goalReached = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DaySummaryTableCompanion(
                readingPlanId: readingPlanId,
                rsDate: rsDate,
                rsSeconds: rsSeconds,
                rsVerses: rsVerses,
                goalType: goalType,
                goalValue: goalValue,
                goalReached: goalReached,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int readingPlanId,
                required String rsDate,
                required int rsSeconds,
                required int rsVerses,
                Value<String?> goalType = const Value.absent(),
                Value<int?> goalValue = const Value.absent(),
                Value<int> goalReached = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DaySummaryTableCompanion.insert(
                readingPlanId: readingPlanId,
                rsDate: rsDate,
                rsSeconds: rsSeconds,
                rsVerses: rsVerses,
                goalType: goalType,
                goalValue: goalValue,
                goalReached: goalReached,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DaySummaryTableTable, DaySummaryRow>(table),
                  BaseReferences<
                    _$ReadingPlanDatabase,
                    $DaySummaryTableTable,
                    DaySummaryRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DaySummaryTableTableProcessedTableManager =
    ProcessedTableManager<
      _$ReadingPlanDatabase,
      $DaySummaryTableTable,
      DaySummaryRow,
      $$DaySummaryTableTableFilterComposer,
      $$DaySummaryTableTableOrderingComposer,
      $$DaySummaryTableTableAnnotationComposer,
      $$DaySummaryTableTableCreateCompanionBuilder,
      $$DaySummaryTableTableUpdateCompanionBuilder,
      (
        DaySummaryRow,
        BaseReferences<
          _$ReadingPlanDatabase,
          $DaySummaryTableTable,
          DaySummaryRow
        >,
      ),
      DaySummaryRow,
      PrefetchHooks Function()
    >;

class $ReadingPlanDatabaseManager {
  final _$ReadingPlanDatabase _db;
  $ReadingPlanDatabaseManager(this._db);
  $$ReadingPlanTableTableTableManager get readingPlanTable =>
      $$ReadingPlanTableTableTableManager(_db, _db.readingPlanTable);
  $$ReadingPlanBookTableTableTableManager get readingPlanBookTable =>
      $$ReadingPlanBookTableTableTableManager(_db, _db.readingPlanBookTable);
  $$ReadingSessionTableTableTableManager get readingSessionTable =>
      $$ReadingSessionTableTableTableManager(_db, _db.readingSessionTable);
  $$SessionLogTableTableTableManager get sessionLogTable =>
      $$SessionLogTableTableTableManager(_db, _db.sessionLogTable);
  $$VerseStateTableTableTableManager get verseStateTable =>
      $$VerseStateTableTableTableManager(_db, _db.verseStateTable);
  $$DaySummaryTableTableTableManager get daySummaryTable =>
      $$DaySummaryTableTableTableManager(_db, _db.daySummaryTable);
}
