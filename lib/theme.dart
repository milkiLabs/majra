import 'package:material_ui/material_ui.dart';

ThemeData buildTheme(Brightness brightness) {
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xFF39796B),
    brightness: brightness,
  );

  final radius = BorderRadius.circular(12);
  final shape = RoundedRectangleBorder(borderRadius: radius);

  return ThemeData(
    colorScheme: colors,
    cardTheme: CardThemeData(
      elevation: 0,
      color: colors.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 8),
      shape: shape,
      clipBehavior: Clip.antiAlias,
    ),
    dialogTheme: DialogThemeData(shape: shape),
    inputDecorationTheme: InputDecorationThemeData(
      border: OutlineInputBorder(borderRadius: radius),
    ),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
