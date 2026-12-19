import 'package:gbt/design/elements/DropdownInput.dart';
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

enum _DropdownLeadingIconOption { none, globe }

extension on _DropdownLeadingIconOption {
  String get label => switch (this) {
    _DropdownLeadingIconOption.none => 'None',
    _DropdownLeadingIconOption.globe => 'Globe',
  };

  IconData? get icon => switch (this) {
    _DropdownLeadingIconOption.none => null,
    _DropdownLeadingIconOption.globe => Icons.language,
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

const _bookOptions = [
  'Genesis',
  'Exodus',
  'Leviticus',
  'Numbers',
  'Deuteronomy',
];

class DropdownInputCatalog extends StatefulWidget {
  const DropdownInputCatalog({super.key});

  @override
  State<DropdownInputCatalog> createState() => _DropdownInputCatalogState();
}

class _DropdownInputCatalogState extends State<DropdownInputCatalog> {
  String? _selected = _bookOptions.first;

  @override
  Widget build(BuildContext context) {
    final isExpanded = context.knobs.boolean(
      label: 'Expanded',
      initialValue: true,
    );
    final leadingIconOption = context.knobs.object
        .dropdown<_DropdownLeadingIconOption>(
          label: 'Leading icon',
          options: _DropdownLeadingIconOption.values,
          initialOption: _DropdownLeadingIconOption.none,
          labelBuilder: (option) => option.label,
        );
    final leadingIcon = switch (leadingIconOption.icon) {
      null => null,
      final icon => Icon(icon),
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: DropdownInput<String>(
            value: _selected,
            items: [
              for (final book in _bookOptions)
                DropdownMenuItem(value: book, child: Text(book)),
            ],
            leadingIcon: leadingIcon,
            isExpanded: isExpanded,
            onChanged: (value) {
              if (value == null) return;
              setState(() => _selected = value);
            },
          ),
        ),
      ),
    );
  }
}
