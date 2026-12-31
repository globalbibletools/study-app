// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'lexicon_database.dart';

// ignore_for_file: type=lint
class $LexiconStrongsTableTable extends LexiconStrongsTable
    with TableInfo<$LexiconStrongsTableTable, LexiconStrongsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LexiconStrongsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _strongsCodeMeta = const VerificationMeta(
    'strongsCode',
  );
  @override
  late final GeneratedColumn<String> strongsCode = GeneratedColumn<String>(
    'strongs_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lemmaIdMeta = const VerificationMeta(
    'lemmaId',
  );
  @override
  late final GeneratedColumn<int> lemmaId = GeneratedColumn<int>(
    'lemma_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [strongsCode, lemmaId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'strongs';
  @override
  VerificationContext validateIntegrity(
    Insertable<LexiconStrongsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('strongs_code')) {
      context.handle(
        _strongsCodeMeta,
        strongsCode.isAcceptableOrUnknown(
          data['strongs_code']!,
          _strongsCodeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_strongsCodeMeta);
    }
    if (data.containsKey('lemma_id')) {
      context.handle(
        _lemmaIdMeta,
        lemmaId.isAcceptableOrUnknown(data['lemma_id']!, _lemmaIdMeta),
      );
    } else if (isInserting) {
      context.missing(_lemmaIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {strongsCode, lemmaId};
  @override
  LexiconStrongsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LexiconStrongsRow(
      strongsCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}strongs_code'],
      )!,
      lemmaId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lemma_id'],
      )!,
    );
  }

  @override
  $LexiconStrongsTableTable createAlias(String alias) {
    return $LexiconStrongsTableTable(attachedDatabase, alias);
  }
}

class LexiconStrongsRow extends DataClass
    implements Insertable<LexiconStrongsRow> {
  final String strongsCode;
  final int lemmaId;
  const LexiconStrongsRow({required this.strongsCode, required this.lemmaId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['strongs_code'] = Variable<String>(strongsCode);
    map['lemma_id'] = Variable<int>(lemmaId);
    return map;
  }

  LexiconStrongsTableCompanion toCompanion(bool nullToAbsent) {
    return LexiconStrongsTableCompanion(
      strongsCode: Value(strongsCode),
      lemmaId: Value(lemmaId),
    );
  }

  factory LexiconStrongsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LexiconStrongsRow(
      strongsCode: serializer.fromJson<String>(json['strongsCode']),
      lemmaId: serializer.fromJson<int>(json['lemmaId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'strongsCode': serializer.toJson<String>(strongsCode),
      'lemmaId': serializer.toJson<int>(lemmaId),
    };
  }

  LexiconStrongsRow copyWith({String? strongsCode, int? lemmaId}) =>
      LexiconStrongsRow(
        strongsCode: strongsCode ?? this.strongsCode,
        lemmaId: lemmaId ?? this.lemmaId,
      );
  LexiconStrongsRow copyWithCompanion(LexiconStrongsTableCompanion data) {
    return LexiconStrongsRow(
      strongsCode: data.strongsCode.present
          ? data.strongsCode.value
          : this.strongsCode,
      lemmaId: data.lemmaId.present ? data.lemmaId.value : this.lemmaId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LexiconStrongsRow(')
          ..write('strongsCode: $strongsCode, ')
          ..write('lemmaId: $lemmaId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(strongsCode, lemmaId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LexiconStrongsRow &&
          other.strongsCode == this.strongsCode &&
          other.lemmaId == this.lemmaId);
}

class LexiconStrongsTableCompanion extends UpdateCompanion<LexiconStrongsRow> {
  final Value<String> strongsCode;
  final Value<int> lemmaId;
  final Value<int> rowid;
  const LexiconStrongsTableCompanion({
    this.strongsCode = const Value.absent(),
    this.lemmaId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LexiconStrongsTableCompanion.insert({
    required String strongsCode,
    required int lemmaId,
    this.rowid = const Value.absent(),
  }) : strongsCode = Value(strongsCode),
       lemmaId = Value(lemmaId);
  static Insertable<LexiconStrongsRow> custom({
    Expression<String>? strongsCode,
    Expression<int>? lemmaId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (strongsCode != null) 'strongs_code': strongsCode,
      if (lemmaId != null) 'lemma_id': lemmaId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LexiconStrongsTableCompanion copyWith({
    Value<String>? strongsCode,
    Value<int>? lemmaId,
    Value<int>? rowid,
  }) {
    return LexiconStrongsTableCompanion(
      strongsCode: strongsCode ?? this.strongsCode,
      lemmaId: lemmaId ?? this.lemmaId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (strongsCode.present) {
      map['strongs_code'] = Variable<String>(strongsCode.value);
    }
    if (lemmaId.present) {
      map['lemma_id'] = Variable<int>(lemmaId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LexiconStrongsTableCompanion(')
          ..write('strongsCode: $strongsCode, ')
          ..write('lemmaId: $lemmaId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LexiconGrammarTableTable extends LexiconGrammarTable
    with TableInfo<$LexiconGrammarTableTable, LexiconGrammarRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LexiconGrammarTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    '_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _grammarTextMeta = const VerificationMeta(
    'grammarText',
  );
  @override
  late final GeneratedColumn<String> grammarText = GeneratedColumn<String>(
    'text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  @override
  List<GeneratedColumn> get $columns => [id, grammarText];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'grammar';
  @override
  VerificationContext validateIntegrity(
    Insertable<LexiconGrammarRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('_id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['_id']!, _idMeta));
    }
    if (data.containsKey('text')) {
      context.handle(
        _grammarTextMeta,
        grammarText.isAcceptableOrUnknown(data['text']!, _grammarTextMeta),
      );
    } else if (isInserting) {
      context.missing(_grammarTextMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LexiconGrammarRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LexiconGrammarRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}_id'],
      )!,
      grammarText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text'],
      )!,
    );
  }

  @override
  $LexiconGrammarTableTable createAlias(String alias) {
    return $LexiconGrammarTableTable(attachedDatabase, alias);
  }
}

class LexiconGrammarRow extends DataClass
    implements Insertable<LexiconGrammarRow> {
  final int id;
  final String grammarText;
  const LexiconGrammarRow({required this.id, required this.grammarText});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['_id'] = Variable<int>(id);
    map['text'] = Variable<String>(grammarText);
    return map;
  }

  LexiconGrammarTableCompanion toCompanion(bool nullToAbsent) {
    return LexiconGrammarTableCompanion(
      id: Value(id),
      grammarText: Value(grammarText),
    );
  }

  factory LexiconGrammarRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LexiconGrammarRow(
      id: serializer.fromJson<int>(json['id']),
      grammarText: serializer.fromJson<String>(json['grammarText']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'grammarText': serializer.toJson<String>(grammarText),
    };
  }

  LexiconGrammarRow copyWith({int? id, String? grammarText}) =>
      LexiconGrammarRow(
        id: id ?? this.id,
        grammarText: grammarText ?? this.grammarText,
      );
  LexiconGrammarRow copyWithCompanion(LexiconGrammarTableCompanion data) {
    return LexiconGrammarRow(
      id: data.id.present ? data.id.value : this.id,
      grammarText: data.grammarText.present
          ? data.grammarText.value
          : this.grammarText,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LexiconGrammarRow(')
          ..write('id: $id, ')
          ..write('grammarText: $grammarText')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, grammarText);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LexiconGrammarRow &&
          other.id == this.id &&
          other.grammarText == this.grammarText);
}

class LexiconGrammarTableCompanion extends UpdateCompanion<LexiconGrammarRow> {
  final Value<int> id;
  final Value<String> grammarText;
  const LexiconGrammarTableCompanion({
    this.id = const Value.absent(),
    this.grammarText = const Value.absent(),
  });
  LexiconGrammarTableCompanion.insert({
    this.id = const Value.absent(),
    required String grammarText,
  }) : grammarText = Value(grammarText);
  static Insertable<LexiconGrammarRow> custom({
    Expression<int>? id,
    Expression<String>? grammarText,
  }) {
    return RawValuesInsertable({
      if (id != null) '_id': id,
      if (grammarText != null) 'text': grammarText,
    });
  }

  LexiconGrammarTableCompanion copyWith({
    Value<int>? id,
    Value<String>? grammarText,
  }) {
    return LexiconGrammarTableCompanion(
      id: id ?? this.id,
      grammarText: grammarText ?? this.grammarText,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['_id'] = Variable<int>(id.value);
    }
    if (grammarText.present) {
      map['text'] = Variable<String>(grammarText.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LexiconGrammarTableCompanion(')
          ..write('id: $id, ')
          ..write('grammarText: $grammarText')
          ..write(')'))
        .toString();
  }
}

class $LexiconMeaningsTableTable extends LexiconMeaningsTable
    with TableInfo<$LexiconMeaningsTableTable, LexiconMeaningRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LexiconMeaningsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _lexIdMeta = const VerificationMeta('lexId');
  @override
  late final GeneratedColumn<int> lexId = GeneratedColumn<int>(
    'lex_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _grammarIdMeta = const VerificationMeta(
    'grammarId',
  );
  @override
  late final GeneratedColumn<int> grammarId = GeneratedColumn<int>(
    'grammar_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES grammar (_id)',
    ),
  );
  static const VerificationMeta _lemmaMeta = const VerificationMeta('lemma');
  @override
  late final GeneratedColumn<String> lemma = GeneratedColumn<String>(
    'Lemma',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _definitionShortMeta = const VerificationMeta(
    'definitionShort',
  );
  @override
  late final GeneratedColumn<String> definitionShort = GeneratedColumn<String>(
    'definition_short',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _commentsMeta = const VerificationMeta(
    'comments',
  );
  @override
  late final GeneratedColumn<String> comments = GeneratedColumn<String>(
    'comments',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _glossesMeta = const VerificationMeta(
    'glosses',
  );
  @override
  late final GeneratedColumn<String> glosses = GeneratedColumn<String>(
    'glosses',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    lexId,
    grammarId,
    lemma,
    definitionShort,
    comments,
    glosses,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'meanings';
  @override
  VerificationContext validateIntegrity(
    Insertable<LexiconMeaningRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('lex_id')) {
      context.handle(
        _lexIdMeta,
        lexId.isAcceptableOrUnknown(data['lex_id']!, _lexIdMeta),
      );
    }
    if (data.containsKey('grammar_id')) {
      context.handle(
        _grammarIdMeta,
        grammarId.isAcceptableOrUnknown(data['grammar_id']!, _grammarIdMeta),
      );
    }
    if (data.containsKey('Lemma')) {
      context.handle(
        _lemmaMeta,
        lemma.isAcceptableOrUnknown(data['Lemma']!, _lemmaMeta),
      );
    } else if (isInserting) {
      context.missing(_lemmaMeta);
    }
    if (data.containsKey('definition_short')) {
      context.handle(
        _definitionShortMeta,
        definitionShort.isAcceptableOrUnknown(
          data['definition_short']!,
          _definitionShortMeta,
        ),
      );
    }
    if (data.containsKey('comments')) {
      context.handle(
        _commentsMeta,
        comments.isAcceptableOrUnknown(data['comments']!, _commentsMeta),
      );
    }
    if (data.containsKey('glosses')) {
      context.handle(
        _glossesMeta,
        glosses.isAcceptableOrUnknown(data['glosses']!, _glossesMeta),
      );
    } else if (isInserting) {
      context.missing(_glossesMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {lexId};
  @override
  LexiconMeaningRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LexiconMeaningRow(
      lexId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lex_id'],
      )!,
      grammarId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}grammar_id'],
      ),
      lemma: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}Lemma'],
      )!,
      definitionShort: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}definition_short'],
      ),
      comments: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}comments'],
      ),
      glosses: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}glosses'],
      )!,
    );
  }

  @override
  $LexiconMeaningsTableTable createAlias(String alias) {
    return $LexiconMeaningsTableTable(attachedDatabase, alias);
  }
}

class LexiconMeaningRow extends DataClass
    implements Insertable<LexiconMeaningRow> {
  final int lexId;
  final int? grammarId;
  final String lemma;
  final String? definitionShort;
  final String? comments;
  final String glosses;
  const LexiconMeaningRow({
    required this.lexId,
    this.grammarId,
    required this.lemma,
    this.definitionShort,
    this.comments,
    required this.glosses,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['lex_id'] = Variable<int>(lexId);
    if (!nullToAbsent || grammarId != null) {
      map['grammar_id'] = Variable<int>(grammarId);
    }
    map['Lemma'] = Variable<String>(lemma);
    if (!nullToAbsent || definitionShort != null) {
      map['definition_short'] = Variable<String>(definitionShort);
    }
    if (!nullToAbsent || comments != null) {
      map['comments'] = Variable<String>(comments);
    }
    map['glosses'] = Variable<String>(glosses);
    return map;
  }

  LexiconMeaningsTableCompanion toCompanion(bool nullToAbsent) {
    return LexiconMeaningsTableCompanion(
      lexId: Value(lexId),
      grammarId: grammarId == null && nullToAbsent
          ? const Value.absent()
          : Value(grammarId),
      lemma: Value(lemma),
      definitionShort: definitionShort == null && nullToAbsent
          ? const Value.absent()
          : Value(definitionShort),
      comments: comments == null && nullToAbsent
          ? const Value.absent()
          : Value(comments),
      glosses: Value(glosses),
    );
  }

  factory LexiconMeaningRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LexiconMeaningRow(
      lexId: serializer.fromJson<int>(json['lexId']),
      grammarId: serializer.fromJson<int?>(json['grammarId']),
      lemma: serializer.fromJson<String>(json['lemma']),
      definitionShort: serializer.fromJson<String?>(json['definitionShort']),
      comments: serializer.fromJson<String?>(json['comments']),
      glosses: serializer.fromJson<String>(json['glosses']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'lexId': serializer.toJson<int>(lexId),
      'grammarId': serializer.toJson<int?>(grammarId),
      'lemma': serializer.toJson<String>(lemma),
      'definitionShort': serializer.toJson<String?>(definitionShort),
      'comments': serializer.toJson<String?>(comments),
      'glosses': serializer.toJson<String>(glosses),
    };
  }

  LexiconMeaningRow copyWith({
    int? lexId,
    Value<int?> grammarId = const Value.absent(),
    String? lemma,
    Value<String?> definitionShort = const Value.absent(),
    Value<String?> comments = const Value.absent(),
    String? glosses,
  }) => LexiconMeaningRow(
    lexId: lexId ?? this.lexId,
    grammarId: grammarId.present ? grammarId.value : this.grammarId,
    lemma: lemma ?? this.lemma,
    definitionShort: definitionShort.present
        ? definitionShort.value
        : this.definitionShort,
    comments: comments.present ? comments.value : this.comments,
    glosses: glosses ?? this.glosses,
  );
  LexiconMeaningRow copyWithCompanion(LexiconMeaningsTableCompanion data) {
    return LexiconMeaningRow(
      lexId: data.lexId.present ? data.lexId.value : this.lexId,
      grammarId: data.grammarId.present ? data.grammarId.value : this.grammarId,
      lemma: data.lemma.present ? data.lemma.value : this.lemma,
      definitionShort: data.definitionShort.present
          ? data.definitionShort.value
          : this.definitionShort,
      comments: data.comments.present ? data.comments.value : this.comments,
      glosses: data.glosses.present ? data.glosses.value : this.glosses,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LexiconMeaningRow(')
          ..write('lexId: $lexId, ')
          ..write('grammarId: $grammarId, ')
          ..write('lemma: $lemma, ')
          ..write('definitionShort: $definitionShort, ')
          ..write('comments: $comments, ')
          ..write('glosses: $glosses')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(lexId, grammarId, lemma, definitionShort, comments, glosses);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LexiconMeaningRow &&
          other.lexId == this.lexId &&
          other.grammarId == this.grammarId &&
          other.lemma == this.lemma &&
          other.definitionShort == this.definitionShort &&
          other.comments == this.comments &&
          other.glosses == this.glosses);
}

class LexiconMeaningsTableCompanion extends UpdateCompanion<LexiconMeaningRow> {
  final Value<int> lexId;
  final Value<int?> grammarId;
  final Value<String> lemma;
  final Value<String?> definitionShort;
  final Value<String?> comments;
  final Value<String> glosses;
  const LexiconMeaningsTableCompanion({
    this.lexId = const Value.absent(),
    this.grammarId = const Value.absent(),
    this.lemma = const Value.absent(),
    this.definitionShort = const Value.absent(),
    this.comments = const Value.absent(),
    this.glosses = const Value.absent(),
  });
  LexiconMeaningsTableCompanion.insert({
    this.lexId = const Value.absent(),
    this.grammarId = const Value.absent(),
    required String lemma,
    this.definitionShort = const Value.absent(),
    this.comments = const Value.absent(),
    required String glosses,
  }) : lemma = Value(lemma),
       glosses = Value(glosses);
  static Insertable<LexiconMeaningRow> custom({
    Expression<int>? lexId,
    Expression<int>? grammarId,
    Expression<String>? lemma,
    Expression<String>? definitionShort,
    Expression<String>? comments,
    Expression<String>? glosses,
  }) {
    return RawValuesInsertable({
      if (lexId != null) 'lex_id': lexId,
      if (grammarId != null) 'grammar_id': grammarId,
      if (lemma != null) 'Lemma': lemma,
      if (definitionShort != null) 'definition_short': definitionShort,
      if (comments != null) 'comments': comments,
      if (glosses != null) 'glosses': glosses,
    });
  }

  LexiconMeaningsTableCompanion copyWith({
    Value<int>? lexId,
    Value<int?>? grammarId,
    Value<String>? lemma,
    Value<String?>? definitionShort,
    Value<String?>? comments,
    Value<String>? glosses,
  }) {
    return LexiconMeaningsTableCompanion(
      lexId: lexId ?? this.lexId,
      grammarId: grammarId ?? this.grammarId,
      lemma: lemma ?? this.lemma,
      definitionShort: definitionShort ?? this.definitionShort,
      comments: comments ?? this.comments,
      glosses: glosses ?? this.glosses,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (lexId.present) {
      map['lex_id'] = Variable<int>(lexId.value);
    }
    if (grammarId.present) {
      map['grammar_id'] = Variable<int>(grammarId.value);
    }
    if (lemma.present) {
      map['Lemma'] = Variable<String>(lemma.value);
    }
    if (definitionShort.present) {
      map['definition_short'] = Variable<String>(definitionShort.value);
    }
    if (comments.present) {
      map['comments'] = Variable<String>(comments.value);
    }
    if (glosses.present) {
      map['glosses'] = Variable<String>(glosses.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LexiconMeaningsTableCompanion(')
          ..write('lexId: $lexId, ')
          ..write('grammarId: $grammarId, ')
          ..write('lemma: $lemma, ')
          ..write('definitionShort: $definitionShort, ')
          ..write('comments: $comments, ')
          ..write('glosses: $glosses')
          ..write(')'))
        .toString();
  }
}

abstract class _$LexiconDatabase extends GeneratedDatabase {
  _$LexiconDatabase(QueryExecutor e) : super(e);
  $LexiconDatabaseManager get managers => $LexiconDatabaseManager(this);
  late final $LexiconStrongsTableTable lexiconStrongsTable =
      $LexiconStrongsTableTable(this);
  late final $LexiconGrammarTableTable lexiconGrammarTable =
      $LexiconGrammarTableTable(this);
  late final $LexiconMeaningsTableTable lexiconMeaningsTable =
      $LexiconMeaningsTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    lexiconStrongsTable,
    lexiconGrammarTable,
    lexiconMeaningsTable,
  ];
}

typedef $$LexiconStrongsTableTableCreateCompanionBuilder =
    LexiconStrongsTableCompanion Function({
      required String strongsCode,
      required int lemmaId,
      Value<int> rowid,
    });
typedef $$LexiconStrongsTableTableUpdateCompanionBuilder =
    LexiconStrongsTableCompanion Function({
      Value<String> strongsCode,
      Value<int> lemmaId,
      Value<int> rowid,
    });

class $$LexiconStrongsTableTableFilterComposer
    extends Composer<_$LexiconDatabase, $LexiconStrongsTableTable> {
  $$LexiconStrongsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get strongsCode => $composableBuilder(
    column: $table.strongsCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lemmaId => $composableBuilder(
    column: $table.lemmaId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LexiconStrongsTableTableOrderingComposer
    extends Composer<_$LexiconDatabase, $LexiconStrongsTableTable> {
  $$LexiconStrongsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get strongsCode => $composableBuilder(
    column: $table.strongsCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lemmaId => $composableBuilder(
    column: $table.lemmaId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LexiconStrongsTableTableAnnotationComposer
    extends Composer<_$LexiconDatabase, $LexiconStrongsTableTable> {
  $$LexiconStrongsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get strongsCode => $composableBuilder(
    column: $table.strongsCode,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lemmaId =>
      $composableBuilder(column: $table.lemmaId, builder: (column) => column);
}

class $$LexiconStrongsTableTableTableManager
    extends
        RootTableManager<
          _$LexiconDatabase,
          $LexiconStrongsTableTable,
          LexiconStrongsRow,
          $$LexiconStrongsTableTableFilterComposer,
          $$LexiconStrongsTableTableOrderingComposer,
          $$LexiconStrongsTableTableAnnotationComposer,
          $$LexiconStrongsTableTableCreateCompanionBuilder,
          $$LexiconStrongsTableTableUpdateCompanionBuilder,
          (
            LexiconStrongsRow,
            BaseReferences<
              _$LexiconDatabase,
              $LexiconStrongsTableTable,
              LexiconStrongsRow
            >,
          ),
          LexiconStrongsRow,
          PrefetchHooks Function()
        > {
  $$LexiconStrongsTableTableTableManager(
    _$LexiconDatabase db,
    $LexiconStrongsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LexiconStrongsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LexiconStrongsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LexiconStrongsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> strongsCode = const Value.absent(),
                Value<int> lemmaId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LexiconStrongsTableCompanion(
                strongsCode: strongsCode,
                lemmaId: lemmaId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String strongsCode,
                required int lemmaId,
                Value<int> rowid = const Value.absent(),
              }) => LexiconStrongsTableCompanion.insert(
                strongsCode: strongsCode,
                lemmaId: lemmaId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LexiconStrongsTableTable, LexiconStrongsRow>(
                    table,
                  ),
                  BaseReferences<
                    _$LexiconDatabase,
                    $LexiconStrongsTableTable,
                    LexiconStrongsRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LexiconStrongsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$LexiconDatabase,
      $LexiconStrongsTableTable,
      LexiconStrongsRow,
      $$LexiconStrongsTableTableFilterComposer,
      $$LexiconStrongsTableTableOrderingComposer,
      $$LexiconStrongsTableTableAnnotationComposer,
      $$LexiconStrongsTableTableCreateCompanionBuilder,
      $$LexiconStrongsTableTableUpdateCompanionBuilder,
      (
        LexiconStrongsRow,
        BaseReferences<
          _$LexiconDatabase,
          $LexiconStrongsTableTable,
          LexiconStrongsRow
        >,
      ),
      LexiconStrongsRow,
      PrefetchHooks Function()
    >;
typedef $$LexiconGrammarTableTableCreateCompanionBuilder =
    LexiconGrammarTableCompanion Function({
      Value<int> id,
      required String grammarText,
    });
typedef $$LexiconGrammarTableTableUpdateCompanionBuilder =
    LexiconGrammarTableCompanion Function({
      Value<int> id,
      Value<String> grammarText,
    });

final class $$LexiconGrammarTableTableReferences
    extends
        BaseReferences<
          _$LexiconDatabase,
          $LexiconGrammarTableTable,
          LexiconGrammarRow
        > {
  $$LexiconGrammarTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<
    $LexiconMeaningsTableTable,
    List<LexiconMeaningRow>
  >
  _lexiconMeaningsTableRefsTable(_$LexiconDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.lexiconMeaningsTable,
        aliasName: 'grammar___id__meanings__grammar_id',
      );

  $$LexiconMeaningsTableTableProcessedTableManager
  get lexiconMeaningsTableRefs {
    final manager = $$LexiconMeaningsTableTableTableManager(
      $_db,
      $_db.lexiconMeaningsTable,
    ).filter((f) => f.grammarId.id.sqlEquals($_itemColumn<int>('_id')!));

    final cache = $_typedResult.readTableOrNull(
      _lexiconMeaningsTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$LexiconGrammarTableTableFilterComposer
    extends Composer<_$LexiconDatabase, $LexiconGrammarTableTable> {
  $$LexiconGrammarTableTableFilterComposer({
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

  ColumnFilters<String> get grammarText => $composableBuilder(
    column: $table.grammarText,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> lexiconMeaningsTableRefs(
    Expression<bool> Function($$LexiconMeaningsTableTableFilterComposer f) f,
  ) {
    final $$LexiconMeaningsTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.lexiconMeaningsTable,
      getReferencedColumn: (t) => t.grammarId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LexiconMeaningsTableTableFilterComposer(
            $db: $db,
            $table: $db.lexiconMeaningsTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$LexiconGrammarTableTableOrderingComposer
    extends Composer<_$LexiconDatabase, $LexiconGrammarTableTable> {
  $$LexiconGrammarTableTableOrderingComposer({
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

  ColumnOrderings<String> get grammarText => $composableBuilder(
    column: $table.grammarText,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LexiconGrammarTableTableAnnotationComposer
    extends Composer<_$LexiconDatabase, $LexiconGrammarTableTable> {
  $$LexiconGrammarTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get grammarText => $composableBuilder(
    column: $table.grammarText,
    builder: (column) => column,
  );

  Expression<T> lexiconMeaningsTableRefs<T extends Object>(
    Expression<T> Function($$LexiconMeaningsTableTableAnnotationComposer a) f,
  ) {
    final $$LexiconMeaningsTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.lexiconMeaningsTable,
          getReferencedColumn: (t) => t.grammarId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LexiconMeaningsTableTableAnnotationComposer(
                $db: $db,
                $table: $db.lexiconMeaningsTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$LexiconGrammarTableTableTableManager
    extends
        RootTableManager<
          _$LexiconDatabase,
          $LexiconGrammarTableTable,
          LexiconGrammarRow,
          $$LexiconGrammarTableTableFilterComposer,
          $$LexiconGrammarTableTableOrderingComposer,
          $$LexiconGrammarTableTableAnnotationComposer,
          $$LexiconGrammarTableTableCreateCompanionBuilder,
          $$LexiconGrammarTableTableUpdateCompanionBuilder,
          (LexiconGrammarRow, $$LexiconGrammarTableTableReferences),
          LexiconGrammarRow,
          PrefetchHooks Function({bool lexiconMeaningsTableRefs})
        > {
  $$LexiconGrammarTableTableTableManager(
    _$LexiconDatabase db,
    $LexiconGrammarTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LexiconGrammarTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LexiconGrammarTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LexiconGrammarTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> grammarText = const Value.absent(),
              }) => LexiconGrammarTableCompanion(
                id: id,
                grammarText: grammarText,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String grammarText,
              }) => LexiconGrammarTableCompanion.insert(
                id: id,
                grammarText: grammarText,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LexiconGrammarTableTable, LexiconGrammarRow>(
                    table,
                  ),
                  $$LexiconGrammarTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({lexiconMeaningsTableRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (lexiconMeaningsTableRefs) db.lexiconMeaningsTable,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (lexiconMeaningsTableRefs)
                    await $_getPrefetchedDataByColumns<
                      LexiconGrammarRow,
                      $LexiconGrammarTableTable,
                      LexiconMeaningRow,
                      $LexiconMeaningsTableTable
                    >(
                      currentTable: table,
                      referencedTable: $$LexiconGrammarTableTableReferences
                          ._lexiconMeaningsTableRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$LexiconGrammarTableTableReferences(
                            db,
                            table,
                            p0,
                          ).lexiconMeaningsTableRefs,
                      currentColumn: '_id',
                      referencedColumn: 'grammar_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$LexiconGrammarTableTableProcessedTableManager =
    ProcessedTableManager<
      _$LexiconDatabase,
      $LexiconGrammarTableTable,
      LexiconGrammarRow,
      $$LexiconGrammarTableTableFilterComposer,
      $$LexiconGrammarTableTableOrderingComposer,
      $$LexiconGrammarTableTableAnnotationComposer,
      $$LexiconGrammarTableTableCreateCompanionBuilder,
      $$LexiconGrammarTableTableUpdateCompanionBuilder,
      (LexiconGrammarRow, $$LexiconGrammarTableTableReferences),
      LexiconGrammarRow,
      PrefetchHooks Function({bool lexiconMeaningsTableRefs})
    >;
typedef $$LexiconMeaningsTableTableCreateCompanionBuilder =
    LexiconMeaningsTableCompanion Function({
      Value<int> lexId,
      Value<int?> grammarId,
      required String lemma,
      Value<String?> definitionShort,
      Value<String?> comments,
      required String glosses,
    });
typedef $$LexiconMeaningsTableTableUpdateCompanionBuilder =
    LexiconMeaningsTableCompanion Function({
      Value<int> lexId,
      Value<int?> grammarId,
      Value<String> lemma,
      Value<String?> definitionShort,
      Value<String?> comments,
      Value<String> glosses,
    });

final class $$LexiconMeaningsTableTableReferences
    extends
        BaseReferences<
          _$LexiconDatabase,
          $LexiconMeaningsTableTable,
          LexiconMeaningRow
        > {
  $$LexiconMeaningsTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $LexiconGrammarTableTable _grammarIdTable(_$LexiconDatabase db) =>
      db.lexiconGrammarTable.createAlias('meanings__grammar_id__grammar___id');

  $$LexiconGrammarTableTableProcessedTableManager? get grammarId {
    final $_column = $_itemColumn<int>('grammar_id');
    if ($_column == null) return null;
    final manager = $$LexiconGrammarTableTableTableManager(
      $_db,
      $_db.lexiconGrammarTable,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_grammarIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LexiconMeaningsTableTableFilterComposer
    extends Composer<_$LexiconDatabase, $LexiconMeaningsTableTable> {
  $$LexiconMeaningsTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get lexId => $composableBuilder(
    column: $table.lexId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lemma => $composableBuilder(
    column: $table.lemma,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get definitionShort => $composableBuilder(
    column: $table.definitionShort,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get comments => $composableBuilder(
    column: $table.comments,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get glosses => $composableBuilder(
    column: $table.glosses,
    builder: (column) => ColumnFilters(column),
  );

  $$LexiconGrammarTableTableFilterComposer get grammarId {
    final $$LexiconGrammarTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.grammarId,
      referencedTable: $db.lexiconGrammarTable,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LexiconGrammarTableTableFilterComposer(
            $db: $db,
            $table: $db.lexiconGrammarTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LexiconMeaningsTableTableOrderingComposer
    extends Composer<_$LexiconDatabase, $LexiconMeaningsTableTable> {
  $$LexiconMeaningsTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get lexId => $composableBuilder(
    column: $table.lexId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lemma => $composableBuilder(
    column: $table.lemma,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get definitionShort => $composableBuilder(
    column: $table.definitionShort,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get comments => $composableBuilder(
    column: $table.comments,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get glosses => $composableBuilder(
    column: $table.glosses,
    builder: (column) => ColumnOrderings(column),
  );

  $$LexiconGrammarTableTableOrderingComposer get grammarId {
    final $$LexiconGrammarTableTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.grammarId,
          referencedTable: $db.lexiconGrammarTable,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LexiconGrammarTableTableOrderingComposer(
                $db: $db,
                $table: $db.lexiconGrammarTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LexiconMeaningsTableTableAnnotationComposer
    extends Composer<_$LexiconDatabase, $LexiconMeaningsTableTable> {
  $$LexiconMeaningsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get lexId =>
      $composableBuilder(column: $table.lexId, builder: (column) => column);

  GeneratedColumn<String> get lemma =>
      $composableBuilder(column: $table.lemma, builder: (column) => column);

  GeneratedColumn<String> get definitionShort => $composableBuilder(
    column: $table.definitionShort,
    builder: (column) => column,
  );

  GeneratedColumn<String> get comments =>
      $composableBuilder(column: $table.comments, builder: (column) => column);

  GeneratedColumn<String> get glosses =>
      $composableBuilder(column: $table.glosses, builder: (column) => column);

  $$LexiconGrammarTableTableAnnotationComposer get grammarId {
    final $$LexiconGrammarTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.grammarId,
          referencedTable: $db.lexiconGrammarTable,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LexiconGrammarTableTableAnnotationComposer(
                $db: $db,
                $table: $db.lexiconGrammarTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$LexiconMeaningsTableTableTableManager
    extends
        RootTableManager<
          _$LexiconDatabase,
          $LexiconMeaningsTableTable,
          LexiconMeaningRow,
          $$LexiconMeaningsTableTableFilterComposer,
          $$LexiconMeaningsTableTableOrderingComposer,
          $$LexiconMeaningsTableTableAnnotationComposer,
          $$LexiconMeaningsTableTableCreateCompanionBuilder,
          $$LexiconMeaningsTableTableUpdateCompanionBuilder,
          (LexiconMeaningRow, $$LexiconMeaningsTableTableReferences),
          LexiconMeaningRow,
          PrefetchHooks Function({bool grammarId})
        > {
  $$LexiconMeaningsTableTableTableManager(
    _$LexiconDatabase db,
    $LexiconMeaningsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LexiconMeaningsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LexiconMeaningsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LexiconMeaningsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> lexId = const Value.absent(),
                Value<int?> grammarId = const Value.absent(),
                Value<String> lemma = const Value.absent(),
                Value<String?> definitionShort = const Value.absent(),
                Value<String?> comments = const Value.absent(),
                Value<String> glosses = const Value.absent(),
              }) => LexiconMeaningsTableCompanion(
                lexId: lexId,
                grammarId: grammarId,
                lemma: lemma,
                definitionShort: definitionShort,
                comments: comments,
                glosses: glosses,
              ),
          createCompanionCallback:
              ({
                Value<int> lexId = const Value.absent(),
                Value<int?> grammarId = const Value.absent(),
                required String lemma,
                Value<String?> definitionShort = const Value.absent(),
                Value<String?> comments = const Value.absent(),
                required String glosses,
              }) => LexiconMeaningsTableCompanion.insert(
                lexId: lexId,
                grammarId: grammarId,
                lemma: lemma,
                definitionShort: definitionShort,
                comments: comments,
                glosses: glosses,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LexiconMeaningsTableTable, LexiconMeaningRow>(
                    table,
                  ),
                  $$LexiconMeaningsTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({grammarId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (grammarId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.grammarId,
                                referencedTable:
                                    $$LexiconMeaningsTableTableReferences
                                        ._grammarIdTable(db),
                                referencedColumn:
                                    $$LexiconMeaningsTableTableReferences
                                        ._grammarIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$LexiconMeaningsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$LexiconDatabase,
      $LexiconMeaningsTableTable,
      LexiconMeaningRow,
      $$LexiconMeaningsTableTableFilterComposer,
      $$LexiconMeaningsTableTableOrderingComposer,
      $$LexiconMeaningsTableTableAnnotationComposer,
      $$LexiconMeaningsTableTableCreateCompanionBuilder,
      $$LexiconMeaningsTableTableUpdateCompanionBuilder,
      (LexiconMeaningRow, $$LexiconMeaningsTableTableReferences),
      LexiconMeaningRow,
      PrefetchHooks Function({bool grammarId})
    >;

class $LexiconDatabaseManager {
  final _$LexiconDatabase _db;
  $LexiconDatabaseManager(this._db);
  $$LexiconStrongsTableTableTableManager get lexiconStrongsTable =>
      $$LexiconStrongsTableTableTableManager(_db, _db.lexiconStrongsTable);
  $$LexiconGrammarTableTableTableManager get lexiconGrammarTable =>
      $$LexiconGrammarTableTableTableManager(_db, _db.lexiconGrammarTable);
  $$LexiconMeaningsTableTableTableManager get lexiconMeaningsTable =>
      $$LexiconMeaningsTableTableTableManager(_db, _db.lexiconMeaningsTable);
}
