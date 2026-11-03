import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:flutter/material.dart';

class MessageInputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool isConnected;
  final VoidCallback onSend;
  final Function(String text)? onChanged;

  const MessageInputBar({
    super.key,
    required this.controller,
    required this.isConnected,
    required this.onSend,
    this.onChanged,
  });

  void _showEmojiPicker(BuildContext context) {
    const emojis = ['👍', '❤️', '😊', '😂', '🔥', '🎉', '👋', '🙏', '💯', '✅'];
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Container(
        height: 180,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Quick Emojis',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemCount: emojis.length,
                itemBuilder: (context, index) {
                  return InkWell(
                    onTap: () {
                      controller.text += emojis[index];
                      controller.selection = TextSelection.fromPosition(
                        TextPosition(offset: controller.text.length),
                      );
                      Navigator.pop(ctx);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Center(
                      child: Text(
                        emojis[index],
                        style: const TextStyle(fontSize: 28),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAttachmentOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Container(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Attachments over Bluetooth',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Colors.purpleAccent,
                child: Icon(Icons.image_rounded, color: Colors.white),
              ),
              title: const Text('Image Attachment UI'),
              subtitle: const Text('Bluetooth image transfer capability ready'),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Attachment button UI triggered')),
                );
              },
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Colors.blueAccent,
                child: Icon(Icons.insert_drive_file_rounded, color: Colors.white),
              ),
              title: const Text('File Attachment UI'),
              subtitle: const Text('Direct device file transfer UI'),
              onTap: () {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Attachment button UI triggered')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        boxShadow: const [
          BoxShadow(color: AppColors.shadow, offset: Offset(0, -2), blurRadius: 4),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.add_circle_outline_rounded, color: theme.colorScheme.primary),
            onPressed: () => _showAttachmentOptions(context),
            tooltip: 'Attachments',
          ),
          IconButton(
            icon: Icon(Icons.sentiment_satisfied_alt_rounded, color: theme.colorScheme.primary),
            onPressed: () => _showEmojiPicker(context),
            tooltip: 'Emojis',
          ),
          Expanded(
            child: TextField(
              controller: controller,
              textCapitalization: TextCapitalization.sentences,
              onChanged: onChanged,
              decoration: InputDecoration(
                hintText: isConnected
                    ? AppStrings.hintEncryptedMessage
                    : AppStrings.hintAdvanceMessage,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
          const SizedBox(width: 6),
          CircleAvatar(
            backgroundColor: theme.colorScheme.primary,
            child: IconButton(
              icon: Icon(
                isConnected ? Icons.send_rounded : Icons.outbox_rounded,
                color: AppColors.white,
                size: 18,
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
