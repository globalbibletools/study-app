import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:gbt/design/components/zoom_wrapper.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/design/typography.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/services/service_locator.dart';
import 'package:gbt/ui/common/sparkle_icon.dart';
import 'package:gbt/ui/home/word_details_dialog/similar_verses/similar_verses_page.dart';
import 'package:gbt/ui/messaging/messenger_view_model.dart';
import 'package:gbt/word_details/model.dart';
import 'package:gbt/word_details/word_study_view_model.dart';
import 'package:material_ui/material_ui.dart';

class WordStudyView extends StatefulWidget {
  const WordStudyView({super.key, required this.viewModel});

  final WordStudyViewModel viewModel;

  @override
  State<WordStudyView> createState() => _WordStudyViewState();
}

class _WordStudyViewState extends State<WordStudyView> {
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
        final wordDetails = viewModel.wordDetails;

        return Scaffold(
          appBar: _buildAppBar(context, wordDetails),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    if (wordDetails.grammar.isNotEmpty)
                      _buildGrammar(wordDetails),
                    _buildGloss(wordDetails),
                    _buildLexiconSection(context),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    WordDetails wordDetails,
  ) {
    return AppBar(
      centerTitle: true,
      leading: Button.icon(
        icon: Icons.arrow_back,
        text: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      title: GestureDetector(
        onTap: wordDetails.word.isEmpty ? null : () => _copyWord(wordDetails),
        child: Text(
          wordDetails.word,
          key: const ValueKey('wordStudyTitle'),
          textDirection: wordDetails.isRtl
              ? TextDirection.rtl
              : TextDirection.ltr,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.scriptureTypography.hebrewGreek.titleLarge,
        ),
      ),
      actions: [
        Button.icon(
          icon: Icons.list,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SimilarVersesPage(word: wordDetails),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _copyWord(WordDetails wordDetails) async {
    if (wordDetails.word.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: wordDetails.word));
    if (!mounted) return;
    _messenger.showSuccess(AppLocalizations.of(context)!.wordCopied);
  }

  Widget _buildGrammar(WordDetails wordDetails) {
    final theme = Theme.of(context);
    final grammarStyle = theme.textTheme.bodyMedium!;
    final grammarHighlightStyle = grammarStyle.copyWith(
      color: theme.colorScheme.primary,
    );
    return FittedBox(
      child: SelectableText.rich(
        _buildTappableGrammar(
          wordDetails.grammar,
          grammarStyle,
          grammarHighlightStyle,
        ),
      ),
    );
  }

  TextSpan _buildTappableGrammar(
    String grammar,
    TextStyle defaultStyle,
    TextStyle highlightStyle,
  ) {
    final List<TextSpan> spans = [];
    final separatorPattern = RegExp(r'[|,]');

    grammar.splitMapJoin(
      separatorPattern,
      onMatch: (Match match) {
        final separator = match.group(0)!;
        spans.add(TextSpan(text: separator, style: defaultStyle));
        return '';
      },
      onNonMatch: (String nonMatch) {
        if (nonMatch.isEmpty) return '';
        spans.add(
          TextSpan(
            text: nonMatch,
            style: highlightStyle,
            recognizer: TapGestureRecognizer()
              ..onTap = () {
                final grammar = nonMatch.trim();
                final expansion = viewModel.expandGrammar(grammar);
                final dialogStyle = Theme.of(context).textTheme.headlineLarge!;
                _showGrammarExpansionDialog(expansion, dialogStyle);
              },
          ),
        );
        return '';
      },
    );

    return TextSpan(children: spans);
  }

  void _showGrammarExpansionDialog(String grammarExpansion, TextStyle style) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Text(grammarExpansion, style: style),
          ),
        );
      },
    );
  }

  Widget _buildGloss(WordDetails wordDetails) {
    if (wordDetails.gloss.isEmpty) {
      return const SizedBox.shrink();
    }

    final style = Theme.of(context).textTheme.headlineLarge!;
    if (!wordDetails.glossIsAi) {
      return FittedBox(
        child: SelectableText(
          wordDetails.gloss,
          textAlign: TextAlign.center,
          textDirection: wordDetails.glossTextDirection,
          style: style,
        ),
      );
    }

    final iconSize = style.fontSize ?? 24;
    return FittedBox(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: wordDetails.glossTextDirection,
        children: [
          SparkleIconWidget(
            size: iconSize,
            color: Theme.of(context).colorScheme.primary,
          ),
          SizedBox(width: iconSize * 0.35),
          SelectableText(
            wordDetails.gloss,
            textAlign: TextAlign.center,
            textDirection: wordDetails.glossTextDirection,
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
        final bodyStyle = TypeScale.scaled(textTheme.headlineLarge!, scale);
        final boldStyle = bodyStyle.copyWith(fontWeight: TypeScale.bold);
        final secondaryStyle = bodyStyle.copyWith(
          color: textTheme.bodyMedium?.color?.withValues(alpha: 0.9),
        );
        final lemmaStyle = TypeScale.scaled(
          hebrewGreekTheme.headlineLarge!,
          scale * 1.5,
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
