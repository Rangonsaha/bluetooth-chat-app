import 'package:flutter/material.dart';

/// Raw brand palette for Air Chat. Widgets should not use these directly —
/// read semantic tokens from [AirColors] (via `context.air`) so light and
/// dark mode stay consistent.
class AppPalette {
  AppPalette._();

  // ---------- Brand ----------
  static const Color primary = Color(0xFF2563EB);
  static const Color primaryLight = Color(0xFF3B82F6);
  static const Color primaryDark = Color(0xFF1D4ED8);

  // ---------- Slate neutrals ----------
  static const Color slate950 = Color(0xFF020617);
  static const Color slate900 = Color(0xFF0F172A);
  static const Color slate850 = Color(0xFF162032);
  static const Color slate800 = Color(0xFF1E293B);
  static const Color slate700 = Color(0xFF334155);
  static const Color slate600 = Color(0xFF475569);
  static const Color slate500 = Color(0xFF64748B);
  static const Color slate400 = Color(0xFF94A3B8);
  static const Color slate300 = Color(0xFFCBD5E1);
  static const Color slate200 = Color(0xFFE2E8F0);
  static const Color slate100 = Color(0xFFF1F5F9);
  static const Color slate50 = Color(0xFFF8FAFC);
  static const Color white = Color(0xFFFFFFFF);

  // ---------- Status ----------
  static const Color connected = Color(0xFF16A34A);
  static const Color disconnected = Color(0xFFEF4444);
  static const Color warning = Color(0xFFF59E0B);

  /// Muted, harmonious avatar backgrounds (picked by name hash).
  static const List<Color> avatarColors = [
    Color(0xFF2563EB), // blue
    Color(0xFF0D9488), // teal
    Color(0xFF7C3AED), // violet
    Color(0xFFDB2777), // pink
    Color(0xFFEA580C), // orange
    Color(0xFF0891B2), // cyan
    Color(0xFF4F46E5), // indigo
    Color(0xFF65A30D), // lime
  ];
}
