import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/features/gloss_preview/sparkle_icon.dart';
import 'package:gbt/rxutils/subscription_mixin.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/common/resource_language_text_direction.dart';

class GlossPreview extends StatefulWidget {
  const GlossPreview({
    super.key,
    required this.wordId,
    this.acquire = false,
    this.textStyle,
    this.selectable = false,
    this.onEmpty,
  });

  final String wordId;
  final bool acquire;
  final TextStyle? textStyle;
  final bool selectable;
  final VoidCallback? onEmpty;

  @override
  State<GlossPreview> createState() => _GlossPreviewState();
}

class _GlossPreviewState extends State<GlossPreview> with SubscriptionMixin {
  final _settings = getIt<SettingsRepository>();
  final _resourceService = getIt<ResourceService>();
  final _glossRepository = getIt<GlossRepository>();
  final Map<String, ResourceLanguageTextDirection> _directions = {};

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
    if (widget.wordId != oldWidget.wordId ||
        widget.acquire != oldWidget.acquire) {
      unawaited(_load());
    }
  }

  void _onGlossLangChanged() {
    _directions.clear();
    _langCode = _settings.glossLang.value;
    unawaited(_load());
  }

  Future<Gloss?> _fetchGloss(String langCode) async {
    try {
      return await _glossRepository.getGloss(langCode, widget.wordId);
    } on ResourceMissingException {
      if (!widget.acquire) return null;
      try {
        await _resourceService.acquireResource(ResourceType.gloss, langCode);
      } on ResourceAcquisitionException {
        return null;
      }
      try {
        return await _glossRepository.getGloss(langCode, widget.wordId);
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
    if (gloss == null || gloss.text.isEmpty) {
      if (!mounted || token != _loadToken) return;
      if (_gloss != null) {
        setState(() {
          _gloss = null;
        });
      }
      widget.onEmpty?.call();
      return;
    }
    final direction = await _directionFor(langCode);
    if (!mounted || token != _loadToken) return;
    setState(() {
      _gloss = gloss;
      _direction = direction;
    });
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
