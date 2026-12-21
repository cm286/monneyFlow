import 'package:flutter/material.dart';

const navy = Color(0xFF0B2545);
const emerald = Color(0xFF10B981);
const incomeColor = Color(0xFF16A34A);
const expenseColor = Color(0xFFDC2626);

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: navy,
    brightness: b,
    primary: dark ? const Color(0xFF7FB2FF) : navy,
    secondary: emerald,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? const Color(0xFF0A0F1A) : const Color(0xFFF5F7FA),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
          fontSize: 17, fontWeight: FontWeight.w600, color: dark ? Colors.white : navy),
    ),
    cardTheme: CardTheme(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: dark ? const Color(0xFF131C2E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF131C2E) : Colors.white,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF0F1626) : Colors.white,
      indicatorColor: emerald.withOpacity(0.18),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: emerald, foregroundColor: Colors.white),
  );
}

const iconMap = <String, IconData>{
  'restaurant': Icons.restaurant,
  'directions_car': Icons.directions_car,
  'shopping_bag': Icons.shopping_bag,
  'school': Icons.school,
  'movie': Icons.movie,
  'home': Icons.home,
  'favorite': Icons.favorite,
  'receipt_long': Icons.receipt_long,
  'more_horiz': Icons.more_horiz,
  'payments': Icons.payments,
  'work': Icons.work,
  'menu_book': Icons.menu_book,
  'card_giftcard': Icons.card_giftcard,
  'trending_up': Icons.trending_up,
  'add_circle': Icons.add_circle,
  'pets': Icons.pets,
  'flight': Icons.flight,
  'fitness_center': Icons.fitness_center,
  'category': Icons.category,
};

IconData iconOf(String? n) => iconMap[n] ?? Icons.category;

Color colorOf(String? hex) {
  if (hex == null || hex.length < 7) return const Color(0xFF64748B);
  return Color(int.parse('FF${hex.substring(1, 7)}', radix: 16));
}
