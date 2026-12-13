import 'package:material_ui/material_ui.dart';

abstract final class TypeScale {
  static const fontFamily = 'sbl';

  static const regular = FontWeight.w400;
  static const medium = FontWeight.w500;
  static const bold = FontWeight.w700;

  static const TextTheme textTheme = TextTheme(
    displayLarge: TextStyle(fontSize: 34, height: 1.18, fontWeight: regular),
    displayMedium: TextStyle(fontSize: 30, height: 1.2, fontWeight: regular),
    displaySmall: TextStyle(fontSize: 25, height: 1.28, fontWeight: regular),
    headlineLarge: TextStyle(fontSize: 24, height: 1.33, fontWeight: regular),
    headlineMedium: TextStyle(fontSize: 22, height: 1.27, fontWeight: regular),
    headlineSmall: TextStyle(fontSize: 20, height: 1.4, fontWeight: regular),
    titleLarge: TextStyle(fontSize: 22, height: 1.27, fontWeight: regular),
    titleMedium: TextStyle(fontSize: 16, height: 1.5, fontWeight: medium),
    titleSmall: TextStyle(fontSize: 15, height: 1.33, fontWeight: medium),
    bodyLarge: TextStyle(fontSize: 18, height: 1.33, fontWeight: regular),
    bodyMedium: TextStyle(fontSize: 14, height: 1.43, fontWeight: regular),
    bodySmall: TextStyle(fontSize: 12, height: 1.33, fontWeight: regular),
    labelLarge: TextStyle(fontSize: 14, height: 1.43, fontWeight: medium),
    labelMedium: TextStyle(fontSize: 12, height: 1.33, fontWeight: medium),
    labelSmall: TextStyle(fontSize: 11, height: 1.45, fontWeight: medium),
  );

  static TextStyle scaled(TextStyle style, double factor) =>
      style.copyWith(fontSize: (style.fontSize ?? 0) * factor);

  static TextStyle atSize(TextStyle style, double fontSize) =>
      style.copyWith(fontSize: fontSize);
}
