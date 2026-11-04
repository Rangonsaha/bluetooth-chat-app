import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/presentation/navigation/app_navigator.dart';
import 'package:bluetooth_chat_app/presentation/providers/bluetooth_provider.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/error_banner.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/notice_card.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/section_label.dart';
import 'package:bluetooth_chat_app/presentation/widgets/device_scan/device_list_view.dart';
import 'package:bluetooth_chat_app/presentation/widgets/device_scan/local_device_banner.dart';
import 'package:bluetooth_chat_app/presentation/widgets/device_scan/scan_panel.dart';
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
        // Only push when this screen is on top, to prevent a double push.
        final isOnTop = ModalRoute.of(context)?.isCurrent == true;
        if (isOnTop) {
          AppNavigator.openChat(
            context,
            name: currentConnectedDevice?.name.isNotEmpty == true
                ? currentConnectedDevice!.name
                : AppStrings.connectedDevice,
            address: currentConnectedDevice?.address,
          );
        }
      }
    });

    final notices = <Widget>[
      if (!state.isBluetoothEnabled)
        NoticeCard(
          icon: Icons.bluetooth_disabled_rounded,
          tone: NoticeTone.danger,
          title: AppStrings.bluetoothOffTitle,
          message: AppStrings.bluetoothOffBody,
          actionLabel: AppStrings.turnOn,
          onAction: notifier.enableBluetooth,
        ),
      if (state.isBluetoothEnabled && !state.permissionGranted)
        NoticeCard(
          icon: Icons.shield_outlined,
          tone: NoticeTone.warning,
          title: AppStrings.permissionRequired,
          message: AppStrings.permissionBody,
          actionLabel: AppStrings.grant,
          onAction: notifier.checkPermissions,
        ),
      if (state.isBluetoothEnabled && state.isLocationRequired && !state.isLocationEnabled)
        NoticeCard(
          icon: Icons.location_off_outlined,
          tone: NoticeTone.warning,
          title: AppStrings.locationRequired,
          message: AppStrings.locationBody,
          actionLabel: AppStrings.enable,
          onAction: notifier.openLocationSettings,
        ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.devices)),
      body: RefreshIndicator(
        onRefresh: canScan ? notifier.scan : () async {},
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (state.error != null)
              SliverToBoxAdapter(child: ErrorBanner(message: state.error!, onClose: notifier.clearError)),
            for (final notice in notices)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.sm, AppSpacing.gutter, 0),
                sliver: SliverToBoxAdapter(child: notice),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),
            SliverToBoxAdapter(
              child: ScanPanel(
                isScanning: state.isScanning,
                onScan: canScan ? notifier.scan : null,
                onStop: notifier.stopScan,
              ),
            ),
            if (state.isBluetoothEnabled) ...[
              const SliverToBoxAdapter(child: SectionLabel(title: AppStrings.thisPhone)),
              SliverToBoxAdapter(
                child: _Card(
                  child: Column(
                    children: [
                      LocalDeviceBanner(name: state.localAdapterName, address: state.localAdapterAddress),
                      const SizedBox(height: AppSpacing.md),
                      const Divider(),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Icon(Icons.visibility_outlined, size: 20, color: context.air.textSecondary),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(AppStrings.beDiscoverable, style: context.text.titleSmall),
                                Text(AppStrings.beDiscoverableBody, style: context.text.bodySmall),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          TextButton(
                            onPressed: () => notifier.setDiscoverable(120),
                            child: const Text(AppStrings.makeDiscoverable),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
            DeviceListSlivers(
              pairedDevices: state.pairedDevices,
              discoveredDevices: state.devices,
              isScanning: state.isScanning,
              connectingAddress: state.isConnecting ? state.connectingDeviceAddress : null,
              connectedAddress: state.isConnected ? state.connectedDevice?.address : null,
              onOpenChat: (device) => _openChat(context, ref, device),
              onConnect: (device) => _connectToDevice(context, ref, device),
              onPair: (device) => notifier.bondDevice(device.address),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxxl)),
          ],
        ),
      ),
    );
  }

  String _displayName(BluetoothDeviceEntity device) =>
      device.name.isNotEmpty ? device.name : AppStrings.unknownDevice;

  void _openChat(BuildContext context, WidgetRef ref, BluetoothDeviceEntity device) {
    AppNavigator.openChat(context, name: _displayName(device), address: device.address);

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
      // The isConnected listener above already opens the chat when this screen is on top.
      if (ModalRoute.of(context)?.isCurrent == true) {
        AppNavigator.openChat(context, name: _displayName(device), address: device.address);
      }
    } else {
      final error = ref.read(bluetoothProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error ?? AppStrings.connectionFailed)),
      );
    }
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    final air = context.air;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: air.surface,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: air.border),
      ),
      child: child,
    );
  }
}
