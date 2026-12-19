// ignore_for_file: file_names, prefer_initializing_formals

import 'package:gbt/design/input_style.dart';
import 'package:gbt/design/spacing.dart';
import 'package:material_ui/material_ui.dart';

enum _ButtonVariant { filled, outlined, ghost, text, icon }

class Button extends StatelessWidget {
  const Button.filled({
    super.key,
    required String text,
    this.icon,
    this.onPressed,
    this.isExpanded = false,
  }) : text = text,
       _variant = _ButtonVariant.filled;

  const Button.outlined({
    super.key,
    required String text,
    this.icon,
    this.onPressed,
    this.isExpanded = false,
  }) : text = text,
       _variant = _ButtonVariant.outlined;

  const Button.ghost({
    super.key,
    required String text,
    this.icon,
    this.onPressed,
    this.isExpanded = false,
  }) : text = text,
       _variant = _ButtonVariant.ghost;

  const Button.text({
    super.key,
    required String text,
    this.icon,
    this.onPressed,
    this.isExpanded = false,
  }) : text = text,
       _variant = _ButtonVariant.text;

  const Button.icon({
    super.key,
    required IconData icon,
    String? text,
    this.onPressed,
    this.isExpanded = false,
  }) : icon = icon,
       text = text,
       _variant = _ButtonVariant.icon;

  final String? text;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isExpanded;
  final _ButtonVariant _variant;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final height = InputStyle.heightOf(context);
    final padding =
        (InputStyle.heightOf(context) - InputStyle.lineHeightOf(context)) / 2;
    final disabledBackground = colorScheme.onSurface.withValues(alpha: 0.12);
    final disabledForeground = colorScheme.onSurface.withValues(alpha: 0.38);
    final labelStyle = Theme.of(context).textTheme.labelLarge!;

    final WidgetStateProperty<Color?> backgroundColor = switch (_variant) {
      _ButtonVariant.filled => _stateColor(
        enabled: colorScheme.primary,
        disabled: disabledBackground,
      ),
      _ => _stateColor(
        enabled: Colors.transparent,
        disabled: disabledBackground,
      ),
    };
    final WidgetStateProperty<Color?> foregroundColor = switch (_variant) {
      _ButtonVariant.filled => _stateColor(
        enabled: colorScheme.onPrimary,
        disabled: disabledForeground,
      ),
      _ => _stateColor(
        enabled: colorScheme.primary,
        disabled: disabledForeground,
      ),
    };

    final minimumWidth = switch (_variant) {
      _ButtonVariant.text => 0.0,
      _ButtonVariant.icon => height,
      _ => 64.0,
    };

    final style = ButtonStyle(
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      side: _variant == _ButtonVariant.outlined
          ? WidgetStatePropertyAll(BorderSide(color: colorScheme.primary))
          : null,
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: InputStyle.borderRadius()),
      ),
      textStyle: WidgetStatePropertyAll(
        _variant == _ButtonVariant.text
            ? labelStyle.copyWith(decoration: TextDecoration.underline)
            : labelStyle,
      ),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: padding, vertical: padding),
      ),
      minimumSize: WidgetStatePropertyAll(Size(minimumWidth, height)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      iconSize: const WidgetStatePropertyAll(18),
    );

    final content = _variant == _ButtonVariant.icon
        ? IconButton(
            onPressed: onPressed,
            tooltip: text,
            style: style,
            icon: Icon(icon),
          )
        : switch (_variant) {
            _ButtonVariant.filled => FilledButton(
              onPressed: onPressed,
              style: style,
              child: _label(),
            ),
            _ButtonVariant.outlined => OutlinedButton(
              onPressed: onPressed,
              style: style,
              child: _label(),
            ),
            _ButtonVariant.ghost || _ButtonVariant.text => TextButton(
              onPressed: onPressed,
              style: style,
              child: _label(),
            ),
            _ButtonVariant.icon => throw StateError('unreachable'),
          };

    if (isExpanded) {
      return SizedBox(width: double.infinity, child: content);
    }
    return content;
  }

  Widget _label() {
    final label = Text(text!);
    if (icon == null) {
      return label;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Spacing.sm,
      children: [Icon(icon), label],
    );
  }

  WidgetStateProperty<Color?> _stateColor({
    required Color enabled,
    required Color disabled,
  }) {
    return WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled) ? disabled : enabled,
    );
  }
}
