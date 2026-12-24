import 'package:flutter/services.dart';
import 'package:gbt/design/components/bottom_sheet_header.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/design/components/zoom_wrapper.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/design/spacing.dart';
import 'package:gbt/design/typography.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/services/settings/user_settings.dart';
import 'package:gbt/ui/common/sparkle_icon.dart';
import 'package:gbt/ui/home/word_details_dialog/similar_verses/similar_verses_page.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:gbt/word_details/word_study_view_model.dart';
import 'package:material_ui/material_ui.dart';

class WordStudyBottomSheet extends StatefulWidget {
  const WordStudyBottomSheet({super.key, required this.viewModel});

  final WordStudyViewModel viewModel;

  static Future<void> show(BuildContext context, String wordId) async {
    final l10n = AppLocalizations.of(context)!;
    final messengerViewModel = getIt<MessengerViewModel>();
    WordStudyViewModel viewModel;
    try {
      viewModel = await WordStudyViewModel.create(wordId);
    } catch (error, stackTrace) {
      log.error(
        'Failed to load word details for $wordId',
        error: error,
        stackTrace: stackTrace,
      );
      messengerViewModel.showError(l10n.errorLoadingContent);
      return;
    }

    if (!context.mounted) {
      viewModel.dispose();
      return;
    }

    try {
      await ModalBottomSheet.show<void>(
        context,
        builder: (sheetContext) => WordStudyBottomSheet(viewModel: viewModel),
      );
    } catch (_) {
      viewModel.dispose();
      rethrow;
    }
  }

  @override
  State<WordStudyBottomSheet> createState() => _WordStudyBottomSheetState();
}

class _WordStudyBottomSheetState extends State<WordStudyBottomSheet> {
  late final WordStudyViewModel viewModel;
  final _messenger = getIt<MessengerViewModel>();

  @override
  void initState() {
    super.initState();
    viewModel = widget.viewModel;
  }

  @override
  void dispose() {
    viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, child) {
        return Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(Spacing.md),
                child: ZoomWrapper(
                  initialScale: viewModel.initialFontScale,
                  minScale: UserSettings.minFontScale,
                  maxScale: UserSettings.maxFontScale,
                  onScaleChanged: viewModel.saveFontScale,
                  builder: (context, scale) {
                    final theme = Theme.of(context);
                    final textTheme = theme.textTheme;
                    final hebrewGreekTheme =
                        context.scriptureTypography.hebrewGreek;
                    final bodyStyle = TypeScale.scaled(
                      textTheme.bodyMedium!,
                      scale,
                    );
                    final grammarStyle = TypeScale.scaled(
                      textTheme.bodySmall!,
                      scale,
                    );
                    final boldStyle = bodyStyle.copyWith(
                      fontWeight: TypeScale.bold,
                    );
                    final secondaryStyle = bodyStyle.copyWith(
                      color: textTheme.bodyMedium?.color?.withValues(
                        alpha: 0.9,
                      ),
                    );
                    final lemmaStyle = TypeScale.scaled(
                      hebrewGreekTheme.titleSmall!,
                      scale,
                    );
                    final hasIntro =
                        viewModel.gloss.isNotEmpty ||
                        viewModel.formattedGrammar.isNotEmpty;
                    final hasLexicon = viewModel.lexiconMeanings.isNotEmpty;

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (viewModel.gloss.isNotEmpty) _buildGloss(bodyStyle),
                        if (viewModel.gloss.isNotEmpty &&
                            viewModel.formattedGrammar.isNotEmpty)
                          const SizedBox(height: Spacing.sm),
                        if (viewModel.formattedGrammar.isNotEmpty)
                          _buildGrammar(grammarStyle),
                        if (hasIntro && hasLexicon)
                          const SizedBox(height: Spacing.lg),
                        if (hasLexicon)
                          ..._buildLexicon(
                            bodyStyle,
                            boldStyle,
                            secondaryStyle,
                            grammarStyle,
                            lemmaStyle,
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final prefix = viewModel.word.isEmpty
        ? l10n.wordStudyTitlePrefix
        : '${l10n.wordStudyTitlePrefix} ';

    return BottomSheetHeader(
      title: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: prefix),
            if (viewModel.word.isNotEmpty)
              TextSpan(
                text: viewModel.word,
                style: context.scriptureTypography.hebrewGreek.titleLarge,
              ),
          ],
        ),
        key: const ValueKey('wordStudyTitle'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
        Button.icon(
          icon: Icons.copy,
          onPressed: viewModel.word.isEmpty ? null : _copyWord,
        ),
        Button.icon(icon: Icons.list, onPressed: _openSimilarVerses),
      ],
    );
  }

  Future<void> _copyWord() async {
    if (viewModel.word.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: viewModel.word));
    if (!mounted) return;
    _messenger.showSuccess(AppLocalizations.of(context)!.wordCopied);
  }

  void _openSimilarVerses() {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => SimilarVersesPage(
          word: viewModel.word,
          strongsCode: viewModel.strongsCode,
        ),
      ),
    );
  }

  Widget _buildGrammar(TextStyle style) {
    return SelectableText(
      viewModel.formattedGrammar,
      textAlign: TextAlign.left,
      style: style,
    );
  }

  Widget _buildGloss(TextStyle style) {
    if (viewModel.gloss.isEmpty) {
      return const SizedBox.shrink();
    }

    final gloss = SelectableText(
      viewModel.gloss,
      textAlign: TextAlign.left,
      textDirection: viewModel.glossTextDirection,
      style: style,
    );

    final iconSize = style.fontSize ?? 24;
    final iconColor = Theme.of(context).colorScheme.primary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(
            top: iconSize * ((style.height ?? 1) - 1) / 2,
          ),
          child: viewModel.glossIsAi
              ? SparkleIconWidget(size: iconSize, color: iconColor)
              : Icon(Icons.translate, size: iconSize, color: iconColor),
        ),
        SizedBox(width: iconSize * 0.35),
        Expanded(child: gloss),
      ],
    );
  }

  List<Widget> _buildLexicon(
    TextStyle bodyStyle,
    TextStyle boldStyle,
    TextStyle secondaryStyle,
    TextStyle grammarStyle,
    TextStyle lemmaStyle,
  ) {
    final rows = <Widget>[];
    final meanings = viewModel.lexiconMeanings;
    int oldLemmaId = 0;
    int meaningNumber = 0;
    bool hasLemma = false;
    for (final meaning in meanings) {
      if (meaning.lemmaId != oldLemmaId) {
        if (hasLemma) {
          rows.add(const SizedBox(height: Spacing.lg));
        }
        rows.add(
          Row(
            children: [
              SelectableText(meaning.lemma, style: lemmaStyle),
              const SizedBox(width: Spacing.sm),
              if (meaning.grammar != null)
                SelectableText('(${meaning.grammar})', style: grammarStyle),
            ],
          ),
        );
        rows.add(const SizedBox(height: Spacing.xs));
        oldLemmaId = meaning.lemmaId;
        meaningNumber = 0;
        hasLemma = true;
      } else {
        rows.add(const SizedBox(height: Spacing.xs));
      }
      meaningNumber++;
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText('$meaningNumber. ', style: bodyStyle),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(meaning.glosses, style: boldStyle),
                  const SizedBox(height: Spacing.sm),
                  if (meaning.definitionShort != null)
                    SelectableText(
                      meaning.definitionShort!,
                      style: secondaryStyle,
                    ),
                  if (meaning.definitionShort != null)
                    const SizedBox(height: Spacing.sm),
                  if (meaning.comments != null)
                    SelectableText(meaning.comments!, style: secondaryStyle),
                  if (meaning.comments != null)
                    const SizedBox(height: Spacing.sm),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return rows;
  }
}
