// ignore_for_file: file_names

import 'package:gbt/design/input_style.dart';
import 'package:gbt/design/spacing.dart';
import 'package:material_ui/material_ui.dart';

class TextInput extends StatefulWidget {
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
    this.keyboardBuilder,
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
  final Widget Function(BuildContext, TextEditingController)? keyboardBuilder;

  @override
  State<TextInput> createState() => _TextInputState();
}

class _TextInputState extends State<TextInput> {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  late bool _ownsController;
  late bool _ownsFocusNode;

  @override
  void initState() {
    super.initState();
    _controller = _resolveController();
    _focusNode = _resolveFocusNode();
    _focusNode.addListener(_onFocusChanged);
  }

  TextEditingController _resolveController() {
    _ownsController = widget.controller == null;
    return widget.controller ??
        TextEditingController(text: widget.initialValue);
  }

  FocusNode _resolveFocusNode() {
    _ownsFocusNode = widget.focusNode == null;
    return widget.focusNode ?? FocusNode();
  }

  void _onFocusChanged() {
    if (widget.keyboardBuilder == null) return;
    setState(() {});
  }

  void _disposeAfterFrame(ChangeNotifier notifier) {
    WidgetsBinding.instance.addPostFrameCallback((_) => notifier.dispose());
  }

  @override
  void didUpdateWidget(covariant TextInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      if (_ownsController) _disposeAfterFrame(_controller);
      _controller = _resolveController();
    }
    if (widget.focusNode != oldWidget.focusNode) {
      _focusNode.removeListener(_onFocusChanged);
      if (_ownsFocusNode) _disposeAfterFrame(_focusNode);
      _focusNode = _resolveFocusNode();
      _focusNode.addListener(_onFocusChanged);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    if (_ownsFocusNode) _focusNode.dispose();
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textStyle = InputStyle.textStyle(context);
    final borderRadius = InputStyle.borderRadius();
    const outlineGap = 4.0;
    final padding =
        (InputStyle.heightOf(context) - InputStyle.lineHeightOf(context)) / 2;

    final field = SizedBox(
      height: InputStyle.heightOf(context),
      child: TextFormField(
        controller: _controller,
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        readOnly: widget.keyboardBuilder != null,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        textAlign: widget.textAlign ?? TextAlign.start,
        onChanged: widget.onChanged,
        onFieldSubmitted: widget.onSubmitted,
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
          prefixIcon: widget.leadingIcon == null
              ? null
              : Padding(
                  padding: EdgeInsetsDirectional.only(start: padding),
                  child: IconTheme(
                    data: InputStyle.leadingIconStyle(context),
                    child: Icon(widget.leadingIcon),
                  ),
                ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: Spacing.md,
            minHeight: Spacing.md,
          ),
        ),
      ),
    );

    final keyboardBuilder = widget.keyboardBuilder;
    if (keyboardBuilder == null) return field;

    return TextFieldTapRegion(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          field,
          if (_focusNode.hasFocus) keyboardBuilder(context, _controller),
        ],
      ),
    );
  }
}
