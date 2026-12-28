import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';

class FakeGlossRepository implements GlossRepository {
  FakeGlossRepository({
    this.gloss,
    Map<String, GlossResult>? glosses,
    this.direction = ResourceLanguageTextDirection.ltr,
    Map<String, ResourceLanguageTextDirection>? directions,
    this.isMissing,
  }) : glosses = glosses ?? {},
       directions = directions ?? {};

  GlossResult? gloss;
  final Map<String, GlossResult> glosses;
  ResourceLanguageTextDirection direction;
  final Map<String, ResourceLanguageTextDirection> directions;
  bool Function(String langCode)? isMissing;
  bool missing = false;
  bool throwOnGloss = false;
  bool throwOnDirection = false;
  final List<String> glossLangCodes = [];
  final List<String> glossWordIds = [];
  final List<String> directionLangCodes = [];

  @override
  Future<GlossResult?> getGloss(String langCode, String wordId) async {
    glossLangCodes.add(langCode);
    glossWordIds.add(wordId);
    if (throwOnGloss) throw StateError('gloss failure');
    if (missing || (isMissing?.call(langCode) ?? false)) {
      throw ResourceMissingException(ResourceType.gloss, langCode);
    }
    return glosses[wordId] ?? gloss;
  }

  @override
  Future<ResourceLanguageTextDirection> getTextDirection(
    String langCode,
  ) async {
    directionLangCodes.add(langCode);
    if (throwOnDirection) throw StateError('direction failure');
    return directions[langCode] ?? direction;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
