import 'package:flutter/material.dart';

/// Paleta de la app (la misma del diseño de AI Studio).
class IfixColors {
  static const primary = Color(0xFF0037B0);
  static const primaryContainer = Color(0xFF1D4ED8);
  static const secondary = Color(0xFF006A63);
  static const secondaryContainer = Color(0xFF99EFE5);
  static const error = Color(0xFFBA1A1A);
  static const surface = Color(0xFFF7F9FB);
  static const surfaceContainer = Color(0xFFECEEF0);
  static const onSurface = Color(0xFF191C1E);
  static const surfaceVariant = Color(0xFFE0E1F4);
  static const onSurfaceVariant = Color(0xFF434655);
  static const outline = Color(0xFF747686);
  static const outlineVariant = Color(0xFFC4C5D7);
  static const success = Color(0xFF99EFE5);
  static const onSuccess = Color(0xFF00201D);
  static const warning = Color(0xFFFFDBCF);
  static const onWarning = Color(0xFF390C00);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: IfixColors.primary).copyWith(
    primary: IfixColors.primary,
    secondary: IfixColors.secondary,
    secondaryContainer: IfixColors.secondaryContainer,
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
