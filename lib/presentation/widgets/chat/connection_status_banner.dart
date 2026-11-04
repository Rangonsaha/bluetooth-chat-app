import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/presentation/utils/peer_connection.dart';
import 'package:flutter/material.dart';

/// Slim notice under the header when the peer is not connected,
/// explaining that messages are queued. Hidden while connected.
class ConnectionStatusBanner extends StatelessWidget {
  final PeerConnection connection;
  final VoidCallback? onTurnOnBluetooth;

  const ConnectionStatusBanner({super.key, required this.connection, this.onTurnOnBluetooth});

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    final visible = connection == PeerConnection.disconnected || connection == PeerConnection.bluetoothOff;
    final isOff = connection == PeerConnection.bluetoothOff;

    return AnimatedSize(
      duration: AppDurations.normal,
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: !visible
          ? const SizedBox(width: double.infinity)
          : Container(
              width: double.infinity,
              color: isOff ? air.disconnectedSoft : air.warningSoft,
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
              child: Row(
                children: [
                  Icon(
                    isOff ? Icons.bluetooth_disabled_rounded : Icons.schedule_send_rounded,
                    size: 16,
                    color: isOff ? air.disconnected : air.warning,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      isOff ? AppStrings.bluetoothOffBody : AppStrings.offlineBanner,
                      style: context.text.bodySmall?.copyWith(color: air.textPrimary),
                    ),
                  ),
                  if (isOff && onTurnOnBluetooth != null)
                    TextButton(
                      onPressed: onTurnOnBluetooth,
                      style: TextButton.styleFrom(
                        foregroundColor: air.disconnected,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text(AppStrings.turnOn),
                    ),
                ],
              ),
            ),
    );
  }
}
