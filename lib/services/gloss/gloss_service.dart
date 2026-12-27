import 'package:gbt/services/gloss/gloss_database.dart';
import 'package:gbt/domains/resources/resource_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/data/settings_repository.dart';

class GlossService {
  final _settings = getIt<SettingsRepository>();
  final _resourceService = getIt<ResourceService>();
  final _resourceRepository = getIt<ResourceRepository>();

  GlossDatabase? _db;
  String? _currentLangCode;
  ResourceLanguage? _currentLanguage;

  GlossService() {
    _resourceService.addResourceChangeListener(
      ResourceType.gloss,
      _onGlossResourceChanged,
    );
  }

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
    final path = await _resourceService.getResourceLocalPath(
      ResourceType.gloss,
      langCode,
    );
    final language = await _resourceRepository.getLanguageForResource(
      ResourceType.gloss,
      langCode,
    );

    await _close();

    _db = await GlossDatabase.open(path);
    _currentLangCode = langCode;
    _currentLanguage = language;
  }

  Future<void> _close() async {
    if (_db != null) {
      await _db!.close();
      _db = null;
      _currentLangCode = null;
      _currentLanguage = null;
    }
  }

  void _onGlossResourceChanged(ResourceType type, String id) {
    if (_currentLangCode == null || id == _currentLangCode) {
      _close();
    }
  }
}
