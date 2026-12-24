import 'package:flutter/services.dart';
import 'package:gbt/design/components/bottom_sheet_header.dart';
import 'package:gbt/design/components/modal_bottom_sheet.dart';
import 'package:gbt/design/components/zoom_wrapper.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/design/typography.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/logging/log.dart' as log;
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/common/sparkle_icon.dart';
import 'package:gbt/ui/home/word_details_dialog/similar_verses/similar_verses_page.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:gbt/word_details/word_study_view_model.dart';
import 'package:material_ui/material_ui.dart';

class WordStudyBottomSheet extends StatefulWidget {
  const WordStudyBottomSheet({super.key, required this.viewModel});

  final WordStudyViewModel viewModel;

  static Future<void> navigateTo(BuildContext context, String wordId) async {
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
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    if (viewModel.formattedGrammar.isNotEmpty) _buildGrammar(),
                    _buildGloss(),
                    _buildLexiconSection(context),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return BottomSheetHeader(
      title: Text(
        viewModel.word,
        key: const ValueKey('wordStudyTitle'),
        textDirection: viewModel.isRtl ? TextDirection.rtl : TextDirection.ltr,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.scriptureTypography.hebrewGreek.titleLarge,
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

  Widget _buildGrammar() {
    return SelectableText(
      viewModel.formattedGrammar,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall,
    );
  }

  Widget _buildGloss() {
    if (viewModel.gloss.isEmpty) {
      return const SizedBox.shrink();
    }

    final style = Theme.of(context).textTheme.bodyMedium!;
    if (!viewModel.glossIsAi) {
      return FittedBox(
        child: SelectableText(
          viewModel.gloss,
          textAlign: TextAlign.center,
          textDirection: viewModel.glossTextDirection,
          style: style,
        ),
      );
    }

    final iconSize = style.fontSize ?? 24;
    return FittedBox(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: viewModel.glossTextDirection,
        children: [
          SparkleIconWidget(
            size: iconSize,
            color: Theme.of(context).colorScheme.primary,
          ),
          SizedBox(width: iconSize * 0.35),
          SelectableText(
            viewModel.gloss,
            textAlign: TextAlign.center,
            textDirection: viewModel.glossTextDirection,
            style: style,
          ),
        ],
      ),
    );
  }

  Widget _buildLexiconSection(BuildContext context) {
    return ZoomWrapper(
      initialScale: viewModel.initialFontScale,
      onScaleChanged: viewModel.saveFontScale,
      builder: (context, scale) {
        final theme = Theme.of(context);
        final textTheme = theme.textTheme;
        final hebrewGreekTheme = context.scriptureTypography.hebrewGreek;
        final bodyStyle = TypeScale.scaled(textTheme.bodyMedium!, scale);
        final boldStyle = bodyStyle.copyWith(fontWeight: TypeScale.bold);
        final secondaryStyle = bodyStyle.copyWith(
          color: textTheme.bodyMedium?.color?.withValues(alpha: 0.9),
        );
        final lemmaStyle = TypeScale.scaled(
          hebrewGreekTheme.bodyMedium!,
          scale,
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _buildLexicon(
            bodyStyle,
            boldStyle,
            secondaryStyle,
            lemmaStyle,
          ),
        );
      },
    );
  }

  List<Widget> _buildLexicon(
    TextStyle bodyStyle,
    TextStyle boldStyle,
    TextStyle secondaryStyle,
    TextStyle lemmaStyle,
  ) {
    final rows = <Widget>[];
    final meanings = viewModel.lexiconMeanings;
    int oldLemmaId = 0;
    int meaningNumber = 0;
    for (final meaning in meanings) {
      if (meaning.lemmaId != oldLemmaId) {
        rows.add(
          Row(
            children: [
              SelectableText(meaning.lemma, style: lemmaStyle),
              SizedBox(width: 8),
              if (meaning.grammar != null)
                SelectableText('(${meaning.grammar})', style: secondaryStyle),
            ],
          ),
        );
        rows.add(const SizedBox(height: 8));
        oldLemmaId = meaning.lemmaId;
        meaningNumber = 0;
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
                  const SizedBox(height: 8),
                  if (meaning.definitionShort != null)
                    SelectableText(
                      meaning.definitionShort!,
                      style: secondaryStyle,
                    ),
                  if (meaning.definitionShort != null)
                    const SizedBox(height: 8),
                  if (meaning.comments != null)
                    SelectableText(meaning.comments!, style: secondaryStyle),
                  if (meaning.comments != null) const SizedBox(height: 8),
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
