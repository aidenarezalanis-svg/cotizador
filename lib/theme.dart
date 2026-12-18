import 'package:flutter/material.dart';

/// Paleta oficial de I Fix Medical Solutions (Manual de Identidad Corporativa).
///   Primario:    #2F387F (azul marino)
///   Secundarios: #45559E, #2F3F8D, #50A9CA (cian)
///   Degradado:   #5FA7C7 → #1A65A8
///   Gris:        #5B5B5B
class IfixColors {
  static const primary = Color(0xFF2F387F);
  static const primaryContainer = Color(0xFF45559E);
  static const secondary = Color(0xFF1A65A8);
  static const secondaryContainer = Color(0xFFD5ECF5);
  static const cian = Color(0xFF50A9CA);
  static const gris = Color(0xFF5B5B5B);
  static const error = Color(0xFFBA1A1A);
  static const surface = Color(0xFFF7F8FB);
  static const surfaceContainer = Color(0xFFECEEF3);
  static const onSurface = Color(0xFF1B1C24);
  static const surfaceVariant = Color(0xFFE4E7F4);
  static const onSurfaceVariant = Color(0xFF5B5B5B);
  static const outline = Color(0xFF767884);
  static const outlineVariant = Color(0xFFC6C8D6);
  static const success = Color(0xFFD5ECF5);
  static const onSuccess = Color(0xFF0E3F5C);
  static const warning = Color(0xFFFFDBCF);
  static const onWarning = Color(0xFF390C00);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: IfixColors.primary).copyWith(
    primary: IfixColors.primary,
    primaryContainer: IfixColors.primaryContainer,
    secondary: IfixColors.secondary,
    secondaryContainer: IfixColors.secondaryContainer,
    tertiary: IfixColors.cian,
    error: IfixColors.error,
    surface: IfixColors.surface,
    onSurface: IfixColors.onSurface,
    onSurfaceVariant: IfixColors.onSurfaceVariant,
    outline: IfixColors.outline,
    outlineVariant: IfixColors.outlineVariant,
  );

  final radius = BorderRadius.circular(8);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: IfixColors.surface,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: IfixColors.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: IfixColors.outlineVariant),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: IfixColors.primary,
      linearTrackColor: IfixColors.secondaryContainer,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: radius),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: IfixColors.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
  );
}
