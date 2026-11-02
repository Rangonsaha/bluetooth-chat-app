import 'package:flutter/material.dart';

/// Central color palette. Values match the Material colors previously
/// used inline (noted in comments) so the UI looks identical.
class AppColors {
  AppColors._();

  // ---------- Base ----------
  static const Color seed = Color(0xFF2196F3); // Colors.blue
  static const Color white = Color(0xFFFFFFFF); // Colors.white
  static const Color white70 = Color(0xB3FFFFFF); // Colors.white70
  static const Color shadow = Color(0x1F000000); // Colors.black12

  // ---------- Text ----------
  static const Color textPrimary = Color(0xDD000000); // Colors.black87
  static const Color textSecondary = Color(0xFF424242); // grey.shade800
  static const Color textHint = Color(0xFF757575); // grey.shade600
  static const Color textMuted = Color(0xFF9E9E9E); // Colors.grey

  // ---------- Neutral surfaces ----------
  static const Color neutralLight = Color(0xFFF5F5F5); // grey.shade100
  static const Color neutralSurface = Color(0xFFEEEEEE); // grey.shade200
  static const Color neutralIcon = Color(0xFF616161); // grey.shade700

  // ---------- Info (blue) ----------
  static const Color infoLight = Color(0xFFE3F2FD); // blue.shade50
  static const Color infoSurface = Color(0xFFBBDEFB); // blue.shade100
  static const Color infoMuted = Color(0xFF64B5F6); // blue.shade300

  // ---------- Error (red) ----------
  static const Color error = Color(0xFFF44336); // Colors.red
  static const Color errorLight = Color(0xFFFFEBEE); // red.shade50
  static const Color errorSurface = Color(0xFFFFCDD2); // red.shade100

  // ---------- Warning (orange) ----------
  static const Color warning = Color(0xFFFF9800); // Colors.orange
  static const Color warningSurface = Color(0xFFFFE0B2); // orange.shade100

  // ---------- Caution (amber) ----------
  static const Color caution = Color(0xFFFFC107); // Colors.amber
  static const Color cautionLight = Color(0xFFFFF8E1); // amber.shade50
  static const Color cautionSurface = Color(0xFFFFECB3); // amber.shade100
  static const Color cautionMuted = Color(0xFFFFD54F); // amber.shade300
  static const Color cautionDark = Color(0xFFFF6F00); // amber.shade900

  // ---------- Success (green) ----------
  static const Color success = Color(0xFF4CAF50); // Colors.green
  static const Color successLight = Color(0xFFE8F5E9); // green.shade50
  static const Color successDark = Color(0xFF388E3C); // green.shade700

  // ---------- Connection status dot ----------
  static const Color statusOnline = Color(0xFF69F0AE); // Colors.greenAccent
  static const Color statusConnecting = Color(0xFFFFD740); // Colors.amberAccent
  static const Color statusOffline = Color(0xFFFFAB40); // Colors.orangeAccent
}
