import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/presentation/widgets/device_scan/device_tile.dart';
import 'package:bluetooth_chat_app/presentation/widgets/device_scan/section_header.dart';
import 'package:flutter/material.dart';

/// Scrollable list of paired and discovered devices.
class DeviceListView extends StatelessWidget {
  final List<BluetoothDeviceEntity> pairedDevices;
  final List<BluetoothDeviceEntity> discoveredDevices;
  final bool isScanning;

  /// Address of the device currently being connected to, if any.
  final String? connectingAddress;

  final ValueChanged<BluetoothDeviceEntity> onOpenChat;
  final ValueChanged<BluetoothDeviceEntity> onConnect;
  final ValueChanged<BluetoothDeviceEntity> onPair;

  const DeviceListView({
    super.key,
    required this.pairedDevices,
    required this.discoveredDevices,
    required this.isScanning,
    required this.connectingAddress,
    required this.onOpenChat,
    required this.onConnect,
    required this.onPair,
  });

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        if (pairedDevices.isNotEmpty) ...[
          const SliverToBoxAdapter(
            child: SectionHeader(title: AppStrings.pairedDevices),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final device = pairedDevices[index];
                return DeviceTile(
                  device: device,
                  isConnecting: connectingAddress == device.address,
                  onTap: () => onOpenChat(device),
                  onChat: () => onOpenChat(device),
                );
              },
              childCount: pairedDevices.length,
            ),
          ),
        ],
        SliverToBoxAdapter(
          child: SectionHeader(
            title: AppStrings.discoveredDevices(discoveredDevices.length),
          ),
        ),
        if (discoveredDevices.isEmpty && !isScanning)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: Text(
                  AppStrings.noDevicesFound,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ),
            ),
          )
        else
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final device = discoveredDevices[index];
                return DeviceTile(
                  device: device,
                  isConnecting: connectingAddress == device.address,
                  onTap: () => onConnect(device),
                  onPair: () => onPair(device),
                );
              },
              childCount: discoveredDevices.length,
            ),
          ),
      ],
    );
  }
}