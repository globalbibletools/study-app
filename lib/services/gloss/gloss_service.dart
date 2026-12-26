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
  ResourceHandle? _handle;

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
    final handle = await _resourceService.getResourceHandle(
      ResourceType.gloss,
      langCode,
      onChange: (resourceHandle, _) async {
        released = true;
        resourceHandle.close();
        await _close();
      },
    );

    GlossDatabase? opened;
    try {
      final language = await _resourceService.getLanguageForResource(
        ResourceType.gloss,
        langCode,
      );

      if (released) {
        throw ResourceMissingException(ResourceType.gloss, langCode);
      }
      await _close();
      if (released) {
        throw ResourceMissingException(ResourceType.gloss, langCode);
      }
      opened = await GlossDatabase.open(handle.path);
      if (released) {
        throw ResourceMissingException(ResourceType.gloss, langCode);
      }

      _db = opened;
      _handle = handle;
      _currentLangCode = langCode;
      _currentLanguage = language;
      opened = null;
    } catch (_) {
      handle.close();
      if (opened != null) {
        try {
          await opened.close();
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<void> _close() async {
    final handle = _handle;
    _handle = null;
    final db = _db;
    _db = null;
    _currentLangCode = null;
    _currentLanguage = null;
    try {
      if (db != null) {
        await db.close();
      }
    } finally {
      handle?.close();
    }
  }
}
