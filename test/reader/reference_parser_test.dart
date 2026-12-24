import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/reader/reference_parser.dart';

void main() {
  group('parseReferenceParts', () {
    test('parses book, chapter, and verse', () {
      final parts = parseReferenceParts('John 3:16');

      expect(parts, isNotNull);
      expect(parts!.bookToken, 'John');
      expect(parts.chapterToken, '3');
      expect(parts.verseToken, '16');
    });

    test('parses a book and chapter without a verse', () {
      final parts = parseReferenceParts('John 3');

      expect(parts, isNotNull);
      expect(parts!.bookToken, 'John');
      expect(parts.chapterToken, '3');
      expect(parts.verseToken, isNull);
    });

    test('parses book names containing numbers and whitespace', () {
      final parts = parseReferenceParts('1 John 3:16');

      expect(parts, isNotNull);
      expect(parts!.bookToken, '1 John');
      expect(parts.chapterToken, '3');
      expect(parts.verseToken, '16');
    });

    test('accepts platform-style chapter and verse separators', () {
      for (final reference in ['John 3.16', 'John 3,16', 'John 3 16']) {
        final parts = parseReferenceParts(reference);
        expect(parts, isNotNull, reason: reference);
        expect(parts!.bookToken, 'John', reason: reference);
        expect(parts.chapterToken, '3', reason: reference);
        expect(parts.verseToken, '16', reason: reference);
      }
    });

    test('treats trailing separators as a chapter reference', () {
      for (final reference in ['John 3:', 'John 3.']) {
        final parts = parseReferenceParts(reference);
        expect(parts, isNotNull, reason: reference);
        expect(parts!.bookToken, 'John', reason: reference);
        expect(parts.chapterToken, '3', reason: reference);
        expect(parts.verseToken, isNull, reason: reference);
      }
    });

    test('trims references and trailing punctuation', () {
      final parts = parseReferenceParts('  John 3:16; ');

      expect(parts, isNotNull);
      expect(parts!.bookToken, 'John');
      expect(parts.chapterToken, '3');
      expect(parts.verseToken, '16');
    });

    test('parses a book token without chapter or verse', () {
      final parts = parseReferenceParts('John ');

      expect(parts, isNotNull);
      expect(parts!.bookToken, 'John');
      expect(parts.chapterToken, isNull);
      expect(parts.verseToken, isNull);
    });

    test('returns null for empty input', () {
      expect(parseReferenceParts(''), isNull);
      expect(parseReferenceParts('   '), isNull);
    });
  });

  group('findBookMatches', () {
    final books = [
      const ReferenceBook(id: 1, name: 'Genesis'),
      const ReferenceBook(id: 2, name: 'Gênesis'),
      const ReferenceBook(id: 29, name: 'Joel'),
      const ReferenceBook(id: 32, name: 'Jonah'),
      const ReferenceBook(id: 43, name: 'John'),
      const ReferenceBook(id: 45, name: 'João'),
      const ReferenceBook(id: 62, name: '1 John'),
      const ReferenceBook(id: 63, name: '2 John'),
    ];

    test('normalizes diacritics when matching localized names', () {
      expect(findBookMatches('genesis', books).map((b) => b.id), [1, 2]);
      expect(findBookMatches('gênesis', books).map((b) => b.id), [1, 2]);
      expect(findBookMatches('joao', books).map((b) => b.id), [45]);
    });

    test('sorts matches by likelihood', () {
      final matches = findBookMatches('joh', books).map((b) => b.id);

      expect(matches, [43, 32]);
    });

    test('ranks better subsequence matches first', () {
      final matches = findBookMatches('jhn', books).map((b) => b.id);

      expect(matches, [43]);
    });

    test('lists close matches in score order', () {
      final matches = findBookMatches('jo', books).map((b) => b.id);

      expect(matches, [29, 32, 43, 45]);
      expect(matches, isNot(contains(1)));
    });

    test('returns no matches for unknown input', () {
      expect(findBookMatches('zzz', books), isEmpty);
    });

    test('returns all books for empty input', () {
      expect(findBookMatches('', books), books);
    });
  });
}
