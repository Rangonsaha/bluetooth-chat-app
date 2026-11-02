import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:flutter/material.dart';

/// Placeholder shown before any messages exist for this device.
class EmptyChatView extends StatelessWidget {
  final String deviceName;
  final bool isConnected;

  const EmptyChatView({super.key, required this.deviceName, required this.isConnected});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isConnected ? Icons.chat : Icons.outbox,
            size: 64,
            color: isConnected ? AppColors.infoMuted : AppColors.cautionMuted,
          ),
          const SizedBox(height: 12),
          Text(
            isConnected ? AppStrings.connectedTo(deviceName) : AppStrings.chatWith(deviceName),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text(
            isConnected ? AppStrings.allMessagesEncrypted : AppStrings.typeMessagesInAdvance,
            style: const TextStyle(color: AppColors.textHint, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
