import 'dart:ui' show TextDirection;

class WordDetails {
  const WordDetails({
    required this.word,
    required this.gloss,
    required this.glossIsAi,
    required this.glossTextDirection,
    required this.strongsCode,
    required this.grammar,
  });

  const WordDetails.empty()
    : word = '',
      gloss = '',
      glossIsAi = false,
      glossTextDirection = TextDirection.ltr,
      strongsCode = '',
      grammar = '';

  final String word;
  final String gloss;

  final bool glossIsAi;
  final TextDirection glossTextDirection;

  final String strongsCode;
  final String grammar;

  bool get isRtl => strongsCode.startsWith('H');
}
