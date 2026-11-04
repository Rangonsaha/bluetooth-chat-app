import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/section_label.dart';
import 'package:bluetooth_chat_app/presentation/widgets/device_scan/device_tile.dart';
import 'package:flutter/material.dart';

/// Paired and discovered device sections, as slivers.
class DeviceListSlivers extends StatelessWidget {
  final List<BluetoothDeviceEntity> pairedDevices;
  final List<BluetoothDeviceEntity> discoveredDevices;
  final bool isScanning;

  /// Address of the device currently being connected to, if any.
  final String? connectingAddress;
  final String? connectedAddress;

  final ValueChanged<BluetoothDeviceEntity> onOpenChat;
  final ValueChanged<BluetoothDeviceEntity> onConnect;
  final ValueChanged<BluetoothDeviceEntity> onPair;

  const DeviceListSlivers({
    super.key,
    required this.pairedDevices,
    required this.discoveredDevices,
    required this.isScanning,
    required this.connectingAddress,
    required this.connectedAddress,
    required this.onOpenChat,
    required this.onConnect,
    required this.onPair,
  });

  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        if (pairedDevices.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SectionLabel(title: AppStrings.pairedDevices)),
          SliverToBoxAdapter(
            child: _Group(
              children: [
                for (final device in pairedDevices)
                  DeviceTile(
                    key: ValueKey('p${device.address}'),
                    device: device,
                    isConnecting: connectingAddress == device.address,
                    isConnected: connectedAddress == device.address,
                    onTap: () => onOpenChat(device),
                    onChat: () => onOpenChat(device),
                  ),
              ],
            ),
          ),
        ],
        SliverToBoxAdapter(
          child: SectionLabel(
            title: AppStrings.nearbyDevices,
            trailing: discoveredDevices.isEmpty
                ? null
                : Text('${discoveredDevices.length}', style: context.text.labelSmall),
          ),
        ),
        SliverToBoxAdapter(
          child: AnimatedSwitcher(
            duration: AppDurations.normal,
            child: discoveredDevices.isEmpty
                ? (isScanning ? const _ScanningSkeleton() : const _NoDevices())
                : _Group(
                    key: const ValueKey('list'),
                    children: [
                      for (final device in discoveredDevices)
                        DeviceTile(
                          key: ValueKey('d${device.address}'),
                          device: device,
                          isConnecting: connectingAddress == device.address,
                          isConnected: connectedAddress == device.address,
                          onTap: () => onConnect(device),
                          onPair: () => onPair(device),
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

/// Rounded surface grouping tiles with hairline dividers.
class _Group extends StatelessWidget {
  final List<Widget> children;
  const _Group({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      decoration: BoxDecoration(
        color: air.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: air.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(indent: AppSpacing.lg + 42 + AppSpacing.md),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _NoDevices extends StatelessWidget {
  const _NoDevices();

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    return Container(
      key: const ValueKey('none'),
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.xxl),
      decoration: BoxDecoration(
        color: air.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: air.border),
      ),
      child: Column(
        children: [
          Icon(Icons.devices_other_rounded, size: 32, color: air.textTertiary),
          const SizedBox(height: AppSpacing.sm),
          Text(AppStrings.noNearbyDevices, style: context.text.titleSmall),
          const SizedBox(height: 2),
          Text(AppStrings.noNearbyDevicesBody, textAlign: TextAlign.center, style: context.text.bodySmall),
        ],
      ),
    );
  }
}

/// Placeholder rows while the first scan results are pending.
class _ScanningSkeleton extends StatefulWidget {
  const _ScanningSkeleton();

  @override
  State<_ScanningSkeleton> createState() => _ScanningSkeletonState();
}

class _ScanningSkeletonState extends State<_ScanningSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    return _Group(
      key: const ValueKey('skeleton'),
      children: [
        for (var i = 0; i < 3; i++)
          FadeTransition(
            opacity: Tween<double>(begin: 0.45, end: 1).animate(_controller),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: air.surfaceMuted, borderRadius: AppRadius.mdAll),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _bar(air, 120 + i * 24.0),
                        const SizedBox(height: 6),
                        _bar(air, 90),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _bar(AirColors air, double width) => Container(
        width: width,
        height: 10,
        decoration: BoxDecoration(color: air.surfaceMuted, borderRadius: BorderRadius.circular(5)),
      );
}
