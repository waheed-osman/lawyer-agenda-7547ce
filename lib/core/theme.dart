import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  static final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.system);

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      switch (p.getString('theme')) {
        case 'light':
          themeMode.value = ThemeMode.light;
          break;
        case 'dark':
          themeMode.value = ThemeMode.dark;
          break;
        default:
          themeMode.value = ThemeMode.system;
      }
    } catch (_) {}
  }

  static Future<void> setTheme(ThemeMode m) async {
    themeMode.value = m;
    final p = await SharedPreferences.getInstance();
    await p.setString('theme', m == ThemeMode.light ? 'light' : m == ThemeMode.dark ? 'dark' : 'system');
  }
}

/// لوحة الألوان الموحدة للتطبيق (كحلي قانوني + ذهبي هادئ + زمردي ديني + ألوان دلالية عالية التباين).
class AppColors {
  static const navy = Color(0xFF1F3A5F);
  static const gold = Color(0xFFB8860B);
  static const emerald = Color(0xFF1E7E57);
  static const teal = Color(0xFF00796B);
  static const blue = Color(0xFF1B66B8);
  static const crimson = Color(0xFFC62828);
  static const amber = Color(0xFFC76B00); // أغمق لتباين أفضل على الخلفية البيضاء
  static const purple = Color(0xFF6A3D9A);
  static const brown = Color(0xFF6D4C41);
  static const slate = Color(0xFF546E7A);
}

class AppTheme {
  static const _seed = AppColors.navy;

  static ThemeData _build(Brightness b) {
    final isDark = b == Brightness.dark;
    final bg = isDark ? const Color(0xFF0F151C) : const Color(0xFFF4F6F9);
    final surface = isDark ? const Color(0xFF17202B) : Colors.white;
    final border = isDark ? Colors.white.withValues(alpha: 0.08) : AppColors.navy.withValues(alpha: 0.09);

    final scheme = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: b,
      secondary: isDark ? const Color(0xFFD9AE48) : AppColors.gold,
      surface: surface,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: bg,
        foregroundColor: isDark ? Colors.white : AppColors.navy,
        elevation: 0,
        scrolledUnderElevation: 1,
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: isDark ? Colors.white : AppColors.navy,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        elevation: 3,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? scheme.primary : scheme.onSurface.withValues(alpha: 0.72),
          );
        }),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  static ThemeData light = _build(Brightness.light);
  static ThemeData dark = _build(Brightness.dark);
}
