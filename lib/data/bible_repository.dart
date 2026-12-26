import 'dart:async';
import 'dart:io';

import 'package:database_builder/database_builder.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart';
import 'package:sqflite/sqflite.dart';

class BibleRepository {
  final _resourceService = getIt<ResourceService>();

  final Map<String, Database> _handles = {};
  final Map<String, String> _paths = {};
  final Map<String, Future<Database>> _pendingOpens = {};
  final Map<String, Future<void>> _pendingCloses = {};
  final Map<String, int> _generations = {};

  BibleRepository() {
    _resourceService.addResourceChangeListener(
      ResourceType.bible,
      _onBibleResourceChanged,
    );
  }

  Future<Database> _handleFor(String bibleId) {
    final existing = _handles[bibleId];
    if (existing != null) return Future.value(existing);

    final pending = _pendingOpens[bibleId];
    if (pending != null) return pending;

    final generation = _generations[bibleId] ?? 0;
    late final Future<Database> future;
    future = _openHandle(bibleId, generation).whenComplete(() {
      if (identical(_pendingOpens[bibleId], future)) {
        _pendingOpens.remove(bibleId);
      }
    });
    _pendingOpens[bibleId] = future;
    return future;
  }

  Future<Database> _openHandle(String bibleId, int generation) async {
    final pendingClose = _pendingCloses[bibleId];
    if (pendingClose != null) {
      await pendingClose;
    }

    final path = await _resourceService.resolveResourceLocalPath(
      ResourceType.bible,
      bibleId,
    );

    final Database database;
    try {
      database = await openDatabase(path, readOnly: true);
    } catch (_) {
      if (!await File(path).exists()) {
        throw ResourceMissingException(ResourceType.bible, bibleId);
      }
      rethrow;
    }

    if ((_generations[bibleId] ?? 0) != generation) {
      await database.close();
      throw ResourceMissingException(ResourceType.bible, bibleId);
    }

    _handles[bibleId] = database;
    _paths[bibleId] = path;
    return database;
  }

  Future<T> _runQuery<T>(
    String bibleId,
    Future<T> Function(Database database) query,
  ) async {
    try {
      final database = await _handleFor(bibleId);
      return await query(database);
    } catch (_) {
      final path = _paths[bibleId];
      _generations[bibleId] = (_generations[bibleId] ?? 0) + 1;
      _pendingOpens.remove(bibleId);
      _dropHandle(bibleId);
      if (path != null && !await File(path).exists()) {
        throw ResourceMissingException(ResourceType.bible, bibleId);
      }
      rethrow;
    }
  }

  void _dropHandle(String bibleId) {
    final handle = _handles.remove(bibleId);
    _paths.remove(bibleId);
    if (handle == null) return;

    final previous = _pendingCloses[bibleId] ?? Future<void>.value();
    late final Future<void> close;
    close = previous
        .then<void>((_) async {
          try {
            await handle.close();
          } catch (_) {}
        })
        .whenComplete(() {
          if (identical(_pendingCloses[bibleId], close)) {
            _pendingCloses.remove(bibleId);
          }
        });
    _pendingCloses[bibleId] = close;
    unawaited(close);
  }

  void _onBibleResourceChanged(ResourceType type, String id) {
    _generations[id] = (_generations[id] ?? 0) + 1;
    _pendingOpens.remove(id);
    _dropHandle(id);
  }

  Future<Map<Reference, String>> getVerses(
    String bibleId,
    List<Reference> references,
  ) async {
    if (references.isEmpty) return {};

    return _runQuery(bibleId, (database) async {
      const excludedFormats = ['s', 's1', 's2', 'ms', 'mr', 'r', 'd', 'rem'];
      final formatPlaceholders = List.filled(
        excludedFormats.length,
        '?',
      ).join(',');
      final chunks = _chunkList(references, 500);
      final results = <Reference, String>{};

      for (final chunk in chunks) {
        final placeholders = List.filled(chunk.length, '?').join(',');
        final packedInts = chunk.map((r) => r.toPackedInt).toList();

        final rows = await database.rawQuery(
          'SELECT ${BibleSchema.colReference}, ${BibleSchema.colText}, ${BibleSchema.colFormat} '
          'FROM ${BibleSchema.bibleTextTable} '
          'WHERE ${BibleSchema.colReference} IN ($placeholders) '
          'AND ${BibleSchema.colFormat} NOT IN ($formatPlaceholders) '
          'ORDER BY ${BibleSchema.colId} ASC',
          [...packedInts, ...excludedFormats],
        );

        for (final row in rows) {
          final packed = row[BibleSchema.colReference] as int;
          final ref = Reference.fromPackedInt(packed);
          final rawText = row[BibleSchema.colText] as String;
          final cleanText = stripParatext(rawText);
          if (cleanText.isEmpty) continue;
          if (results.containsKey(ref)) {
            results[ref] = '${results[ref]} $cleanText';
          } else {
            results[ref] = cleanText;
          }
        }
      }

      return results;
    });
  }

  static final _footnoteRegex = RegExp(r'\\(f|fe|x)\b[\s\S]*?\\(f|fe|x)\*');
  static final _tagRegex = RegExp(r'\\[a-zA-Z0-9]+(\*)?');
  static final _whitespaceRegex = RegExp(r'\s+');

  /// Strips footnotes (\f ...\f*), endnotes (\fe ...\fe*), cross references
  /// (\x ...\x*), and USFM character tags (\add, \wj*, etc.), normalizing whitespace.
  static String stripParatext(String usfm) {
    var content = usfm.replaceAll(_footnoteRegex, '');
    content = content.replaceAll(_tagRegex, '');
    return content.replaceAll(_whitespaceRegex, ' ').trim();
  }

  List<List<T>> _chunkList<T>(List<T> list, int chunkSize) {
    final chunks = <List<T>>[];
    for (var i = 0; i < list.length; i += chunkSize) {
      final end = (i + chunkSize < list.length) ? i + chunkSize : list.length;
      chunks.add(list.sublist(i, end));
    }
    return chunks;
  }

  Future<List<UsfmLine>> getChapter(String bibleId, int bookId, int chapter) {
    return _runQuery(bibleId, (database) async {
      final (lowerBound, upperBound) = _chapterBounds(bookId, chapter);

      final verses = await database.query(
        BibleSchema.bibleTextTable,
        columns: [
          BibleSchema.colReference,
          BibleSchema.colText,
          BibleSchema.colFormat,
        ],
        where:
            '${BibleSchema.colReference} >= ? AND ${BibleSchema.colReference} < ?',
        whereArgs: [lowerBound, upperBound],
        orderBy: '${BibleSchema.colId} ASC',
      );

      return verses.map((verse) {
        final format = verse[BibleSchema.colFormat] as String;
        return UsfmLine(
          bookChapterVerse: verse[BibleSchema.colReference] as int,
          text: verse[BibleSchema.colText] as String,
          format: ParagraphFormat.fromJson(format),
        );
      }).toList();
    });
  }

  (int, int) _chapterBounds(int bookId, int chapter) {
    const int bookMultiplier = 1000000;
    const int chapterMultiplier = 1000;
    final int lowerBound =
        bookId * bookMultiplier + chapter * chapterMultiplier;
    final int upperBound =
        bookId * bookMultiplier + (chapter + 1) * chapterMultiplier;
    return (lowerBound, upperBound);
  }
}
