import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gbt/domains/settings/settings_repository.dart';
import 'package:gbt/domains/bible_core/gloss_query_service.dart';
import 'package:gbt/domains/resources/resource_query_service.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/services/logging/log.dart';
import 'package:gbt/features/gloss_preview/sparkle_icon.dart';
import 'package:gbt/rxutils/subscription_mixin.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/common/resource_language_text_direction.dart';

class GlossPreview extends StatefulWidget {
  const GlossPreview({
    super.key,
    required this.wordId,
    this.textStyle,
    this.selectable = false,
  });

  final String wordId;
  final TextStyle? textStyle;
  final bool selectable;

  @override
  State<GlossPreview> createState() => _GlossPreviewState();
}

class _GlossPreviewState extends State<GlossPreview> with SubscriptionMixin {
  final _settings = getIt<SettingsRepository>();
  final _resourceQueryService = getIt<ResourceQueryService>();
  final _glossQueryService = getIt<GlossQueryService>();

  late String _langCode;
  Gloss? _gloss;
  ResourceLanguageTextDirection _direction = ResourceLanguageTextDirection.ltr;
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    _langCode = _settings.glossLang.value;
    subscribeListenable(_settings.glossLang, _onGlossLangChanged);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant GlossPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.wordId != oldWidget.wordId) {
      unawaited(_load());
    }
  }

  void _onGlossLangChanged() {
    _langCode = _settings.glossLang.value;
    unawaited(_load());
  }

  Future<void> _load() async {
    final token = ++_loadToken;
    final langCode = _langCode;
    Gloss? gloss;
    try {
      gloss = await _glossQueryService.getGloss(langCode, widget.wordId);
    } on ResourceMissingException {
      gloss = null;
    }
    if (!mounted || token != _loadToken) return;
    if (gloss == null || gloss.text.isEmpty) {
      setState(() {
        _gloss = null;
      });
      return;
    }
    final direction = await _loadTextDirection(langCode);
    if (!mounted || token != _loadToken) return;
    setState(() {
      _gloss = gloss;
      _direction = direction;
    });
  }

  Future<ResourceLanguageTextDirection> _loadTextDirection(
    String langCode,
  ) async {
    try {
      final language = await _resourceQueryService.getLanguageForResource(
        ResourceType.gloss,
        langCode,
      );
      return language?.textDirection ?? ResourceLanguageTextDirection.ltr;
    } catch (e, stackTrace) {
      error(
        'Failed to load language for ${ResourceType.gloss.name} $langCode',
        error: e,
        stackTrace: stackTrace,
      );
      return ResourceLanguageTextDirection.ltr;
    }
  }

  @override
  void dispose() {
    disposeSubscriptions();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gloss = _gloss;
    if (gloss == null || gloss.text.isEmpty) return const SizedBox.shrink();

    final inheritedStyle = DefaultTextStyle.of(context).style;
    final style = inheritedStyle.copyWith(
      fontSize: widget.textStyle?.fontSize ?? inheritedStyle.fontSize,
    );
    final iconSize = style.fontSize ?? 24;
    final iconColor = Theme.of(context).colorScheme.primary;
    final text = widget.selectable
        ? SelectableText(
            gloss.text,
            textAlign: TextAlign.left,
            textDirection: _direction.toTextDirection,
            style: style,
          )
        : Text(
            gloss.text,
            textDirection: _direction.toTextDirection,
            style: style,
          );

    return Row(
      mainAxisSize: widget.selectable ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(
            top: iconSize * ((style.height ?? 1) - 1) / 2,
          ),
          child: gloss.isAiGenerated
              ? SparkleIconWidget(size: iconSize, color: iconColor)
              : Icon(Icons.translate, size: iconSize, color: iconColor),
        ),
        SizedBox(width: iconSize * 0.35),
        if (widget.selectable) Expanded(child: text) else text,
      ],
    );
  }
}
