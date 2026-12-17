// ignore_for_file: file_names

import 'package:gbt/design/input_metrics.dart';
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
  final Widget? leadingIcon;
  final bool isExpanded;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final borderRadius = BorderRadius.circular(14);
    final leading = leadingIcon;
    final dropdown = DropdownButtonHideUnderline(
      child: DropdownButton<T>(
        value: value,
        items: items,
        isExpanded: isExpanded,
        isDense: true,
        hint: hint,
        borderRadius: borderRadius,
        dropdownColor: colorScheme.surfaceContainerLow,
        icon: Padding(
          padding: const EdgeInsetsDirectional.only(start: Spacing.xs),
          child: Icon(Icons.keyboard_arrow_down, color: colorScheme.onSurface),
        ),
        style: Theme.of(context).textTheme.titleMedium,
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
      constraints: BoxConstraints(minHeight: InputMetrics.heightOf(context)),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: borderRadius,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: InputMetrics.paddingOf(context),
        ),
        child: Row(
          mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
          spacing: Spacing.sm,
          children: [
            if (leading != null)
              IconTheme(
                data: IconThemeData(color: colorScheme.primary),
                child: leading,
              ),
            if (isExpanded) Expanded(child: dropdown) else dropdown,
          ],
        ),
      ),
    );
  }
}
