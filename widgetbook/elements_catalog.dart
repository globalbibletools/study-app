import 'package:gbt/design/elements/TextInput.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook/widgetbook.dart';

enum _LeadingIconOption { none, search }

extension on _LeadingIconOption {
  String get label => switch (this) {
    _LeadingIconOption.none => 'None',
    _LeadingIconOption.search => 'Search',
  };

  IconData? get icon => switch (this) {
    _LeadingIconOption.none => null,
    _LeadingIconOption.search => Icons.search,
  };
}

class TextInputCatalog extends StatelessWidget {
  const TextInputCatalog({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final leadingIcon = context.knobs.object
        .dropdown<_LeadingIconOption>(
          label: 'Leading icon',
          options: _LeadingIconOption.values,
          initialOption: _LeadingIconOption.none,
          labelBuilder: (option) => option.label,
        )
        .icon;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SizedBox(
          width: 360,
          child: TextInput(controller: controller, leadingIcon: leadingIcon),
        ),
      ),
    );
  }
}
