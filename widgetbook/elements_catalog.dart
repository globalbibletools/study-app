import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/elements/DropdownInput.dart';
import 'package:gbt/design/elements/NumberInput.dart';
import 'package:gbt/design/elements/Spinner.dart';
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
            leadingIcon: leadingIconOption.icon,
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

enum _NumberLeadingIconOption { none, calendar, clock }

extension on _NumberLeadingIconOption {
  String get label => switch (this) {
    _NumberLeadingIconOption.none => 'None',
    _NumberLeadingIconOption.calendar => 'Calendar',
    _NumberLeadingIconOption.clock => 'Clock',
  };

  IconData? get icon => switch (this) {
    _NumberLeadingIconOption.none => null,
    _NumberLeadingIconOption.calendar => Icons.calendar_today_outlined,
    _NumberLeadingIconOption.clock => Icons.schedule,
  };
}

class NumberInputCatalog extends StatefulWidget {
  const NumberInputCatalog({super.key});

  @override
  State<NumberInputCatalog> createState() => _NumberInputCatalogState();
}

class _NumberInputCatalogState extends State<NumberInputCatalog> {
  num _value = 10;

  @override
  Widget build(BuildContext context) {
    final enableStepper = context.knobs.boolean(
      label: 'Stepper',
      initialValue: true,
    );
    final isExpanded = context.knobs.boolean(
      label: 'Expanded',
      initialValue: false,
    );
    final leadingIconOption = context.knobs.object
        .dropdown<_NumberLeadingIconOption>(
          label: 'Leading icon',
          options: _NumberLeadingIconOption.values,
          initialOption: _NumberLeadingIconOption.none,
          labelBuilder: (option) => option.label,
        );
    final precision = context.knobs.int.slider(
      label: 'Precision',
      initialValue: 0,
      min: 0,
      max: 2,
    );
    final minValue = context.knobs.int.slider(
      label: 'Min',
      initialValue: 0,
      min: 0,
      max: 20,
    );
    final maxValue = context.knobs.int.slider(
      label: 'Max',
      initialValue: 50,
      min: 20,
      max: 100,
    );
    final step = context.knobs.int.slider(
      label: 'Step',
      initialValue: 1,
      min: 1,
      max: 5,
    );

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: NumberInput(
            value: _value,
            enableStepper: enableStepper,
            isExpanded: isExpanded,
            minValue: minValue,
            maxValue: maxValue,
            step: step,
            precision: precision,
            leadingIcon: leadingIconOption.icon,
            onChanged: (value) => setState(() => _value = value),
          ),
        ),
      ),
    );
  }
}

enum _ButtonType { filled, outlined, ghost, icon, link }

extension on _ButtonType {
  String get label => switch (this) {
    _ButtonType.filled => 'Filled',
    _ButtonType.outlined => 'Outlined',
    _ButtonType.ghost => 'Ghost',
    _ButtonType.icon => 'Icon',
    _ButtonType.link => 'Link',
  };
}

enum _ButtonIconAlignmentOption { start, end }

extension on _ButtonIconAlignmentOption {
  String get label => switch (this) {
    _ButtonIconAlignmentOption.start => 'Start',
    _ButtonIconAlignmentOption.end => 'End',
  };

  IconAlignment get value => switch (this) {
    _ButtonIconAlignmentOption.start => IconAlignment.start,
    _ButtonIconAlignmentOption.end => IconAlignment.end,
  };
}

enum _ButtonIconOption { none, add, search }

extension on _ButtonIconOption {
  String get label => switch (this) {
    _ButtonIconOption.none => 'None',
    _ButtonIconOption.add => 'Add',
    _ButtonIconOption.search => 'Search',
  };

  IconData? get icon => switch (this) {
    _ButtonIconOption.none => null,
    _ButtonIconOption.add => Icons.add,
    _ButtonIconOption.search => Icons.search,
  };
}

class ButtonCatalog extends StatelessWidget {
  const ButtonCatalog({super.key});

  @override
  Widget build(BuildContext context) {
    final type = context.knobs.object.dropdown<_ButtonType>(
      label: 'Type',
      options: _ButtonType.values,
      initialOption: _ButtonType.filled,
      labelBuilder: (option) => option.label,
    );
    final icon = context.knobs.object
        .dropdown<_ButtonIconOption>(
          label: 'Icon',
          options: _ButtonIconOption.values,
          initialOption: _ButtonIconOption.none,
          labelBuilder: (option) => option.label,
        )
        .icon;
    final expanded = context.knobs.boolean(
      label: 'Expanded',
      initialValue: false,
    );
    final destructive = context.knobs.boolean(
      label: 'Destructive',
      initialValue: false,
    );
    final loading = context.knobs.boolean(
      label: 'Loading',
      initialValue: false,
    );
    final loadingText = context.knobs.string(
      label: 'Loading text',
      initialValue: 'Loading…',
    );
    final compact = context.knobs.boolean(
      label: 'Compact',
      initialValue: false,
    );
    final iconAlignment = context.knobs.object
        .dropdown<_ButtonIconAlignmentOption>(
          label: 'Icon alignment',
          options: _ButtonIconAlignmentOption.values,
          initialOption: _ButtonIconAlignmentOption.start,
          labelBuilder: (option) => option.label,
        )
        .value;

    final button = switch (type) {
      _ButtonType.filled => Button.filled(
        text: 'Click Me',
        icon: icon,
        iconAlignment: iconAlignment,
        isExpanded: expanded,
        isDestructive: destructive,
        isLoading: loading,
        loadingText: loadingText.isEmpty ? null : loadingText,
        isCompact: compact,
        onPressed: () {},
      ),
      _ButtonType.outlined => Button.outlined(
        text: 'Click Me',
        icon: icon,
        iconAlignment: iconAlignment,
        isExpanded: expanded,
        isDestructive: destructive,
        isLoading: loading,
        loadingText: loadingText.isEmpty ? null : loadingText,
        isCompact: compact,
        onPressed: () {},
      ),
      _ButtonType.ghost => Button.ghost(
        text: 'Click Me',
        icon: icon,
        iconAlignment: iconAlignment,
        isExpanded: expanded,
        isDestructive: destructive,
        isLoading: loading,
        loadingText: loadingText.isEmpty ? null : loadingText,
        isCompact: compact,
        onPressed: () {},
      ),
      _ButtonType.icon => Button.icon(
        icon: icon ?? Icons.add,
        text: 'Click Me',
        isDestructive: destructive,
        isLoading: loading,
        isCompact: compact,
        onPressed: () {},
      ),
      _ButtonType.link => Button.link(
        text: 'Click Me',
        icon: icon,
        iconAlignment: iconAlignment,
        onPressed: () {},
      ),
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: button,
        ),
      ),
    );
  }
}

class SpinnerCatalog extends StatelessWidget {
  const SpinnerCatalog({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: Spinner());
  }
}
