import 'package:gbt/domains/bible_core/gloss_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';

class FakeGlossQueryService implements GlossQueryService {
  FakeGlossQueryService({
    this.gloss,
    Map<String, Gloss>? glosses,
    this.isMissing,
  }) : glosses = glosses ?? {};

  Gloss? gloss;
  final Map<String, Gloss> glosses;
  bool Function(String langCode)? isMissing;
  bool missing = false;
  bool throwOnGloss = false;
  final List<String> glossLangCodes = [];
  final List<String> glossWordIds = [];

  @override
  Future<Gloss?> getGloss(String langCode, String wordId) async {
    glossLangCodes.add(langCode);
    glossWordIds.add(wordId);
    if (throwOnGloss) throw StateError('gloss failure');
    if (missing || (isMissing?.call(langCode) ?? false)) {
      throw ResourceMissingException(ResourceType.gloss, langCode);
    }
    return glosses[wordId] ?? gloss;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
