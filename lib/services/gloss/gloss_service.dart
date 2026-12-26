import 'package:gbt/services/gloss/gloss_database.dart';
import 'package:gbt/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';

class GlossService {
  final _settings = getIt<SettingsRepository>();
  final _resourceService = getIt<ResourceService>();

  GlossDatabase? _db;
  String? _currentLangCode;
  ResourceLanguage? _currentLanguage;
  ResourceFileHolder? _holder;
  String? _holderLangCode;

  Future<bool> glossesExists(String langCode) async {
    return _resourceService.resourceExists(ResourceType.gloss, langCode);
  }

  Future<GlossResult?> glossForId({
    required String wordId,
    bool acquire = true,
  }) async {
    final langCode = _settings.glossLang.value;

    if (_currentLangCode != langCode) {
      try {
        await _openForLang(langCode);
      } on ResourceMissingException {
        if (!acquire) return null;
        try {
          await _resourceService.acquireResource(ResourceType.gloss, langCode);
        } on ResourceAcquisitionException {
          return null;
        }
        try {
          await _openForLang(langCode);
        } on ResourceMissingException {
          return null;
        }
      }
    }

    final textDirection =
        _currentLanguage?.textDirection ?? ResourceLanguageTextDirection.ltr;
    return _db!.getGloss(wordId, textDirection);
  }

  Future<void> _openForLang(String langCode) async {
    var released = false;
    late final ResourceFileHolder holder;
    holder = ResourceFileHolder(() async {
      released = true;
      await _close();
      _resourceService.unregisterResourceFileHolder(
        ResourceType.gloss,
        langCode,
        holder,
      );
    });

    var acquiredPath = false;
    GlossDatabase? opened;
    try {
      final path = await _resourceService.getResourceLocalPath(
        ResourceType.gloss,
        langCode,
        holder: holder,
      );
      acquiredPath = true;
      final language = await _resourceService.getLanguageForResource(
        ResourceType.gloss,
        langCode,
      );

      if (released) {
        throw ResourceMissingException(ResourceType.gloss, langCode);
      }
      await _close();
      opened = await GlossDatabase.open(path);
      if (released) {
        throw ResourceMissingException(ResourceType.gloss, langCode);
      }

      _db = opened;
      _holder = holder;
      _holderLangCode = langCode;
      _currentLangCode = langCode;
      _currentLanguage = language;
      opened = null;
    } catch (_) {
      if (acquiredPath) {
        _resourceService.unregisterResourceFileHolder(
          ResourceType.gloss,
          langCode,
          holder,
        );
      }
      if (opened != null) {
        try {
          await opened.close();
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<void> _close() async {
    final holder = _holder;
    final holderLangCode = _holderLangCode;
    _holder = null;
    _holderLangCode = null;
    if (holder != null && holderLangCode != null) {
      _resourceService.unregisterResourceFileHolder(
        ResourceType.gloss,
        holderLangCode,
        holder,
      );
    }
    final db = _db;
    _db = null;
    _currentLangCode = null;
    _currentLanguage = null;
    if (db != null) {
      await db.close();
    }
  }
}
