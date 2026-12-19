// ignore_for_file: file_names

import 'package:material_ui/material_ui.dart';

class Spinner extends StatelessWidget {
  const Spinner({super.key, this.size = 18, this.strokeWidth = 2, this.color});

  final double size;
  final double strokeWidth;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        strokeWidth: strokeWidth,
        color: color ?? Theme.of(context).colorScheme.primary,
      ),
    );
  }
}
