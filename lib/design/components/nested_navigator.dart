import 'package:material_ui/material_ui.dart';

class NestedNavigator extends StatefulWidget {
  const NestedNavigator({super.key, required this.child});

  final Widget child;

  @override
  State<NestedNavigator> createState() => _NestedNavigatorState();
}

class _NestedNavigatorState extends State<NestedNavigator> {
  final GlobalKey<NavigatorState> _innerKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return NavigatorPopHandler(
      onPopWithResult: (result) => _innerKey.currentState!.maybePop(),
      child: Navigator(
        key: _innerKey,
        onGenerateRoute: (_) => MaterialPageRoute(
          builder: (_) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, result) =>
                Navigator.of(context).pop(),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
