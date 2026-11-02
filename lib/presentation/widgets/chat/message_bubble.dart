import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:flutter/material.dart';

/// A single chat message bubble (sent, received or queued).
class MessageBubble extends StatelessWidget {
  final ChatMessage message;

  const MessageBubble({super.key, required this.message});

  static String _formatTimestamp(DateTime time) {
    final hour = time.hour > 12 ? time.hour - 12 : (time.hour == 0 ? 12 : time.hour);
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? AppStrings.pm : AppStrings.am;
    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final isMe = message.isMe;

    final Color bubbleColor;
    if (!isMe) {
      bubbleColor = AppColors.neutralSurface;
    } else if (message.isPending) {
      bubbleColor = primary.withAlpha(180);
    } else {
      bubbleColor = primary;
    }

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 2),
            bottomRight: Radius.circular(isMe ? 2 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              message.text,
              style: TextStyle(
                color: isMe ? AppColors.white : AppColors.textPrimary,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: message.isPending
                  ? const [
                      Icon(Icons.access_time_rounded, size: 11, color: AppColors.white70),
                      SizedBox(width: 3),
                      Text(
                        AppStrings.queued,
                        style: TextStyle(color: AppColors.white70, fontSize: 10),
                      ),
                    ]
                  : [
                      Icon(
                        Icons.lock,
                        size: 10,
                        color: isMe ? AppColors.white70 : AppColors.successDark,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        _formatTimestamp(message.timestamp),
                        style: TextStyle(
                          color: isMe ? AppColors.white70 : AppColors.textHint,
                          fontSize: 10,
                        ),
                      ),
                    ],
            ),
          ],
        ),
      ),
    );
  }
}
