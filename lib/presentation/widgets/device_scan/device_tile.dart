import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/status_dot.dart';
import 'package:flutter/material.dart';

class DeviceTile extends StatelessWidget {
  final BluetoothDeviceEntity device;
  final bool isConnecting;
  final bool isConnected;
  final VoidCallback onTap;
  final VoidCallback? onPair;
  final VoidCallback? onChat;

  const DeviceTile({
    super.key,
    required this.device,
    required this.isConnecting,
    required this.onTap,
    this.isConnected = false,
    this.onPair,
    this.onChat,
  });

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    final primary = context.colors.primary;
    final name = device.name.isNotEmpty ? device.name : AppStrings.unknownDevice;

    final Widget status;
    if (isConnecting) {
      status = _StatusText(color: air.warning, label: AppStrings.statusConnecting, pulsing: true);
    } else if (isConnected) {
      status = _StatusText(color: air.connected, label: AppStrings.statusConnected);
    } else {
      status = Text(
        device.isPaired ? '${device.address} · ${AppStrings.paired}' : device.address,
        style: context.text.bodySmall?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    final Widget trailing;
    if (isConnecting) {
      trailing = const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2));
    } else if (device.isPaired && onChat != null) {
      trailing = FilledButton.tonalIcon(
        onPressed: onChat,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          backgroundColor: air.primarySoft,
          foregroundColor: primary,
        ),
        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
        label: const Text(AppStrings.chat),
      );
    } else if (!device.isPaired && onPair != null) {
      trailing = OutlinedButton(
        onPressed: onPair,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        ),
        child: const Text(AppStrings.pair),
      );
    } else {
      trailing = Icon(Icons.chevron_right_rounded, color: air.textTertiary);
    }

    return InkWell(
      onTap: isConnecting ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: device.isPaired ? air.primarySoft : air.surfaceMuted,
                borderRadius: AppRadius.mdAll,
              ),
              child: Icon(
                device.isPaired ? Icons.smartphone_rounded : Icons.bluetooth_rounded,
                size: 22,
                color: device.isPaired ? primary : air.textSecondary,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: context.text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  AnimatedSwitcher(duration: AppDurations.normal, child: KeyedSubtree(key: ValueKey('$isConnecting$isConnected'), child: status)),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            AnimatedSwitcher(duration: AppDurations.normal, child: KeyedSubtree(key: ValueKey('t$isConnecting'), child: trailing)),
          ],
        ),
      ),
    );
  }
}

class _StatusText extends StatelessWidget {
  final Color color;
  final String label;
  final bool pulsing;
  const _StatusText({required this.color, required this.label, this.pulsing = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        StatusDot(color: color, size: 6, pulsing: pulsing),
        const SizedBox(width: 2),
        Text(label, style: context.text.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w500)),
      ],
    );
  }
}
