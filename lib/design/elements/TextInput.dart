// ignore_for_file: file_names

import 'package:flutter/services.dart' show TextInputFormatter;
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
    this.keyboardType,
    this.textInputAction,
    this.textAlign,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.leadingIcon,
  });

  final TextEditingController? controller;
  final String? initialValue;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool readOnly;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextAlign? textAlign;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final IconData? leadingIcon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textStyle = Theme.of(
      context,
    ).textTheme.titleMedium?.copyWith(color: colorScheme.onSurface);
    final borderRadius = BorderRadius.circular(14);

    return SizedBox(
      height: 48,
      child: CustomPaint(
        key: const Key('text-input-shadow'),
        foregroundPainter: _InsetShadowPainter(
          borderRadius: borderRadius,
          color: colorScheme.shadow.withValues(alpha: 0.2),
        ),
        child: TextFormField(
          controller: controller,
          initialValue: initialValue,
          focusNode: focusNode,
          autofocus: autofocus,
          readOnly: readOnly,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          textAlign: textAlign ?? TextAlign.start,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          onFieldSubmitted: onSubmitted,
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
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect);
    canvas.save();
    canvas.clipRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = Spacing.xs
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, Spacing.xs);
    canvas.drawRRect(rrect.shift(const Offset(0, Spacing.xs / 2)), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_InsetShadowPainter oldDelegate) =>
      borderRadius != oldDelegate.borderRadius || color != oldDelegate.color;
}
