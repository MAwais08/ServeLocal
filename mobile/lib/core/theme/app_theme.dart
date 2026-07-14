import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';

class AppSpacing {
  const AppSpacing._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

class AppTheme {
  const AppTheme._();

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: isDark ? AppColors.tealDarkMode : AppColors.teal,
      onPrimary: Colors.white,
      secondary: isDark ? AppColors.greenDark : AppColors.green,
      onSecondary: Colors.white,
      error: isDark ? AppColors.errorDark : AppColors.error,
      onError: Colors.white,
      surface: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      onSurface: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      // Inter is the design's body typeface. Setting it here makes every Text
      // that doesn't opt into Poppins render in Inter instead of falling back
      // to the platform default (Roboto), which is what made the built screens
      // look off versus the approved design.
      fontFamily: 'Inter',
      scaffoldBackgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      dividerColor: isDark ? AppColors.darkBorder : AppColors.lightBorder,
    );
  }
}
