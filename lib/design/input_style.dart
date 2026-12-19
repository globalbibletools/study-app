import 'package:gbt/design/radius_scale.dart';
import 'package:gbt/design/spacing.dart';
import 'package:material_ui/material_ui.dart';

abstract final class InputStyle {
  static TextStyle textStyle(BuildContext context) => Theme.of(context)
      .textTheme
      .bodyMedium!
      .copyWith(color: Theme.of(context).colorScheme.onSurface);

  static Color fillColor(BuildContext context) =>
      Theme.of(context).colorScheme.surfaceContainerLow;

  static BorderRadius borderRadius() => BorderRadius.circular(RadiusScale.md);

  static IconThemeData leadingIconStyle(BuildContext context) =>
      IconThemeData(color: Theme.of(context).colorScheme.primary, size: 24);

  static double lineHeightOf(BuildContext context) {
    final style = textStyle(context);
    final lineHeight = style.height ?? 1.0;
    return MediaQuery.textScalerOf(context).scale(style.fontSize ?? 14) *
        lineHeight;
  }

  static double heightOf(BuildContext context) =>
      lineHeightOf(context) + Spacing.sm * 2;
}
