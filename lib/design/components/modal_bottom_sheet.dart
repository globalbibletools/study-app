import 'package:gbt/design/radius_scale.dart';
import 'package:material_ui/material_ui.dart';

class ModalBottomSheet extends StatelessWidget {
  const ModalBottomSheet({
    super.key,
    required this.child,
    this.heightFactor = 0.85,
  });

  final Widget child;
  final double heightFactor;

  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    double heightFactor = 0.85,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(RadiusScale.lg),
        ),
      ),
      builder: (sheetContext) => ModalBottomSheet(
        heightFactor: heightFactor,
        child: builder(sheetContext),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * heightFactor,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(RadiusScale.lg),
        ),
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: _handle(context),
                ),
                const SizedBox(height: 16),
                Expanded(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _handle(BuildContext context) {
    return Container(
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }
}
