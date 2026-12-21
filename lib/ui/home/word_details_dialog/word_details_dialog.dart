import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/design/typography.dart';
import 'package:gbt/ui/common/sparkle_icon.dart';
import 'package:gbt/ui/home/common/zoom_wrapper.dart';
import 'package:gbt/ui/home/word_details_dialog/similar_verses/similar_verses_page.dart';
import 'package:gbt/ui/home/word_details_dialog/dialog_manager.dart';

class WordDetailsDialog extends StatefulWidget {
  const WordDetailsDialog({
    super.key,
    required this.wordId,
    required this.isRtl,
  });

  final String wordId;
  final bool isRtl;

  @override
  State<WordDetailsDialog> createState() => _WordDetailsDialogState();
}

class _WordDetailsDialogState extends State<WordDetailsDialog> {
  final manager = WordDetailsDialogManager();
  bool _isCopied = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    manager.init(widget.wordId);
    // Note: Styles are now defined inside the build method to react to scaling
  }

  @override
  void dispose() {
    manager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: manager,
      builder: (context, child) {
        final wordDetails = manager.wordDetails;
        if (wordDetails == null) return const SizedBox();

        final theme = Theme.of(context);
        final textTheme = theme.textTheme;
        final hebrewGreekTheme = context.scriptureTypography.hebrewGreek;
        final grammarStyle = textTheme.bodyMedium!;
        final grammarHighlightStyle = grammarStyle.copyWith(
          color: theme.colorScheme.primary,
        );
        final glossStyle = textTheme.headlineLarge!;

        return AlertDialog(
          contentPadding: const EdgeInsets.fromLTRB(0, 0, 0, 24.0),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Stack(
              alignment: AlignmentDirectional.topCenter,
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      _buildHebrewGreekWord(
                        wordDetails,
                        hebrewGreekTheme.displayMedium!,
                      ),
                      _buildGrammar(
                        wordDetails,
                        grammarStyle,
                        grammarHighlightStyle,
                      ),
                      _buildActionButtons(context, wordDetails),
                      _buildGloss(wordDetails, glossStyle),
                      _buildLexiconSection(),
                    ],
                  ),
                ),
                _buildCloseButton(context),
              ],
            ),
          ),
        );
      },
    );
  }

  // Pass style as parameter
  FittedBox _buildHebrewGreekWord(WordDetails wordDetails, TextStyle style) {
    return FittedBox(
      child: SelectableText(
        wordDetails.word,
        textAlign: TextAlign.center,
        style: style,
      ),
    );
  }

  // Pass styles as parameters
  FittedBox _buildGrammar(
    WordDetails wordDetails,
    TextStyle defaultStyle,
    TextStyle highlightStyle,
  ) {
    return FittedBox(
      child: SelectableText.rich(
        _buildTappableGrammar(
          wordDetails.grammar,
          defaultStyle,
          highlightStyle,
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
                final expansion = manager.expandGrammar(grammar);
                // We recreate the dialog style locally since it's a new dialog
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

  Widget _buildActionButtons(BuildContext context, WordDetails wordDetails) {
    final theme = Theme.of(context);
    final iconColor = theme.colorScheme.primary;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Button.icon(
          icon: Icons.list,
          onPressed: () {
            Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute(
                builder: (context) => SimilarVersesPage(word: wordDetails),
              ),
            );
          },
        ),
        const SizedBox(width: 24),
        IconButton(
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (Widget child, Animation<double> animation) {
              return ScaleTransition(scale: animation, child: child);
            },
            child: Icon(
              _isCopied ? Icons.check : Icons.copy,
              key: ValueKey<bool>(_isCopied),
              color: _isCopied ? Colors.green : iconColor,
            ),
          ),
          onPressed: () => _handleCopy(wordDetails.word),
        ),
      ],
    );
  }

  Future<void> _handleCopy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() {
      _isCopied = true;
    });
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    setState(() {
      _isCopied = false;
    });
  }

  Widget _buildCloseButton(BuildContext context) {
    return Positioned(
      top: 0,
      right: 0,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Button.icon(
          icon: Icons.close,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  Widget _buildGloss(WordDetails wordDetails, TextStyle style) {
    if (wordDetails.gloss.isEmpty) {
      return const SizedBox.shrink();
    }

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

  Widget _buildLexiconSection() {
    return ZoomWrapper(
      initialScale: manager.initialFontScale,
      onScaleChanged: manager.saveFontScale,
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
    final meanings = manager.lexiconMeanings;
    int oldLemmaId = 0;
    int meaningNumber = 0;
    for (final meaning in meanings) {
      if (meaning.lemmaId != oldLemmaId) {
        rows.add(
          Row(
            children: [
              SelectableText(
                meaning.lemma,
                // Lemma is slightly larger than body
                style: lemmaStyle,
              ),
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
