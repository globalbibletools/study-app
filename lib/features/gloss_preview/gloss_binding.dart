import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/rxutils/subscription_mixin.dart';
import 'package:gbt/services/service_locator.dart';

class GlossBinding extends ChangeNotifier with SubscriptionMixin {
  GlossBinding({required this.wordId, required this.acquire}) {
    _langCode = _settings.glossLang.value;
    subscribeListenable(_settings.glossLang, _onGlossLangChanged);
    unawaited(_load());
  }

  final String wordId;
  final bool acquire;
  final _settings = getIt<SettingsRepository>();
  final _resourceService = getIt<ResourceService>();
  final _glossRepository = getIt<GlossRepository>();
  final Map<String, ResourceLanguageTextDirection> _directions = {};

  late String _langCode;
  Gloss? _gloss;
  Gloss? get gloss => _gloss;

  ResourceLanguageTextDirection _direction = ResourceLanguageTextDirection.ltr;
  ResourceLanguageTextDirection get direction => _direction;

  bool _loaded = false;
  bool get loaded => _loaded;

  int _loadToken = 0;
  bool _disposed = false;

  void _onGlossLangChanged() {
    _directions.clear();
    _langCode = _settings.glossLang.value;
    unawaited(_load());
  }

  Future<Gloss?> _fetchGloss(String langCode) async {
    try {
      return await _glossRepository.getGloss(langCode, wordId);
    } on ResourceMissingException {
      if (!acquire) return null;
      try {
        await _resourceService.acquireResource(ResourceType.gloss, langCode);
      } on ResourceAcquisitionException {
        return null;
      }
      try {
        return await _glossRepository.getGloss(langCode, wordId);
      } on ResourceMissingException {
        return null;
      }
    }
  }

  Future<ResourceLanguageTextDirection> _directionFor(String langCode) async {
    final cached = _directions[langCode];
    if (cached != null) return cached;
    final direction = await _resourceService.getTextDirection(
      ResourceType.gloss,
      langCode,
    );
    _directions[langCode] = direction;
    return direction;
  }

  Future<void> _load() async {
    final token = ++_loadToken;
    final langCode = _langCode;
    final gloss = await _fetchGloss(langCode);
    if (_disposed || token != _loadToken) return;
    if (gloss == null || gloss.text.isEmpty) {
      _gloss = null;
      _loaded = true;
      notifyListeners();
      return;
    }
    final direction = await _directionFor(langCode);
    if (_disposed || token != _loadToken) return;
    _gloss = gloss;
    _direction = direction;
    _loaded = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    disposeSubscriptions();
    super.dispose();
  }
}
