import 'package:material_ui/material_ui.dart';
import 'package:gbt/design/typography.dart';

@immutable
class ScriptureTypography extends ThemeExtension<ScriptureTypography> {
  const ScriptureTypography({required this.hebrewGreek, required this.bible});

  static final dark = ScriptureTypography(
    hebrewGreek: _hebrewGreekTextTheme(Colors.white),
    bible: _bibleTextTheme(Colors.white),
  );

  static final light = ScriptureTypography(
    hebrewGreek: _hebrewGreekTextTheme(Colors.black),
    bible: _bibleTextTheme(Colors.black),
  );

  final TextTheme hebrewGreek;
  final TextTheme bible;

  @override
  ScriptureTypography copyWith({TextTheme? hebrewGreek, TextTheme? bible}) {
    return ScriptureTypography(
      hebrewGreek: hebrewGreek ?? this.hebrewGreek,
      bible: bible ?? this.bible,
    );
  }

  @override
  ScriptureTypography lerp(ScriptureTypography? other, double t) {
    if (other == null) return this;
    return ScriptureTypography(
      hebrewGreek: TextTheme.lerp(hebrewGreek, other.hebrewGreek, t),
      bible: TextTheme.lerp(bible, other.bible, t),
    );
  }
}

TextTheme _hebrewGreekTextTheme(Color color) => TypeScale.textTheme.apply(
  fontFamily: TypeScale.hebrewGreekFontFamily,
  bodyColor: color,
  displayColor: color,
);

TextTheme _bibleTextTheme(Color color) => TypeScale.textTheme.apply(
  fontFamily: TypeScale.scriptureFontFamily,
  fontFamilyFallback: TypeScale.scriptureFontFamilyFallback,
  bodyColor: color,
  displayColor: color,
);

extension ScriptureTypographyAccess on BuildContext {
  ScriptureTypography get scriptureTypography =>
      Theme.of(this).extension<ScriptureTypography>()!;
}
