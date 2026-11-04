import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

/// Composer: emoji picker, multi-line field and an animated send button.
/// When not connected the send button queues the message (outbox).
class MessageInputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool isConnected;
  final VoidCallback onSend;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onAttach;

  const MessageInputBar({
    super.key,
    required this.controller,
    required this.isConnected,
    required this.onSend,
    this.onChanged,
    this.onAttach,
  });

  static const _emojis = ['👍', '❤️', '😊', '😂', '🔥', '🎉', '👋', '🙏', '💯', '✅', '😍', '😮', '😢', '🤝', '👏'];

  void _insertEmoji(String emoji) {
    final text = controller.text;
    final sel = controller.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final updated = text.replaceRange(start, end, emoji);
    controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
    onChanged?.call(updated);
  }

  void _showEmojiPicker(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppStrings.quickEmojis, style: ctx.text.titleMedium),
              const SizedBox(height: AppSpacing.md),
              GridView.count(
                shrinkWrap: true,
                crossAxisCount: 5,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final e in _emojis)
                    InkWell(
                      borderRadius: AppRadius.mdAll,
                      onTap: () {
                        _insertEmoji(e);
                        Navigator.pop(ctx);
                      },
                      child: Center(child: Text(e, style: const TextStyle(fontSize: 28))),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    final primary = context.colors.primary;

    return Container(
      decoration: BoxDecoration(
        color: air.surface,
        border: Border(top: BorderSide(color: air.border)),
      ),
      padding: const EdgeInsets.fromLTRB(AppSpacing.xs, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            IconButton(
              tooltip: AppStrings.emojiTooltip,
              icon: Icon(Icons.emoji_emotions_outlined, color: air.textSecondary),
              onPressed: () => _showEmojiPicker(context),
            ),
            if (onAttach != null)
              IconButton(
                tooltip: AppStrings.attachTooltip,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.attach_file_rounded, color: air.textSecondary),
                onPressed: onAttach,
              ),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                minLines: 1,
                maxLines: 5,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                style: context.text.bodyLarge,
                decoration: const InputDecoration(
                  hintText: AppStrings.messageHint,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 11),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(22)),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(22)),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(22)),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                final hasText = value.text.trim().isNotEmpty;
                return _SendButton(
                  enabled: hasText,
                  queued: !isConnected,
                  color: primary,
                  disabledColor: air.surfaceMuted,
                  disabledIconColor: air.textTertiary,
                  onPressed: onSend,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  final bool enabled;
  final bool queued;
  final Color color;
  final Color disabledColor;
  final Color disabledIconColor;
  final VoidCallback onPressed;

  const _SendButton({
    required this.enabled,
    required this.queued,
    required this.color,
    required this.disabledColor,
    required this.disabledIconColor,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: queued ? AppStrings.queueTooltip : AppStrings.sendTooltip,
      child: AnimatedScale(
        scale: enabled ? 1 : 0.92,
        duration: AppDurations.fast,
        child: Material(
          color: enabled ? color : disabledColor,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? onPressed : null,
            child: SizedBox(
              width: 44,
              height: 44,
              child: AnimatedSwitcher(
                duration: AppDurations.fast,
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: Icon(
                  queued ? Icons.schedule_send_rounded : Icons.send_rounded,
                  key: ValueKey(queued),
                  size: 20,
                  color: enabled ? Colors.white : disabledIconColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
