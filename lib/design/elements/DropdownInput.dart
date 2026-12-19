// ignore_for_file: file_names

import 'package:gbt/design/input_style.dart';
import 'package:gbt/design/spacing.dart';
import 'package:material_ui/material_ui.dart';

class DropdownInput<T> extends StatelessWidget {
  const DropdownInput({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
    this.leadingIcon,
    this.isExpanded = true,
  });

  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final Widget? hint;
  final IconData? leadingIcon;
  final bool isExpanded;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final borderRadius = InputStyle.borderRadius();
    final fillColor = InputStyle.fillColor(context);
    final leading = leadingIcon;
    final dropdown = DropdownButtonHideUnderline(
      child: DropdownButton<T>(
        value: value,
        items: items,
        isExpanded: isExpanded,
        isDense: true,
        hint: hint,
        borderRadius: borderRadius,
        dropdownColor: fillColor,
        icon: Padding(
          padding: const EdgeInsetsDirectional.only(start: Spacing.xs),
          child: Icon(Icons.keyboard_arrow_down, color: colorScheme.onSurface),
        ),
        style: InputStyle.textStyle(context),
        selectedItemBuilder: (context) => [
          for (final item in items)
            if (item.value == value)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: item.child,
              )
            else
              const SizedBox.shrink(),
        ],
        onChanged: onChanged,
      ),
    );

    return Container(
      constraints: BoxConstraints(minHeight: InputStyle.heightOf(context)),
      decoration: BoxDecoration(color: fillColor, borderRadius: borderRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
        child: Row(
          mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
          spacing: Spacing.xs,
          children: [
            if (leading != null)
              IconTheme(
                data: InputStyle.leadingIconStyle(context),
                child: Icon(leading),
              ),
            if (isExpanded) Expanded(child: dropdown) else dropdown,
          ],
        ),
      ),
    );
  }
}
