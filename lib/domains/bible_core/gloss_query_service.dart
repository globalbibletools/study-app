import 'package:database_builder/database_builder.dart';
import 'package:gbt/domains/bible_core/gloss.dart';
import 'package:gbt/domains/resources/database_registry.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/logging/log.dart';

export 'package:gbt/domains/bible_core/gloss.dart';

class GlossQueryService {
  final _registry = DatabaseRegistry(ResourceType.gloss);

  Future<Gloss?> getGloss(String langCode, String wordId) {
    return _registry.query(langCode, (database) async {
      try {
        final query =
            '''
          SELECT t.${GlossSchema.textColText} AS gloss,
                 v.${GlossSchema.versesColIsAi} AS is_ai
          FROM ${GlossSchema.versesTable} v
          LEFT JOIN ${GlossSchema.textTable} t
          ON v.${GlossSchema.versesColText} = t.${GlossSchema.textColId}
          WHERE v.${GlossSchema.versesColWordId} = ?
          ''';
        final words = await database.rawQuery(query, [wordId]);
        if (words.isEmpty) return null;

        final text = words.first['gloss'] as String?;
        if (text == null || text.isEmpty) return null;

        final isAi = (words.first['is_ai'] as int? ?? 0) == 1;
        return Gloss(text: text, isAiGenerated: isAi);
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
