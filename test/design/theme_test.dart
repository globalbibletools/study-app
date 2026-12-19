import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/design/severity_colors.dart';
import 'package:gbt/design/theme.dart';

void main() {
  group('darkTheme', () {
    test('is dark brightness', () {
      expect(darkTheme.brightness, Brightness.dark);
    });

    test('uses the teal primary color', () {
      expect(darkTheme.primaryColor, const Color(0xFF00BFB2));
    });

    test('has a black scaffold background', () {
      expect(darkTheme.scaffoldBackgroundColor, Colors.black);
    });
  });

  group('lightTheme', () {
    test('is light brightness', () {
      expect(lightTheme.brightness, Brightness.light);
    });

    test('uses the darker teal primary color', () {
      expect(lightTheme.primaryColor, const Color(0xFF007F76));
    });

    test('has a white scaffold background', () {
      expect(lightTheme.scaffoldBackgroundColor, Colors.white);
    });
  });

  test('themes have opposing brightness', () {
    expect(darkTheme.brightness, isNot(lightTheme.brightness));
  });

  test('register severity colors per brightness', () {
    expect(darkTheme.extension<SeverityColors>(), same(SeverityColors.dark));
    expect(lightTheme.extension<SeverityColors>(), same(SeverityColors.light));
  });

  test('register scripture typography per brightness', () {
    expect(
      darkTheme.extension<ScriptureTypography>(),
      same(ScriptureTypography.dark),
    );
    expect(
      lightTheme.extension<ScriptureTypography>(),
      same(ScriptureTypography.light),
    );
  });
}
