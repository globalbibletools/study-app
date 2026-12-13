import 'package:material_ui/material_ui.dart';
import 'package:widgetbook/widgetbook.dart';

enum _CatalogLanguage { english, hebrew, greek }

extension on _CatalogLanguage {
  String get label => switch (this) {
    _CatalogLanguage.english => 'English',
    _CatalogLanguage.hebrew => 'Hebrew',
    _CatalogLanguage.greek => 'Greek',
  };

  String sample(String englishText) => switch (this) {
    _CatalogLanguage.english => englishText,
    _CatalogLanguage.hebrew => 'בְּרֵאשִׁית בָּרָא אֱלֹהִים',
    _CatalogLanguage.greek => 'Ἐν ἀρχῇ ἦν ὁ λόγος',
  };

  TextDirection get textDirection =>
      this == _CatalogLanguage.hebrew ? TextDirection.rtl : TextDirection.ltr;
}

class TypographyCatalog extends StatelessWidget {
  const TypographyCatalog({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final language = context.knobs.object.dropdown(
      label: 'Language',
      options: _CatalogLanguage.values,
      initialOption: _CatalogLanguage.english,
      labelBuilder: (language) => language.label,
    );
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
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    entry.style?.fontSize?.toStringAsFixed(0) ?? '—',
                    style: TextStyle(
                      fontSize: 16,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      language.sample(_titleCaseStyleName(entry.name)),
                      style: entry.style,
                      textDirection: language.textDirection,
                    ),
                  ),
                ],
              ),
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
