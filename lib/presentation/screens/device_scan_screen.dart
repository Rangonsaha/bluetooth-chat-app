import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/presentation/providers/bluetooth_provider.dart';
import 'package:bluetooth_chat_app/presentation/screens/chat_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DeviceScanScreen extends ConsumerWidget {
  const DeviceScanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bluetoothProvider);

    // Auto navigate to chat if an incoming or outgoing connection is completed
    ref.listen(bluetoothProvider.select((s) => s.isConnected), (previous, isConnected) {
      if (isConnected && (previous == false || previous == null) && context.mounted) {
        final currentConnectedDevice = ref.read(bluetoothProvider).connectedDevice;
        // Check if top route is already ChatScreen to prevent double-push
        final isAlreadyOnChat = ModalRoute.of(context)?.isCurrent != true;
        if (!isAlreadyOnChat) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatScreen(
                deviceName: currentConnectedDevice?.name.isNotEmpty == true
                    ? currentConnectedDevice!.name
                    : 'Connected Device',
                deviceAddress: currentConnectedDevice?.address,
              ),
            ),
          );
        }
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bluetooth Chat'),
        actions: [
          IconButton(
            icon: state.isScanning
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.refresh),
            tooltip: 'Scan Devices',
            onPressed: (state.isScanning || !state.isBluetoothEnabled)
                ? null
                : () {
                    ref.read(bluetoothProvider.notifier).scan();
                  },
          ),
        ],
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          if (state.isScanning) const LinearProgressIndicator(),

          // Banner 0: Local Device Info (My Device Name & Address)
          if (state.isBluetoothEnabled)
            Container(
              width: double.infinity,
              color: Colors.blue.shade100,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Theme.of(context).colorScheme.primary.withAlpha(40),
                    child: Icon(
                      Icons.smartphone,
                      size: 20,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Device: ${state.localAdapterName ?? "This Device"}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          (state.localAdapterAddress != null &&
                                  state.localAdapterAddress != '02:00:00:00:00:00')
                              ? 'Address: ${state.localAdapterAddress}'
                              : 'Address: (Protected by Android Privacy)',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // Banner 1: Bluetooth OFF
          if (!state.isBluetoothEnabled)
            Container(
              color: Colors.orange.shade100,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.bluetooth_disabled, color: Colors.orange),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Bluetooth is turned OFF.',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      ref.read(bluetoothProvider.notifier).enableBluetooth();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('TURN ON'),
                  ),
                ],
              ),
            ),

          // Banner 2: Permission Needed
          if (state.isBluetoothEnabled && !state.permissionGranted)
            Container(
              color: Colors.amber.shade100,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.security, color: Colors.amber),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Bluetooth permission required.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      ref.read(bluetoothProvider.notifier).checkPermissions();
                    },
                    child: const Text('GRANT'),
                  ),
                ],
              ),
            ),

          // Banner 3: Location Service Required
          if (state.isBluetoothEnabled && state.isLocationRequired && !state.isLocationEnabled)
            Container(
              color: Colors.red.shade100,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.location_off, color: Colors.red),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Location service must be ON for device scanning on Android.',
                      style: TextStyle(fontSize: 12, color: Colors.black87),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      ref.read(bluetoothProvider.notifier).openLocationSettings();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    ),
                    child: const Text('ENABLE'),
                  ),
                ],
              ),
            ),

          // Error Display
          if (state.error != null)
            Container(
              color: Colors.red.shade50,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.error!,
                      style: const TextStyle(color: Colors.red, fontSize: 13),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      ref.read(bluetoothProvider.notifier).clearError();
                    },
                  ),
                ],
              ),
            ),

          // Server Listening Notice + Make Discoverable Option
          if (state.isBluetoothEnabled)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Colors.blue.shade50,
              child: Row(
                children: [
                  Icon(
                    Icons.cell_tower,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Listening for incoming chat connections',
                      style: TextStyle(fontSize: 12, color: Colors.black87),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      ref.read(bluetoothProvider.notifier).setDiscoverable(120);
                    },
                    icon: const Icon(Icons.visibility, size: 16),
                    label: const Text('MAKE DISCOVERABLE', style: TextStyle(fontSize: 11)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),

          // Scan Button
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: (state.isScanning || !state.isBluetoothEnabled)
                    ? null
                    : () {
                        ref.read(bluetoothProvider.notifier).scan();
                      },
                icon: const Icon(Icons.bluetooth_searching),
                label: Text(
                  state.isScanning ? 'Scanning for Devices...' : 'Scan Nearby Devices',
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ),

          Expanded(
            child: CustomScrollView(
              slivers: [
                if (state.pairedDevices.isNotEmpty) ...[
                  const SliverToBoxAdapter(
                    child: SectionHeader(title: 'Paired Devices'),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final device = state.pairedDevices[index];
                        final isThisTileConnecting = state.isConnecting &&
                            state.connectingDeviceAddress == device.address;
                        return DeviceTile(
                          device: device,
                          isConnecting: isThisTileConnecting,
                          onTap: () => _openChat(context, ref, device),
                          onChat: () => _openChat(context, ref, device),
                        );
                      },
                      childCount: state.pairedDevices.length,
                    ),
                  ),
                ],

                SliverToBoxAdapter(
                  child: SectionHeader(
                    title: 'Discovered Devices (${state.devices.length})',
                  ),
                ),

                if (state.devices.isEmpty && !state.isScanning)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          'No Bluetooth devices found.\nTap "Scan Nearby Devices" to discover devices.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final device = state.devices[index];
                        final isThisTileConnecting = state.isConnecting &&
                            state.connectingDeviceAddress == device.address;
                        return DeviceTile(
                          device: device,
                          isConnecting: isThisTileConnecting,
                          onTap: () => _connectToDevice(context, ref, device),
                          onPair: () {
                            ref.read(bluetoothProvider.notifier).bondDevice(device.address);
                          },
                        );
                      },
                      childCount: state.devices.length,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openChat(
    BuildContext context,
    WidgetRef ref,
    BluetoothDeviceEntity device,
  ) {
    final nameToShow = device.name.isNotEmpty ? device.name : 'Unknown Device';
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          deviceName: nameToShow,
          deviceAddress: device.address,
        ),
      ),
    );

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
    if (success && context.mounted) {
      final nameToShow = device.name.isNotEmpty ? device.name : 'Unknown Device';
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            deviceName: nameToShow,
            deviceAddress: device.address,
          ),
        ),
      );
    } else if (!success && context.mounted) {
      final error = ref.read(bluetoothProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error ?? 'Connection failed'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  const SectionHeader({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.grey.shade200,
      width: double.infinity,
      child: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 13,
          color: Colors.black87,
        ),
      ),
    );
  }
}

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
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: device.isPaired ? Colors.blue.shade100 : Colors.grey.shade200,
        child: Icon(
          device.isPaired ? Icons.bluetooth_connected : Icons.bluetooth,
          color: device.isPaired ? Theme.of(context).colorScheme.primary : Colors.grey.shade700,
        ),
      ),
      title: Text(
        device.name.isNotEmpty ? device.name : 'Unknown Device',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${device.address}${device.isPaired ? ' • Paired' : ''}',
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
                    child: const Text('PAIR', style: TextStyle(fontSize: 12)),
                  ),
                if (device.isPaired && onChat != null)
                  IconButton(
                    icon: Icon(
                      Icons.chat_bubble_outline,
                      color: Theme.of(context).colorScheme.primary,
                      size: 20,
                    ),
                    tooltip: 'Open Chat / Outbox',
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
