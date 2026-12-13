import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/theme.dart';
import 'package:gbt/design/typography.dart';
import 'package:gbt/services/settings/user_settings.dart';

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
        'displayLarge': [34.0, 1.18, FontWeight.w400],
        'displayMedium': [30.0, 1.2, FontWeight.w400],
        'displaySmall': [25.0, 1.28, FontWeight.w400],
        'headlineLarge': [24.0, 1.33, FontWeight.w400],
        'headlineMedium': [22.0, 1.27, FontWeight.w400],
        'headlineSmall': [20.0, 1.4, FontWeight.w400],
        'titleLarge': [22.0, 1.27, FontWeight.bold],
        'titleMedium': [16.0, 1.5, FontWeight.w500],
        'titleSmall': [15.0, 1.33, FontWeight.w500],
        'bodyLarge': [18.0, 1.33, FontWeight.w400],
        'bodyMedium': [14.0, 1.43, FontWeight.w400],
        'bodySmall': [12.0, 1.33, FontWeight.w400],
        'labelLarge': [14.0, 1.43, FontWeight.w500],
        'labelMedium': [12.0, 1.33, FontWeight.w500],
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
          expect(style.color, isNotNull);
        }

        final title = theme.textTheme.bodyLarge!;
        expect(title.fontSize, TypeScale.textTheme.bodyLarge!.fontSize);
        expect(title.fontWeight, TypeScale.textTheme.bodyLarge!.fontWeight);
        expect(title.height, TypeScale.textTheme.bodyLarge!.height);
      });

      test('${entry.key} app bar title uses the headline small role', () {
        final titleStyle = entry.value.appBarTheme.titleTextStyle!;

        expect(
          titleStyle.fontSize,
          TypeScale.textTheme.headlineSmall!.fontSize,
        );
        expect(titleStyle.fontWeight, TypeScale.bold);
        expect(titleStyle.fontFamily, TypeScale.fontFamily);
      });
    }

    test('uses white text in dark and black text in light', () {
      expect(darkTheme.textTheme.bodyLarge!.color, Colors.white);
      expect(lightTheme.textTheme.bodyLarge!.color, Colors.black);
    });
  });

  test('the user-adjustable scripture base matches the reading role', () {
    expect(
      UserSettings().baseFontSize,
      TypeScale.textTheme.headlineSmall!.fontSize,
    );
  });
}
