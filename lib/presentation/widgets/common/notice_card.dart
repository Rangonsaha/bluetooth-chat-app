import 'package:bluetooth_chat_app/core/enums.dart';
export 'package:bluetooth_chat_app/core/enums.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

/// Rounded inline card with icon, title, body and an optional action.
/// Used for Bluetooth-off, permission, location and similar states.
class NoticeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final NoticeTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onClose;

  const NoticeCard({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.tone = NoticeTone.info,
    this.actionLabel,
    this.onAction,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    final (Color fg, Color bg) = switch (tone) {
      NoticeTone.info => (context.colors.primary, air.primarySoft),
      NoticeTone.success => (air.connected, air.connectedSoft),
      NoticeTone.warning => (air.warning, air.warningSoft),
      NoticeTone.danger => (air.disconnected, air.disconnectedSoft),
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.sm, AppSpacing.md),
      decoration: BoxDecoration(
        color: air.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: air.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: bg, borderRadius: AppRadius.mdAll),
            child: Icon(icon, color: fg, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: context.text.titleSmall),
                if (message != null) ...[
                  const SizedBox(height: 2),
                  Text(message!, style: context.text.bodySmall),
                ],
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.sm),
              child: TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(foregroundColor: fg),
                child: Text(actionLabel!),
              ),
            ),
          if (onClose != null)
            IconButton(
              icon: Icon(Icons.close_rounded, size: 18, color: air.textSecondary),
              onPressed: onClose,
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}
