import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/presentation/providers/bluetooth_provider.dart';
import 'package:bluetooth_chat_app/presentation/screens/chat_screen.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/error_banner.dart';
import 'package:bluetooth_chat_app/presentation/widgets/device_scan/action_banner.dart';
import 'package:bluetooth_chat_app/presentation/widgets/device_scan/device_list_view.dart';
import 'package:bluetooth_chat_app/presentation/widgets/device_scan/discoverable_banner.dart';
import 'package:bluetooth_chat_app/presentation/widgets/device_scan/local_device_banner.dart';
import 'package:bluetooth_chat_app/presentation/widgets/device_scan/scan_button.dart';
import 'package:bluetooth_chat_app/presentation/widgets/device_scan/scan_icon_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DeviceScanScreen extends ConsumerWidget {
  const DeviceScanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bluetoothProvider);
    final notifier = ref.read(bluetoothProvider.notifier);
    final canScan = !state.isScanning && state.isBluetoothEnabled;

    // Auto navigate to chat if an incoming or outgoing connection is completed
    ref.listen(bluetoothProvider.select((s) => s.isConnected), (previous, isConnected) {
      if (isConnected && (previous == false || previous == null) && context.mounted) {
        final currentConnectedDevice = ref.read(bluetoothProvider).connectedDevice;
        // Check if top route is already ChatScreen to prevent double-push
        final isAlreadyOnChat = ModalRoute.of(context)?.isCurrent != true;
        if (!isAlreadyOnChat) {
          _pushChat(
            context,
            name: currentConnectedDevice?.name.isNotEmpty == true ? currentConnectedDevice!.name : AppStrings.connectedDevice,
            address: currentConnectedDevice?.address,
          );
        }
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.appTitle),
        actions: [
          ScanIconButton(
            isScanning: state.isScanning,
            onPressed: canScan ? notifier.scan : null,
          ),
        ],
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: AppColors.white,
      ),
      body: Column(
        children: [
          if (state.isScanning) const LinearProgressIndicator(),

          // Local device info (my device name & address)
          if (state.isBluetoothEnabled)
            LocalDeviceBanner(
              name: state.localAdapterName,
              address: state.localAdapterAddress,
            ),

          // Bluetooth OFF
          if (!state.isBluetoothEnabled)
            ActionBanner(
              icon: Icons.bluetooth_disabled,
              iconColor: AppColors.warning,
              backgroundColor: AppColors.warningSurface,
              message: AppStrings.bluetoothOff,
              messageStyle: const TextStyle(fontWeight: FontWeight.bold),
              action: ElevatedButton(
                onPressed: notifier.enableBluetooth,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.warning,
                  foregroundColor: AppColors.white,
                ),
                child: const Text(AppStrings.turnOn),
              ),
            ),

          // Permission needed
          if (state.isBluetoothEnabled && !state.permissionGranted)
            ActionBanner(
              icon: Icons.security,
              iconColor: AppColors.caution,
              backgroundColor: AppColors.cautionSurface,
              message: AppStrings.permissionRequired,
              messageStyle: const TextStyle(fontSize: 13),
              action: TextButton(
                onPressed: notifier.checkPermissions,
                child: const Text(AppStrings.grant),
              ),
            ),

          // Location service required
          if (state.isBluetoothEnabled && state.isLocationRequired && !state.isLocationEnabled)
            ActionBanner(
              icon: Icons.location_off,
              iconColor: AppColors.error,
              backgroundColor: AppColors.errorSurface,
              message: AppStrings.locationRequired,
              messageStyle: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
              action: ElevatedButton(
                onPressed: notifier.openLocationSettings,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: AppColors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                ),
                child: const Text(AppStrings.enable),
              ),
            ),

          if (state.error != null)
            ErrorBanner(message: state.error!, onClose: notifier.clearError),

          // Server listening notice + make discoverable
          if (state.isBluetoothEnabled) DiscoverableBanner(onMakeDiscoverable: () => notifier.setDiscoverable(120)),

          ScanButton(
            isScanning: state.isScanning,
            onPressed: canScan ? notifier.scan : null,
          ),

          Expanded(
            child: DeviceListView(
              pairedDevices: state.pairedDevices,
              discoveredDevices: state.devices,
              isScanning: state.isScanning,
              connectingAddress: state.isConnecting ? state.connectingDeviceAddress : null,
              onOpenChat: (device) => _openChat(context, ref, device),
              onConnect: (device) => _connectToDevice(context, ref, device),
              onPair: (device) => notifier.bondDevice(device.address),
            ),
          ),
        ],
      ),
    );
  }

  void _pushChat(BuildContext context, {required String name, String? address}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(deviceName: name, deviceAddress: address),
      ),
    );
  }

  String _displayName(BluetoothDeviceEntity device) => device.name.isNotEmpty ? device.name : AppStrings.unknownDevice;

  void _openChat(BuildContext context, WidgetRef ref, BluetoothDeviceEntity device) {
    _pushChat(context, name: _displayName(device), address: device.address);

    // If not connected yet, start connection attempt in background
    final state = ref.read(bluetoothProvider);
    if (!state.isConnected && !state.isConnecting) {
      ref.read(bluetoothProvider.notifier).connect(device);
    }
  }

  Future<void> _connectToDevice(
    BuildContext context,
    WidgetRef ref,
    BluetoothDeviceEntity device,
  ) async {
    final success = await ref.read(bluetoothProvider.notifier).connect(device);
    if (!context.mounted) return;

    if (success) {
      _pushChat(context, name: _displayName(device), address: device.address);
    } else {
      final error = ref.read(bluetoothProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error ?? AppStrings.connectionFailed),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }
}