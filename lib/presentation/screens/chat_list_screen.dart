import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/presentation/providers/bluetooth_provider.dart';
import 'package:bluetooth_chat_app/presentation/screens/chat_screen.dart';
import 'package:bluetooth_chat_app/presentation/screens/device_scan_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

class ChatListScreen extends ConsumerWidget {
  const ChatListScreen({super.key});

  static String _formatTimestamp(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inDays == 0 && now.day == time.day) {
      return DateFormat('h:mm a').format(time);
    } else if (difference.inDays < 7) {
      return DateFormat('EEE').format(time);
    } else {
      return DateFormat('MMM d').format(time);
    }
  }

  static Color _getAvatarColor(String name) {
    final colors = [
      Colors.blue,
      Colors.teal,
      Colors.deepPurple,
      Colors.indigo,
      Colors.orange,
      Colors.pink,
      Colors.green,
    ];
    final hash = name.codeUnits.fold(0, (prev, element) => prev + element);
    return colors[hash % colors.length];
  }

  static String _getInitials(String name) {
    final parts = name.trim().split(' ');
    if (parts.isEmpty || parts[0].isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bluetoothProvider);
    final notifier = ref.read(bluetoothProvider.notifier);
    final conversations = state.conversations;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.chat_bubble_rounded, size: 22),
            SizedBox(width: 10),
            Text(
              'Chats',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Stack(
              children: [
                const Icon(Icons.bluetooth_searching_rounded),
                if (state.isScanning)
                  const Positioned(
                    right: 0,
                    top: 0,
                    child: SizedBox(
                      width: 8,
                      height: 8,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
              ],
            ),
            tooltip: 'Find Bluetooth Devices',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DeviceScanScreen()),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Connection status banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: state.isBluetoothEnabled
                ? (state.isConnected ? AppColors.successLight : Colors.grey.shade100)
                : AppColors.warningSurface,
            child: Row(
              children: [
                Icon(
                  state.isBluetoothEnabled
                      ? (state.isConnected ? Icons.bluetooth_connected : Icons.bluetooth)
                      : Icons.bluetooth_disabled,
                  size: 18,
                  color: state.isBluetoothEnabled
                      ? (state.isConnected ? AppColors.successDark : Colors.grey.shade700)
                      : AppColors.warning,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    state.isBluetoothEnabled
                        ? (state.isConnected
                            ? 'Connected to ${state.connectedDevice?.name ?? state.connectedDevice?.address}'
                            : 'Bluetooth Ready • Offline')
                        : 'Bluetooth is turned OFF',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: state.isBluetoothEnabled
                          ? (state.isConnected ? AppColors.successDark : Colors.grey.shade800)
                          : AppColors.warning,
                    ),
                  ),
                ),
                if (!state.isBluetoothEnabled)
                  TextButton(
                    onPressed: notifier.enableBluetooth,
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    child: const Text('TURN ON'),
                  )
                else if (!state.isConnected)
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const DeviceScanScreen()),
                      );
                    },
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    child: const Text('CONNECT'),
                  ),
              ],
            ),
          ),

          Expanded(
            child: conversations.isEmpty
                ? _buildEmptyState(context)
                : ListView.separated(
                    itemCount: conversations.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
                    itemBuilder: (context, index) {
                      final conv = conversations[index];
                      final isConnected = state.isConnected && state.connectedDevice?.address == conv.address;

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        leading: Stack(
                          children: [
                            CircleAvatar(
                              radius: 26,
                              backgroundColor: _getAvatarColor(conv.name),
                              child: Text(
                                _getInitials(conv.name),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: isConnected ? AppColors.success : Colors.grey.shade400,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                              ),
                            ),
                          ],
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                conv.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              _formatTimestamp(conv.lastTimestamp),
                              style: TextStyle(
                                fontSize: 12,
                                color: conv.unreadCount > 0
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.grey.shade600,
                                fontWeight: conv.unreadCount > 0 ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  conv.lastMessage,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: conv.unreadCount > 0 ? Colors.black87 : Colors.grey.shade600,
                                    fontWeight: conv.unreadCount > 0 ? FontWeight.bold : FontWeight.normal,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (conv.unreadCount > 0)
                                Container(
                                  margin: const EdgeInsets.only(left: 8),
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.primary,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    conv.unreadCount > 99 ? '99+' : conv.unreadCount.toString(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ChatScreen(
                                deviceName: conv.name,
                                deviceAddress: conv.address,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DeviceScanScreen()),
          );
        },
        icon: const Icon(Icons.bluetooth_searching),
        label: const Text('Connect Device'),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withAlpha(20),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.chat_bubble_outline_rounded,
                size: 64,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'No Conversations Yet',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Scan and connect to nearby Bluetooth devices to start messaging offline.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DeviceScanScreen()),
                );
              },
              icon: const Icon(Icons.bluetooth_searching),
              label: const Text('Scan Nearby Devices'),
            ),
          ],
        ),
      ),
    );
  }
}
