import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/presentation/utils/peer_connection.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/air_avatar.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/status_dot.dart';
import 'package:flutter/material.dart';

enum _ChatMenu { connect, disconnect, devices }

/// Chat app bar: back, avatar, name, live connection status and a more menu.
class ChatHeader extends StatelessWidget implements PreferredSizeWidget {
  final String name;
  final PeerConnection connection;

  /// Null when connecting isn't possible right now.
  final VoidCallback? onConnect;
  final VoidCallback onDisconnect;
  final VoidCallback onOpenDevices;

  /// Starts a voice call; the call button is hidden when null.
  final VoidCallback? onCall;

  const ChatHeader({
    super.key,
    required this.name,
    required this.connection,
    required this.onConnect,
    required this.onDisconnect,
    required this.onOpenDevices,
    this.onCall,
  });

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    final statusColor = connection.color(context);
    final displayName = name.isNotEmpty ? name : AppStrings.unknownDevice;

    return AppBar(
      toolbarHeight: 64,
      titleSpacing: 0,
      backgroundColor: air.surface,
      shape: Border(bottom: BorderSide(color: air.border)),
      title: Row(
        children: [
          AirAvatar(
            name: displayName,
            size: 40,
            statusColor: connection == PeerConnection.connected ? statusColor : null,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium),
                const SizedBox(height: 1),
                AnimatedSwitcher(
                  duration: AppDurations.normal,
                  child: Row(
                    key: ValueKey(connection),
                    children: [
                      StatusDot(color: statusColor, size: 7, pulsing: connection.isBusy),
                      const SizedBox(width: 2),
                      Flexible(
                        child: Text(
                          connection.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall?.copyWith(
                            color: connection == PeerConnection.disconnected ? air.textSecondary : statusColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (connection == PeerConnection.connected) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Icon(Icons.lock_rounded, size: 11, color: air.textSecondary),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        if (connection.isBusy)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        if (onCall != null)
          IconButton(
            tooltip: AppStrings.callTooltip,
            icon: const Icon(Icons.call_rounded),
            color: Theme.of(context).colorScheme.primary,
            onPressed: onCall,
          ),
        PopupMenuButton<_ChatMenu>(
          tooltip: AppStrings.moreTooltip,
          icon: const Icon(Icons.more_vert_rounded),
          onSelected: (item) {
            switch (item) {
              case _ChatMenu.connect:
                onConnect?.call();
              case _ChatMenu.disconnect:
                onDisconnect();
              case _ChatMenu.devices:
                onOpenDevices();
            }
          },
          itemBuilder: (context) => [
            if (connection == PeerConnection.connected)
              const PopupMenuItem(
                value: _ChatMenu.disconnect,
                child: _MenuRow(icon: Icons.link_off_rounded, label: AppStrings.disconnect),
              )
            else
              PopupMenuItem(
                value: _ChatMenu.connect,
                enabled: onConnect != null,
                child: const _MenuRow(icon: Icons.bluetooth_connected_rounded, label: AppStrings.connectNow),
              ),
            const PopupMenuItem(
              value: _ChatMenu.devices,
              child: _MenuRow(icon: Icons.devices_other_rounded, label: AppStrings.viewDevices),
            ),
          ],
        ),
        const SizedBox(width: AppSpacing.xs),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MenuRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: context.air.textSecondary),
        const SizedBox(width: AppSpacing.md),
        Text(label),
      ],
    );
  }
}
