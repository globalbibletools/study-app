// ignore_for_file: file_names, prefer_initializing_formals

import 'package:gbt/design/elements/Spinner.dart';
import 'package:gbt/design/input_style.dart';
import 'package:gbt/design/radius_scale.dart';
import 'package:gbt/design/spacing.dart';
import 'package:material_ui/material_ui.dart';

enum _ButtonVariant { filled, outlined, ghost, icon, link }

class Button extends StatelessWidget {
  const Button.filled({
    super.key,
    required String text,
    this.icon,
    this.iconAlignment = IconAlignment.start,
    this.onPressed,
    this.isExpanded = false,
    this.isDestructive = false,
    this.isLoading = false,
    this.loadingText,
    this.isCompact = false,
  }) : text = text,
       textStyle = null,
       _variant = _ButtonVariant.filled;

  const Button.outlined({
    super.key,
    String? text,
    this.icon,
    this.iconAlignment = IconAlignment.start,
    this.onPressed,
    this.isExpanded = false,
    this.isDestructive = false,
    this.isLoading = false,
    this.loadingText,
    this.isCompact = false,
  }) : assert(text != null || icon != null),
       text = text,
       textStyle = null,
       _variant = _ButtonVariant.outlined;

  const Button.ghost({
    super.key,
    required String text,
    this.icon,
    this.iconAlignment = IconAlignment.start,
    this.onPressed,
    this.isExpanded = false,
    this.isDestructive = false,
    this.isLoading = false,
    this.loadingText,
    this.isCompact = false,
  }) : text = text,
       textStyle = null,
       _variant = _ButtonVariant.ghost;

  const Button.icon({
    super.key,
    required IconData icon,
    String? text,
    this.onPressed,
    this.isDestructive = false,
    this.isLoading = false,
    this.isCompact = false,
  }) : icon = icon,
       text = text,
       loadingText = null,
       iconAlignment = IconAlignment.start,
       textStyle = null,
       isExpanded = false,
       _variant = _ButtonVariant.icon;

  const Button.link({
    super.key,
    required String text,
    this.icon,
    this.iconAlignment = IconAlignment.start,
    this.onPressed,
    this.textStyle,
  }) : text = text,
       loadingText = null,
       isExpanded = false,
       isDestructive = false,
       isLoading = false,
       isCompact = false,
       _variant = _ButtonVariant.link;

  final String? text;
  final String? loadingText;
  final TextStyle? textStyle;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isExpanded;
  final bool isDestructive;
  final bool isLoading;
  final bool isCompact;
  final IconAlignment iconAlignment;
  final _ButtonVariant _variant;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isIconButton = _variant == _ButtonVariant.icon;
    final isLink = _variant == _ButtonVariant.link;
    final isIconOnly = !isIconButton && !isLink && text == null;
    final labelStyle = isCompact
        ? theme.textTheme.labelMedium!
        : theme.textTheme.labelLarge!;
    final disabledBackground = isIconButton
        ? Colors.transparent
        : colorScheme.onSurface.withValues(alpha: 0.12);
    final disabledForeground = colorScheme.onSurface.withValues(alpha: 0.38);

    final double buttonHeight;
    final double verticalPadding;
    final double iconSize;
    if (isLink) {
      buttonHeight = 0;
      verticalPadding = 0;
      iconSize = 20;
    } else if (isIconButton) {
      buttonHeight = isCompact ? 28 : 40;
      iconSize = isCompact ? 18 : 24;
      verticalPadding = (buttonHeight - iconSize) / 2;
    } else if (isCompact) {
      iconSize = 16;
      buttonHeight =
          _scaledLineHeight(context, labelStyle) + Spacing.sm + Spacing.xs;
      verticalPadding =
          (buttonHeight - _scaledLineHeight(context, labelStyle)) / 2;
    } else {
      iconSize = 18;
      buttonHeight = InputStyle.heightOf(context);
      verticalPadding =
          (InputStyle.heightOf(context) - InputStyle.lineHeightOf(context)) / 2;
    }

    final isSquare = isIconButton || isIconOnly;
    final horizontalPadding = isSquare ? verticalPadding : verticalPadding * 2;
    final minimumWidth = isLink
        ? 0.0
        : isSquare
        ? buttonHeight
        : 64.0;
    final minimumHeight = isLink ? 0.0 : buttonHeight;

    final enabledBackground = switch (_variant) {
      _ButtonVariant.filled when isDestructive => colorScheme.error,
      _ButtonVariant.filled => colorScheme.primary,
      _ => Colors.transparent,
    };
    final enabledForeground = switch (_variant) {
      _ButtonVariant.filled when isDestructive => colorScheme.onError,
      _ButtonVariant.filled => colorScheme.onPrimary,
      _ when isDestructive => colorScheme.error,
      _ => colorScheme.primary,
    };
    final accentColor = isDestructive ? colorScheme.error : colorScheme.primary;

    final WidgetStateProperty<Color?> backgroundColor = isLink
        ? const WidgetStatePropertyAll(Colors.transparent)
        : _stateColor(enabled: enabledBackground, disabled: disabledBackground);
    final WidgetStateProperty<Color?> foregroundColor = _stateColor(
      enabled: enabledForeground,
      disabled: disabledForeground,
    );

    final linkTextStyle = isLink
        ? labelStyle
              .merge(textStyle)
              .copyWith(
                fontWeight: FontWeight.w600,
                color: onPressed == null
                    ? disabledForeground
                    : colorScheme.primary,
              )
        : null;

    final style = ButtonStyle(
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      overlayColor: isLink
          ? const WidgetStatePropertyAll(Colors.transparent)
          : null,
      side: _variant == _ButtonVariant.outlined
          ? WidgetStatePropertyAll(BorderSide(color: accentColor))
          : null,
      shape: WidgetStatePropertyAll(
        isLink
            ? const RoundedRectangleBorder()
            : RoundedRectangleBorder(
                borderRadius: isCompact
                    ? BorderRadius.circular(RadiusScale.sm)
                    : InputStyle.borderRadius(),
              ),
      ),
      textStyle: WidgetStatePropertyAll(linkTextStyle ?? labelStyle),
      padding: WidgetStatePropertyAll(
        isLink
            ? EdgeInsets.zero
            : EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: verticalPadding,
              ),
      ),
      minimumSize: WidgetStatePropertyAll(Size(minimumWidth, minimumHeight)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      iconSize: WidgetStatePropertyAll(iconSize),
      animationDuration: isLink ? Duration.zero : null,
      splashFactory: isLink ? NoSplash.splashFactory : null,
      alignment: isLink ? AlignmentDirectional.centerStart : null,
    );

    final effectiveOnPressed = isLoading ? null : onPressed;
    final spinner = ExcludeSemantics(
      child: Spinner(size: iconSize, color: enabledForeground),
    );

    final Widget content;
    if (isIconButton) {
      content = IconButton(
        onPressed: effectiveOnPressed,
        tooltip: text,
        style: style,
        icon: isLoading ? spinner : Icon(icon),
      );
    } else {
      final child = _label(spinner, textStyle: linkTextStyle);
      content = switch (_variant) {
        _ButtonVariant.filled => FilledButton(
          onPressed: effectiveOnPressed,
          style: style,
          child: child,
        ),
        _ButtonVariant.outlined => OutlinedButton(
          onPressed: effectiveOnPressed,
          style: style,
          child: child,
        ),
        _ButtonVariant.ghost => TextButton(
          onPressed: effectiveOnPressed,
          style: style,
          child: child,
        ),
        _ButtonVariant.link => TextButton(
          onPressed: effectiveOnPressed,
          style: style,
          child: child,
        ),
        _ButtonVariant.icon => throw StateError('unreachable'),
      };
    }

    if (isExpanded) {
      return SizedBox(width: double.infinity, child: content);
    }
    return content;
  }

  Widget _label(Widget spinner, {TextStyle? textStyle}) {
    final labelText = isLoading ? (loadingText ?? text) : text;
    final label = labelText == null ? null : Text(labelText, style: textStyle);
    final Widget? leading;
    if (isLoading) {
      leading = spinner;
    } else if (icon != null) {
      leading = Icon(icon);
    } else {
      leading = null;
    }

    if (label == null) {
      return leading!;
    }
    if (leading == null) {
      return label;
    }
    final labelChild = _variant == _ButtonVariant.link
        ? Flexible(child: label)
        : label;
    final children = iconAlignment == IconAlignment.end
        ? [labelChild, leading]
        : [leading, labelChild];
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: isCompact ? Spacing.xs : Spacing.sm,
      children: children,
    );
  }

  double _scaledLineHeight(BuildContext context, TextStyle style) {
    final lineHeight = style.height ?? 1.0;
    return MediaQuery.textScalerOf(context).scale(style.fontSize ?? 14) *
        lineHeight;
  }

  WidgetStateProperty<Color?> _stateColor({
    required Color enabled,
    required Color disabled,
  }) {
    return WidgetStateProperty.resolveWith(
      (states) => !isLoading && states.contains(WidgetState.disabled)
          ? disabled
          : enabled,
    );
  }
}
