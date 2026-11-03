import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class MessageActionSheet extends StatelessWidget {
  final ChatMessage message;
  final Function(String emoji) onReactionSelected;
  final VoidCallback onReply;
  final VoidCallback onDeleteLocal;
  final VoidCallback? onDeleteForEveryone;

  const MessageActionSheet({
    super.key,
    required this.message,
    required this.onReactionSelected,
    required this.onReply,
    required this.onDeleteLocal,
    this.onDeleteForEveryone,
  });

  static const List<String> _reactions = ['❤️', '😂', '👍', '😮', '😢', '🙏'];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Emoji reactions bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: _reactions.map((emoji) {
                return GestureDetector(
                  onTap: () {
                    onReactionSelected(emoji);
                    Navigator.pop(context);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Text(
                      emoji,
                      style: const TextStyle(fontSize: 26),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),

          // Action Options
          ListTile(
            leading: const Icon(Icons.reply_rounded),
            title: const Text('Reply'),
            onTap: () {
              Navigator.pop(context);
              onReply();
            },
          ),
          ListTile(
            leading: const Icon(Icons.copy_rounded),
            title: const Text('Copy Message'),
            onTap: () {
              Clipboard.setData(ClipboardData(text: message.text));
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Message copied to clipboard')),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline_rounded, color: Colors.red),
            title: const Text('Delete Locally', style: TextStyle(color: Colors.red)),
            onTap: () {
              Navigator.pop(context);
              onDeleteLocal();
            },
          ),
          if (message.isMe && onDeleteForEveryone != null && !message.isDeleted)
            ListTile(
              leading: const Icon(Icons.delete_forever_rounded, color: Colors.red),
              title: const Text('Delete for Everyone', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                onDeleteForEveryone!();
              },
            ),
        ],
      ),
    );
  }
}
