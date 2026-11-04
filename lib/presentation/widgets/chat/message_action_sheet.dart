import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/domain/entities/chat_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Long-press sheet: quick reactions + reply / copy / delete.
class MessageActionSheet extends StatelessWidget {
  final ChatMessage message;
  final ValueChanged<String> onReactionSelected;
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
    final air = context.air;
    final danger = air.disconnected;
    final canInteract = !message.isDeleted;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canInteract) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                decoration: BoxDecoration(color: air.surfaceMuted, borderRadius: AppRadius.lgAll),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    for (final emoji in _reactions)
                      _ReactionButton(
                        emoji: emoji,
                        selected: message.reaction == emoji,
                        onTap: () {
                          Navigator.pop(context);
                          onReactionSelected(emoji);
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Container(
              decoration: BoxDecoration(color: air.surfaceMuted, borderRadius: AppRadius.lgAll),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  if (canInteract) ...[
                    _ActionRow(
                      icon: Icons.reply_rounded,
                      label: AppStrings.reply,
                      onTap: () {
                        Navigator.pop(context);
                        onReply();
                      },
                    ),
                    if (message.text.trim().isNotEmpty)
                    _ActionRow(
                      icon: Icons.content_copy_rounded,
                      label: AppStrings.copy,
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: message.text));
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text(AppStrings.copied), duration: Duration(seconds: 2)),
                        );
                      },
                    ),
                  ],
                  _ActionRow(
                    icon: Icons.delete_outline_rounded,
                    label: AppStrings.deleteForMe,
                    color: danger,
                    onTap: () {
                      Navigator.pop(context);
                      onDeleteLocal();
                    },
                  ),
                  if (message.isMe && onDeleteForEveryone != null && canInteract)
                    _ActionRow(
                      icon: Icons.delete_forever_rounded,
                      label: AppStrings.deleteForEveryone,
                      color: danger,
                      onTap: () {
                        Navigator.pop(context);
                        onDeleteForEveryone!();
                      },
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

class _ReactionButton extends StatelessWidget {
  final String emoji;
  final bool selected;
  final VoidCallback onTap;
  const _ReactionButton({required this.emoji, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 26,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? context.air.primarySoft : Colors.transparent,
        ),
        child: Text(emoji, style: const TextStyle(fontSize: 26)),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback onTap;
  const _ActionRow({required this.icon, required this.label, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.air.textPrimary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 14),
        child: Row(
          children: [
            Expanded(child: Text(label, style: context.text.bodyLarge?.copyWith(color: c))),
            Icon(icon, size: 20, color: c),
          ],
        ),
      ),
    );
  }
}
