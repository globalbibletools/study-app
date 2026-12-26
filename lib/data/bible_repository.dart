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

  final Map<String, Future<_BibleHandle?>> _entries = {};

  Future<({_BibleHandle handle, Future<_BibleHandle?> entry})> _checkout(
    String bibleId,
  ) async {
    while (true) {
      final entry = _entries[bibleId] ?? _startOpen(bibleId);
      final handle = await entry;
      if (handle == null) continue;
      if (!identical(_entries[bibleId], entry)) continue;
      handle.checkout();
      return (handle: handle, entry: entry);
    }
  }

  Future<_BibleHandle?> _startOpen(String bibleId) {
    late final Future<_BibleHandle?> entry;
    entry = _openHandle(bibleId).then<_BibleHandle?>(
      (handle) => handle,
      onError: (Object error, StackTrace stackTrace) {
        if (identical(_entries[bibleId], entry)) {
          _entries.remove(bibleId);
        }
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
    _entries[bibleId] = entry;
    return entry;
  }

  Future<_BibleHandle> _openHandle(String bibleId) async {
    final holder = ResourceFileHolder(() => _invalidate(bibleId));
    final String path;
    try {
      path = await _resourceService.getResourceLocalPath(
        ResourceType.bible,
        bibleId,
        holder: holder,
      );
    } catch (_) {
      _resourceService.unregisterResourceFileHolder(
        ResourceType.bible,
        bibleId,
        holder,
      );
      rethrow;
    }

    try {
      return _BibleHandle(await openDatabase(path, readOnly: true), () {
        _resourceService.unregisterResourceFileHolder(
          ResourceType.bible,
          bibleId,
          holder,
        );
      });
    } catch (_) {
      _resourceService.unregisterResourceFileHolder(
        ResourceType.bible,
        bibleId,
        holder,
      );
      if (!await File(path).exists()) {
        throw ResourceMissingException(ResourceType.bible, bibleId);
      }
      rethrow;
    }
  }

  Future<void> _invalidate(String bibleId) {
    final current = _entries[bibleId];
    if (current == null) return Future.value();

    late final Future<_BibleHandle?> closing;
    closing = current
        .then<_BibleHandle?>((handle) async {
          if (handle != null) {
            await handle.retire();
          }
          return null;
        }, onError: (Object _, StackTrace _) async => null)
        .whenComplete(() {
          if (identical(_entries[bibleId], closing)) {
            _entries.remove(bibleId);
          }
        });
    _entries[bibleId] = closing;
    return closing.then((_) {});
  }

  Future<T> _runQuery<T>(
    String bibleId,
    Future<T> Function(Database database) query,
  ) async {
    final (:handle, :entry) = await _checkout(bibleId);
    try {
      return await query(handle.database);
    } catch (_) {
      final path = handle.database.path;
      if (identical(_entries[bibleId], entry)) {
        unawaited(_invalidate(bibleId));
      }
      if (!await File(path).exists()) {
        throw ResourceMissingException(ResourceType.bible, bibleId);
      }
      rethrow;
    } finally {
      handle.release();
    }
  }

  Future<Map<String, Map<Reference, String>>> getVerses(
    Set<String> bibleIds,
    List<Reference> references,
  ) async {
    if (bibleIds.isEmpty || references.isEmpty) return {};

    final entries = await Future.wait(
      bibleIds.map(
        (bibleId) async =>
            MapEntry(bibleId, await _getVerses(bibleId, references)),
      ),
    );
    return Map.fromEntries(entries);
  }

  Future<Map<Reference, String>> _getVerses(
    String bibleId,
    List<Reference> references,
  ) {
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

class _BibleHandle {
  _BibleHandle(this.database, this._onClose);

  final Database database;
  final void Function() _onClose;
  int _leases = 0;
  bool _retired = false;
  Completer<void>? _drained;
  Future<void>? _closeFuture;

  void checkout() {
    if (_retired) {
      throw StateError('Cannot check out a retired bible handle');
    }
    _leases++;
  }

  void release() {
    assert(_leases > 0);
    _leases--;
    if (_leases == 0) {
      final drained = _drained;
      _drained = null;
      drained?.complete();
    }
  }

  Future<void> retire() {
    _retired = true;
    return _closeFuture ??= _closeWhenDrained();
  }

  Future<void> _closeWhenDrained() async {
    if (_leases > 0) {
      final drained = Completer<void>();
      _drained = drained;
      await drained.future;
    }
    try {
      await database.close();
    } catch (_) {
    } finally {
      _onClose();
    }
  }
}
