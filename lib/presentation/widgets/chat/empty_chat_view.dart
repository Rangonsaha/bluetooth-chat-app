import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/air_avatar.dart';
import 'package:flutter/material.dart';

/// Shown before any messages exist with this device.
class EmptyChatView extends StatelessWidget {
  final String deviceName;
  final bool isConnected;

  const EmptyChatView({super.key, required this.deviceName, required this.isConnected});

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AirAvatar(name: deviceName, size: 80),
            const SizedBox(height: AppSpacing.lg),
            Text(deviceName, style: context.text.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xs),
            Text(
              AppStrings.chatWith(deviceName),
              style: context.text.bodyMedium?.copyWith(color: air.textSecondary),
            ),
            const SizedBox(height: AppSpacing.xl),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
              decoration: BoxDecoration(color: air.surfaceMuted, borderRadius: AppRadius.mdAll),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isConnected ? Icons.lock_rounded : Icons.schedule_send_rounded,
                    size: 16,
                    color: air.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      isConnected ? AppStrings.emptyChatConnected : AppStrings.emptyChatOffline,
                      style: context.text.bodySmall,
                    ),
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
