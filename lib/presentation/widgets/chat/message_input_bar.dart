import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/voice_recorder_bar.dart';
import 'package:flutter/material.dart';

/// Messenger-style composer:
///
///   [+] [camera] [gallery] [mic]  ( Aa            😊 )  [👍 / send]
///
/// While typing, the action icons collapse into a single chevron to give the
/// text field room. Tapping the mic swaps the whole bar for a voice recorder.
/// When not connected the send button queues the message (outbox).
class MessageInputBar extends StatefulWidget {
  final TextEditingController controller;
  final bool isConnected;
  final VoidCallback onSend;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onMore;
  final VoidCallback? onCamera;
  final VoidCallback? onGallery;
  final void Function(String path, Duration duration)? onVoiceRecorded;
  final VoidCallback? onLike;

  const MessageInputBar({
    super.key,
    required this.controller,
    required this.isConnected,
    required this.onSend,
    this.onChanged,
    this.onMore,
    this.onCamera,
    this.onGallery,
    this.onVoiceRecorded,
    this.onLike,
  });

  @override
  State<MessageInputBar> createState() => _MessageInputBarState();
}

class _MessageInputBarState extends State<MessageInputBar> {
  static const _emojis = ['👍', '❤️', '😊', '😂', '🔥', '🎉', '👋', '🙏', '💯', '✅', '😍', '😮', '😢', '🤝', '👏'];

  bool _recording = false;

  /// True when the user tapped the chevron to bring the icons back while typing.
  bool _forceExpanded = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChange);
  }

  @override
  void didUpdateWidget(MessageInputBar old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onTextChange);
      widget.controller.addListener(_onTextChange);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChange);
    super.dispose();
  }

  bool get _hasText => widget.controller.text.trim().isNotEmpty;

  void _onTextChange() {
    // Collapse again as soon as the user keeps typing.
    if (_forceExpanded && _hasText) setState(() => _forceExpanded = false);
    if (!_hasText) setState(() {});
  }

  void _insertEmoji(String emoji) {
    final controller = widget.controller;
    final text = controller.text;
    final sel = controller.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final updated = text.replaceRange(start, end, emoji);
    controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
    widget.onChanged?.call(updated);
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

  void _startRecording() {
    FocusScope.of(context).unfocus();
    setState(() => _recording = true);
  }

  @override
  Widget build(BuildContext context) {
    final air = context.air;

    return Container(
      decoration: BoxDecoration(
        color: air.surface,
        border: Border(top: BorderSide(color: air.border)),
      ),
      padding: const EdgeInsets.fromLTRB(AppSpacing.xs, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
      child: SafeArea(
        top: false,
        child: AnimatedSwitcher(
          duration: AppDurations.fast,
          child: _recording
              ? VoiceRecorderBar(
                  key: const ValueKey('recorder'),
                  onCancel: () => setState(() => _recording = false),
                  onSend: (path, duration) {
                    setState(() => _recording = false);
                    widget.onVoiceRecorded?.call(path, duration);
                  },
                )
              : KeyedSubtree(key: const ValueKey('composer'), child: _composer(context)),
        ),
      ),
    );
  }

  Widget _composer(BuildContext context) {
    final air = context.air;
    final primary = context.colors.primary;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.controller,
      builder: (context, value, _) {
        final hasText = value.text.trim().isNotEmpty;
        final collapsed = hasText && !_forceExpanded;

        Widget action(IconData icon, String tooltip, VoidCallback? onTap) => IconButton(
              tooltip: tooltip,
              visualDensity: VisualDensity.compact,
              icon: Icon(icon, color: primary),
              onPressed: onTap,
            );

        final actions = [
          if (widget.onMore != null) action(Icons.add_circle_rounded, AppStrings.moreTooltip2, widget.onMore),
          if (widget.onCamera != null) action(Icons.photo_camera_rounded, AppStrings.cameraTooltip, widget.onCamera),
          if (widget.onGallery != null) action(Icons.image_rounded, AppStrings.galleryTooltip, widget.onGallery),
          if (widget.onVoiceRecorded != null) action(Icons.mic_rounded, AppStrings.voiceTooltip, _startRecording),
        ];

        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AnimatedSize(
              duration: AppDurations.fast,
              curve: Curves.easeOut,
              alignment: Alignment.centerLeft,
              child: collapsed && actions.isNotEmpty
                  ? action(Icons.chevron_right_rounded, AppStrings.moreTooltip2, () => setState(() => _forceExpanded = true))
                  : Row(mainAxisSize: MainAxisSize.min, children: actions),
            ),
            if (actions.isEmpty) const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextField(
                controller: widget.controller,
                onChanged: widget.onChanged,
                onTap: () {
                  if (_forceExpanded) setState(() => _forceExpanded = false);
                },
                minLines: 1,
                maxLines: 5,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                style: context.text.bodyLarge,
                decoration: InputDecoration(
                  hintText: AppStrings.messageHint,
                  isDense: true,
                  contentPadding: const EdgeInsets.fromLTRB(AppSpacing.lg, 11, 4, 11),
                  suffixIcon: IconButton(
                    tooltip: AppStrings.emojiTooltip,
                    icon: Icon(Icons.emoji_emotions_rounded, color: primary),
                    onPressed: () => _showEmojiPicker(context),
                  ),
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(22)),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(22)),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(22)),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            AnimatedSwitcher(
              duration: AppDurations.fast,
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: hasText || widget.onLike == null
                  ? _SendButton(
                      key: const ValueKey('send'),
                      enabled: hasText,
                      queued: !widget.isConnected,
                      color: primary,
                      disabledColor: air.surfaceMuted,
                      disabledIconColor: air.textTertiary,
                      onPressed: widget.onSend,
                    )
                  : IconButton(
                      key: const ValueKey('like'),
                      tooltip: AppStrings.likeTooltip,
                      icon: Icon(Icons.thumb_up_alt_rounded, color: primary, size: 26),
                      onPressed: widget.onLike,
                    ),
            ),
          ],
        );
      },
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
    super.key,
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
