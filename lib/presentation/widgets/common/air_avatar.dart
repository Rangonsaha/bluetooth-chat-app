import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_palette.dart';
import 'package:flutter/material.dart';

/// Circular initials avatar with an optional presence dot.
class AirAvatar extends StatelessWidget {
  final String name;
  final double size;

  /// Color of the presence dot; null hides it.
  final Color? statusColor;

  const AirAvatar({
    super.key,
    required this.name,
    this.size = 48,
    this.statusColor,
  });

  static Color colorFor(String name) {
    final hash = name.codeUnits.fold<int>(0, (p, e) => (p * 31 + e) & 0x7fffffff);
    return AppPalette.avatarColors[hash % AppPalette.avatarColors.length];
  }

  static String initialsFor(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts[0].characters.first + parts[1].characters.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final base = colorFor(name);
    final dotSize = size * 0.28;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.lerp(base, Colors.white, 0.12)!, base],
              ),
            ),
            child: Text(
              initialsFor(name),
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: size * 0.38,
                letterSpacing: 0.2,
              ),
            ),
          ),
          if (statusColor != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: context.air.background, width: size * 0.05),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
