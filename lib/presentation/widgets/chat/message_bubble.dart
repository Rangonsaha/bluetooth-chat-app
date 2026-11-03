import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback onLongPress;

  const MessageBubble({
    super.key,
    required this.message,
    required this.onLongPress,
  });

  static String _formatTimestamp(DateTime time) {
    return DateFormat('h:mm a').format(time);
  }

  Widget _buildStatusIcon(MessageDeliveryStatus status) {
    switch (status) {
      case MessageDeliveryStatus.pending:
        return const Icon(Icons.access_time_rounded, size: 12, color: AppColors.white70);
      case MessageDeliveryStatus.sent:
        return const Icon(Icons.check_rounded, size: 12, color: AppColors.white70);
      case MessageDeliveryStatus.delivered:
        return const Icon(Icons.done_all_rounded, size: 13, color: AppColors.white70);
      case MessageDeliveryStatus.read:
        return const Icon(Icons.done_all_rounded, size: 13, color: Colors.lightBlueAccent);
    }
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
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isMe ? 18 : 2),
                  bottomRight: Radius.circular(isMe ? 2 : 18),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    offset: Offset(0, 1),
                    blurRadius: 2,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  // Quoted Reply Preview
                  if (message.replyToText != null && message.replyToText!.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black.withAlpha(25),
                        borderRadius: BorderRadius.circular(8),
                        border: Border(
                          left: BorderSide(
                            color: isMe ? Colors.white : primary,
                            width: 3,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            message.replyToSender ?? 'Replying to',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                              color: isMe ? Colors.white : primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            message.replyToText!,
                            style: TextStyle(
                              fontSize: 12,
                              color: isMe ? Colors.white70 : AppColors.textSecondary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),

                  // Message Text
                  Text(
                    message.isDeleted ? 'This message was deleted' : message.text,
                    style: TextStyle(
                      color: message.isDeleted
                          ? (isMe ? Colors.white70 : Colors.grey.shade600)
                          : (isMe ? AppColors.white : AppColors.textPrimary),
                      fontSize: 15,
                      fontStyle: message.isDeleted ? FontStyle.italic : FontStyle.normal,
                    ),
                  ),

                  const SizedBox(height: 4),

                  // Timestamp & Status Icon
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatTimestamp(message.timestamp),
                        style: TextStyle(
                          color: isMe ? AppColors.white70 : AppColors.textHint,
                          fontSize: 10,
                        ),
                      ),
                      if (isMe) ...[
                        const SizedBox(width: 4),
                        _buildStatusIcon(message.status),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            // Reaction Badge
            if (message.reaction != null && message.reaction!.isNotEmpty)
              Positioned(
                bottom: -6,
                right: isMe ? null : 8,
                left: isMe ? 8 : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300, width: 1),
                    boxShadow: const [
                      BoxShadow(color: Colors.black12, blurRadius: 2, offset: Offset(0, 1)),
                    ],
                  ),
                  child: Text(
                    message.reaction!,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
