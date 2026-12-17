import 'package:gbt/design/spacing.dart';
import 'package:material_ui/material_ui.dart';

abstract final class InputMetrics {
  static double heightOf(BuildContext context) {
    final style = Theme.of(context).textTheme.titleMedium!;
    final lineHeight = style.height ?? 1.0;
    final lineBox =
        MediaQuery.textScalerOf(context).scale(style.fontSize ?? 16) *
        lineHeight;
    return lineBox + (Spacing.md - Spacing.xs) * 2;
  }
}
