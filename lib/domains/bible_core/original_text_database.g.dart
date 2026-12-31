// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'original_text_database.dart';

// ignore_for_file: type=lint
class $OriginalVersesTableTable extends OriginalVersesTable
    with TableInfo<$OriginalVersesTableTable, OriginalVerseRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OriginalVersesTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _verseIdMeta = const VerificationMeta(
    'verseId',
  );
  @override
  late final GeneratedColumn<String> verseId = GeneratedColumn<String>(
    'verse_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookMeta = const VerificationMeta('book');
  @override
  late final GeneratedColumn<int> book = GeneratedColumn<int>(
    'book',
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
  @override
  List<GeneratedColumn> get $columns => [verseId, book, chapter, verse];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'verses';
  @override
  VerificationContext validateIntegrity(
    Insertable<OriginalVerseRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('verse_id')) {
      context.handle(
        _verseIdMeta,
        verseId.isAcceptableOrUnknown(data['verse_id']!, _verseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_verseIdMeta);
    }
    if (data.containsKey('book')) {
      context.handle(
        _bookMeta,
        book.isAcceptableOrUnknown(data['book']!, _bookMeta),
      );
    } else if (isInserting) {
      context.missing(_bookMeta);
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
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {verseId};
  @override
  OriginalVerseRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OriginalVerseRow(
      verseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}verse_id'],
      )!,
      book: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book'],
      )!,
      chapter: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}chapter'],
      )!,
      verse: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}verse'],
      )!,
    );
  }

  @override
  $OriginalVersesTableTable createAlias(String alias) {
    return $OriginalVersesTableTable(attachedDatabase, alias);
  }
}

class OriginalVerseRow extends DataClass
    implements Insertable<OriginalVerseRow> {
  final String verseId;
  final int book;
  final int chapter;
  final int verse;
  const OriginalVerseRow({
    required this.verseId,
    required this.book,
    required this.chapter,
    required this.verse,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['verse_id'] = Variable<String>(verseId);
    map['book'] = Variable<int>(book);
    map['chapter'] = Variable<int>(chapter);
    map['verse'] = Variable<int>(verse);
    return map;
  }

  OriginalVersesTableCompanion toCompanion(bool nullToAbsent) {
    return OriginalVersesTableCompanion(
      verseId: Value(verseId),
      book: Value(book),
      chapter: Value(chapter),
      verse: Value(verse),
    );
  }

  factory OriginalVerseRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OriginalVerseRow(
      verseId: serializer.fromJson<String>(json['verseId']),
      book: serializer.fromJson<int>(json['book']),
      chapter: serializer.fromJson<int>(json['chapter']),
      verse: serializer.fromJson<int>(json['verse']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'verseId': serializer.toJson<String>(verseId),
      'book': serializer.toJson<int>(book),
      'chapter': serializer.toJson<int>(chapter),
      'verse': serializer.toJson<int>(verse),
    };
  }

  OriginalVerseRow copyWith({
    String? verseId,
    int? book,
    int? chapter,
    int? verse,
  }) => OriginalVerseRow(
    verseId: verseId ?? this.verseId,
    book: book ?? this.book,
    chapter: chapter ?? this.chapter,
    verse: verse ?? this.verse,
  );
  OriginalVerseRow copyWithCompanion(OriginalVersesTableCompanion data) {
    return OriginalVerseRow(
      verseId: data.verseId.present ? data.verseId.value : this.verseId,
      book: data.book.present ? data.book.value : this.book,
      chapter: data.chapter.present ? data.chapter.value : this.chapter,
      verse: data.verse.present ? data.verse.value : this.verse,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OriginalVerseRow(')
          ..write('verseId: $verseId, ')
          ..write('book: $book, ')
          ..write('chapter: $chapter, ')
          ..write('verse: $verse')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(verseId, book, chapter, verse);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OriginalVerseRow &&
          other.verseId == this.verseId &&
          other.book == this.book &&
          other.chapter == this.chapter &&
          other.verse == this.verse);
}

class OriginalVersesTableCompanion extends UpdateCompanion<OriginalVerseRow> {
  final Value<String> verseId;
  final Value<int> book;
  final Value<int> chapter;
  final Value<int> verse;
  final Value<int> rowid;
  const OriginalVersesTableCompanion({
    this.verseId = const Value.absent(),
    this.book = const Value.absent(),
    this.chapter = const Value.absent(),
    this.verse = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OriginalVersesTableCompanion.insert({
    required String verseId,
    required int book,
    required int chapter,
    required int verse,
    this.rowid = const Value.absent(),
  }) : verseId = Value(verseId),
       book = Value(book),
       chapter = Value(chapter),
       verse = Value(verse);
  static Insertable<OriginalVerseRow> custom({
    Expression<String>? verseId,
    Expression<int>? book,
    Expression<int>? chapter,
    Expression<int>? verse,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (verseId != null) 'verse_id': verseId,
      if (book != null) 'book': book,
      if (chapter != null) 'chapter': chapter,
      if (verse != null) 'verse': verse,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OriginalVersesTableCompanion copyWith({
    Value<String>? verseId,
    Value<int>? book,
    Value<int>? chapter,
    Value<int>? verse,
    Value<int>? rowid,
  }) {
    return OriginalVersesTableCompanion(
      verseId: verseId ?? this.verseId,
      book: book ?? this.book,
      chapter: chapter ?? this.chapter,
      verse: verse ?? this.verse,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (verseId.present) {
      map['verse_id'] = Variable<String>(verseId.value);
    }
    if (book.present) {
      map['book'] = Variable<int>(book.value);
    }
    if (chapter.present) {
      map['chapter'] = Variable<int>(chapter.value);
    }
    if (verse.present) {
      map['verse'] = Variable<int>(verse.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OriginalVersesTableCompanion(')
          ..write('verseId: $verseId, ')
          ..write('book: $book, ')
          ..write('chapter: $chapter, ')
          ..write('verse: $verse, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OriginalWordsTableTable extends OriginalWordsTable
    with TableInfo<$OriginalWordsTableTable, OriginalWordRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OriginalWordsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _wordIdMeta = const VerificationMeta('wordId');
  @override
  late final GeneratedColumn<String> wordId = GeneratedColumn<String>(
    'word_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _verseIdMeta = const VerificationMeta(
    'verseId',
  );
  @override
  late final GeneratedColumn<String> verseId = GeneratedColumn<String>(
    'verse_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES verses (verse_id)',
    ),
  );
  static const VerificationMeta _textIdMeta = const VerificationMeta('textId');
  @override
  late final GeneratedColumn<int> textId = GeneratedColumn<int>(
    'text',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _grammarMeta = const VerificationMeta(
    'grammar',
  );
  @override
  late final GeneratedColumn<int> grammar = GeneratedColumn<int>(
    'grammar',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _strongsMeta = const VerificationMeta(
    'strongs',
  );
  @override
  late final GeneratedColumn<int> strongs = GeneratedColumn<int>(
    'strongs',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    wordId,
    verseId,
    textId,
    grammar,
    strongs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'words';
  @override
  VerificationContext validateIntegrity(
    Insertable<OriginalWordRow> instance, {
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
    if (data.containsKey('verse_id')) {
      context.handle(
        _verseIdMeta,
        verseId.isAcceptableOrUnknown(data['verse_id']!, _verseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_verseIdMeta);
    }
    if (data.containsKey('text')) {
      context.handle(
        _textIdMeta,
        textId.isAcceptableOrUnknown(data['text']!, _textIdMeta),
      );
    } else if (isInserting) {
      context.missing(_textIdMeta);
    }
    if (data.containsKey('grammar')) {
      context.handle(
        _grammarMeta,
        grammar.isAcceptableOrUnknown(data['grammar']!, _grammarMeta),
      );
    } else if (isInserting) {
      context.missing(_grammarMeta);
    }
    if (data.containsKey('strongs')) {
      context.handle(
        _strongsMeta,
        strongs.isAcceptableOrUnknown(data['strongs']!, _strongsMeta),
      );
    } else if (isInserting) {
      context.missing(_strongsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {wordId};
  @override
  OriginalWordRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OriginalWordRow(
      wordId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}word_id'],
      )!,
      verseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}verse_id'],
      )!,
      textId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}text'],
      )!,
      grammar: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}grammar'],
      )!,
      strongs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}strongs'],
      )!,
    );
  }

  @override
  $OriginalWordsTableTable createAlias(String alias) {
    return $OriginalWordsTableTable(attachedDatabase, alias);
  }
}

class OriginalWordRow extends DataClass implements Insertable<OriginalWordRow> {
  final String wordId;
  final String verseId;
  final int textId;
  final int grammar;
  final int strongs;
  const OriginalWordRow({
    required this.wordId,
    required this.verseId,
    required this.textId,
    required this.grammar,
    required this.strongs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['word_id'] = Variable<String>(wordId);
    map['verse_id'] = Variable<String>(verseId);
    map['text'] = Variable<int>(textId);
    map['grammar'] = Variable<int>(grammar);
    map['strongs'] = Variable<int>(strongs);
    return map;
  }

  OriginalWordsTableCompanion toCompanion(bool nullToAbsent) {
    return OriginalWordsTableCompanion(
      wordId: Value(wordId),
      verseId: Value(verseId),
      textId: Value(textId),
      grammar: Value(grammar),
      strongs: Value(strongs),
    );
  }

  factory OriginalWordRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OriginalWordRow(
      wordId: serializer.fromJson<String>(json['wordId']),
      verseId: serializer.fromJson<String>(json['verseId']),
      textId: serializer.fromJson<int>(json['textId']),
      grammar: serializer.fromJson<int>(json['grammar']),
      strongs: serializer.fromJson<int>(json['strongs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'wordId': serializer.toJson<String>(wordId),
      'verseId': serializer.toJson<String>(verseId),
      'textId': serializer.toJson<int>(textId),
      'grammar': serializer.toJson<int>(grammar),
      'strongs': serializer.toJson<int>(strongs),
    };
  }

  OriginalWordRow copyWith({
    String? wordId,
    String? verseId,
    int? textId,
    int? grammar,
    int? strongs,
  }) => OriginalWordRow(
    wordId: wordId ?? this.wordId,
    verseId: verseId ?? this.verseId,
    textId: textId ?? this.textId,
    grammar: grammar ?? this.grammar,
    strongs: strongs ?? this.strongs,
  );
  OriginalWordRow copyWithCompanion(OriginalWordsTableCompanion data) {
    return OriginalWordRow(
      wordId: data.wordId.present ? data.wordId.value : this.wordId,
      verseId: data.verseId.present ? data.verseId.value : this.verseId,
      textId: data.textId.present ? data.textId.value : this.textId,
      grammar: data.grammar.present ? data.grammar.value : this.grammar,
      strongs: data.strongs.present ? data.strongs.value : this.strongs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OriginalWordRow(')
          ..write('wordId: $wordId, ')
          ..write('verseId: $verseId, ')
          ..write('textId: $textId, ')
          ..write('grammar: $grammar, ')
          ..write('strongs: $strongs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(wordId, verseId, textId, grammar, strongs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OriginalWordRow &&
          other.wordId == this.wordId &&
          other.verseId == this.verseId &&
          other.textId == this.textId &&
          other.grammar == this.grammar &&
          other.strongs == this.strongs);
}

class OriginalWordsTableCompanion extends UpdateCompanion<OriginalWordRow> {
  final Value<String> wordId;
  final Value<String> verseId;
  final Value<int> textId;
  final Value<int> grammar;
  final Value<int> strongs;
  final Value<int> rowid;
  const OriginalWordsTableCompanion({
    this.wordId = const Value.absent(),
    this.verseId = const Value.absent(),
    this.textId = const Value.absent(),
    this.grammar = const Value.absent(),
    this.strongs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OriginalWordsTableCompanion.insert({
    required String wordId,
    required String verseId,
    required int textId,
    required int grammar,
    required int strongs,
    this.rowid = const Value.absent(),
  }) : wordId = Value(wordId),
       verseId = Value(verseId),
       textId = Value(textId),
       grammar = Value(grammar),
       strongs = Value(strongs);
  static Insertable<OriginalWordRow> custom({
    Expression<String>? wordId,
    Expression<String>? verseId,
    Expression<int>? textId,
    Expression<int>? grammar,
    Expression<int>? strongs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (wordId != null) 'word_id': wordId,
      if (verseId != null) 'verse_id': verseId,
      if (textId != null) 'text': textId,
      if (grammar != null) 'grammar': grammar,
      if (strongs != null) 'strongs': strongs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OriginalWordsTableCompanion copyWith({
    Value<String>? wordId,
    Value<String>? verseId,
    Value<int>? textId,
    Value<int>? grammar,
    Value<int>? strongs,
    Value<int>? rowid,
  }) {
    return OriginalWordsTableCompanion(
      wordId: wordId ?? this.wordId,
      verseId: verseId ?? this.verseId,
      textId: textId ?? this.textId,
      grammar: grammar ?? this.grammar,
      strongs: strongs ?? this.strongs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (wordId.present) {
      map['word_id'] = Variable<String>(wordId.value);
    }
    if (verseId.present) {
      map['verse_id'] = Variable<String>(verseId.value);
    }
    if (textId.present) {
      map['text'] = Variable<int>(textId.value);
    }
    if (grammar.present) {
      map['grammar'] = Variable<int>(grammar.value);
    }
    if (strongs.present) {
      map['strongs'] = Variable<int>(strongs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OriginalWordsTableCompanion(')
          ..write('wordId: $wordId, ')
          ..write('verseId: $verseId, ')
          ..write('textId: $textId, ')
          ..write('grammar: $grammar, ')
          ..write('strongs: $strongs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OriginalTextTableTable extends OriginalTextTable
    with TableInfo<$OriginalTextTableTable, OriginalTextRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OriginalTextTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    '_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _textValueMeta = const VerificationMeta(
    'textValue',
  );
  @override
  late final GeneratedColumn<String> textValue = GeneratedColumn<String>(
    'text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noPunctuationMeta = const VerificationMeta(
    'noPunctuation',
  );
  @override
  late final GeneratedColumn<String> noPunctuation = GeneratedColumn<String>(
    'no_punctuation',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _normalizedMeta = const VerificationMeta(
    'normalized',
  );
  @override
  late final GeneratedColumn<String> normalized = GeneratedColumn<String>(
    'normalized',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    textValue,
    noPunctuation,
    normalized,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'text';
  @override
  VerificationContext validateIntegrity(
    Insertable<OriginalTextRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('_id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['_id']!, _idMeta));
    }
    if (data.containsKey('text')) {
      context.handle(
        _textValueMeta,
        textValue.isAcceptableOrUnknown(data['text']!, _textValueMeta),
      );
    } else if (isInserting) {
      context.missing(_textValueMeta);
    }
    if (data.containsKey('no_punctuation')) {
      context.handle(
        _noPunctuationMeta,
        noPunctuation.isAcceptableOrUnknown(
          data['no_punctuation']!,
          _noPunctuationMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_noPunctuationMeta);
    }
    if (data.containsKey('normalized')) {
      context.handle(
        _normalizedMeta,
        normalized.isAcceptableOrUnknown(data['normalized']!, _normalizedMeta),
      );
    } else if (isInserting) {
      context.missing(_normalizedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OriginalTextRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OriginalTextRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}_id'],
      )!,
      textValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text'],
      )!,
      noPunctuation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}no_punctuation'],
      )!,
      normalized: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}normalized'],
      )!,
    );
  }

  @override
  $OriginalTextTableTable createAlias(String alias) {
    return $OriginalTextTableTable(attachedDatabase, alias);
  }
}

class OriginalTextRow extends DataClass implements Insertable<OriginalTextRow> {
  final int id;
  final String textValue;
  final String noPunctuation;
  final String normalized;
  const OriginalTextRow({
    required this.id,
    required this.textValue,
    required this.noPunctuation,
    required this.normalized,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['_id'] = Variable<int>(id);
    map['text'] = Variable<String>(textValue);
    map['no_punctuation'] = Variable<String>(noPunctuation);
    map['normalized'] = Variable<String>(normalized);
    return map;
  }

  OriginalTextTableCompanion toCompanion(bool nullToAbsent) {
    return OriginalTextTableCompanion(
      id: Value(id),
      textValue: Value(textValue),
      noPunctuation: Value(noPunctuation),
      normalized: Value(normalized),
    );
  }

  factory OriginalTextRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OriginalTextRow(
      id: serializer.fromJson<int>(json['id']),
      textValue: serializer.fromJson<String>(json['textValue']),
      noPunctuation: serializer.fromJson<String>(json['noPunctuation']),
      normalized: serializer.fromJson<String>(json['normalized']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'textValue': serializer.toJson<String>(textValue),
      'noPunctuation': serializer.toJson<String>(noPunctuation),
      'normalized': serializer.toJson<String>(normalized),
    };
  }

  OriginalTextRow copyWith({
    int? id,
    String? textValue,
    String? noPunctuation,
    String? normalized,
  }) => OriginalTextRow(
    id: id ?? this.id,
    textValue: textValue ?? this.textValue,
    noPunctuation: noPunctuation ?? this.noPunctuation,
    normalized: normalized ?? this.normalized,
  );
  OriginalTextRow copyWithCompanion(OriginalTextTableCompanion data) {
    return OriginalTextRow(
      id: data.id.present ? data.id.value : this.id,
      textValue: data.textValue.present ? data.textValue.value : this.textValue,
      noPunctuation: data.noPunctuation.present
          ? data.noPunctuation.value
          : this.noPunctuation,
      normalized: data.normalized.present
          ? data.normalized.value
          : this.normalized,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OriginalTextRow(')
          ..write('id: $id, ')
          ..write('textValue: $textValue, ')
          ..write('noPunctuation: $noPunctuation, ')
          ..write('normalized: $normalized')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, textValue, noPunctuation, normalized);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OriginalTextRow &&
          other.id == this.id &&
          other.textValue == this.textValue &&
          other.noPunctuation == this.noPunctuation &&
          other.normalized == this.normalized);
}

class OriginalTextTableCompanion extends UpdateCompanion<OriginalTextRow> {
  final Value<int> id;
  final Value<String> textValue;
  final Value<String> noPunctuation;
  final Value<String> normalized;
  const OriginalTextTableCompanion({
    this.id = const Value.absent(),
    this.textValue = const Value.absent(),
    this.noPunctuation = const Value.absent(),
    this.normalized = const Value.absent(),
  });
  OriginalTextTableCompanion.insert({
    this.id = const Value.absent(),
    required String textValue,
    required String noPunctuation,
    required String normalized,
  }) : textValue = Value(textValue),
       noPunctuation = Value(noPunctuation),
       normalized = Value(normalized);
  static Insertable<OriginalTextRow> custom({
    Expression<int>? id,
    Expression<String>? textValue,
    Expression<String>? noPunctuation,
    Expression<String>? normalized,
  }) {
    return RawValuesInsertable({
      if (id != null) '_id': id,
      if (textValue != null) 'text': textValue,
      if (noPunctuation != null) 'no_punctuation': noPunctuation,
      if (normalized != null) 'normalized': normalized,
    });
  }

  OriginalTextTableCompanion copyWith({
    Value<int>? id,
    Value<String>? textValue,
    Value<String>? noPunctuation,
    Value<String>? normalized,
  }) {
    return OriginalTextTableCompanion(
      id: id ?? this.id,
      textValue: textValue ?? this.textValue,
      noPunctuation: noPunctuation ?? this.noPunctuation,
      normalized: normalized ?? this.normalized,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['_id'] = Variable<int>(id.value);
    }
    if (textValue.present) {
      map['text'] = Variable<String>(textValue.value);
    }
    if (noPunctuation.present) {
      map['no_punctuation'] = Variable<String>(noPunctuation.value);
    }
    if (normalized.present) {
      map['normalized'] = Variable<String>(normalized.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OriginalTextTableCompanion(')
          ..write('id: $id, ')
          ..write('textValue: $textValue, ')
          ..write('noPunctuation: $noPunctuation, ')
          ..write('normalized: $normalized')
          ..write(')'))
        .toString();
  }
}

class $OriginalGrammarTableTable extends OriginalGrammarTable
    with TableInfo<$OriginalGrammarTableTable, OriginalGrammarRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OriginalGrammarTableTable(this.attachedDatabase, [this._alias]);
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
    'grammar',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
    Insertable<OriginalGrammarRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('_id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['_id']!, _idMeta));
    }
    if (data.containsKey('grammar')) {
      context.handle(
        _grammarTextMeta,
        grammarText.isAcceptableOrUnknown(data['grammar']!, _grammarTextMeta),
      );
    } else if (isInserting) {
      context.missing(_grammarTextMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OriginalGrammarRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OriginalGrammarRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}_id'],
      )!,
      grammarText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}grammar'],
      )!,
    );
  }

  @override
  $OriginalGrammarTableTable createAlias(String alias) {
    return $OriginalGrammarTableTable(attachedDatabase, alias);
  }
}

class OriginalGrammarRow extends DataClass
    implements Insertable<OriginalGrammarRow> {
  final int id;
  final String grammarText;
  const OriginalGrammarRow({required this.id, required this.grammarText});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['_id'] = Variable<int>(id);
    map['grammar'] = Variable<String>(grammarText);
    return map;
  }

  OriginalGrammarTableCompanion toCompanion(bool nullToAbsent) {
    return OriginalGrammarTableCompanion(
      id: Value(id),
      grammarText: Value(grammarText),
    );
  }

  factory OriginalGrammarRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OriginalGrammarRow(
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

  OriginalGrammarRow copyWith({int? id, String? grammarText}) =>
      OriginalGrammarRow(
        id: id ?? this.id,
        grammarText: grammarText ?? this.grammarText,
      );
  OriginalGrammarRow copyWithCompanion(OriginalGrammarTableCompanion data) {
    return OriginalGrammarRow(
      id: data.id.present ? data.id.value : this.id,
      grammarText: data.grammarText.present
          ? data.grammarText.value
          : this.grammarText,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OriginalGrammarRow(')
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
      (other is OriginalGrammarRow &&
          other.id == this.id &&
          other.grammarText == this.grammarText);
}

class OriginalGrammarTableCompanion
    extends UpdateCompanion<OriginalGrammarRow> {
  final Value<int> id;
  final Value<String> grammarText;
  const OriginalGrammarTableCompanion({
    this.id = const Value.absent(),
    this.grammarText = const Value.absent(),
  });
  OriginalGrammarTableCompanion.insert({
    this.id = const Value.absent(),
    required String grammarText,
  }) : grammarText = Value(grammarText);
  static Insertable<OriginalGrammarRow> custom({
    Expression<int>? id,
    Expression<String>? grammarText,
  }) {
    return RawValuesInsertable({
      if (id != null) '_id': id,
      if (grammarText != null) 'grammar': grammarText,
    });
  }

  OriginalGrammarTableCompanion copyWith({
    Value<int>? id,
    Value<String>? grammarText,
  }) {
    return OriginalGrammarTableCompanion(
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
      map['grammar'] = Variable<String>(grammarText.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OriginalGrammarTableCompanion(')
          ..write('id: $id, ')
          ..write('grammarText: $grammarText')
          ..write(')'))
        .toString();
  }
}

class $OriginalStrongsTableTable extends OriginalStrongsTable
    with TableInfo<$OriginalStrongsTableTable, OriginalStrongsRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OriginalStrongsTableTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    '_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rootMeta = const VerificationMeta('root');
  @override
  late final GeneratedColumn<String> root = GeneratedColumn<String>(
    'root',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, code, root];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'strongs';
  @override
  VerificationContext validateIntegrity(
    Insertable<OriginalStrongsRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('_id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['_id']!, _idMeta));
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('root')) {
      context.handle(
        _rootMeta,
        root.isAcceptableOrUnknown(data['root']!, _rootMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  OriginalStrongsRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OriginalStrongsRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}_id'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      root: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}root'],
      ),
    );
  }

  @override
  $OriginalStrongsTableTable createAlias(String alias) {
    return $OriginalStrongsTableTable(attachedDatabase, alias);
  }
}

class OriginalStrongsRow extends DataClass
    implements Insertable<OriginalStrongsRow> {
  final int id;
  final String code;
  final String? root;
  const OriginalStrongsRow({required this.id, required this.code, this.root});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['_id'] = Variable<int>(id);
    map['code'] = Variable<String>(code);
    if (!nullToAbsent || root != null) {
      map['root'] = Variable<String>(root);
    }
    return map;
  }

  OriginalStrongsTableCompanion toCompanion(bool nullToAbsent) {
    return OriginalStrongsTableCompanion(
      id: Value(id),
      code: Value(code),
      root: root == null && nullToAbsent ? const Value.absent() : Value(root),
    );
  }

  factory OriginalStrongsRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OriginalStrongsRow(
      id: serializer.fromJson<int>(json['id']),
      code: serializer.fromJson<String>(json['code']),
      root: serializer.fromJson<String?>(json['root']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'code': serializer.toJson<String>(code),
      'root': serializer.toJson<String?>(root),
    };
  }

  OriginalStrongsRow copyWith({
    int? id,
    String? code,
    Value<String?> root = const Value.absent(),
  }) => OriginalStrongsRow(
    id: id ?? this.id,
    code: code ?? this.code,
    root: root.present ? root.value : this.root,
  );
  OriginalStrongsRow copyWithCompanion(OriginalStrongsTableCompanion data) {
    return OriginalStrongsRow(
      id: data.id.present ? data.id.value : this.id,
      code: data.code.present ? data.code.value : this.code,
      root: data.root.present ? data.root.value : this.root,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OriginalStrongsRow(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('root: $root')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, code, root);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OriginalStrongsRow &&
          other.id == this.id &&
          other.code == this.code &&
          other.root == this.root);
}

class OriginalStrongsTableCompanion
    extends UpdateCompanion<OriginalStrongsRow> {
  final Value<int> id;
  final Value<String> code;
  final Value<String?> root;
  const OriginalStrongsTableCompanion({
    this.id = const Value.absent(),
    this.code = const Value.absent(),
    this.root = const Value.absent(),
  });
  OriginalStrongsTableCompanion.insert({
    this.id = const Value.absent(),
    required String code,
    this.root = const Value.absent(),
  }) : code = Value(code);
  static Insertable<OriginalStrongsRow> custom({
    Expression<int>? id,
    Expression<String>? code,
    Expression<String>? root,
  }) {
    return RawValuesInsertable({
      if (id != null) '_id': id,
      if (code != null) 'code': code,
      if (root != null) 'root': root,
    });
  }

  OriginalStrongsTableCompanion copyWith({
    Value<int>? id,
    Value<String>? code,
    Value<String?>? root,
  }) {
    return OriginalStrongsTableCompanion(
      id: id ?? this.id,
      code: code ?? this.code,
      root: root ?? this.root,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['_id'] = Variable<int>(id.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (root.present) {
      map['root'] = Variable<String>(root.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OriginalStrongsTableCompanion(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('root: $root')
          ..write(')'))
        .toString();
  }
}

abstract class _$OriginalTextDatabase extends GeneratedDatabase {
  _$OriginalTextDatabase(QueryExecutor e) : super(e);
  $OriginalTextDatabaseManager get managers =>
      $OriginalTextDatabaseManager(this);
  late final $OriginalVersesTableTable originalVersesTable =
      $OriginalVersesTableTable(this);
  late final $OriginalWordsTableTable originalWordsTable =
      $OriginalWordsTableTable(this);
  late final $OriginalTextTableTable originalTextTable =
      $OriginalTextTableTable(this);
  late final $OriginalGrammarTableTable originalGrammarTable =
      $OriginalGrammarTableTable(this);
  late final $OriginalStrongsTableTable originalStrongsTable =
      $OriginalStrongsTableTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    originalVersesTable,
    originalWordsTable,
    originalTextTable,
    originalGrammarTable,
    originalStrongsTable,
  ];
}

typedef $$OriginalVersesTableTableCreateCompanionBuilder =
    OriginalVersesTableCompanion Function({
      required String verseId,
      required int book,
      required int chapter,
      required int verse,
      Value<int> rowid,
    });
typedef $$OriginalVersesTableTableUpdateCompanionBuilder =
    OriginalVersesTableCompanion Function({
      Value<String> verseId,
      Value<int> book,
      Value<int> chapter,
      Value<int> verse,
      Value<int> rowid,
    });

final class $$OriginalVersesTableTableReferences
    extends
        BaseReferences<
          _$OriginalTextDatabase,
          $OriginalVersesTableTable,
          OriginalVerseRow
        > {
  $$OriginalVersesTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$OriginalWordsTableTable, List<OriginalWordRow>>
  _originalWordsTableRefsTable(_$OriginalTextDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.originalWordsTable,
        aliasName: 'verses__verse_id__words__verse_id',
      );

  $$OriginalWordsTableTableProcessedTableManager get originalWordsTableRefs {
    final manager =
        $$OriginalWordsTableTableTableManager(
          $_db,
          $_db.originalWordsTable,
        ).filter(
          (f) => f.verseId.verseId.sqlEquals($_itemColumn<String>('verse_id')!),
        );

    final cache = $_typedResult.readTableOrNull(
      _originalWordsTableRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$OriginalVersesTableTableFilterComposer
    extends Composer<_$OriginalTextDatabase, $OriginalVersesTableTable> {
  $$OriginalVersesTableTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get verseId => $composableBuilder(
    column: $table.verseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get book => $composableBuilder(
    column: $table.book,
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

  Expression<bool> originalWordsTableRefs(
    Expression<bool> Function($$OriginalWordsTableTableFilterComposer f) f,
  ) {
    final $$OriginalWordsTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.verseId,
      referencedTable: $db.originalWordsTable,
      getReferencedColumn: (t) => t.verseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$OriginalWordsTableTableFilterComposer(
            $db: $db,
            $table: $db.originalWordsTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$OriginalVersesTableTableOrderingComposer
    extends Composer<_$OriginalTextDatabase, $OriginalVersesTableTable> {
  $$OriginalVersesTableTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get verseId => $composableBuilder(
    column: $table.verseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get book => $composableBuilder(
    column: $table.book,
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
}

class $$OriginalVersesTableTableAnnotationComposer
    extends Composer<_$OriginalTextDatabase, $OriginalVersesTableTable> {
  $$OriginalVersesTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get verseId =>
      $composableBuilder(column: $table.verseId, builder: (column) => column);

  GeneratedColumn<int> get book =>
      $composableBuilder(column: $table.book, builder: (column) => column);

  GeneratedColumn<int> get chapter =>
      $composableBuilder(column: $table.chapter, builder: (column) => column);

  GeneratedColumn<int> get verse =>
      $composableBuilder(column: $table.verse, builder: (column) => column);

  Expression<T> originalWordsTableRefs<T extends Object>(
    Expression<T> Function($$OriginalWordsTableTableAnnotationComposer a) f,
  ) {
    final $$OriginalWordsTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.verseId,
          referencedTable: $db.originalWordsTable,
          getReferencedColumn: (t) => t.verseId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$OriginalWordsTableTableAnnotationComposer(
                $db: $db,
                $table: $db.originalWordsTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$OriginalVersesTableTableTableManager
    extends
        RootTableManager<
          _$OriginalTextDatabase,
          $OriginalVersesTableTable,
          OriginalVerseRow,
          $$OriginalVersesTableTableFilterComposer,
          $$OriginalVersesTableTableOrderingComposer,
          $$OriginalVersesTableTableAnnotationComposer,
          $$OriginalVersesTableTableCreateCompanionBuilder,
          $$OriginalVersesTableTableUpdateCompanionBuilder,
          (OriginalVerseRow, $$OriginalVersesTableTableReferences),
          OriginalVerseRow,
          PrefetchHooks Function({bool originalWordsTableRefs})
        > {
  $$OriginalVersesTableTableTableManager(
    _$OriginalTextDatabase db,
    $OriginalVersesTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OriginalVersesTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OriginalVersesTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$OriginalVersesTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> verseId = const Value.absent(),
                Value<int> book = const Value.absent(),
                Value<int> chapter = const Value.absent(),
                Value<int> verse = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OriginalVersesTableCompanion(
                verseId: verseId,
                book: book,
                chapter: chapter,
                verse: verse,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String verseId,
                required int book,
                required int chapter,
                required int verse,
                Value<int> rowid = const Value.absent(),
              }) => OriginalVersesTableCompanion.insert(
                verseId: verseId,
                book: book,
                chapter: chapter,
                verse: verse,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OriginalVersesTableTable, OriginalVerseRow>(
                    table,
                  ),
                  $$OriginalVersesTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({originalWordsTableRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (originalWordsTableRefs) db.originalWordsTable,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (originalWordsTableRefs)
                    await $_getPrefetchedDataByColumns<
                      OriginalVerseRow,
                      $OriginalVersesTableTable,
                      OriginalWordRow,
                      $OriginalWordsTableTable
                    >(
                      currentTable: table,
                      referencedTable: $$OriginalVersesTableTableReferences
                          ._originalWordsTableRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$OriginalVersesTableTableReferences(
                            db,
                            table,
                            p0,
                          ).originalWordsTableRefs,
                      currentColumn: 'verse_id',
                      referencedColumn: 'verse_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$OriginalVersesTableTableProcessedTableManager =
    ProcessedTableManager<
      _$OriginalTextDatabase,
      $OriginalVersesTableTable,
      OriginalVerseRow,
      $$OriginalVersesTableTableFilterComposer,
      $$OriginalVersesTableTableOrderingComposer,
      $$OriginalVersesTableTableAnnotationComposer,
      $$OriginalVersesTableTableCreateCompanionBuilder,
      $$OriginalVersesTableTableUpdateCompanionBuilder,
      (OriginalVerseRow, $$OriginalVersesTableTableReferences),
      OriginalVerseRow,
      PrefetchHooks Function({bool originalWordsTableRefs})
    >;
typedef $$OriginalWordsTableTableCreateCompanionBuilder =
    OriginalWordsTableCompanion Function({
      required String wordId,
      required String verseId,
      required int textId,
      required int grammar,
      required int strongs,
      Value<int> rowid,
    });
typedef $$OriginalWordsTableTableUpdateCompanionBuilder =
    OriginalWordsTableCompanion Function({
      Value<String> wordId,
      Value<String> verseId,
      Value<int> textId,
      Value<int> grammar,
      Value<int> strongs,
      Value<int> rowid,
    });

final class $$OriginalWordsTableTableReferences
    extends
        BaseReferences<
          _$OriginalTextDatabase,
          $OriginalWordsTableTable,
          OriginalWordRow
        > {
  $$OriginalWordsTableTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $OriginalVersesTableTable _verseIdTable(_$OriginalTextDatabase db) =>
      db.originalVersesTable.createAlias('words__verse_id__verses__verse_id');

  $$OriginalVersesTableTableProcessedTableManager get verseId {
    final $_column = $_itemColumn<String>('verse_id')!;

    final manager = $$OriginalVersesTableTableTableManager(
      $_db,
      $_db.originalVersesTable,
    ).filter((f) => f.verseId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_verseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$OriginalWordsTableTableFilterComposer
    extends Composer<_$OriginalTextDatabase, $OriginalWordsTableTable> {
  $$OriginalWordsTableTableFilterComposer({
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

  ColumnFilters<int> get grammar => $composableBuilder(
    column: $table.grammar,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get strongs => $composableBuilder(
    column: $table.strongs,
    builder: (column) => ColumnFilters(column),
  );

  $$OriginalVersesTableTableFilterComposer get verseId {
    final $$OriginalVersesTableTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.verseId,
      referencedTable: $db.originalVersesTable,
      getReferencedColumn: (t) => t.verseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$OriginalVersesTableTableFilterComposer(
            $db: $db,
            $table: $db.originalVersesTable,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$OriginalWordsTableTableOrderingComposer
    extends Composer<_$OriginalTextDatabase, $OriginalWordsTableTable> {
  $$OriginalWordsTableTableOrderingComposer({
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

  ColumnOrderings<int> get grammar => $composableBuilder(
    column: $table.grammar,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get strongs => $composableBuilder(
    column: $table.strongs,
    builder: (column) => ColumnOrderings(column),
  );

  $$OriginalVersesTableTableOrderingComposer get verseId {
    final $$OriginalVersesTableTableOrderingComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.verseId,
          referencedTable: $db.originalVersesTable,
          getReferencedColumn: (t) => t.verseId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$OriginalVersesTableTableOrderingComposer(
                $db: $db,
                $table: $db.originalVersesTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$OriginalWordsTableTableAnnotationComposer
    extends Composer<_$OriginalTextDatabase, $OriginalWordsTableTable> {
  $$OriginalWordsTableTableAnnotationComposer({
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

  GeneratedColumn<int> get grammar =>
      $composableBuilder(column: $table.grammar, builder: (column) => column);

  GeneratedColumn<int> get strongs =>
      $composableBuilder(column: $table.strongs, builder: (column) => column);

  $$OriginalVersesTableTableAnnotationComposer get verseId {
    final $$OriginalVersesTableTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.verseId,
          referencedTable: $db.originalVersesTable,
          getReferencedColumn: (t) => t.verseId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$OriginalVersesTableTableAnnotationComposer(
                $db: $db,
                $table: $db.originalVersesTable,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$OriginalWordsTableTableTableManager
    extends
        RootTableManager<
          _$OriginalTextDatabase,
          $OriginalWordsTableTable,
          OriginalWordRow,
          $$OriginalWordsTableTableFilterComposer,
          $$OriginalWordsTableTableOrderingComposer,
          $$OriginalWordsTableTableAnnotationComposer,
          $$OriginalWordsTableTableCreateCompanionBuilder,
          $$OriginalWordsTableTableUpdateCompanionBuilder,
          (OriginalWordRow, $$OriginalWordsTableTableReferences),
          OriginalWordRow,
          PrefetchHooks Function({bool verseId})
        > {
  $$OriginalWordsTableTableTableManager(
    _$OriginalTextDatabase db,
    $OriginalWordsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OriginalWordsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OriginalWordsTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OriginalWordsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> wordId = const Value.absent(),
                Value<String> verseId = const Value.absent(),
                Value<int> textId = const Value.absent(),
                Value<int> grammar = const Value.absent(),
                Value<int> strongs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OriginalWordsTableCompanion(
                wordId: wordId,
                verseId: verseId,
                textId: textId,
                grammar: grammar,
                strongs: strongs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String wordId,
                required String verseId,
                required int textId,
                required int grammar,
                required int strongs,
                Value<int> rowid = const Value.absent(),
              }) => OriginalWordsTableCompanion.insert(
                wordId: wordId,
                verseId: verseId,
                textId: textId,
                grammar: grammar,
                strongs: strongs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OriginalWordsTableTable, OriginalWordRow>(table),
                  $$OriginalWordsTableTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({verseId = false}) {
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
                    if (verseId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.verseId,
                                referencedTable:
                                    $$OriginalWordsTableTableReferences
                                        ._verseIdTable(db),
                                referencedColumn:
                                    $$OriginalWordsTableTableReferences
                                        ._verseIdTable(db)
                                        .verseId,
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

typedef $$OriginalWordsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$OriginalTextDatabase,
      $OriginalWordsTableTable,
      OriginalWordRow,
      $$OriginalWordsTableTableFilterComposer,
      $$OriginalWordsTableTableOrderingComposer,
      $$OriginalWordsTableTableAnnotationComposer,
      $$OriginalWordsTableTableCreateCompanionBuilder,
      $$OriginalWordsTableTableUpdateCompanionBuilder,
      (OriginalWordRow, $$OriginalWordsTableTableReferences),
      OriginalWordRow,
      PrefetchHooks Function({bool verseId})
    >;
typedef $$OriginalTextTableTableCreateCompanionBuilder =
    OriginalTextTableCompanion Function({
      Value<int> id,
      required String textValue,
      required String noPunctuation,
      required String normalized,
    });
typedef $$OriginalTextTableTableUpdateCompanionBuilder =
    OriginalTextTableCompanion Function({
      Value<int> id,
      Value<String> textValue,
      Value<String> noPunctuation,
      Value<String> normalized,
    });

class $$OriginalTextTableTableFilterComposer
    extends Composer<_$OriginalTextDatabase, $OriginalTextTableTable> {
  $$OriginalTextTableTableFilterComposer({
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

  ColumnFilters<String> get textValue => $composableBuilder(
    column: $table.textValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noPunctuation => $composableBuilder(
    column: $table.noPunctuation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get normalized => $composableBuilder(
    column: $table.normalized,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OriginalTextTableTableOrderingComposer
    extends Composer<_$OriginalTextDatabase, $OriginalTextTableTable> {
  $$OriginalTextTableTableOrderingComposer({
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

  ColumnOrderings<String> get textValue => $composableBuilder(
    column: $table.textValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noPunctuation => $composableBuilder(
    column: $table.noPunctuation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get normalized => $composableBuilder(
    column: $table.normalized,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OriginalTextTableTableAnnotationComposer
    extends Composer<_$OriginalTextDatabase, $OriginalTextTableTable> {
  $$OriginalTextTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get textValue =>
      $composableBuilder(column: $table.textValue, builder: (column) => column);

  GeneratedColumn<String> get noPunctuation => $composableBuilder(
    column: $table.noPunctuation,
    builder: (column) => column,
  );

  GeneratedColumn<String> get normalized => $composableBuilder(
    column: $table.normalized,
    builder: (column) => column,
  );
}

class $$OriginalTextTableTableTableManager
    extends
        RootTableManager<
          _$OriginalTextDatabase,
          $OriginalTextTableTable,
          OriginalTextRow,
          $$OriginalTextTableTableFilterComposer,
          $$OriginalTextTableTableOrderingComposer,
          $$OriginalTextTableTableAnnotationComposer,
          $$OriginalTextTableTableCreateCompanionBuilder,
          $$OriginalTextTableTableUpdateCompanionBuilder,
          (
            OriginalTextRow,
            BaseReferences<
              _$OriginalTextDatabase,
              $OriginalTextTableTable,
              OriginalTextRow
            >,
          ),
          OriginalTextRow,
          PrefetchHooks Function()
        > {
  $$OriginalTextTableTableTableManager(
    _$OriginalTextDatabase db,
    $OriginalTextTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OriginalTextTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OriginalTextTableTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OriginalTextTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> textValue = const Value.absent(),
                Value<String> noPunctuation = const Value.absent(),
                Value<String> normalized = const Value.absent(),
              }) => OriginalTextTableCompanion(
                id: id,
                textValue: textValue,
                noPunctuation: noPunctuation,
                normalized: normalized,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String textValue,
                required String noPunctuation,
                required String normalized,
              }) => OriginalTextTableCompanion.insert(
                id: id,
                textValue: textValue,
                noPunctuation: noPunctuation,
                normalized: normalized,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OriginalTextTableTable, OriginalTextRow>(table),
                  BaseReferences<
                    _$OriginalTextDatabase,
                    $OriginalTextTableTable,
                    OriginalTextRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OriginalTextTableTableProcessedTableManager =
    ProcessedTableManager<
      _$OriginalTextDatabase,
      $OriginalTextTableTable,
      OriginalTextRow,
      $$OriginalTextTableTableFilterComposer,
      $$OriginalTextTableTableOrderingComposer,
      $$OriginalTextTableTableAnnotationComposer,
      $$OriginalTextTableTableCreateCompanionBuilder,
      $$OriginalTextTableTableUpdateCompanionBuilder,
      (
        OriginalTextRow,
        BaseReferences<
          _$OriginalTextDatabase,
          $OriginalTextTableTable,
          OriginalTextRow
        >,
      ),
      OriginalTextRow,
      PrefetchHooks Function()
    >;
typedef $$OriginalGrammarTableTableCreateCompanionBuilder =
    OriginalGrammarTableCompanion Function({
      Value<int> id,
      required String grammarText,
    });
typedef $$OriginalGrammarTableTableUpdateCompanionBuilder =
    OriginalGrammarTableCompanion Function({
      Value<int> id,
      Value<String> grammarText,
    });

class $$OriginalGrammarTableTableFilterComposer
    extends Composer<_$OriginalTextDatabase, $OriginalGrammarTableTable> {
  $$OriginalGrammarTableTableFilterComposer({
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
}

class $$OriginalGrammarTableTableOrderingComposer
    extends Composer<_$OriginalTextDatabase, $OriginalGrammarTableTable> {
  $$OriginalGrammarTableTableOrderingComposer({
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

class $$OriginalGrammarTableTableAnnotationComposer
    extends Composer<_$OriginalTextDatabase, $OriginalGrammarTableTable> {
  $$OriginalGrammarTableTableAnnotationComposer({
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
}

class $$OriginalGrammarTableTableTableManager
    extends
        RootTableManager<
          _$OriginalTextDatabase,
          $OriginalGrammarTableTable,
          OriginalGrammarRow,
          $$OriginalGrammarTableTableFilterComposer,
          $$OriginalGrammarTableTableOrderingComposer,
          $$OriginalGrammarTableTableAnnotationComposer,
          $$OriginalGrammarTableTableCreateCompanionBuilder,
          $$OriginalGrammarTableTableUpdateCompanionBuilder,
          (
            OriginalGrammarRow,
            BaseReferences<
              _$OriginalTextDatabase,
              $OriginalGrammarTableTable,
              OriginalGrammarRow
            >,
          ),
          OriginalGrammarRow,
          PrefetchHooks Function()
        > {
  $$OriginalGrammarTableTableTableManager(
    _$OriginalTextDatabase db,
    $OriginalGrammarTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OriginalGrammarTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OriginalGrammarTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$OriginalGrammarTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> grammarText = const Value.absent(),
              }) => OriginalGrammarTableCompanion(
                id: id,
                grammarText: grammarText,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String grammarText,
              }) => OriginalGrammarTableCompanion.insert(
                id: id,
                grammarText: grammarText,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OriginalGrammarTableTable, OriginalGrammarRow>(
                    table,
                  ),
                  BaseReferences<
                    _$OriginalTextDatabase,
                    $OriginalGrammarTableTable,
                    OriginalGrammarRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OriginalGrammarTableTableProcessedTableManager =
    ProcessedTableManager<
      _$OriginalTextDatabase,
      $OriginalGrammarTableTable,
      OriginalGrammarRow,
      $$OriginalGrammarTableTableFilterComposer,
      $$OriginalGrammarTableTableOrderingComposer,
      $$OriginalGrammarTableTableAnnotationComposer,
      $$OriginalGrammarTableTableCreateCompanionBuilder,
      $$OriginalGrammarTableTableUpdateCompanionBuilder,
      (
        OriginalGrammarRow,
        BaseReferences<
          _$OriginalTextDatabase,
          $OriginalGrammarTableTable,
          OriginalGrammarRow
        >,
      ),
      OriginalGrammarRow,
      PrefetchHooks Function()
    >;
typedef $$OriginalStrongsTableTableCreateCompanionBuilder =
    OriginalStrongsTableCompanion Function({
      Value<int> id,
      required String code,
      Value<String?> root,
    });
typedef $$OriginalStrongsTableTableUpdateCompanionBuilder =
    OriginalStrongsTableCompanion Function({
      Value<int> id,
      Value<String> code,
      Value<String?> root,
    });

class $$OriginalStrongsTableTableFilterComposer
    extends Composer<_$OriginalTextDatabase, $OriginalStrongsTableTable> {
  $$OriginalStrongsTableTableFilterComposer({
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

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get root => $composableBuilder(
    column: $table.root,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OriginalStrongsTableTableOrderingComposer
    extends Composer<_$OriginalTextDatabase, $OriginalStrongsTableTable> {
  $$OriginalStrongsTableTableOrderingComposer({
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

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get root => $composableBuilder(
    column: $table.root,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OriginalStrongsTableTableAnnotationComposer
    extends Composer<_$OriginalTextDatabase, $OriginalStrongsTableTable> {
  $$OriginalStrongsTableTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get root =>
      $composableBuilder(column: $table.root, builder: (column) => column);
}

class $$OriginalStrongsTableTableTableManager
    extends
        RootTableManager<
          _$OriginalTextDatabase,
          $OriginalStrongsTableTable,
          OriginalStrongsRow,
          $$OriginalStrongsTableTableFilterComposer,
          $$OriginalStrongsTableTableOrderingComposer,
          $$OriginalStrongsTableTableAnnotationComposer,
          $$OriginalStrongsTableTableCreateCompanionBuilder,
          $$OriginalStrongsTableTableUpdateCompanionBuilder,
          (
            OriginalStrongsRow,
            BaseReferences<
              _$OriginalTextDatabase,
              $OriginalStrongsTableTable,
              OriginalStrongsRow
            >,
          ),
          OriginalStrongsRow,
          PrefetchHooks Function()
        > {
  $$OriginalStrongsTableTableTableManager(
    _$OriginalTextDatabase db,
    $OriginalStrongsTableTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OriginalStrongsTableTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OriginalStrongsTableTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$OriginalStrongsTableTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<String?> root = const Value.absent(),
              }) =>
                  OriginalStrongsTableCompanion(id: id, code: code, root: root),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String code,
                Value<String?> root = const Value.absent(),
              }) => OriginalStrongsTableCompanion.insert(
                id: id,
                code: code,
                root: root,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OriginalStrongsTableTable, OriginalStrongsRow>(
                    table,
                  ),
                  BaseReferences<
                    _$OriginalTextDatabase,
                    $OriginalStrongsTableTable,
                    OriginalStrongsRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OriginalStrongsTableTableProcessedTableManager =
    ProcessedTableManager<
      _$OriginalTextDatabase,
      $OriginalStrongsTableTable,
      OriginalStrongsRow,
      $$OriginalStrongsTableTableFilterComposer,
      $$OriginalStrongsTableTableOrderingComposer,
      $$OriginalStrongsTableTableAnnotationComposer,
      $$OriginalStrongsTableTableCreateCompanionBuilder,
      $$OriginalStrongsTableTableUpdateCompanionBuilder,
      (
        OriginalStrongsRow,
        BaseReferences<
          _$OriginalTextDatabase,
          $OriginalStrongsTableTable,
          OriginalStrongsRow
        >,
      ),
      OriginalStrongsRow,
      PrefetchHooks Function()
    >;

class $OriginalTextDatabaseManager {
  final _$OriginalTextDatabase _db;
  $OriginalTextDatabaseManager(this._db);
  $$OriginalVersesTableTableTableManager get originalVersesTable =>
      $$OriginalVersesTableTableTableManager(_db, _db.originalVersesTable);
  $$OriginalWordsTableTableTableManager get originalWordsTable =>
      $$OriginalWordsTableTableTableManager(_db, _db.originalWordsTable);
  $$OriginalTextTableTableTableManager get originalTextTable =>
      $$OriginalTextTableTableTableManager(_db, _db.originalTextTable);
  $$OriginalGrammarTableTableTableManager get originalGrammarTable =>
      $$OriginalGrammarTableTableTableManager(_db, _db.originalGrammarTable);
  $$OriginalStrongsTableTableTableManager get originalStrongsTable =>
      $$OriginalStrongsTableTableTableManager(_db, _db.originalStrongsTable);
}
