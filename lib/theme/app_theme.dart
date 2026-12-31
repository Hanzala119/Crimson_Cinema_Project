import 'package:flutter/material.dart';

// All colors and common sizes are defined once here,
// so every screen looks the same.
class AppColors {
  static const red = Color(0xFFE50914);
  static const redDark = Color(0xFFB3070F);
  static const redSoft = Color(0xFFFDEAEC);
  static const ink = Color(0xFF1A1A1D);
  static const muted = Color(0xFF74747D);
  static const line = Color(0xFFE8E8EC);
  static const seatFree = Color(0xFFF0F0F3);
  static const seatBooked = Color(0xFFC4C4CB);
}

class AppSizes {
  static const double radius = 16;
  static const double pagePadding = 20;
}

class AppTheme {
  static OutlineInputBorder _border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color),
      );

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.red,
          primary: AppColors.red,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.ink,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: _border(AppColors.line),
          enabledBorder: _border(AppColors.line),
          focusedBorder: _border(AppColors.red),
        ),
      );
}
