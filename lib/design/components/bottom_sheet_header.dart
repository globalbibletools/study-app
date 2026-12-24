import 'package:material_ui/material_ui.dart';

class BottomSheetHeader extends StatelessWidget implements PreferredSizeWidget {
  const BottomSheetHeader({
    super.key,
    required this.title,
    this.actions = const <Widget>[],
  });

  final Widget title;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleStyle =
        theme.appBarTheme.titleTextStyle ?? theme.textTheme.titleLarge;

    return SizedBox(
      height: preferredSize.height,
      child: NavigationToolbar(
        centerMiddle: actions.length <= 1,
        middleSpacing: NavigationToolbar.kMiddleSpacing,
        middle: Semantics(
          header: true,
          child: DefaultTextStyle(
            style: titleStyle!,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            child: title,
          ),
        ),
        trailing: actions.isEmpty
            ? null
            : Padding(
                padding: const EdgeInsetsDirectional.only(end: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: actions),
              ),
      ),
    );
  }
}
