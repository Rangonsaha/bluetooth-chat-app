import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:flutter/material.dart';

/// App bar action: disconnect when connected, otherwise connect (with spinner).
class ChatConnectionAction extends StatelessWidget {
  final bool isConnected;
  final bool isConnecting;
  final VoidCallback onDisconnect;

  /// Null disables the connect button.
  final VoidCallback? onConnect;

  const ChatConnectionAction({
    super.key,
    required this.isConnected,
    required this.isConnecting,
    required this.onDisconnect,
    this.onConnect,
  });

  @override
  Widget build(BuildContext context) {
    if (isConnected) {
      return IconButton(
        icon: const Icon(Icons.bluetooth_disabled),
        tooltip: AppStrings.disconnectTooltip,
        onPressed: onDisconnect,
      );
    }

    return IconButton(
      icon: isConnecting
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white),
            )
          : const Icon(Icons.bluetooth_searching),
      tooltip: AppStrings.connectNowTooltip,
      onPressed: onConnect,
    );
  }
}
