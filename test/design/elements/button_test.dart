import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/input_style.dart';
import 'package:gbt/design/radius_scale.dart';
import 'package:gbt/design/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget wrap(Widget child, {double textScale = 1.0}) {
    return MaterialApp(
      theme: lightTheme,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(body: Center(child: child)),
        ),
      ),
    );
  }

  const key = Key('button');

  final variants = <String, Widget Function({VoidCallback? onPressed})>{
    'filled': ({onPressed}) =>
        Button.filled(key: key, text: 'Click Me', onPressed: onPressed),
    'outlined': ({onPressed}) =>
        Button.outlined(key: key, text: 'Click Me', onPressed: onPressed),
    'ghost': ({onPressed}) =>
        Button.ghost(key: key, text: 'Click Me', onPressed: onPressed),
    'text': ({onPressed}) =>
        Button.text(key: key, text: 'Click Me', onPressed: onPressed),
    'icon': ({onPressed}) => Button.icon(
      key: key,
      icon: Icons.add,
      text: 'Add',
      onPressed: onPressed,
    ),
  };

  for (final scale in [1.0, 1.3]) {
    testWidgets('matches input height at text scale $scale', (tester) async {
      for (final entry in variants.entries) {
        await tester.pumpWidget(wrap(entry.value(onPressed: () {})));

        final context = tester.element(find.byKey(key));
        expect(
          tester.getSize(find.byKey(key)).height,
          closeTo(InputStyle.heightOf(context), 0.1),
          reason: entry.key,
        );
      }
    });
  }

  testWidgets('resolves variant and disabled colors from the color scheme', (
    tester,
  ) async {
    final colorScheme = lightTheme.colorScheme;
    final disabledBackground = colorScheme.onSurface.withValues(alpha: 0.12);
    final disabledForeground = colorScheme.onSurface.withValues(alpha: 0.38);

    final expectations =
        <
          String,
          (Widget Function({VoidCallback? onPressed}), ButtonStyle Function())
        >{
          'filled': (
            variants['filled']!,
            () => tester.widget<FilledButton>(find.byType(FilledButton)).style!,
          ),
          'outlined': (
            variants['outlined']!,
            () => tester
                .widget<OutlinedButton>(find.byType(OutlinedButton))
                .style!,
          ),
          'ghost': (
            variants['ghost']!,
            () => tester.widget<TextButton>(find.byType(TextButton)).style!,
          ),
          'text': (
            variants['text']!,
            () => tester.widget<TextButton>(find.byType(TextButton)).style!,
          ),
          'icon': (
            variants['icon']!,
            () => tester.widget<IconButton>(find.byType(IconButton)).style!,
          ),
        };

    for (final entry in expectations.entries) {
      await tester.pumpWidget(wrap(entry.value.$1(onPressed: () {})));
      final enabledStyle = entry.value.$2();
      final enabledBackground = entry.key == 'filled'
          ? colorScheme.primary
          : Colors.transparent;
      final enabledForeground = entry.key == 'filled'
          ? colorScheme.onPrimary
          : colorScheme.primary;

      expect(
        enabledStyle.backgroundColor!.resolve({}),
        enabledBackground,
        reason: entry.key,
      );
      expect(
        enabledStyle.foregroundColor!.resolve({}),
        enabledForeground,
        reason: entry.key,
      );
      expect(
        enabledStyle.backgroundColor!.resolve({WidgetState.disabled}),
        disabledBackground,
        reason: entry.key,
      );
      expect(
        enabledStyle.foregroundColor!.resolve({WidgetState.disabled}),
        disabledForeground,
        reason: entry.key,
      );
      expect(
        enabledStyle.shape!.resolve({}),
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RadiusScale.md),
        ),
        reason: entry.key,
      );
      expect(enabledStyle.tapTargetSize, MaterialTapTargetSize.shrinkWrap);

      await tester.pumpWidget(wrap(entry.value.$1(onPressed: null)));
      final disabledStyle = entry.value.$2();
      expect(
        disabledStyle.backgroundColor!.resolve({WidgetState.disabled}),
        disabledBackground,
        reason: '${entry.key} disabled background',
      );
      expect(
        disabledStyle.foregroundColor!.resolve({WidgetState.disabled}),
        disabledForeground,
        reason: '${entry.key} disabled foreground',
      );
    }
  });

  testWidgets('outlined has primary side and link is underlined', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(variants['outlined']!(onPressed: () {})));
    final outlined = tester.widget<OutlinedButton>(find.byType(OutlinedButton));
    expect(
      outlined.style!.side!.resolve({}),
      BorderSide(color: lightTheme.colorScheme.primary),
    );

    await tester.pumpWidget(wrap(variants['text']!(onPressed: () {})));
    final link = tester.widget<TextButton>(find.byType(TextButton));
    final linkStyle = link.style!.textStyle!.resolve({})!;
    expect(linkStyle.decoration, TextDecoration.underline);
    expect(linkStyle.fontWeight, FontWeight.w500);
  });

  testWidgets('disabled buttons are not interactive', (tester) async {
    var taps = 0;
    await tester.pumpWidget(wrap(variants['filled']!(onPressed: null)));
    final filled = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(filled.onPressed, isNull);

    await tester.pumpWidget(
      wrap(Button.filled(key: key, text: 'Click Me', onPressed: () => taps++)),
    );
    await tester.tap(find.byKey(key));
    expect(taps, 1);
  });

  testWidgets('expands to available width when isExpanded is true', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Button.filled(
            key: key,
            text: 'Click Me',
            isExpanded: true,
            onPressed: () {},
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(key)).width, closeTo(300, 0.1));

    await tester.pumpWidget(
      wrap(
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Button.filled(key: key, text: 'Click Me', onPressed: () {}),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(key)).width, lessThan(300));
  });

  testWidgets('link variant allows a width narrower than regular buttons', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(Button.text(key: key, text: 'Go', onPressed: () {})),
    );
    expect(tester.getSize(find.byKey(key)).width, lessThan(64));
  });

  testWidgets('renders icons at 18px on text buttons', (tester) async {
    await tester.pumpWidget(
      wrap(
        Button.filled(key: key, text: 'Add', icon: Icons.add, onPressed: () {}),
      ),
    );

    final icon = find.byIcon(Icons.add);
    expect(icon, findsOneWidget);
    expect(tester.getSize(icon), const Size(18, 18));
    expect(find.text('Add'), findsOneWidget);
  });

  testWidgets('icon variant exposes its text as tooltip and semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var tapped = false;
    await tester.pumpWidget(
      wrap(
        Button.icon(
          key: key,
          icon: Icons.add,
          text: 'Add item',
          onPressed: () => tapped = true,
        ),
      ),
    );

    expect(find.byType(IconButton), findsOneWidget);
    expect(find.byIcon(Icons.add), findsOneWidget);
    expect(tester.getSize(find.byIcon(Icons.add)), const Size(18, 18));
    expect(find.byTooltip('Add item'), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(IconButton)),
      isSemantics(
        tooltip: 'Add item',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );

    await tester.tap(find.byType(IconButton));
    expect(tapped, isTrue);
    semantics.dispose();
  });
}
