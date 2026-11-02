import 'package:flutter/material.dart';

/// Colored banner with an icon, a message and an action button.
/// Used for Bluetooth-off, permission and location warnings.
class ActionBanner extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color backgroundColor;
  final String message;
  final TextStyle? messageStyle;
  final Widget action;

  const ActionBanner({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.backgroundColor,
    required this.message,
    required this.action,
    this.messageStyle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: backgroundColor,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: iconColor),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: messageStyle)),
          action,
        ],
      ),
    );
  }
}