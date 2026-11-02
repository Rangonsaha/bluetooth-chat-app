import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:flutter/material.dart';

/// Dismissible inline error message.
class ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onClose;
  final Color backgroundColor;
  final bool showIcon;

  const ErrorBanner({
    super.key,
    required this.message,
    required this.onClose,
    this.backgroundColor = AppColors.errorLight,
    this.showIcon = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: backgroundColor,
      padding: showIcon
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 8)
          : const EdgeInsets.all(8),
      child: Row(
        children: [
          if (showIcon) ...[
            const Icon(Icons.error_outline, color: AppColors.error, size: 20),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: AppColors.error, fontSize: showIcon ? 13 : null),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}
