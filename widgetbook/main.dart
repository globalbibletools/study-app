import 'package:gbt/design/theme.dart';
import 'package:gbt/l10n/app_localizations.dart';
import 'package:gbt/l10n/localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook/widgetbook.dart';

import 'elements_catalog.dart';
import 'typography_catalog.dart';

void main() {
  final textInputController = TextEditingController(text: 'In the beginning');

  runApp(
    Widgetbook(
      directories: [
        WidgetbookFolder(
          name: 'Elements',
          children: [
            WidgetbookComponent(
              name: 'Text input',
              useCases: [
                WidgetbookUseCase(
                  name: 'Default',
                  builder: (context) =>
                      TextInputCatalog(controller: textInputController),
                ),
              ],
            ),
            WidgetbookComponent(
              name: 'Dropdown input',
              useCases: [
                WidgetbookUseCase(
                  name: 'Default',
                  builder: (context) => const DropdownInputCatalog(),
                ),
              ],
            ),
            WidgetbookComponent(
              name: 'Number input',
              useCases: [
                WidgetbookUseCase(
                  name: 'Default',
                  builder: (context) => const NumberInputCatalog(),
                ),
              ],
            ),
            WidgetbookComponent(
              name: 'Button',
              useCases: [
                WidgetbookUseCase(
                  name: 'Default',
                  builder: (context) => const ButtonCatalog(),
                ),
              ],
            ),
            WidgetbookComponent(
              name: 'Spinner',
              useCases: [
                WidgetbookUseCase(
                  name: 'Default',
                  builder: (context) => const SpinnerCatalog(),
                ),
              ],
            ),
          ],
        ),
        WidgetbookComponent(
          name: 'Typography',
          useCases: [
            WidgetbookUseCase(
              name: 'Text styles',
              builder: (context) => const TypographyCatalog(),
            ),
          ],
        ),
      ],
      appBuilder: (context, child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Material(child: child),
      ),
      addons: [
        ThemeAddon<ThemeData>(
          themes: [
            WidgetbookTheme(name: 'Light', data: lightTheme),
            WidgetbookTheme(name: 'Dark', data: darkTheme),
          ],
          themeBuilder: (context, theme, child) => Theme(
            data: theme,
            child: ColoredBox(
              color: theme.scaffoldBackgroundColor,
              child: DefaultTextStyle(
                style: theme.textTheme.bodyMedium!,
                child: child,
              ),
            ),
          ),
        ),
        TextScaleAddon(initialScale: 1, min: 0.5, max: 2, divisions: 15),
      ],
    ),
  );
}
