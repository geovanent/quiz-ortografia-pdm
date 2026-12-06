import 'package:flutter/material.dart';

/// Cores do jogo que não fazem parte do esquema do Material.
abstract final class GameColors {
  static const star = Color(0xFFFFB300);
  static const success = Color(0xFF1E9E5A);
  static const heart = Color(0xFFE53950);
  static const flame = Color(0xFFFF8A1F);
  static const headerGradient = [Color(0xFF1E5BD8), Color(0xFF16A3E0)];
}

ThemeData buildTheme(Brightness brightness) {
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xFF1E5BD8),
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
  );
  final base = ThemeData(colorScheme: colors);
  const rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(18)),
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      titleSmall: base.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: brightness == Brightness.light
          ? GameColors.headerGradient.first
          : null,
      foregroundColor: brightness == Brightness.light ? Colors.white : null,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        color: brightness == Brightness.light ? Colors.white : colors.onSurface,
      ),
    ),
    cardTheme: const CardThemeData(shape: rounded),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        shape: rounded,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
    ),
  );
}
