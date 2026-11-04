import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/domain/entities/conversation.dart';
import 'package:bluetooth_chat_app/presentation/utils/peer_connection.dart';
import 'package:bluetooth_chat_app/presentation/utils/time_format.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/air_avatar.dart';
import 'package:flutter/material.dart';

class ConversationTile extends StatelessWidget {
  final ConversationEntity conversation;
  final PeerConnection connection;
  final VoidCallback onTap;

  const ConversationTile({
    super.key,
    required this.conversation,
    required this.connection,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    final primary = context.colors.primary;
    final hasUnread = conversation.unreadCount > 0;
    final showDot = connection == PeerConnection.connected || connection.isBusy;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter, vertical: AppSpacing.md - 2),
        child: Row(
          children: [
            AirAvatar(
              name: conversation.name,
              size: 52,
              statusColor: showDot ? connection.color(context) : null,
            ),
            const SizedBox(width: AppSpacing.md + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          conversation.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleMedium,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        TimeFormat.conversation(conversation.lastTimestamp),
                        style: context.text.bodySmall?.copyWith(
                          color: hasUnread ? primary : air.textSecondary,
                          fontWeight: hasUnread ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (connection.isBusy) ...[
                        Text(
                          connection.label,
                          style: context.text.bodyMedium?.copyWith(color: connection.color(context)),
                        ),
                      ] else
                        Expanded(
                          child: Text(
                            conversation.lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodyMedium?.copyWith(
                              color: hasUnread ? air.textPrimary : air.textSecondary,
                              fontWeight: hasUnread ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                        ),
                      if (connection.isBusy) const Spacer(),
                      AnimatedSwitcher(
                        duration: AppDurations.normal,
                        transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                        child: hasUnread
                            ? _UnreadBadge(count: conversation.unreadCount)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  final int count;
  const _UnreadBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: AppSpacing.sm),
      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.colors.primary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}
