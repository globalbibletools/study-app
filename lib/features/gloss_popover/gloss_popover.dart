import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/rxutils/subscription_mixin.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/common/resource_language_text_direction.dart';
import 'package:gbt/features/gloss_popover/word_popup.dart';

class GlossPopover {
  static _Binding? _binding;

  static Future<void> show({
    required BuildContext context,
    required String wordId,
    required Offset anchorPosition,
    bool acquire = false,
  }) async {
    final popup = await resolve(wordId: wordId, acquire: acquire);
    if (popup == null || !context.mounted) return;
    WordPopup.show(
      context: context,
      anchorPosition: anchorPosition,
      popup: popup,
    );
  }

  static Future<WordPopup?> resolve({
    required String wordId,
    bool acquire = false,
  }) {
    return _currentBinding().resolve(wordId: wordId, acquire: acquire);
  }

  static _Binding _currentBinding() {
    final existing = _binding;
    if (existing != null && existing.isCurrent) return existing;
    existing?.dispose();
    final binding = _Binding();
    _binding = binding;
    return binding;
  }
}

class _Binding with SubscriptionMixin {
  _Binding() {
    _langCode = _settings.glossLang.value;
    subscribeListenable(_settings.glossLang, _onGlossLangChanged);
  }

  final _settings = getIt<SettingsRepository>();
  final _resourceService = getIt<ResourceService>();
  final _glossRepository = getIt<GlossRepository>();
  late String _langCode;
  Future<ResourceLanguageTextDirection>? _directionFuture;

  bool get isCurrent =>
      identical(_settings, getIt<SettingsRepository>()) &&
      identical(_resourceService, getIt<ResourceService>()) &&
      identical(_glossRepository, getIt<GlossRepository>());

  void _onGlossLangChanged() {
    _langCode = _settings.glossLang.value;
    _directionFuture = null;
  }

  Future<ResourceLanguageTextDirection> _directionFor(String langCode) {
    if (_langCode != langCode) {
      return _resourceService.getTextDirection(ResourceType.gloss, langCode);
    }
    return _directionFuture ??= _resourceService.getTextDirection(
      ResourceType.gloss,
      langCode,
    );
  }

  Future<WordPopup?> resolve({
    required String wordId,
    required bool acquire,
  }) async {
    final langCode = _langCode;
    Gloss? gloss;
    try {
      gloss = await _glossRepository.getGloss(langCode, wordId);
    } on ResourceMissingException {
      if (!acquire) return null;
      try {
        await _resourceService.acquireResource(ResourceType.gloss, langCode);
      } on ResourceAcquisitionException {
        return null;
      }
      try {
        gloss = await _glossRepository.getGloss(langCode, wordId);
      } on ResourceMissingException {
        return null;
      }
    }
    if (gloss == null || gloss.text.isEmpty) return null;
    final direction = await _directionFor(langCode);
    return WordPopup(
      text: gloss.text,
      isAiGenerated: gloss.isAiGenerated,
      textDirection: direction.toTextDirection,
    );
  }

  void dispose() => disposeSubscriptions();
}
