import 'package:material_ui/material_ui.dart';
import 'package:widgetbook/widgetbook.dart';

enum _CatalogLanguage { english, hebrew, greek }

extension on _CatalogLanguage {
  String get label => switch (this) {
    _CatalogLanguage.english => 'English',
    _CatalogLanguage.hebrew => 'Hebrew',
    _CatalogLanguage.greek => 'Greek',
  };

  String get sample => switch (this) {
    _CatalogLanguage.english => 'In the beginning',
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
    final labelStyle = TextStyle(
      fontSize: 10,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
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
          Table(
            columnWidths: const {
              0: IntrinsicColumnWidth(),
              1: FlexColumnWidth(),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              for (final (index, group) in groups.indexed) ...[
                if (index > 0)
                  const TableRow(
                    children: [SizedBox(height: 16), SizedBox(height: 16)],
                  ),
                for (final entry in group)
                  TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          verticalDirection: VerticalDirection.up,
                          children: [
                            Text(
                              _fontSizeLabel(entry.style),
                              style: labelStyle,
                              textAlign: TextAlign.right,
                            ),
                            Text(
                              _titleCaseStyleName(entry.name),
                              style: labelStyle,
                              textAlign: TextAlign.right,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        language.sample,
                        style: entry.style,
                        textDirection: language.textDirection,
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

String _fontSizeLabel(TextStyle? style) {
  final fontSize = style?.fontSize;
  return fontSize == null ? '—' : '${fontSize.toStringAsFixed(0)}px';
}

String _titleCaseStyleName(String name) {
  return name
      .split(RegExp(r'(?=[A-Z])'))
      .map((word) => word[0].toUpperCase() + word.substring(1))
      .join(' ');
}
