import 'package:material_ui/material_ui.dart';

class ProgressCircle extends StatelessWidget {
  static const double defaultSize = 64;

  const ProgressCircle({
    super.key,
    required this.percent,
    this.size = defaultSize,
    this.strokeWidth = 6,
    this.textStyle,
  });

  final double percent;
  final double size;
  final double strokeWidth;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final labelStyle = textStyle ?? theme.textTheme.labelLarge;
    final normalizedPercent = percent.clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              value: normalizedPercent,
              strokeWidth: strokeWidth,
              strokeAlign: CircularProgressIndicator.strokeAlignInside,
              color: colorScheme.primary,
              backgroundColor: colorScheme.primary.withValues(alpha: 0.16),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${(normalizedPercent * 100).round()}%',
                style: labelStyle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
