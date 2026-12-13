import 'package:material_ui/material_ui.dart';
import 'package:gbt/design/severity_colors.dart';
import 'package:gbt/design/typography.dart';

// The original bright teal (Best for Dark backgrounds)
const _primaryColorDark = Color(0xFF00BFB2);

// A darker, richer teal (Best for Light backgrounds)
// This is a darker shade of the original hue to ensure readability on white.
const _primaryColorLight = Color(0xFF007F76);

TextTheme _textTheme(Color color) => TypeScale.textTheme.apply(
  fontFamily: TypeScale.fontFamily,
  bodyColor: color,
  displayColor: color,
);

TextStyle _appBarTitleStyle(Color color) =>
    _textTheme(color).headlineSmall!.copyWith(fontWeight: TypeScale.bold);

TextStyle get _buttonTextStyle =>
    TypeScale.textTheme.labelLarge!.copyWith(fontFamily: TypeScale.fontFamily);

final darkTheme = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: Colors.black,
  primaryColor: _primaryColorDark,
  fontFamily: TypeScale.fontFamily,
  textTheme: _textTheme(Colors.white),
  appBarTheme: AppBarTheme(
    backgroundColor: Colors.black,
    iconTheme: const IconThemeData(color: _primaryColorDark),
    titleTextStyle: _appBarTitleStyle(Colors.white),
  ),
  iconTheme: const IconThemeData(color: _primaryColorDark),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      textStyle: _buttonTextStyle,
      side: const BorderSide(
        color: _primaryColorDark,
      ), // Added border for visibility
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: _primaryColorDark,
      side: const BorderSide(color: _primaryColorDark),
      textStyle: _buttonTextStyle,
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: _primaryColorDark,
      textStyle: _buttonTextStyle,
    ),
  ),
  colorScheme: const ColorScheme.dark(
    primary: _primaryColorDark,
    onPrimary: Colors.black,
    surface: Color.fromARGB(255, 30, 30, 30),
    onSurface: Colors.white,
    surfaceContainerLowest: Color(0xFF151515),
    surfaceContainerLow: Color(0xFF2A2A2A),
    surfaceContainer: Color(0xFF333333),
    surfaceContainerHigh: Color(0xFF3D3D3D),
    surfaceContainerHighest: Color(0xFF484848),
  ),
  extensions: <ThemeExtension<dynamic>>[SeverityColors.dark],
);

final lightTheme = ThemeData(
  brightness: Brightness.light,
  scaffoldBackgroundColor: Colors.white,
  primaryColor: _primaryColorLight, // Using the new darker teal
  fontFamily: TypeScale.fontFamily,
  textTheme: _textTheme(Colors.black),
  appBarTheme: AppBarTheme(
    backgroundColor: Colors.white,
    elevation: 0, // Flat look usually looks cleaner in light mode
    scrolledUnderElevation: 2, // Slight shadow when scrolling
    iconTheme: const IconThemeData(color: _primaryColorLight),
    titleTextStyle: _appBarTitleStyle(Colors.black),
  ),
  iconTheme: const IconThemeData(color: _primaryColorLight),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: _primaryColorLight,
      foregroundColor: Colors.white,
      textStyle: _buttonTextStyle,
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: _primaryColorLight,
      side: const BorderSide(color: _primaryColorLight),
      textStyle: _buttonTextStyle,
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: _primaryColorLight,
      textStyle: _buttonTextStyle,
    ),
  ),
  colorScheme: const ColorScheme.light(
    primary: _primaryColorLight,
    onPrimary: Colors.white,
    surface: Color(0xFFF5F5F5),
    onSurface: Colors.black,
    secondary: _primaryColorLight,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Color(0xFFECECEC),
    surfaceContainer: Color(0xFFE4E4E4),
    surfaceContainerHigh: Color(0xFFDCDCDC),
    surfaceContainerHighest: Color(0xFFD4D4D4),
  ),
  extensions: <ThemeExtension<dynamic>>[SeverityColors.light],
);
