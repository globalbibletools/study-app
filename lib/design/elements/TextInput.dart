// ignore_for_file: file_names

import 'package:gbt/design/input_metrics.dart';
import 'package:gbt/design/spacing.dart';
import 'package:material_ui/material_ui.dart';

class TextInput extends StatelessWidget {
  const TextInput({
    super.key,
    this.initialValue,
    this.textAlign,
    this.leadingIcon,
    this.autofocus = false,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.controller,
  });

  final String? initialValue;
  final TextAlign? textAlign;
  final IconData? leadingIcon;
  final bool autofocus;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textStyle = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface);
    final borderRadius = BorderRadius.circular(14);

    return SizedBox(
      height: InputMetrics.heightOf(context),
      child: TextFormField(
        controller: controller,
        initialValue: initialValue,
        focusNode: focusNode,
        autofocus: autofocus,
        readOnly: keyboardType == TextInputType.none,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        textAlign: textAlign ?? TextAlign.start,
        onChanged: onChanged,
        onFieldSubmitted: onSubmitted,
        textAlignVertical: TextAlignVertical.center,
        style: textStyle,
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: Spacing.md - Spacing.xs,
            vertical: Spacing.sm,
          ),
          filled: true,
          fillColor: colorScheme.surfaceContainerLow,
          border: OutlineInputBorder(
            borderRadius: borderRadius,
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: borderRadius,
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: borderRadius,
            borderSide: BorderSide(color: colorScheme.primary, width: 2),
          ),
          prefixIcon: leadingIcon == null
              ? null
              : Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: Spacing.md,
                    end: Spacing.sm,
                  ),
                  child: Icon(leadingIcon),
                ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: Spacing.md,
            minHeight: Spacing.md,
          ),
        ),
      ),
    );
  }
}
