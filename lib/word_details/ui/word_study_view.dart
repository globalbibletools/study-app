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
        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: _buildAppBar(context),
          body: SingleChildScrollView(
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
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      leading: Button.icon(
        icon: Icons.arrow_back,
        text: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      title: GestureDetector(
        onTap: viewModel.word.isEmpty ? null : _copyWord,
        child: Text(
          viewModel.word,
          key: const ValueKey('wordStudyTitle'),
          textDirection: viewModel.isRtl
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
              builder: (_) => SimilarVersesPage(
                word: viewModel.word,
                strongsCode: viewModel.strongsCode,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _copyWord() async {
    if (viewModel.word.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: viewModel.word));
    if (!mounted) return;
    _messenger.showSuccess(AppLocalizations.of(context)!.wordCopied);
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
