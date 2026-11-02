import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:flutter/material.dart';

/// Text field and send/queue button at the bottom of the chat.
class MessageInputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool isConnected;
  final VoidCallback onSend;

  const MessageInputBar({
    super.key,
    required this.controller,
    required this.isConnected,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        boxShadow: const [
          BoxShadow(color: AppColors.shadow, offset: Offset(0, -2), blurRadius: 4),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: isConnected
                    ? AppStrings.hintEncryptedMessage
                    : AppStrings.hintAdvanceMessage,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: AppColors.neutralLight,
              ),
              onSubmitted: (_) => onSend(),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            backgroundColor: theme.colorScheme.primary,
            child: IconButton(
              icon: Icon(
                isConnected ? Icons.send : Icons.outbox,
                color: AppColors.white,
                size: 20,
              ),
              onPressed: onSend,
              tooltip: isConnected ? AppStrings.sendNowTooltip : AppStrings.queueMessageTooltip,
            ),
          ),
        ],
      ),
    );
  }
}
