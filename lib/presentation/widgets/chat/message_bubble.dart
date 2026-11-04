import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:bluetooth_chat_app/presentation/utils/time_format.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/attachment_view.dart';
import 'package:flutter/material.dart';

/// One chat bubble. Consecutive messages from the same sender are grouped:
/// only the last one in a group gets the small "tail" corner.
class MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final VoidCallback onLongPress;

  /// Upload/download progress of this message's attachment, if any.
  final double? transferProgress;

  const MessageBubble({
    super.key,
    required this.message,
    required this.onLongPress,
    this.isFirstInGroup = true,
    this.isLastInGroup = true,
    this.transferProgress,
  });

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    final isMe = message.isMe;
    final hasReaction = message.reaction != null && message.reaction!.isNotEmpty;
    final maxWidth = MediaQuery.sizeOf(context).width * 0.78;

    final bg = isMe ? air.bubbleOutgoing : air.bubbleIncoming;
    final fg = isMe ? air.bubbleOutgoingText : air.bubbleIncomingText;
    final meta = isMe ? air.bubbleOutgoingMeta : air.bubbleIncomingMeta;

    // Sender-side corners tighten where a bubble joins its neighbour in a group.
    const r = Radius.circular(AppRadius.bubble);
    const tight = Radius.circular(AppRadius.bubbleTail);
    final senderTop = isFirstInGroup ? r : tight;
    final senderBottom = isLastInGroup ? r : tight;
    final effectiveRadius = BorderRadius.only(
      topLeft: isMe ? r : senderTop,
      bottomLeft: isMe ? r : senderBottom,
      topRight: isMe ? senderTop : r,
      bottomRight: isMe ? senderBottom : r,
    );

    return Padding(
      padding: EdgeInsets.only(
        top: isFirstInGroup ? AppSpacing.sm : 2,
        bottom: hasReaction ? AppSpacing.md + 2 : 0,
        left: isMe ? 48 : 0,
        right: isMe ? 0 : 48,
      ),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: GestureDetector(
          onLongPress: onLongPress,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedOpacity(
                duration: AppDurations.normal,
                opacity: message.isPending && transferProgress == null ? 0.72 : 1,
                child: Container(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  padding: message.hasAttachment && !message.isDeleted
                      ? const EdgeInsets.fromLTRB(4, 4, 8, 4)
                      : const EdgeInsets.fromLTRB(12, 8, 10, 6),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: effectiveRadius,
                    border: isMe ? null : Border.all(color: air.border, width: 0.8),
                  ),
                  child: Column(
                    // Attachments: time/status sits under the media, right-aligned.
                    crossAxisAlignment: message.hasAttachment && !message.isDeleted
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!message.isDeleted && (message.replyToText?.isNotEmpty ?? false))
                        _ReplyQuote(message: message, isMe: isMe),
                      if (message.hasAttachment && !message.isDeleted)
                        AttachmentView(message: message, progress: transferProgress, fg: fg, meta: meta),
                      _TextWithMeta(message: message, fg: fg, meta: meta),
                    ],
                  ),
                ),
              ),
              if (hasReaction)
                Positioned(
                  bottom: -14,
                  right: isMe ? 10 : null,
                  left: isMe ? null : 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: air.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: air.border),
                    ),
                    child: Text(message.reaction!, style: const TextStyle(fontSize: 13)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Message text with time + status tucked into the bottom-right corner.
class _TextWithMeta extends StatelessWidget {
  final ChatMessage message;
  final Color fg;
  final Color meta;

  const _TextWithMeta({required this.message, required this.fg, required this.meta});

  @override
  Widget build(BuildContext context) {
    final deleted = message.isDeleted;
    final metaRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(TimeFormat.message(message.timestamp), style: TextStyle(fontSize: 11, color: meta)),
        if (message.isMe && !deleted) ...[
          const SizedBox(width: 3),
          _StatusIcon(status: message.status, color: meta),
        ],
      ],
    );

    // Attachment without a caption: just the time/status under the media.
    if (message.hasAttachment && !deleted && message.text.trim().isEmpty) {
      return metaRow;
    }

    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: AppSpacing.sm,
      runSpacing: 2,
      children: [
        Text(
          deleted ? AppStrings.deletedMessage : message.text,
          style: TextStyle(
            fontSize: 15.5,
            height: 1.3,
            color: deleted ? meta : fg,
            fontStyle: deleted ? FontStyle.italic : FontStyle.normal,
          ),
        ),
        Padding(padding: const EdgeInsets.only(top: 4), child: metaRow),
      ],
    );
  }
}

class _StatusIcon extends StatelessWidget {
  final MessageDeliveryStatus status;
  final Color color;
  const _StatusIcon({required this.status, required this.color});

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color c) = switch (status) {
      MessageDeliveryStatus.pending => (Icons.schedule_rounded, color),
      MessageDeliveryStatus.sent => (Icons.check_rounded, color),
      MessageDeliveryStatus.delivered => (Icons.done_all_rounded, color),
      MessageDeliveryStatus.read => (Icons.done_all_rounded, context.air.readReceipt),
    };
    return AnimatedSwitcher(
      duration: AppDurations.normal,
      child: Icon(icon, key: ValueKey(status), size: 14, color: c),
    );
  }
}

class _ReplyQuote extends StatelessWidget {
  final ChatMessage message;
  final bool isMe;
  const _ReplyQuote({required this.message, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    final accent = isMe ? Colors.white : context.colors.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: BoxDecoration(
        color: isMe ? Colors.white.withValues(alpha: 0.16) : air.surfaceMuted,
        borderRadius: AppRadius.smAll,
        border: Border(left: BorderSide(color: accent, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message.replyToSender ?? AppStrings.reply,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: accent),
          ),
          const SizedBox(height: 1),
          Text(
            message.replyToText!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              color: isMe ? air.bubbleOutgoingMeta : air.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
