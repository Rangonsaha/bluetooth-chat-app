import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:flutter/material.dart';

class DeviceTile extends StatelessWidget {
  final BluetoothDeviceEntity device;
  final bool isConnecting;
  final VoidCallback onTap;
  final VoidCallback? onPair;
  final VoidCallback? onChat;

  const DeviceTile({
    super.key,
    required this.device,
    required this.isConnecting,
    required this.onTap,
    this.onPair,
    this.onChat,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: device.isPaired ? AppColors.infoSurface : AppColors.neutralSurface,
        child: Icon(
          device.isPaired ? Icons.bluetooth_connected : Icons.bluetooth,
          color: device.isPaired ? primary : AppColors.neutralIcon,
        ),
      ),
      title: Text(
        device.name.isNotEmpty ? device.name : AppStrings.unknownDevice,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${device.address}${device.isPaired ? AppStrings.pairedSuffix : ''}',
        style: const TextStyle(fontSize: 12),
      ),
      trailing: isConnecting
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!device.isPaired && onPair != null)
                  TextButton(
                    onPressed: onPair,
                    child: const Text(AppStrings.pair, style: TextStyle(fontSize: 12)),
                  ),
                if (device.isPaired && onChat != null)
                  IconButton(
                    icon: Icon(Icons.chat_bubble_outline, color: primary, size: 20),
                    tooltip: AppStrings.openChatTooltip,
                    onPressed: onChat,
                  )
                else
                  const Icon(Icons.chevron_right),
              ],
            ),
      onTap: isConnecting ? null : onTap,
    );
  }
}