// ignore_for_file: file_names

import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:gbt/design/input_metrics.dart';
import 'package:gbt/design/spacing.dart';
import 'package:material_ui/material_ui.dart';

class TextInput extends StatelessWidget {
  const TextInput({
    super.key,
    this.controller,
    this.initialValue,
    this.focusNode,
    this.autofocus = false,
    this.readOnly = false,
    this.showCursor,
    this.keyboardType,
    this.textInputAction,
    this.textAlign,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.onTapOutside,
    this.leadingIcon,
    this.trailingIcon,
    this.onTrailingIconPressed,
  });

  final TextEditingController? controller;
  final String? initialValue;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool readOnly;
  final bool? showCursor;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextAlign? textAlign;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TapRegionCallback? onTapOutside;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final VoidCallback? onTrailingIconPressed;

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
        readOnly: readOnly,
        showCursor: showCursor,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        textAlign: textAlign ?? TextAlign.start,
        inputFormatters: inputFormatters,
        onChanged: onChanged,
        onFieldSubmitted: onSubmitted,
        onTapOutside: onTapOutside,
        textAlignVertical: TextAlignVertical.center,
        style: textStyle,
        decoration: InputDecoration(
          isDense: true,
          // OutlineInputBorder adds a 4px input gap, so 12px here yields
          // the 16px content inset on each side.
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
          suffixIcon: trailingIcon == null
              ? null
              : IconButton(
                  onPressed: onTrailingIconPressed,
                  icon: Icon(trailingIcon),
                ),
        ),
      ),
    );
  }
}
