// ignore_for_file: file_names

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/input_style.dart';
import 'package:gbt/design/spacing.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

class NumberInput extends StatefulWidget {
  NumberInput({
    super.key,
    required this.value,
    required this.onChanged,
    this.enableStepper = false,
    this.isExpanded = false,
    this.minValue,
    this.maxValue,
    this.step = 1,
    this.precision = 0,
    this.leadingIcon,
  }) : assert(precision >= 0 && precision <= 9),
       assert(step.isFinite && step > 0),
       assert(minValue == null || minValue.isFinite),
       assert(maxValue == null || maxValue.isFinite),
       assert(minValue == null || maxValue == null || minValue <= maxValue),
       assert(_isStepCompatible(step, precision)),
       assert(minValue == null || _isAligned(minValue, precision)),
       assert(maxValue == null || _isAligned(maxValue, precision));

  final num value;
  final ValueChanged<num> onChanged;
  final bool enableStepper;
  final bool isExpanded;
  final num? minValue;
  final num? maxValue;
  final num step;
  final int precision;
  final IconData? leadingIcon;

  static double _scaleFor(int precision) {
    var scale = 1.0;
    for (var i = 0; i < precision; i++) {
      scale *= 10;
    }
    return scale;
  }

  static bool _isStepCompatible(num step, int precision) {
    if (!step.isFinite || step <= 0) return false;
    final scaled = step * _scaleFor(precision);
    if (!scaled.isFinite) return false;
    final rounded = scaled.roundToDouble();
    return (scaled - rounded).abs() < 1e-7 && rounded >= 1;
  }

  static bool _isAligned(num value, int precision) {
    if (!value.isFinite) return false;
    final scaled = value * _scaleFor(precision);
    if (!scaled.isFinite) return false;
    return (scaled - scaled.roundToDouble()).abs() < 1e-7;
  }

  @override
  State<NumberInput> createState() => _NumberInputState();
}

class _NumberInputState extends State<NumberInput> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  late int _scale;
  late num _value;
  late String _decimalSeparator;
  bool _textInitialized = false;
  bool _userEdited = false;
  bool _externalValueChangedWhileFocused = false;

  @override
  void initState() {
    super.initState();
    _scale = _pow10(widget.precision);
    _value = _unitsToNum(_numToUnits(widget.value));
    _controller = TextEditingController();
    _focusNode = FocusNode()..addListener(_onFocusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context);
    final separator = NumberFormat.decimalPattern(
      locale.toString(),
    ).symbols.DECIMAL_SEP;
    if (!_textInitialized) {
      _textInitialized = true;
      _decimalSeparator = separator;
      _controller.text = _formatUnits(_numToUnits(_value));
    } else if (separator != _decimalSeparator) {
      _decimalSeparator = separator;
      if (!_focusNode.hasFocus && !_userEdited) {
        _writeText(_formatUnits(_numToUnits(_value)));
      }
    }
  }

  @override
  void didUpdateWidget(covariant NumberInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scale = _pow10(widget.precision);
    final valueChanged = widget.value != oldWidget.value;
    final precisionChanged = widget.precision != oldWidget.precision;
    if (!valueChanged && !precisionChanged) return;

    _value = _unitsToNum(_numToUnits(widget.value));
    if (_focusNode.hasFocus) {
      if (valueChanged || precisionChanged) {
        _externalValueChangedWhileFocused = true;
      }
      return;
    }
    _userEdited = false;
    _externalValueChangedWhileFocused = false;
    _writeText(_formatUnits(_numToUnits(_value)));
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  static int _pow10(int precision) {
    var result = 1;
    for (var i = 0; i < precision; i++) {
      result *= 10;
    }
    return result;
  }

  int _numToUnits(num value) {
    final scaled = value * _scale;
    final rounded = scaled.roundToDouble();
    if ((scaled - rounded).abs() < 1e-7) return rounded.toInt();
    return scaled.truncate().toInt();
  }

  num _unitsToNum(int units) {
    if (_scale == 1) return units;
    if (units % _scale == 0) return units ~/ _scale;
    return units / _scale;
  }

  int _clampUnits(int units) {
    var clamped = units;
    final min = widget.minValue;
    if (min != null) {
      final minUnits = _numToUnits(min);
      if (clamped < minUnits) clamped = minUnits;
    }
    final max = widget.maxValue;
    if (max != null) {
      final maxUnits = _numToUnits(max);
      if (clamped > maxUnits) clamped = maxUnits;
    }
    return clamped;
  }

  String _formatUnits(int units) {
    final negative = units < 0;
    final absolute = units.abs();
    final integerPart = absolute ~/ _scale;
    final fraction = absolute % _scale;
    var fractionText = widget.precision == 0
        ? ''
        : fraction.toString().padLeft(widget.precision, '0');
    if (fractionText.isNotEmpty) {
      fractionText = fractionText.replaceFirst(RegExp(r'0+$'), '');
    }
    final buffer = StringBuffer();
    if (negative && absolute != 0) buffer.write('-');
    buffer.write(integerPart);
    if (fractionText.isNotEmpty) {
      buffer.write(_decimalSeparator);
      buffer.write(fractionText);
    }
    return buffer.toString();
  }

  int? _parseUnits(String text) {
    if (text.isEmpty) return null;
    var body = text;
    var negative = false;
    if (body.startsWith('-')) {
      negative = true;
      body = body.substring(1);
    }
    if (body.isEmpty) return null;

    final separators = <String>{'.', _decimalSeparator};
    var separatorIndex = -1;
    for (var i = 0; i < body.length; i++) {
      final char = body[i];
      if (separators.contains(char)) {
        if (separatorIndex != -1) return null;
        separatorIndex = i;
      } else if (!_isAsciiDigit(char)) {
        return null;
      }
    }

    final integerText = separatorIndex == -1
        ? body
        : body.substring(0, separatorIndex);
    var fractionText = separatorIndex == -1
        ? ''
        : body.substring(separatorIndex + 1);
    if (integerText.isEmpty && fractionText.isEmpty) return null;

    if (fractionText.length > widget.precision) {
      fractionText = fractionText.substring(0, widget.precision);
    }
    fractionText = fractionText.padRight(widget.precision, '0');
    final digits = (integerText.isEmpty ? '0' : integerText) + fractionText;
    final units = int.tryParse(digits);
    if (units == null) return null;
    return negative ? -units : units;
  }

  static bool _isAsciiDigit(String char) {
    final code = char.codeUnitAt(0);
    return code >= 48 && code <= 57;
  }

  void _writeText(String text) {
    if (_controller.text == text) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _onFocusChanged() {
    final focused = _focusNode.hasFocus;
    if (focused) {
      _userEdited = false;
      _externalValueChangedWhileFocused = false;
    } else {
      _commitOnBlur();
    }
    if (mounted) setState(() {});
  }

  void _onTextChanged(String text) {
    _userEdited = true;
    _externalValueChangedWhileFocused = false;
  }

  void _commitOnBlur() {
    if (!_userEdited) {
      if (_externalValueChangedWhileFocused) {
        _externalValueChangedWhileFocused = false;
        _writeText(_formatUnits(_numToUnits(_value)));
      }
      return;
    }
    _userEdited = false;
    _externalValueChangedWhileFocused = false;
    final parsed = _parseUnits(_controller.text);
    if (parsed == null) {
      _writeText(_formatUnits(_numToUnits(_value)));
      return;
    }
    final previous = _value;
    final committedUnits = _clampUnits(parsed);
    _value = _unitsToNum(committedUnits);
    _writeText(_formatUnits(committedUnits));
    if (_value != previous) {
      widget.onChanged(_value);
    }
  }

  void _step(int direction) {
    final previous = _value;
    final parsed = _parseUnits(_controller.text);
    final base = _clampUnits(parsed ?? _numToUnits(_value));
    final nextUnits = _clampUnits(base + direction * _numToUnits(widget.step));
    _value = _unitsToNum(nextUnits);
    _userEdited = false;
    _externalValueChangedWhileFocused = false;
    _writeText(_formatUnits(nextUnits));
    if (_value != previous) {
      widget.onChanged(_value);
    }
    if (!_focusNode.hasFocus) {
      _focusNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final style = InputStyle.textStyle(context);
    final height = InputStyle.heightOf(context);
    final focused = _focusNode.hasFocus;
    final borderRadius = InputStyle.borderRadius();

    final numberField = TextField(
      controller: _controller,
      focusNode: _focusNode,
      keyboardType: TextInputType.numberWithOptions(
        decimal: widget.precision > 0,
        signed: widget.minValue != null && widget.minValue! < 0,
      ),
      textAlign: TextAlign.start,
      textAlignVertical: TextAlignVertical.center,
      textInputAction: TextInputAction.done,
      maxLines: 1,
      inputFormatters: [
        _NumberInputFormatter(decimalSeparator: _decimalSeparator),
      ],
      onChanged: _onTextChanged,
      onSubmitted: (_) => _focusNode.unfocus(),
      onTapOutside: (_) => _focusNode.unfocus(),
      style: style,
      decoration: const InputDecoration.collapsed(hintText: null),
    );

    final Widget numberRegion;
    if (widget.isExpanded) {
      numberRegion = Expanded(child: numberField);
    } else {
      final minWidth = _measureText(context, '000', style) + 2;
      numberRegion = ValueListenableBuilder<TextEditingValue>(
        valueListenable: _controller,
        builder: (context, value, _) {
          final text = value.text.isEmpty ? '0' : value.text;
          final width = math.max(
            minWidth,
            _measureText(context, text, style) + 2,
          );
          return SizedBox(width: width, child: numberField);
        },
      );
    }

    final buttons = widget.enableStepper
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _stepButton(
                icon: Icons.remove,
                label: l10n.decrease,
                height: height,
                onPressed: () => _step(-1),
              ),
              _stepButton(
                icon: Icons.add,
                label: l10n.increase,
                height: height,
                onPressed: () => _step(1),
              ),
            ],
          )
        : null;

    return SizedBox(
      height: height,
      width: widget.isExpanded ? double.infinity : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: InputStyle.fillColor(context),
          borderRadius: borderRadius,
          border: focused
              ? Border.all(color: colorScheme.primary, width: 2)
              : null,
        ),
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: Spacing.sm,
            end: buttons != null ? Spacing.xs : Spacing.sm,
          ),
          child: TextFieldTapRegion(
            child: Row(
              mainAxisSize: widget.isExpanded
                  ? MainAxisSize.max
                  : MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (widget.leadingIcon != null) ...[
                  IconTheme(
                    data: InputStyle.leadingIconStyle(context),
                    child: Icon(widget.leadingIcon),
                  ),
                  const SizedBox(width: Spacing.xs),
                ],
                numberRegion,
                if (buttons != null) ...[
                  const SizedBox(width: Spacing.sm),
                  buttons,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  double _measureText(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    return painter.width;
  }

  Widget _stepButton({
    required IconData icon,
    required String label,
    required double height,
    required VoidCallback onPressed,
  }) {
    final button = Button.icon(
      icon: icon,
      text: label,
      isCompact: true,
      onPressed: onPressed,
    );
    if (height >= 28) {
      return ExcludeFocus(child: button);
    }
    return ExcludeFocus(
      child: SizedBox(
        width: height,
        height: height,
        child: FittedBox(fit: BoxFit.scaleDown, child: button),
      ),
    );
  }
}

class _NumberInputFormatter extends TextInputFormatter {
  const _NumberInputFormatter({required this.decimalSeparator});

  final String decimalSeparator;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return _isValidPartial(newValue.text) ? newValue : oldValue;
  }

  bool _isValidPartial(String text) {
    if (text.isEmpty) return true;
    var index = 0;
    if (text.startsWith('-')) {
      index = 1;
      if (text.length == 1) return true;
    }
    var sawSeparator = false;
    for (; index < text.length; index++) {
      final char = text[index];
      final code = char.codeUnitAt(0);
      if (code >= 48 && code <= 57) continue;
      if (char == '.' || char == decimalSeparator) {
        if (sawSeparator) return false;
        sawSeparator = true;
        continue;
      }
      return false;
    }
    return true;
  }
}
