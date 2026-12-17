import 'package:gbt/design/radius_scale.dart';
import 'package:gbt/design/spacing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class NumberStepperInput extends StatefulWidget {
  const NumberStepperInput({
    super.key,
    required this.initialValue,
    required this.onChanged,
    this.minValue = 1,
    this.maxValue,
    this.step = 1,
    this.allowDecimal = false,
    this.keyPrefix = 'number-stepper',
    this.leadingIcon,
  });

  final num initialValue;
  final ValueChanged<num> onChanged;
  final num minValue;
  final num? maxValue;
  final num step;
  final bool allowDecimal;
  final String keyPrefix;
  final IconData? leadingIcon;

  @override
  State<NumberStepperInput> createState() => _NumberStepperInputState();
}

class _NumberStepperInputState extends State<NumberStepperInput> {
  late num _value;
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _value = _clamp(widget.initialValue);
    _controller = TextEditingController(text: _format(_value));
    _focusNode = FocusNode()..addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (!mounted) return;
    setState(() => _focused = _focusNode.hasFocus);
  }

  num _clamp(num value) {
    final max = widget.maxValue;
    if (max != null && value > max) return max;
    return value;
  }

  void _setValue(num value) {
    if (value < widget.minValue) return;
    final next = _clamp(value);
    if (next == _value) return;

    setState(() => _value = next);
    _syncController();
    widget.onChanged(next);
  }

  void _onTextChanged(String text) {
    final parsed = _parse(text);
    if (parsed == null || parsed < widget.minValue) return;

    final next = _clamp(parsed);
    if (next == _value) return;

    setState(() => _value = next);
    widget.onChanged(next);
  }

  num? _parse(String text) {
    final normalized = text.replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    if (widget.allowDecimal) return double.tryParse(normalized);
    return int.tryParse(normalized);
  }

  String _format(num value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toString();
  }

  void _syncController() {
    final text = _format(_value);
    if (_controller.text == text) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Widget _circleButton({
    required Key key,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return IconButton(
      key: key,
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      style: IconButton.styleFrom(
        fixedSize: const Size(34, 34),
        minimumSize: const Size(34, 34),
        padding: EdgeInsets.zero,
        foregroundColor: colorScheme.primary,
        backgroundColor: colorScheme.surfaceContainerLow,
        side: BorderSide(color: colorScheme.primary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RadiusScale.md),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Spacing.xs,
      children: [
        _circleButton(
          key: Key('${widget.keyPrefix}-decrease'),
          icon: Icons.remove,
          onTap: () => _setValue(_value - widget.step),
        ),
        _NumberStepperField(
          keyPrefix: widget.keyPrefix,
          controller: _controller,
          focusNode: _focusNode,
          focused: _focused,
          allowDecimal: widget.allowDecimal,
          allowZero: widget.minValue <= 0,
          leadingIcon: widget.leadingIcon,
          onChanged: _onTextChanged,
        ),
        _circleButton(
          key: Key('${widget.keyPrefix}-increase'),
          icon: Icons.add,
          onTap: () => _setValue(_value + widget.step),
        ),
      ],
    );
  }
}

class _NumberStepperField extends StatelessWidget {
  const _NumberStepperField({
    required this.keyPrefix,
    required this.controller,
    required this.focusNode,
    required this.focused,
    required this.allowDecimal,
    required this.allowZero,
    required this.leadingIcon,
    required this.onChanged,
  });

  final String keyPrefix;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool focused;
  final bool allowDecimal;
  final bool allowZero;
  final IconData? leadingIcon;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(14);
    final width = leadingIcon == null ? 52.0 : 52.0 + Spacing.lg;

    return Container(
      width: width,
      height: 34,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: radius,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: focused ? colorScheme.primary : Colors.transparent,
          width: 2,
        ),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: CustomPaint(
          key: Key('$keyPrefix-field-shadow'),
          painter: _InsetShadowPainter(
            borderRadius: radius,
            color: colorScheme.shadow.withValues(alpha: 0.18),
            offset: const Offset(0, 1),
            blurRadius: 3,
          ),
          child: Row(
            children: [
              if (leadingIcon != null) ...[
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: Spacing.sm),
                  child: Icon(
                    leadingIcon,
                    size: 16,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: Spacing.xs),
              ],
              Expanded(
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (context, value, _) {
                    final fontSize = switch (value.text.length) {
                      <= 3 => 26.0,
                      4 => 22.0,
                      _ => 18.0,
                    };
                    return Center(
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        keyboardType: TextInputType.numberWithOptions(
                          decimal: allowDecimal,
                        ),
                        textAlign: TextAlign.center,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [
                          _NumberInputFormatter(
                            allowDecimal: allowDecimal,
                            allowZero: allowZero,
                          ),
                        ],
                        onChanged: onChanged,
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight: FontWeight.w500,
                          color: colorScheme.onSurface,
                        ),
                        decoration: const InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InsetShadowPainter extends CustomPainter {
  const _InsetShadowPainter({
    required this.borderRadius,
    required this.color,
    required this.offset,
    required this.blurRadius,
  });

  final BorderRadius borderRadius;
  final Color color;
  final Offset offset;
  final double blurRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = borderRadius.toRRect(Offset.zero & size);
    final inner = borderRadius.toRRect((Offset.zero & size).shift(offset));
    final shadowPath = Path.combine(
      PathOperation.difference,
      Path()..addRRect(outer),
      Path()..addRRect(inner),
    );

    canvas.save();
    canvas.clipRRect(outer);
    canvas.drawPath(
      shadowPath,
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurRadius),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _InsetShadowPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.color != color ||
        oldDelegate.offset != offset ||
        oldDelegate.blurRadius != blurRadius;
  }
}

class _NumberInputFormatter extends TextInputFormatter {
  const _NumberInputFormatter({
    required this.allowDecimal,
    required this.allowZero,
  });

  final bool allowDecimal;
  final bool allowZero;

  static final _decimalInput = RegExp(r'^\d*[.,]?\d*$');
  static final _positiveIntegerInput = RegExp(r'^[1-9][0-9]*$');
  static final _nonNegativeIntegerInput = RegExp(r'^[0-9]+$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;

    final valid = allowDecimal
        ? _decimalInput.hasMatch(newValue.text)
        : (allowZero ? _nonNegativeIntegerInput : _positiveIntegerInput)
              .hasMatch(newValue.text);
    return valid ? newValue : oldValue;
  }
}
