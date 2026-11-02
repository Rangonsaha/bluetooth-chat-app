import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:flutter/material.dart';

/// Encrypted notice when connected, offline/outbox notice otherwise.
class ConnectionStatusBanner extends StatelessWidget {
  final bool isConnected;

  const ConnectionStatusBanner({super.key, required this.isConnected});

  @override
  Widget build(BuildContext context) {
    if (!isConnected) {
      return Container(
        color: AppColors.cautionLight,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: const Row(
          children: [
            Icon(Icons.outbox, size: 18, color: AppColors.caution),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                AppStrings.offlineBanner,
                style: TextStyle(fontSize: 12, color: AppColors.cautionDark),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      color: AppColors.successLight,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: const Row(
        children: [
          Icon(Icons.security, size: 16, color: AppColors.success),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              AppStrings.encryptedBanner,
              style: TextStyle(fontSize: 11, color: AppColors.success),
            ),
          ),
        ],
      ),
    );
  }
}
