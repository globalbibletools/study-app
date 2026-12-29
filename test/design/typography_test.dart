import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/scripture_typography.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/design/typography.dart';
import 'package:gbt/domains/settings/settings_repository.dart';

void main() {
  group('TypeScale', () {
    test('defines every TextTheme slot', () {
      final slots = {
        'displayLarge': TypeScale.textTheme.displayLarge,
        'displayMedium': TypeScale.textTheme.displayMedium,
        'displaySmall': TypeScale.textTheme.displaySmall,
        'headlineLarge': TypeScale.textTheme.headlineLarge,
        'headlineMedium': TypeScale.textTheme.headlineMedium,
        'headlineSmall': TypeScale.textTheme.headlineSmall,
        'titleLarge': TypeScale.textTheme.titleLarge,
        'titleMedium': TypeScale.textTheme.titleMedium,
        'titleSmall': TypeScale.textTheme.titleSmall,
        'bodyLarge': TypeScale.textTheme.bodyLarge,
        'bodyMedium': TypeScale.textTheme.bodyMedium,
        'bodySmall': TypeScale.textTheme.bodySmall,
        'labelLarge': TypeScale.textTheme.labelLarge,
        'labelMedium': TypeScale.textTheme.labelMedium,
        'labelSmall': TypeScale.textTheme.labelSmall,
      };

      for (final entry in slots.entries) {
        expect(entry.value, isNotNull, reason: entry.key);
        expect(entry.value!.fontSize, isNotNull, reason: entry.key);
        expect(entry.value!.height, isNotNull, reason: entry.key);
      }
    });

    test('keeps the established sizes, heights, and weights', () {
      const expected = {
        'displayLarge': [34.0, 1.41, FontWeight.w400],
        'displayMedium': [30.0, 1.47, FontWeight.w400],
        'displaySmall': [25.0, 1.44, FontWeight.w400],
        'headlineLarge': [24.0, 1.5, FontWeight.w400],
        'headlineMedium': [22.0, 1.45, FontWeight.w400],
        'headlineSmall': [20.0, 1.4, FontWeight.w400],
        'titleLarge': [22.0, 1.45, FontWeight.w400],
        'titleMedium': [16.0, 1.5, FontWeight.w500],
        'titleSmall': [15.0, 1.6, FontWeight.w500],
        'bodyLarge': [18.0, 1.56, FontWeight.w400],
        'bodyMedium': [14.0, 1.43, FontWeight.w400],
        'bodySmall': [12.0, 1.67, FontWeight.w400],
        'labelLarge': [14.0, 1.43, FontWeight.w500],
        'labelMedium': [12.0, 1.67, FontWeight.w500],
        'labelSmall': [11.0, 1.45, FontWeight.w500],
      };
      final actual = {
        'displayLarge': TypeScale.textTheme.displayLarge,
        'displayMedium': TypeScale.textTheme.displayMedium,
        'displaySmall': TypeScale.textTheme.displaySmall,
        'headlineLarge': TypeScale.textTheme.headlineLarge,
        'headlineMedium': TypeScale.textTheme.headlineMedium,
        'headlineSmall': TypeScale.textTheme.headlineSmall,
        'titleLarge': TypeScale.textTheme.titleLarge,
        'titleMedium': TypeScale.textTheme.titleMedium,
        'titleSmall': TypeScale.textTheme.titleSmall,
        'bodyLarge': TypeScale.textTheme.bodyLarge,
        'bodyMedium': TypeScale.textTheme.bodyMedium,
        'bodySmall': TypeScale.textTheme.bodySmall,
        'labelLarge': TypeScale.textTheme.labelLarge,
        'labelMedium': TypeScale.textTheme.labelMedium,
        'labelSmall': TypeScale.textTheme.labelSmall,
      };

      for (final entry in expected.entries) {
        final style = actual[entry.key]!;
        expect(style.fontSize, entry.value[0], reason: entry.key);
        expect(style.height, entry.value[1], reason: entry.key);
        expect(style.fontWeight, entry.value[2], reason: entry.key);
      }
    });

    test('resolves to line boxes on the 4px grid', () {
      const expected = {
        'displayLarge': 48,
        'displayMedium': 44,
        'displaySmall': 36,
        'headlineLarge': 36,
        'headlineMedium': 32,
        'headlineSmall': 28,
        'titleLarge': 32,
        'titleMedium': 24,
        'titleSmall': 24,
        'bodyLarge': 28,
        'bodyMedium': 20,
        'bodySmall': 20,
        'labelLarge': 20,
        'labelMedium': 20,
        'labelSmall': 16,
      };
      final actual = {
        'displayLarge': TypeScale.textTheme.displayLarge,
        'displayMedium': TypeScale.textTheme.displayMedium,
        'displaySmall': TypeScale.textTheme.displaySmall,
        'headlineLarge': TypeScale.textTheme.headlineLarge,
        'headlineMedium': TypeScale.textTheme.headlineMedium,
        'headlineSmall': TypeScale.textTheme.headlineSmall,
        'titleLarge': TypeScale.textTheme.titleLarge,
        'titleMedium': TypeScale.textTheme.titleMedium,
        'titleSmall': TypeScale.textTheme.titleSmall,
        'bodyLarge': TypeScale.textTheme.bodyLarge,
        'bodyMedium': TypeScale.textTheme.bodyMedium,
        'bodySmall': TypeScale.textTheme.bodySmall,
        'labelLarge': TypeScale.textTheme.labelLarge,
        'labelMedium': TypeScale.textTheme.labelMedium,
        'labelSmall': TypeScale.textTheme.labelSmall,
      };

      for (final entry in expected.entries) {
        final style = actual[entry.key]!;
        final lineBox = (style.fontSize! * style.height!).round();

        expect(lineBox, entry.value, reason: entry.key);
        expect(lineBox % 4, 0, reason: '${entry.key} line box');
        expect(
          lineBox,
          greaterThanOrEqualTo(style.fontSize! * 1.362),
          reason: '${entry.key} clears the Noto natural box',
        );
      }
    });

    test('uses only the regular, medium, and bold weight tokens', () {
      expect(TypeScale.regular, FontWeight.w400);
      expect(TypeScale.medium, FontWeight.w500);
      expect(TypeScale.bold, FontWeight.w700);

      final allowed = {TypeScale.regular, TypeScale.medium, TypeScale.bold};
      final slots = <TextStyle?>[
        TypeScale.textTheme.displayLarge,
        TypeScale.textTheme.displayMedium,
        TypeScale.textTheme.displaySmall,
        TypeScale.textTheme.headlineLarge,
        TypeScale.textTheme.headlineMedium,
        TypeScale.textTheme.headlineSmall,
        TypeScale.textTheme.titleLarge,
        TypeScale.textTheme.titleMedium,
        TypeScale.textTheme.titleSmall,
        TypeScale.textTheme.bodyLarge,
        TypeScale.textTheme.bodyMedium,
        TypeScale.textTheme.bodySmall,
        TypeScale.textTheme.labelLarge,
        TypeScale.textTheme.labelMedium,
        TypeScale.textTheme.labelSmall,
      ];

      for (final style in slots) {
        expect(allowed, contains(style!.fontWeight));
      }
    });

    test('scaled changes only the font size', () {
      final base = TypeScale.textTheme.headlineLarge!;
      final scaled = TypeScale.scaled(base, 1.5);

      expect(scaled.fontSize, 36);
      expect(scaled.fontWeight, base.fontWeight);
      expect(scaled.height, base.height);
    });

    test('atSize changes only the font size', () {
      final base = TypeScale.textTheme.bodyLarge!;
      final sized = TypeScale.atSize(base, 23);

      expect(sized.fontSize, 23);
      expect(sized.fontWeight, base.fontWeight);
      expect(sized.height, base.height);
    });
  });

  group('themes', () {
    for (final entry in {'dark': darkTheme, 'light': lightTheme}.entries) {
      test('${entry.key} theme applies the type scale', () {
        final theme = entry.value;

        for (final style in [
          theme.textTheme.displayLarge,
          theme.textTheme.bodyLarge,
          theme.textTheme.bodyMedium,
          theme.textTheme.titleLarge,
          theme.textTheme.labelSmall,
        ]) {
          expect(style!.fontFamily, TypeScale.fontFamily);
          expect(style.fontFamilyFallback, TypeScale.fontFamilyFallback);
          expect(style.color, isNotNull);
        }

        final title = theme.textTheme.bodyLarge!;
        expect(title.fontSize, TypeScale.textTheme.bodyLarge!.fontSize);
        expect(title.fontWeight, TypeScale.textTheme.bodyLarge!.fontWeight);
        expect(title.height, TypeScale.textTheme.bodyLarge!.height);
      });

      test('${entry.key} app bar uses the default title style', () {
        expect(entry.value.appBarTheme.titleTextStyle, isNull);

        final titleStyle = entry.value.textTheme.titleLarge!;

        expect(titleStyle.fontSize, TypeScale.textTheme.titleLarge!.fontSize);
        expect(titleStyle.fontWeight, FontWeight.w400);
        expect(titleStyle.fontFamily, TypeScale.fontFamily);
      });
    }

    test('uses white text in dark and black text in light', () {
      expect(darkTheme.textTheme.bodyLarge!.color, Colors.white);
      expect(lightTheme.textTheme.bodyLarge!.color, Colors.black);
    });
  });

  group('ScriptureTypography', () {
    for (final entry in {'dark': darkTheme, 'light': lightTheme}.entries) {
      test('${entry.key} theme registers the extension', () {
        expect(entry.value.extension<ScriptureTypography>(), isNotNull);
      });

      test('${entry.key} extension carries sbl and Noto Serif', () {
        final typography = entry.value.extension<ScriptureTypography>()!;

        expect(typography.hebrewGreek.bodyLarge!.fontFamily, 'sbl');
        expect(typography.hebrewGreek.bodyLarge!.fontFamilyFallback, isNull);
        expect(typography.bible.bodyLarge!.fontFamily, 'Noto Serif');
        expect(typography.bible.bodyLarge!.fontFamilyFallback, [
          'Noto Naskh Arabic',
        ]);
      });

      test('${entry.key} extension bakes brightness colors', () {
        final typography = entry.value.extension<ScriptureTypography>()!;
        final color = entry.key == 'dark' ? Colors.white : Colors.black;

        for (final style in [
          typography.hebrewGreek.displayLarge,
          typography.hebrewGreek.bodyLarge,
          typography.bible.displayLarge,
          typography.bible.bodyLarge,
        ]) {
          expect(style!.color, color);
        }
      });

      test('${entry.key} extension keeps roles, sizes, and weights', () {
        final typography = entry.value.extension<ScriptureTypography>()!;

        for (final theme in [typography.hebrewGreek, typography.bible]) {
          for (final (actual, expected) in [
            (theme.displayLarge, TypeScale.textTheme.displayLarge),
            (theme.headlineSmall, TypeScale.textTheme.headlineSmall),
            (theme.bodyLarge, TypeScale.textTheme.bodyLarge),
            (theme.labelSmall, TypeScale.textTheme.labelSmall),
          ]) {
            expect(actual!.fontSize, expected!.fontSize);
            expect(actual.height, expected.height);
            expect(actual.fontWeight, expected.fontWeight);
          }
        }
      });
    }

    test('copyWith changes only the given fields', () {
      final replacement = ScriptureTypography.dark.bible;
      final result = ScriptureTypography.dark.copyWith(bible: replacement);
      expect(result.bible, same(replacement));
      expect(result.hebrewGreek, ScriptureTypography.dark.hebrewGreek);
    });

    test('lerp returns self when other is null', () {
      expect(
        ScriptureTypography.dark.lerp(null, 0.5),
        same(ScriptureTypography.dark),
      );
    });
  });

  test('the user-adjustable scripture base matches the reading role', () {
    expect(
      SettingsRepository.baseFontSize,
      TypeScale.textTheme.headlineSmall!.fontSize,
    );
  });
}
