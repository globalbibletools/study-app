import 'package:unorm_dart/unorm_dart.dart' as unorm;

class ReferenceParts {
  const ReferenceParts({this.bookToken, this.chapterToken, this.verseToken});

  final String? bookToken;
  final String? chapterToken;
  final String? verseToken;
}

class ReferenceBook {
  const ReferenceBook({required this.id, required this.name});

  final int id;
  final String name;
}

final _referenceRegex = RegExp(
  r'^(.+?)(?:[.]?\s*(\d+)(?:([:.,]|\s)(\d+))?)?[;:.,]?$',
);

ReferenceParts? parseReferenceParts(String reference) {
  final trimmed = reference.trim();
  if (trimmed.isEmpty) return null;
  final match = _referenceRegex.firstMatch(trimmed);
  if (match == null) return null;
  return ReferenceParts(
    bookToken: match.group(1),
    chapterToken: match.group(2),
    verseToken: match.group(4),
  );
}

final _combiningMarks = RegExp(r'[\u0300-\u036f]');

String normalizeBookSearch(String input) {
  if (input.isEmpty) return '';
  var normalized = unorm.nfd(input);
  normalized = normalized.replaceAll(_combiningMarks, '');
  return normalized.toLowerCase();
}

List<ReferenceBook> findBookMatches(String input, List<ReferenceBook> books) {
  final normalizedInput = normalizeBookSearch(input.trim());
  if (normalizedInput.isEmpty) return List.of(books);

  final scored = <({ReferenceBook book, int score, int index})>[];

  for (var bookIndex = 0; bookIndex < books.length; bookIndex++) {
    final book = books[bookIndex];
    final searchKey = normalizeBookSearch(book.name);
    if (!searchKey.startsWith(normalizedInput[0])) continue;

    var score = 0;
    var lastIndex = -1;
    var isMatch = true;

    for (var i = 0; i < normalizedInput.length; i++) {
      final char = normalizedInput[i];
      final index = searchKey.indexOf(char, lastIndex + 1);
      if (index == -1) {
        isMatch = false;
        break;
      }
      score += index;
      lastIndex = index;
    }

    if (isMatch) {
      scored.add((book: book, score: score, index: bookIndex));
    }
  }

  scored.sort((a, b) {
    final scoreComparison = a.score.compareTo(b.score);
    if (scoreComparison != 0) return scoreComparison;
    return a.index.compareTo(b.index);
  });

  return [for (final match in scored) match.book];
}
