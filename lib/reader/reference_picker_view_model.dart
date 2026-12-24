import 'package:flutter/foundation.dart';
import 'package:gbt/common/bible_navigation.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/reader/reference_parser.dart';
import 'package:gbt/services/service_locator.dart';

enum ReferencePickerStage { books, chapters, verses }

class _ReferenceEvaluation {
  const _ReferenceEvaluation({
    required this.books,
    this.book,
    this.chapter,
    this.verse,
    this.invalid = false,
    this.verseRequested = false,
    this.target,
  });

  final List<ReferenceBook> books;
  final ReferenceBook? book;
  final int? chapter;
  final int? verse;
  final bool invalid;
  final bool verseRequested;
  final Reference? target;
}

class ReferencePickerViewModel extends ChangeNotifier {
  ReferencePickerViewModel({
    required this.currentReference,
    required List<ReferenceBook> books,
  }) : _books = List.unmodifiable(books) {
    _evaluation = _evaluate();
  }

  final Reference currentReference;
  final _bibleNavigation = getIt<BibleNavigation>();
  final List<ReferenceBook> _books;

  String _reference = '';
  int? _selectedBookId;
  bool _explicitVerseStage = false;
  late _ReferenceEvaluation _evaluation;

  String get reference => _reference;
  bool get invalid => _evaluation.invalid;
  List<ReferenceBook> get books => _evaluation.books;
  ReferenceBook? get book => _evaluation.book;
  int? get chapter => _evaluation.chapter;
  int? get verse => _evaluation.verse;
  Reference? get target => _evaluation.target;
  bool get canSubmit => _evaluation.target != null;

  ReferencePickerStage get stage {
    final book = _evaluation.book;
    if (book == null) return ReferencePickerStage.books;
    if (_evaluation.chapter != null &&
        (_explicitVerseStage || _evaluation.verseRequested)) {
      return ReferencePickerStage.verses;
    }
    if (_bibleNavigation.getChapterCount(book.id) == 1) {
      return ReferencePickerStage.verses;
    }
    return ReferencePickerStage.chapters;
  }

  int get chapterCount {
    final book = _evaluation.book;
    if (book == null) return 0;
    return _bibleNavigation.getChapterCount(book.id);
  }

  int get verseCount {
    final book = _evaluation.book;
    final chapter = _evaluation.chapter;
    if (book == null || chapter == null) return 0;
    return _bibleNavigation.getVerseCount(book.id, chapter);
  }

  int? get highlightedChapter {
    final parsed = _evaluation.chapter;
    if (parsed != null) return parsed;
    final book = _evaluation.book;
    if (book != null && currentReference.bookId == book.id) {
      return currentReference.chapter;
    }
    return null;
  }

  int? get highlightedVerse {
    final parsed = _evaluation.verse;
    if (parsed != null) return parsed;
    final book = _evaluation.book;
    final chapter = _evaluation.chapter;
    if (book != null &&
        chapter != null &&
        currentReference.bookId == book.id &&
        currentReference.chapter == chapter) {
      return currentReference.verse;
    }
    return null;
  }

  void setReference(String value) {
    if (_reference == value && _selectedBookId == null) return;
    _reference = value;
    _selectedBookId = null;
    _explicitVerseStage = false;
    _recompute();
  }

  void selectBook(int bookId) {
    final book = _bookById(bookId);
    if (book == null) return;
    _selectedBookId = book.id;
    _reference = '${book.name} ';
    _explicitVerseStage = false;
    _recompute();
  }

  void selectChapter(int chapter) {
    final book = _evaluation.book;
    if (book == null) return;
    _selectedBookId = book.id;
    _reference = '${book.name} $chapter:';
    _explicitVerseStage = true;
    _recompute();
  }

  void selectVerse(int verse) {
    final book = _evaluation.book;
    final chapter = _evaluation.chapter;
    if (book == null || chapter == null) return;
    _selectedBookId = book.id;
    _reference = '${book.name} $chapter:$verse';
    _explicitVerseStage = true;
    _recompute();
  }

  bool selectTopMatch() {
    final evaluation = _evaluation;
    if (evaluation.book != null || evaluation.books.isEmpty) return false;
    final parts = parseReferenceParts(_reference);
    if (parts?.bookToken == null || parts!.chapterToken != null) return false;
    selectBook(evaluation.books.first.id);
    return true;
  }

  void goBack() {
    final evaluation = _evaluation;
    final book = evaluation.book;
    if (book == null) return;

    final currentStage = stage;
    if (currentStage == ReferencePickerStage.verses) {
      if (_bibleNavigation.getChapterCount(book.id) == 1) {
        _clearToBooks();
        return;
      }
      if (evaluation.verseRequested && evaluation.chapter != null) {
        _selectedBookId = book.id;
        _reference = '${book.name} ${evaluation.chapter}';
        _explicitVerseStage = false;
        _recompute();
        return;
      }
      _explicitVerseStage = false;
      _recompute();
      return;
    }

    if (currentStage == ReferencePickerStage.chapters) {
      _clearToBooks();
    }
  }

  void _clearToBooks() {
    _reference = '';
    _selectedBookId = null;
    _explicitVerseStage = false;
    _recompute();
  }

  void _recompute() {
    _evaluation = _evaluate();
    notifyListeners();
  }

  ReferenceBook? _bookById(int id) {
    for (final book in _books) {
      if (book.id == id) return book;
    }
    return null;
  }

  bool _isExactBookMatch(ReferenceBook book, String? bookToken) {
    if (bookToken == null) return false;
    return normalizeBookSearch(book.name) == normalizeBookSearch(bookToken);
  }

  _ReferenceEvaluation _evaluate() {
    final trimmed = _reference.trim();
    if (trimmed.isEmpty) {
      return _ReferenceEvaluation(books: _books);
    }

    final parts = parseReferenceParts(_reference);
    if (parts == null) {
      return _ReferenceEvaluation(books: _books, invalid: true);
    }

    final bookToken = parts.bookToken?.trim();
    final filteredBooks = bookToken == null || bookToken.isEmpty
        ? _books
        : findBookMatches(bookToken, _books);

    if (filteredBooks.isEmpty) {
      return const _ReferenceEvaluation(books: [], invalid: true);
    }

    ReferenceBook? resolvedBook;
    if (_selectedBookId != null) {
      resolvedBook = _bookById(_selectedBookId!);
    } else if (filteredBooks.length == 1 ||
        parts.chapterToken != null ||
        _isExactBookMatch(filteredBooks.first, bookToken)) {
      resolvedBook = filteredBooks.first;
    }

    if (resolvedBook == null) {
      return _ReferenceEvaluation(books: filteredBooks);
    }

    final chapterCount = _bibleNavigation.getChapterCount(resolvedBook.id);
    final singleChapter = chapterCount == 1;
    int? chapter;
    var invalid = false;

    if (parts.chapterToken != null) {
      final parsedChapter = int.tryParse(parts.chapterToken!);
      if (parsedChapter == null ||
          parsedChapter < 1 ||
          parsedChapter > chapterCount) {
        invalid = true;
        if (singleChapter) chapter = 1;
      } else {
        chapter = parsedChapter;
      }
    } else if (singleChapter) {
      chapter = 1;
    }

    int? parsedVerse;
    if (chapter != null && !invalid && parts.verseToken != null) {
      final candidate = int.tryParse(parts.verseToken!);
      final verseCount = _bibleNavigation.getVerseCount(
        resolvedBook.id,
        chapter,
      );
      if (candidate == null || candidate < 1 || candidate > verseCount) {
        invalid = true;
      } else {
        parsedVerse = candidate;
      }
    }

    Reference? target;
    if (!invalid && chapter != null) {
      target = Reference(
        bookId: resolvedBook.id,
        chapter: chapter,
        verse: parsedVerse ?? 1,
      );
    }

    return _ReferenceEvaluation(
      books: [resolvedBook],
      book: resolvedBook,
      chapter: chapter,
      verse: parsedVerse,
      invalid: invalid,
      verseRequested: parts.verseToken != null,
      target: target,
    );
  }
}
