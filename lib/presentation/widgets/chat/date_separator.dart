import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/presentation/utils/time_format.dart';
import 'package:flutter/material.dart';

class DateSeparator extends StatelessWidget {
  final DateTime date;
  const DateSeparator({super.key, required this.date});

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
          decoration: BoxDecoration(
            color: air.surfaceMuted,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            TimeFormat.separator(date),
            style: context.text.labelMedium?.copyWith(color: air.textSecondary),
          ),
        ),
      ),
    );
  }
}
