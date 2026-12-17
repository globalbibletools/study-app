// ignore_for_file: file_names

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
    this.compact = false,
    this.isExpanded = true,
  });

  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final Widget? hint;
  final Widget? leadingIcon;
  final bool compact;
  final bool isExpanded;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final radius = compact ? 12.0 : 14.0;
    final borderRadius = BorderRadius.circular(radius);
    final textStyle = TextStyle(
      color: colorScheme.onSurface,
      fontSize: compact ? 15 : 16,
      fontWeight: FontWeight.w500,
    );
    final dropdown = DropdownButtonHideUnderline(
      child: DropdownButton<T>(
        value: value,
        items: items,
        isExpanded: isExpanded,
        hint: hint,
        borderRadius: borderRadius,
        dropdownColor: colorScheme.surfaceContainerLow,
        icon: Padding(
          padding: const EdgeInsetsDirectional.only(start: Spacing.xs),
          child: Icon(
            Icons.keyboard_arrow_down,
            color: colorScheme.onSurface,
            size: compact ? 20 : 24,
          ),
        ),
        style: textStyle,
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
      height: compact ? 36 : 48,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: borderRadius,
      ),
      child: CustomPaint(
        foregroundPainter: _InsetShadowPainter(
          borderRadius: borderRadius,
          color: colorScheme.shadow.withValues(alpha: 0.24),
        ),
        child: Padding(
          padding: compact
              ? const EdgeInsetsDirectional.only(
                  start: Spacing.md,
                  end: Spacing.sm,
                )
              : const EdgeInsets.symmetric(horizontal: Spacing.md),
          child: Row(
            mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
            spacing: Spacing.sm,
            children: [
              ?leadingIcon,
              if (isExpanded) Expanded(child: dropdown) else dropdown,
            ],
          ),
        ),
      ),
    );
  }
}

class _InsetShadowPainter extends CustomPainter {
  const _InsetShadowPainter({required this.borderRadius, required this.color});

  final BorderRadius borderRadius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = borderRadius.toRRect(Offset.zero & size);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

    canvas.save();
    canvas.clipRRect(rrect);
    canvas.translate(0, 1);
    canvas.drawRRect(rrect, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _InsetShadowPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.color != color;
  }
}
