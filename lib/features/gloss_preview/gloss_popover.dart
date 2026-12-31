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

class GlossPopover extends StatefulWidget {
  const GlossPopover({
    super.key,
    required this.wordId,
    required this.anchorPosition,
    required this.textStyle,
    required this.topPadding,
    this.acquire = false,
    this.onDismiss,
  });

  final String wordId;
  final Offset anchorPosition;
  final TextStyle textStyle;
  final double topPadding;
  final bool acquire;
  final VoidCallback? onDismiss;

  static OverlayEntry? _activeEntry;
  static _PopoverBinding? _binding;

  static void dismissActive() {
    _activeEntry?.remove();
    _activeEntry = null;
  }

  static _PopoverBinding _sharedBinding() {
    final settings = getIt<SettingsRepository>();
    final resourceQueryService = getIt<ResourceQueryService>();
    final existing = _binding;
    if (existing != null &&
        identical(existing.settings, settings) &&
        identical(existing.resourceQueryService, resourceQueryService)) {
      return existing;
    }
    existing?.dispose();
    final binding = _PopoverBinding();
    _binding = binding;
    return binding;
  }

  static void show({
    required BuildContext context,
    required String wordId,
    required Offset anchorPosition,
    bool acquire = false,
    VoidCallback? onDismiss,
  }) {
    dismissActive();

    final overlayState = Overlay.maybeOf(context);
    if (overlayState == null) return;

    final theme = Theme.of(context);
    final topPadding = MediaQuery.paddingOf(context).top;
    final textStyle = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontFamily: 'sbl',
        fontSize: 14.0,
        color: theme.colorScheme.onInverseSurface,
      ),
    );

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) {
        return GlossPopover(
          wordId: wordId,
          anchorPosition: anchorPosition,
          textStyle: textStyle,
          topPadding: topPadding,
          acquire: acquire,
          onDismiss: onDismiss,
        );
      },
    );

    _activeEntry = entry;
    overlayState.insert(entry);
  }

  @override
  State<GlossPopover> createState() => _GlossPopoverState();
}

class _PopoverBinding with SubscriptionMixin {
  _PopoverBinding() {
    _langCode = settings.glossLang.value;
    subscribeListenable(settings.glossLang, _onGlossLangChanged);
    _directionFuture = _refreshDirection();
  }

  final settings = getIt<SettingsRepository>();
  final resourceQueryService = getIt<ResourceQueryService>();
  late String _langCode;
  ResourceLanguageTextDirection _direction = ResourceLanguageTextDirection.ltr;
  Future<ResourceLanguageTextDirection>? _directionFuture;

  String get langCode => _langCode;

  void _onGlossLangChanged() {
    _langCode = settings.glossLang.value;
    _directionFuture = _refreshDirection();
  }

  Future<ResourceLanguageTextDirection> _refreshDirection() async {
    final langCode = _langCode;
    final direction = await _directionFor(langCode);
    if (_langCode == langCode) {
      _direction = direction;
    }
    return direction;
  }

  Future<ResourceLanguageTextDirection> directionFor(String langCode) async {
    if (_langCode == langCode) {
      await (_directionFuture ??= _refreshDirection());
      return _direction;
    }
    return _directionFor(langCode);
  }

  Future<ResourceLanguageTextDirection> _directionFor(String langCode) async {
    try {
      final language = await resourceQueryService.getLanguageForResource(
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

  void dispose() => disposeSubscriptions();
}

class _GlossPopoverState extends State<GlossPopover> {
  final _glossQueryService = getIt<GlossQueryService>();
  late final _PopoverBinding _binding;
  late String _langCode;
  Gloss? _gloss;
  ResourceLanguageTextDirection _direction = ResourceLanguageTextDirection.ltr;
  Timer? _timer;
  bool _allowDismissOnTapOutside = false;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _binding = GlossPopover._sharedBinding();
    _langCode = _binding.langCode;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _allowDismissOnTapOutside = true;
    });
    _timer = Timer(const Duration(seconds: 3), _dismiss);
    unawaited(_load());
  }

  Future<void> _load() async {
    final langCode = _langCode;
    Gloss? gloss;
    try {
      gloss = await _glossQueryService.getGloss(langCode, widget.wordId);
    } on ResourceMissingException {
      if (!widget.acquire) {
        _dismiss();
        return;
      }
      try {
        await getIt<ResourceService>().acquireResource(
          ResourceType.gloss,
          langCode,
        );
      } on ResourceAcquisitionException {
        _dismiss();
        return;
      }
      try {
        gloss = await _glossQueryService.getGloss(langCode, widget.wordId);
      } on ResourceMissingException {
        _dismiss();
        return;
      }
    }
    if (gloss == null || gloss.text.isEmpty) {
      _dismiss();
      return;
    }
    final direction = await _binding.directionFor(langCode);
    if (!mounted || _dismissed) return;
    setState(() {
      _gloss = gloss;
      _direction = direction;
    });
  }

  void _dismiss() {
    if (_dismissed) return;
    _dismissed = true;
    GlossPopover.dismissActive();
    widget.onDismiss?.call();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gloss = _gloss;
    final inheritedStyle = widget.textStyle;
    final iconSize = inheritedStyle.fontSize ?? 20;
    final iconColor = theme.colorScheme.primary;
    final content = gloss == null || gloss.text.isEmpty
        ? const SizedBox.shrink()
        : Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(
                  top: iconSize * ((inheritedStyle.height ?? 1) - 1) / 2,
                ),
                child: gloss.isAiGenerated
                    ? SparkleIconWidget(size: iconSize, color: iconColor)
                    : Icon(Icons.translate, size: iconSize, color: iconColor),
              ),
              SizedBox(width: iconSize * 0.35),
              Text(
                gloss.text,
                textDirection: _direction.toTextDirection,
                style: inheritedStyle,
              ),
            ],
          );

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              if (!_allowDismissOnTapOutside) return;
              _dismiss();
            },
          ),
        ),
        CustomSingleChildLayout(
          delegate: _GlossPopoverPositionDelegate(
            anchorPosition: widget.anchorPosition,
            topPadding: widget.topPadding,
          ),
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.inverseSurface,
                borderRadius: BorderRadius.circular(8.0),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black38,
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: DefaultTextStyle(style: widget.textStyle, child: content),
            ),
          ),
        ),
      ],
    );
  }
}

class _GlossPopoverPositionDelegate extends SingleChildLayoutDelegate {
  const _GlossPopoverPositionDelegate({
    required this.anchorPosition,
    required this.topPadding,
  });

  final Offset anchorPosition;
  final double topPadding;

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    double x = anchorPosition.dx - childSize.width / 2;
    if (x < 16.0) x = 16.0;
    if (x + childSize.width > size.width - 16.0) {
      x = size.width - 16.0 - childSize.width;
    }

    double y = anchorPosition.dy - childSize.height - 8.0;
    if (y < topPadding + 16.0) {
      y = anchorPosition.dy + 24.0;
    }
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(covariant _GlossPopoverPositionDelegate oldDelegate) {
    return oldDelegate.anchorPosition != anchorPosition ||
        oldDelegate.topPadding != topPadding;
  }
}
