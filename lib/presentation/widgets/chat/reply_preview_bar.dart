import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:flutter/material.dart';

class ReplyPreviewBar extends StatelessWidget {
  final ChatMessage replyMessage;
  final VoidCallback onCancel;

  const ReplyPreviewBar({
    super.key,
    required this.replyMessage,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        border: Border(
          top: BorderSide(color: Colors.grey.shade300, width: 1),
          left: BorderSide(color: primary, width: 4),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  replyMessage.isMe ? 'Replying to Yourself' : 'Replying to Message',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  replyMessage.text,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade800,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 20),
            onPressed: onCancel,
            tooltip: 'Cancel Reply',
          ),
        ],
      ),
    );
  }
}
