// ignore_for_file: file_names, prefer_initializing_formals

import 'package:gbt/design/elements/Spinner.dart';
import 'package:gbt/design/input_style.dart';
import 'package:gbt/design/spacing.dart';
import 'package:material_ui/material_ui.dart';

enum _ButtonVariant { filled, outlined, ghost, icon }

class Button extends StatelessWidget {
  const Button.filled({
    super.key,
    required String text,
    this.icon,
    this.onPressed,
    this.isExpanded = false,
    this.isDestructive = false,
    this.isLoading = false,
    this.loadingText,
  }) : text = text,
       _variant = _ButtonVariant.filled;

  const Button.outlined({
    super.key,
    required String text,
    this.icon,
    this.onPressed,
    this.isExpanded = false,
    this.isDestructive = false,
    this.isLoading = false,
    this.loadingText,
  }) : text = text,
       _variant = _ButtonVariant.outlined;

  const Button.ghost({
    super.key,
    required String text,
    this.icon,
    this.onPressed,
    this.isExpanded = false,
    this.isDestructive = false,
    this.isLoading = false,
    this.loadingText,
  }) : text = text,
       _variant = _ButtonVariant.ghost;

  const Button.icon({
    super.key,
    required IconData icon,
    String? text,
    this.onPressed,
    this.isDestructive = false,
    this.isLoading = false,
  }) : icon = icon,
       text = text,
       loadingText = null,
       isExpanded = false,
       _variant = _ButtonVariant.icon;

  final String? text;
  final String? loadingText;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isExpanded;
  final bool isDestructive;
  final bool isLoading;
  final _ButtonVariant _variant;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isIconButton = _variant == _ButtonVariant.icon;
    final height = InputStyle.heightOf(context);
    final padding =
        (InputStyle.heightOf(context) - InputStyle.lineHeightOf(context)) / 2;
    final iconSize = isIconButton ? 24.0 : 18.0;
    final disabledBackground = colorScheme.onSurface.withValues(alpha: 0.12);
    final disabledForeground = colorScheme.onSurface.withValues(alpha: 0.38);
    final labelStyle = Theme.of(context).textTheme.labelLarge!;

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

    final WidgetStateProperty<Color?> backgroundColor = _stateColor(
      enabled: enabledBackground,
      disabled: disabledBackground,
    );
    final WidgetStateProperty<Color?> foregroundColor = _stateColor(
      enabled: enabledForeground,
      disabled: disabledForeground,
    );

    final minimumWidth = isIconButton ? 40.0 : 64.0;
    final minimumHeight = isIconButton ? 40.0 : height;

    final style = ButtonStyle(
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      side: _variant == _ButtonVariant.outlined
          ? WidgetStatePropertyAll(BorderSide(color: accentColor))
          : null,
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: InputStyle.borderRadius()),
      ),
      textStyle: WidgetStatePropertyAll(labelStyle),
      padding: WidgetStatePropertyAll(
        isIconButton
            ? EdgeInsets.all(Spacing.sm)
            : EdgeInsets.symmetric(horizontal: padding * 2, vertical: padding),
      ),
      minimumSize: WidgetStatePropertyAll(Size(minimumWidth, minimumHeight)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      iconSize: WidgetStatePropertyAll(iconSize),
    );

    final effectiveOnPressed = isLoading ? null : onPressed;
    final spinner = ExcludeSemantics(
      child: Spinner(size: iconSize, color: enabledForeground),
    );

    final content = _variant == _ButtonVariant.icon
        ? IconButton(
            onPressed: effectiveOnPressed,
            tooltip: text,
            style: style,
            icon: isLoading ? spinner : Icon(icon),
          )
        : switch (_variant) {
            _ButtonVariant.filled => FilledButton(
              onPressed: effectiveOnPressed,
              style: style,
              child: _label(spinner),
            ),
            _ButtonVariant.outlined => OutlinedButton(
              onPressed: effectiveOnPressed,
              style: style,
              child: _label(spinner),
            ),
            _ButtonVariant.ghost => TextButton(
              onPressed: effectiveOnPressed,
              style: style,
              child: _label(spinner),
            ),
            _ButtonVariant.icon => throw StateError('unreachable'),
          };

    if (isExpanded) {
      return SizedBox(width: double.infinity, child: content);
    }
    return content;
  }

  Widget _label(Widget spinner) {
    final label = Text(isLoading ? (loadingText ?? text!) : text!);
    final Widget? leading = isLoading
        ? spinner
        : (icon == null ? null : Icon(icon));
    if (leading == null) {
      return label;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Spacing.sm,
      children: [leading, label],
    );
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
