import 'package:gbt/design/spacing.dart';
import 'package:material_ui/material_ui.dart';

abstract final class InputMetrics {
  static double lineHeightOf(BuildContext context, [TextStyle? style]) {
    final resolvedStyle = style ?? Theme.of(context).textTheme.bodyMedium!;
    final lineHeight = resolvedStyle.height ?? 1.0;
    return MediaQuery.textScalerOf(
          context,
        ).scale(resolvedStyle.fontSize ?? 14) *
        lineHeight;
  }

  static double heightOf(BuildContext context) =>
      lineHeightOf(context) + Spacing.sm * 2;

  static double paddingOf(BuildContext context, {TextStyle? style}) =>
      (heightOf(context) - lineHeightOf(context, style)) / 2;
}
