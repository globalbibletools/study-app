import 'package:material_ui/material_ui.dart';
import 'package:gbt/features/gloss_preview/gloss_binding.dart';
import 'package:gbt/features/gloss_preview/sparkle_icon.dart';
import 'package:gbt/ui/common/resource_language_text_direction.dart';

class GlossPreview extends StatefulWidget {
  const GlossPreview({
    super.key,
    required String wordId,
    bool acquire = false,
    this.textStyle,
    this.selectable = false,
  }) : _binding = null,
       _wordId = wordId,
       _acquire = acquire;

  const GlossPreview.bound({
    super.key,
    required GlossBinding binding,
    this.textStyle,
    this.selectable = false,
  }) : _binding = binding,
       _wordId = null,
       _acquire = false;

  final GlossBinding? _binding;
  final String? _wordId;
  final bool _acquire;
  final TextStyle? textStyle;
  final bool selectable;

  @override
  State<GlossPreview> createState() => _GlossPreviewState();
}

class _GlossPreviewState extends State<GlossPreview> {
  GlossBinding? _ownedBinding;

  GlossBinding get _binding => widget._binding ?? _ownedBinding!;

  @override
  void initState() {
    super.initState();
    if (widget._binding == null) {
      _ownedBinding = GlossBinding(
        wordId: widget._wordId!,
        acquire: widget._acquire,
      );
    }
  }

  @override
  void didUpdateWidget(covariant GlossPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget._binding == null &&
        (widget._wordId != oldWidget._wordId ||
            widget._acquire != oldWidget._acquire)) {
      _ownedBinding?.dispose();
      _ownedBinding = GlossBinding(
        wordId: widget._wordId!,
        acquire: widget._acquire,
      );
    }
  }

  @override
  void dispose() {
    _ownedBinding?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _binding,
      builder: (context, child) {
        final gloss = _binding.gloss;
        if (gloss == null || gloss.text.isEmpty) {
          return const SizedBox.shrink();
        }

        final inheritedStyle = DefaultTextStyle.of(context).style;
        final style = inheritedStyle.copyWith(
          fontSize: widget.textStyle?.fontSize ?? inheritedStyle.fontSize,
        );
        final iconSize = style.fontSize ?? 24;
        final iconColor = Theme.of(context).colorScheme.primary;
        final text = widget.selectable
            ? SelectableText(
                gloss.text,
                textAlign: TextAlign.left,
                textDirection: _binding.direction.toTextDirection,
                style: style,
              )
            : Text(
                gloss.text,
                textDirection: _binding.direction.toTextDirection,
                style: style,
              );

        return Row(
          mainAxisSize: widget.selectable ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(
                top: iconSize * ((style.height ?? 1) - 1) / 2,
              ),
              child: gloss.isAiGenerated
                  ? SparkleIconWidget(size: iconSize, color: iconColor)
                  : Icon(Icons.translate, size: iconSize, color: iconColor),
            ),
            SizedBox(width: iconSize * 0.35),
            if (widget.selectable) Expanded(child: text) else text,
          ],
        );
      },
    );
  }
}
