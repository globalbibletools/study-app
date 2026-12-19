import 'package:flutter_test/flutter_test.dart';
import 'package:gbt/design/elements/Button.dart';
import 'package:gbt/design/elements/Spinner.dart';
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
    'icon': ({onPressed}) => Button.icon(
      key: key,
      icon: Icons.add,
      text: 'Add',
      onPressed: onPressed,
    ),
  };

  for (final scale in [1.0, 1.3]) {
    testWidgets('matches input height at text scale $scale', (tester) async {
      for (final entry in variants.entries.where(
        (entry) => entry.key != 'icon',
      )) {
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

  testWidgets('icon button uses material default size at all text scales', (
    tester,
  ) async {
    for (final scale in [1.0, 1.3]) {
      await tester.pumpWidget(
        wrap(variants['icon']!(onPressed: () {}), textScale: scale),
      );

      expect(tester.getSize(find.byKey(key)), const Size(40, 40));
      expect(tester.getSize(find.byIcon(Icons.add)), const Size(24, 24));
    }
  });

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
      final expectedDisabledBackground = entry.key == 'icon'
          ? Colors.transparent
          : disabledBackground;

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
        expectedDisabledBackground,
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
        expectedDisabledBackground,
        reason: '${entry.key} disabled background',
      );
      expect(
        disabledStyle.foregroundColor!.resolve({WidgetState.disabled}),
        disabledForeground,
        reason: '${entry.key} disabled foreground',
      );
    }
  });

  testWidgets('outlined has primary side', (tester) async {
    await tester.pumpWidget(wrap(variants['outlined']!(onPressed: () {})));
    final outlined = tester.widget<OutlinedButton>(find.byType(OutlinedButton));
    expect(
      outlined.style!.side!.resolve({}),
      BorderSide(color: lightTheme.colorScheme.primary),
    );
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

  testWidgets('icon buttons use symmetrical padding', (tester) async {
    await tester.pumpWidget(wrap(variants['icon']!(onPressed: () {})));
    final iconButton = tester.widget<IconButton>(find.byType(IconButton));
    final padding = iconButton.style!.padding!.resolve({})!;
    expect(padding.horizontal, padding.vertical);

    await tester.pumpWidget(wrap(variants['filled']!(onPressed: () {})));
    final filled = tester.widget<FilledButton>(find.byType(FilledButton));
    final filledPadding = filled.style!.padding!.resolve({})!;
    expect(filledPadding.horizontal, filledPadding.vertical * 2);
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
    expect(tester.getSize(find.byIcon(Icons.add)), const Size(24, 24));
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

  testWidgets('destructive variants use error colors', (tester) async {
    final colorScheme = lightTheme.colorScheme;

    await tester.pumpWidget(
      wrap(
        Button.filled(
          key: key,
          text: 'Delete',
          isDestructive: true,
          onPressed: () {},
        ),
      ),
    );
    final filled = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(filled.style!.backgroundColor!.resolve({}), colorScheme.error);
    expect(filled.style!.foregroundColor!.resolve({}), colorScheme.onError);

    await tester.pumpWidget(
      wrap(
        Button.outlined(
          key: key,
          text: 'Delete',
          isDestructive: true,
          onPressed: () {},
        ),
      ),
    );
    final outlined = tester.widget<OutlinedButton>(find.byType(OutlinedButton));
    expect(outlined.style!.foregroundColor!.resolve({}), colorScheme.error);
    expect(
      outlined.style!.side!.resolve({}),
      BorderSide(color: colorScheme.error),
    );

    await tester.pumpWidget(
      wrap(
        Button.ghost(
          key: key,
          text: 'Delete',
          isDestructive: true,
          onPressed: () {},
        ),
      ),
    );
    expect(
      tester
          .widget<TextButton>(find.byType(TextButton))
          .style!
          .foregroundColor!
          .resolve({}),
      colorScheme.error,
    );

    await tester.pumpWidget(
      wrap(
        Button.icon(
          key: key,
          icon: Icons.delete,
          text: 'Delete',
          isDestructive: true,
          onPressed: () {},
        ),
      ),
    );
    expect(
      tester
          .widget<IconButton>(find.byType(IconButton))
          .style!
          .foregroundColor!
          .resolve({}),
      colorScheme.error,
    );
  });

  testWidgets('loading state shows a spinner and disables interaction', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      wrap(
        Button.filled(
          key: key,
          text: 'Save',
          icon: Icons.save,
          loadingText: 'Saving…',
          isLoading: true,
          onPressed: () => taps++,
        ),
      ),
    );

    expect(find.byType(Spinner), findsOneWidget);
    expect(find.text('Saving…'), findsOneWidget);
    expect(find.text('Save'), findsNothing);
    expect(find.byIcon(Icons.save), findsNothing);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    final style = tester.widget<FilledButton>(find.byType(FilledButton)).style!;
    expect(
      style.backgroundColor!.resolve({WidgetState.disabled}),
      lightTheme.colorScheme.primary,
    );
    expect(
      style.foregroundColor!.resolve({WidgetState.disabled}),
      lightTheme.colorScheme.onPrimary,
    );

    await tester.tap(find.byKey(key), warnIfMissed: false);
    expect(taps, 0);
  });

  testWidgets('loading without loading text keeps the button label', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        Button.outlined(
          key: key,
          text: 'Save',
          isLoading: true,
          onPressed: () {},
        ),
      ),
    );

    expect(find.byType(Spinner), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('loading icon button replaces the icon with a spinner', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      wrap(
        Button.icon(
          key: key,
          icon: Icons.add,
          text: 'Add item',
          isLoading: true,
          onPressed: () => taps++,
        ),
      ),
    );

    expect(find.byType(Spinner), findsOneWidget);
    expect(find.byIcon(Icons.add), findsNothing);
    expect(find.byTooltip('Add item'), findsOneWidget);
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).onPressed,
      isNull,
    );

    await tester.tap(find.byType(IconButton), warnIfMissed: false);
    expect(taps, 0);
  });

  testWidgets('compact text button uses labelMedium and smaller metrics', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        Button.filled(
          key: key,
          text: 'Compact',
          icon: Icons.add,
          isCompact: true,
          onPressed: () {},
        ),
      ),
    );

    final context = tester.element(find.byKey(key));
    final labelMedium = Theme.of(context).textTheme.labelMedium!;
    final expectedHeight =
        MediaQuery.textScalerOf(context).scale(labelMedium.fontSize!) *
            labelMedium.height! +
        12;
    expect(
      tester.getSize(find.byKey(key)).height,
      closeTo(expectedHeight, 0.1),
    );
    expect(tester.getSize(find.byIcon(Icons.add)), const Size(16, 16));

    final filled = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(filled.style!.textStyle!.resolve({}), labelMedium);
    expect(
      filled.style!.shape!.resolve({}),
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RadiusScale.sm),
      ),
    );
  });

  testWidgets('compact icon button uses 18px icon and 28px container', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        Button.icon(
          key: key,
          icon: Icons.delete,
          isDestructive: true,
          isCompact: true,
          onPressed: () {},
        ),
      ),
    );

    expect(tester.getSize(find.byKey(key)), const Size(28, 28));
    expect(tester.getSize(find.byIcon(Icons.delete)), const Size(18, 18));
  });

  testWidgets('outlined button can render icon-only', (tester) async {
    await tester.pumpWidget(
      wrap(Button.outlined(key: key, icon: Icons.add, onPressed: () {})),
    );

    final context = tester.element(find.byKey(key));
    final size = tester.getSize(find.byKey(key));
    expect(size.width, closeTo(size.height, 0.1));
    expect(size.height, closeTo(InputStyle.heightOf(context), 0.1));
    expect(tester.getSize(find.byIcon(Icons.add)), const Size(18, 18));
    expect(find.byType(OutlinedButton), findsOneWidget);
  });

  testWidgets('iconAlignment end places the icon after the label', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        Button.filled(
          key: key,
          text: 'Next',
          icon: Icons.chevron_right,
          iconAlignment: IconAlignment.end,
          onPressed: () {},
        ),
      ),
    );

    expect(
      tester.getCenter(find.byIcon(Icons.chevron_right)).dx,
      greaterThan(tester.getCenter(find.text('Next')).dx),
    );
  });

  testWidgets('link is inline with no overlay and preserves caller weight', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      wrap(
        Button.link(
          key: key,
          text: 'Plan',
          icon: Icons.chevron_right,
          iconAlignment: IconAlignment.end,
          textStyle: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w300,
            color: Colors.red,
          ),
          onPressed: () => taps++,
        ),
      ),
    );

    final label = tester.widget<Text>(find.text('Plan'));
    expect(label.style!.fontSize, 20);
    expect(label.style!.fontWeight, FontWeight.w300);
    expect(label.style!.color, lightTheme.colorScheme.primary);
    expect(
      tester.getCenter(find.byIcon(Icons.chevron_right)).dx,
      greaterThan(tester.getCenter(find.text('Plan')).dx),
    );

    final textButton = tester.widget<TextButton>(find.byType(TextButton));
    final style = textButton.style!;
    expect(style.padding!.resolve({}), EdgeInsets.zero);
    expect(style.minimumSize!.resolve({}), Size.zero);
    expect(style.tapTargetSize, MaterialTapTargetSize.shrinkWrap);
    expect(style.overlayColor!.resolve({}), Colors.transparent);
    expect(style.animationDuration, Duration.zero);
    expect(style.splashFactory, NoSplash.splashFactory);

    await tester.tap(find.byKey(key));
    expect(taps, 1);
  });
}
