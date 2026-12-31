import 'package:drift/drift.dart';
import 'package:gbt/domains/bible_core/gloss.dart';
import 'package:gbt/domains/bible_core/gloss_database.dart';
import 'package:gbt/domains/resources/database_registry.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/logging/log.dart';

export 'package:gbt/domains/bible_core/gloss.dart';

class GlossQueryService {
  GlossQueryService({DatabaseRegistry<GlossDatabase>? registry})
    : _registry =
          registry ??
          DatabaseRegistry(ResourceType.gloss, GlossDatabase.openReadOnly);

  final DatabaseRegistry<GlossDatabase> _registry;

  Future<Gloss?> getGloss(String langCode, String wordId) {
    return _registry.query(langCode, (database) async {
      try {
        final verses = database.glossVersesTable;
        final text = database.glossTextTable;
        final query = database.select(verses).join([
          leftOuterJoin(text, text.id.equalsExp(verses.textId)),
        ])..where(verses.wordId.equals(wordId));
        final words = await query.get();
        if (words.isEmpty) return null;

        final row = words.first;
        final glossText = row.readTableOrNull(text)?.glossText;
        if (glossText == null || glossText.isEmpty) return null;

        final isAi = row.readTable(verses).isAi == 1;
        return Gloss(text: glossText, isAiGenerated: isAi);
      } catch (e, s) {
        error(
          'Error getting gloss for wordId $wordId',
          error: e,
          stackTrace: s,
        );
        rethrow;
      }
    });
  }
}
