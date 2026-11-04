import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:flutter/material.dart';

/// Small uppercase section heading used in lists and settings.
class SectionLabel extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const SectionLabel({super.key, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.gutter + 4, AppSpacing.xl, AppSpacing.gutter, AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: context.text.labelSmall?.copyWith(color: context.air.textSecondary),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
