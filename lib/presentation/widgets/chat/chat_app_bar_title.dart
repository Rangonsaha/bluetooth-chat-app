import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:flutter/material.dart';

/// Device name plus a colored connection-status line.
class ChatAppBarTitle extends StatelessWidget {
  final String deviceName;
  final bool isConnected;
  final bool isConnecting;

  const ChatAppBarTitle({
    super.key,
    required this.deviceName,
    required this.isConnected,
    required this.isConnecting,
  });

  @override
  Widget build(BuildContext context) {
    final Color dotColor;
    final String statusText;
    if (isConnected) {
      dotColor = AppColors.statusOnline;
      statusText = AppStrings.statusConnectedEncrypted;
    } else if (isConnecting) {
      dotColor = AppColors.statusConnecting;
      statusText = AppStrings.statusConnecting;
    } else {
      dotColor = AppColors.statusOffline;
      statusText = AppStrings.statusWaitingForBluetooth;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          deviceName.isNotEmpty ? deviceName : AppStrings.unknownDevice,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Row(
          children: [
            Icon(Icons.circle, size: 9, color: dotColor),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                statusText,
                style: const TextStyle(fontSize: 11, color: AppColors.white70),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
