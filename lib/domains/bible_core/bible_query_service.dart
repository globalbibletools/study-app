import 'package:drift/drift.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/domains/bible_core/bible_database.dart';
import 'package:gbt/domains/resources/database_registry.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:scripture/scripture.dart';
import 'package:scripture/scripture_core.dart';

class BibleQueryService {
  BibleQueryService({DatabaseRegistry<BibleDatabase>? registry})
    : _registry =
          registry ??
          DatabaseRegistry(ResourceType.bible, BibleDatabase.openReadOnly);

  final DatabaseRegistry<BibleDatabase> _registry;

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
    return _registry.query(bibleId, (database) async {
      const excludedFormats = ['s', 's1', 's2', 'ms', 'mr', 'r', 'd', 'rem'];
      final chunks = _chunkList(references, 500);
      final results = <Reference, String>{};

      for (final chunk in chunks) {
        final packedInts = chunk.map((r) => r.toPackedInt).toList();
        final table = database.bibleTextTable;
        final rows =
            await (database.select(table)
                  ..where(
                    (row) =>
                        row.reference.isIn(packedInts) &
                        row.format.isNotIn(excludedFormats),
                  )
                  ..orderBy([(row) => OrderingTerm.asc(row.id)]))
                .get();

        for (final row in rows) {
          final ref = Reference.fromPackedInt(row.reference);
          final cleanText = stripParatext(row.verseText);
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
    return _registry.query(bibleId, (database) async {
      final (lowerBound, upperBound) = _chapterBounds(bookId, chapter);
      final table = database.bibleTextTable;

      final verses =
          await (database.select(table)
                ..where(
                  (row) =>
                      row.reference.isBiggerOrEqualValue(lowerBound) &
                      row.reference.isSmallerThanValue(upperBound),
                )
                ..orderBy([(row) => OrderingTerm.asc(row.id)]))
              .get();

      return verses.map((verse) {
        return UsfmLine(
          bookChapterVerse: verse.reference,
          text: verse.verseText,
          format: ParagraphFormat.fromJson(verse.format),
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
