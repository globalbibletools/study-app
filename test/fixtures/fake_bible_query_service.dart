import 'dart:async';

import 'package:gbt/domains/bible_core/bible_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:scripture/scripture.dart';

class FakeBibleQueryService implements BibleQueryService {
  FakeBibleQueryService({
    Map<(int, int), List<UsfmLine>>? linesByChapter,
    Map<String, List<UsfmLine>>? linesByBible,
    this.isMissing,
  }) : linesByChapter = linesByChapter ?? const {},
       linesByBible = linesByBible ?? const {};

  final Map<(int, int), List<UsfmLine>> linesByChapter;
  final Map<String, List<UsfmLine>> linesByBible;
  bool Function(String bibleId)? isMissing;
  bool missing = false;
  final Map<(int, int), int> loadCounts = {};
  final List<String> requestedBibleIds = [];
  final List<Completer<List<UsfmLine>>> gates = [];

  @override
  Future<List<UsfmLine>> getChapter(
    String bibleId,
    int bookId,
    int chapter,
  ) async {
    final key = (bookId, chapter);
    loadCounts[key] = (loadCounts[key] ?? 0) + 1;
    requestedBibleIds.add(bibleId);
    if (gates.isNotEmpty) return gates.removeAt(0).future;
    if (missing || (isMissing?.call(bibleId) ?? false)) {
      throw ResourceMissingException(ResourceType.bible, bibleId);
    }
    return linesByBible[bibleId] ?? linesByChapter[key] ?? const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
