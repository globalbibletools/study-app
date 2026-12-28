import 'package:flutter/gestures.dart';
import 'package:gbt/common/book_name.dart';
import 'package:gbt/common/reference.dart';
import 'package:gbt/common/word.dart';
import 'package:gbt/design/components/windowed_list.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/design/typography.dart';
import 'package:gbt/data/settings_repository.dart';
import 'package:gbt/domains/gloss/gloss_repository.dart';
import 'package:gbt/domains/resources/resource_service.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/reader/ui/reader_view.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/common/word_popup.dart';
import 'package:material_ui/material_ui.dart';

class ParallelVerseData {
  final String bibleId;
  final String badge;
  final String text;
  final TextDirection textDirection;

  const ParallelVerseData({
    required this.bibleId,
    required this.badge,
    required this.text,
    this.textDirection = TextDirection.ltr,
  });
}

class VerseResult {
  const VerseResult({
    required this.reference,
    required this.words,
    required this.highlightedWordIds,
    this.parallelVerses = const [],
  });

  final Reference reference;
  final List<HebrewGreekWord> words;
  final Set<String> highlightedWordIds;
  final List<ParallelVerseData> parallelVerses;

  bool isWordHighlighted(HebrewGreekWord word) =>
      highlightedWordIds.contains(word.id);
}

class VerseResultsList extends StatefulWidget {
  const VerseResultsList({
    super.key,
    required this.loader,
    required this.textDirection,
    this.glossTextDirection = TextDirection.ltr,
    this.glossLangCode,
    this.totalCount,
    this.pageSize = defaultWindowedListPageSize,
  });

  final WindowedListLoader<VerseResult> loader;
  final TextDirection textDirection;
  final TextDirection glossTextDirection;
  final String? glossLangCode;
  final int? totalCount;
  final int pageSize;

  @override
  State<VerseResultsList> createState() => _VerseResultsListState();
}

class _VerseResultsListState extends State<VerseResultsList> {
  late int _totalCount;

  @override
  void initState() {
    super.initState();
    _totalCount = widget.totalCount ?? 0;
  }

  @override
  void didUpdateWidget(covariant VerseResultsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final totalCount = widget.totalCount;
    if (totalCount != null) {
      _totalCount = totalCount;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final textDirection = widget.textDirection;

    return Directionality(
      textDirection: textDirection,
      child: Column(
        children: [
          Center(
            child: Text(
              l10n.resultsCount(_totalCount),
              style: theme.textTheme.headlineSmall,
              textDirection: TextDirection.ltr,
            ),
          ),
          Expanded(
            child: WindowedListView<VerseResult>(
              loader: widget.loader,
              pageSize: widget.pageSize,
              itemKey: (result) => ValueKey(result.reference),
              onTotalCountChanged: (totalCount) {
                if (!mounted || totalCount == _totalCount) return;
                setState(() {
                  _totalCount = totalCount;
                });
              },
              onScrolled: WordPopup.dismissActive,
              onError: (error, stackTrace) {
                log.error(
                  'Error loading verse results',
                  error: error,
                  stackTrace: stackTrace,
                );
              },
              itemBuilder: (context, result) {
                return VerseListItem(
                  result: result,
                  textDirection: textDirection,
                  glossTextDirection: widget.glossTextDirection,
                  glossLangCode: widget.glossLangCode,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class VerseListItem extends StatefulWidget {
  const VerseListItem({
    super.key,
    required this.result,
    required this.textDirection,
    this.glossTextDirection = TextDirection.ltr,
    this.glossLangCode,
    this.highlightColor,
    this.fontSize = 20.0,
  });

  final VerseResult result;
  final TextDirection textDirection;
  final TextDirection glossTextDirection;
  final String? glossLangCode;
  final Color? highlightColor;
  final double fontSize;

  @override
  State<VerseListItem> createState() => _VerseListItemState();
}

class _VerseListItemState extends State<VerseListItem> {
  final List<TapGestureRecognizer> _recognizers = [];
  final _glossRepository = getIt<GlossRepository>();

  void _clearRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  Future<void> _onWordTapped(
    HebrewGreekWord word,
    Offset globalPosition,
  ) async {
    final langCode =
        widget.glossLangCode ?? getIt<SettingsRepository>().glossLang.value;
    GlossResult? gloss;
    try {
      gloss = await _glossRepository.getGloss(langCode, word.id);
    } on ResourceMissingException {
      return;
    }
    if (!mounted || gloss == null || gloss.gloss.isEmpty) return;

    WordPopup.show(
      context: context,
      anchorPosition: globalPosition,
      popup: WordPopup(
        text: gloss.gloss,
        isAiGenerated: gloss.isAiGenerated,
        textDirection: widget.glossTextDirection,
      ),
    );
  }

  void _openPreview() {
    WordPopup.dismissActive();
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            ReaderView.preview(reference: widget.result.reference),
      ),
    );
  }

  String _formatReference(BuildContext context, Reference reference) {
    final bookName = bookNameForId(context, reference.bookId);
    return '$bookName ${reference.chapter}:${reference.verse}';
  }

  TextSpan _buildSpans(BuildContext context) {
    _clearRecognizers();
    const maqaph = '־';
    final theme = Theme.of(context);
    final defaultHighlightColor = theme.colorScheme.primary;
    final verseStyle = context.scriptureTypography.hebrewGreek.headlineSmall!
        .copyWith(fontSize: widget.fontSize);
    final spans = <TextSpan>[];

    for (final word in widget.result.words) {
      final isHighlighted = widget.result.isWordHighlighted(word);
      final color = isHighlighted
          ? (widget.highlightColor ?? defaultHighlightColor)
          : null;
      final text = word.text.endsWith(maqaph) ? word.text : '${word.text} ';

      final recognizer = TapGestureRecognizer()
        ..onTapUp = (details) {
          _onWordTapped(word, details.globalPosition);
        };
      _recognizers.add(recognizer);

      spans.add(
        TextSpan(
          text: text,
          style: verseStyle.copyWith(color: color),
          recognizer: recognizer,
        ),
      );
    }

    return TextSpan(children: spans);
  }

  Widget _buildListTile(
    BuildContext context,
    Widget titleWidget,
    TextSpan verseSpan,
  ) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final hebrewGreekTheme = context.scriptureTypography.hebrewGreek;
    final bibleTheme = context.scriptureTypography.bible;
    return ListTile(
      title: titleWidget,
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(
            verseSpan,
            textDirection: widget.textDirection,
            style: hebrewGreekTheme.headlineSmall!.copyWith(
              fontSize: widget.fontSize,
            ),
          ),
          if (widget.result.parallelVerses.isNotEmpty) ...[
            const SizedBox(height: 8.0),
            for (final parallel in widget.result.parallelVerses)
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: Directionality(
                  textDirection: parallel.textDirection,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          parallel.badge,
                          style: textTheme.labelSmall!.copyWith(
                            fontWeight: TypeScale.bold,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8.0),
                      Expanded(
                        child: Text(
                          parallel.text,
                          textDirection: parallel.textDirection,
                          textAlign: parallel.textDirection == TextDirection.rtl
                              ? TextAlign.right
                              : TextAlign.left,
                          style: bibleTheme.bodyMedium!.copyWith(
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final formattedReference = _formatReference(
      context,
      widget.result.reference,
    );
    final titleWidget = InkWell(
      onTap: _openPreview,
      borderRadius: BorderRadius.circular(4.0),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              formattedReference,
              style: textTheme.titleSmall!.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: 4.0),
            Icon(
              Icons.arrow_outward,
              size: 14.0,
              color: theme.colorScheme.primary.withValues(alpha: 0.7),
            ),
          ],
        ),
      ),
    );

    return _buildListTile(context, titleWidget, _buildSpans(context));
  }
}
