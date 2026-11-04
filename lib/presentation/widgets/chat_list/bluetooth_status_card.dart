import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/status_dot.dart';
import 'package:flutter/material.dart';

/// Compact global Bluetooth status shown under the search bar.
class BluetoothStatusCard extends StatelessWidget {
  final bool isBluetoothEnabled;
  final bool isConnected;
  final bool isConnecting;
  final String? connectedName;
  final VoidCallback onTurnOn;
  final VoidCallback onConnect;

  const BluetoothStatusCard({
    super.key,
    required this.isBluetoothEnabled,
    required this.isConnected,
    required this.isConnecting,
    required this.connectedName,
    required this.onTurnOn,
    required this.onConnect,
  });

  @override
  Widget build(BuildContext context) {
    final air = context.air;

    final Color tint;
    final IconData icon;
    final String title;
    final String subtitle;
    String? action;
    VoidCallback? onAction;

    if (!isBluetoothEnabled) {
      tint = air.disconnected;
      icon = Icons.bluetooth_disabled_rounded;
      title = AppStrings.bluetoothOffTitle;
      subtitle = AppStrings.bluetoothOffBody;
      action = AppStrings.turnOn;
      onAction = onTurnOn;
    } else if (isConnected) {
      tint = air.connected;
      icon = Icons.bluetooth_connected_rounded;
      title = AppStrings.connectedTo(connectedName ?? AppStrings.connectedDevice);
      subtitle = AppStrings.connectedBody;
    } else if (isConnecting) {
      tint = air.warning;
      icon = Icons.bluetooth_searching_rounded;
      title = AppStrings.statusConnecting;
      subtitle = AppStrings.bluetoothReadyBody;
    } else {
      tint = air.textSecondary;
      icon = Icons.bluetooth_rounded;
      title = AppStrings.bluetoothReady;
      subtitle = AppStrings.bluetoothReadyBody;
      action = AppStrings.connect;
      onAction = onConnect;
    }

    return AnimatedContainer(
      duration: AppDurations.normal,
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm + 2, AppSpacing.xs, AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: air.surface,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: air.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: tint),
          const SizedBox(width: AppSpacing.sm + 2),
          Expanded(
            child: AnimatedSwitcher(
              duration: AppDurations.normal,
              child: Column(
                key: ValueKey(title),
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: context.text.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      StatusDot(color: tint, size: 6, pulsing: isConnecting || isConnected),
                    ],
                  ),
                  Text(subtitle, style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action))
          else
            const SizedBox(width: AppSpacing.sm),
        ],
      ),
    );
  }
}
