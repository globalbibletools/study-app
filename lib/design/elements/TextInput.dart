// ignore_for_file: file_names

import 'package:gbt/design/input_style.dart';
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
    final textStyle = InputStyle.textStyle(context);
    final borderRadius = InputStyle.borderRadius();
    const outlineGap = 4.0;
    final padding =
        (InputStyle.heightOf(context) - InputStyle.lineHeightOf(context)) / 2;

    return TextFormField(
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
        contentPadding: EdgeInsets.symmetric(
          horizontal: padding - outlineGap,
          vertical: padding,
        ),
        filled: true,
        fillColor: InputStyle.fillColor(context),
        border: OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide.none,
          gapPadding: outlineGap,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide.none,
          gapPadding: outlineGap,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: borderRadius,
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
          gapPadding: outlineGap,
        ),
        prefixIcon: leadingIcon == null
            ? null
            : Padding(
                padding: EdgeInsetsDirectional.only(start: padding),
                child: IconTheme(
                  data: InputStyle.leadingIconStyle(context),
                  child: Icon(leadingIcon),
                ),
              ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: Spacing.md,
          minHeight: Spacing.md,
        ),
      ),
    );
  }
}
