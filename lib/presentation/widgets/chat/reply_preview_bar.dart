import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:flutter/material.dart';

class ReplyPreviewBar extends StatelessWidget {
  final ChatMessage replyMessage;
  final String peerName;
  final VoidCallback onCancel;

  const ReplyPreviewBar({
    super.key,
    required this.replyMessage,
    required this.peerName,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    final primary = context.colors.primary;

    return Container(
      color: air.surface,
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.xs, 0),
      child: Row(
        children: [
          Icon(Icons.reply_rounded, color: primary, size: 22),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Container(
              padding: const EdgeInsets.only(left: AppSpacing.sm + 2),
              decoration: BoxDecoration(border: Border(left: BorderSide(color: primary, width: 3))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppStrings.replyingTo(replyMessage.isMe ? AppStrings.yourself : peerName),
                    style: context.text.labelMedium?.copyWith(color: primary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    replyMessage.previewText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.close_rounded, size: 20, color: air.textSecondary),
            onPressed: onCancel,
          ),
        ],
      ),
    );
  }
}
