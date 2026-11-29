import 'package:flutter/material.dart';

const Color navy = Color(0xFF0B1F4B);
const Color royal = Color(0xFF1E4FD8);
const Color emerald = Color(0xFF10B981);
const Color warning = Color(0xFFF59E0B);
const Color danger = Color(0xFFDC2626);

ThemeData buildTheme(Brightness b) {
  final light = b == Brightness.light;
  final base = ColorScheme.fromSeed(seedColor: royal, brightness: b);
  final scheme = light
      ? base.copyWith(primary: navy, secondary: royal, tertiary: emerald)
      : base.copyWith(tertiary: emerald);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: light ? const Color(0xFFF5F7FB) : null,
    appBarTheme: AppBarTheme(
      backgroundColor: light ? navy : null,
      foregroundColor: light ? Colors.white : null,
      centerTitle: false,
    ),
  );
}
