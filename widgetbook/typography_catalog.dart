import 'package:material_ui/material_ui.dart';

class TypographyCatalog extends StatelessWidget {
  const TypographyCatalog({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final groups = <List<({String name, TextStyle? style})>>[
      [
        (name: 'displayLarge', style: theme.textTheme.displayLarge),
        (name: 'displayMedium', style: theme.textTheme.displayMedium),
        (name: 'displaySmall', style: theme.textTheme.displaySmall),
      ],
      [
        (name: 'headlineLarge', style: theme.textTheme.headlineLarge),
        (name: 'headlineMedium', style: theme.textTheme.headlineMedium),
        (name: 'headlineSmall', style: theme.textTheme.headlineSmall),
      ],
      [
        (name: 'titleLarge', style: theme.textTheme.titleLarge),
        (name: 'titleMedium', style: theme.textTheme.titleMedium),
        (name: 'titleSmall', style: theme.textTheme.titleSmall),
      ],
      [
        (name: 'bodyLarge', style: theme.textTheme.bodyLarge),
        (name: 'bodyMedium', style: theme.textTheme.bodyMedium),
        (name: 'bodySmall', style: theme.textTheme.bodySmall),
      ],
      [
        (name: 'labelLarge', style: theme.textTheme.labelLarge),
        (name: 'labelMedium', style: theme.textTheme.labelMedium),
        (name: 'labelSmall', style: theme.textTheme.labelSmall),
      ],
    ];

    return ColoredBox(
      color: theme.scaffoldBackgroundColor,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          for (final (index, group) in groups.indexed) ...[
            if (index > 0) const SizedBox(height: 16),
            for (final entry in group)
              Text(_titleCaseStyleName(entry.name), style: entry.style),
          ],
        ],
      ),
    );
  }
}

String _titleCaseStyleName(String name) {
  return name
      .split(RegExp(r'(?=[A-Z])'))
      .map((word) => word[0].toUpperCase() + word.substring(1))
      .join(' ');
}
