import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/core/theme/air_colors.dart';
import 'package:bluetooth_chat_app/core/theme/app_spacing.dart';
import 'package:bluetooth_chat_app/presentation/navigation/app_navigator.dart';
import 'package:bluetooth_chat_app/presentation/providers/bluetooth_provider.dart';
import 'package:bluetooth_chat_app/presentation/utils/peer_connection.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat_list/air_chat_header.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat_list/bluetooth_status_card.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat_list/chat_search_field.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat_list/conversation_tile.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ChatListScreen extends ConsumerStatefulWidget {
  const ChatListScreen({super.key});

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    final q = value.trim().toLowerCase();
    if (q != _query) setState(() => _query = q);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bluetoothProvider);
    final notifier = ref.read(bluetoothProvider.notifier);

    final all = state.conversations;
    final conversations = _query.isEmpty
        ? all
        : all
            .where((c) =>
                c.name.toLowerCase().contains(_query) || c.lastMessage.toLowerCase().contains(_query))
            .toList();

    final Widget body;
    if (all.isEmpty) {
      body = EmptyState(
        key: const ValueKey('empty'),
        icon: Icons.forum_outlined,
        title: AppStrings.noConversations,
        message: AppStrings.noConversationsBody,
        actionLabel: AppStrings.findDevices,
        actionIcon: Icons.bluetooth_searching_rounded,
        onAction: () => AppNavigator.openDevices(context),
      );
    } else if (conversations.isEmpty) {
      body = Padding(
        key: const ValueKey('no-results'),
        padding: const EdgeInsets.all(AppSpacing.xxxl),
        child: Text(
          AppStrings.noSearchResults(_searchController.text.trim()),
          textAlign: TextAlign.center,
          style: context.text.bodyMedium?.copyWith(color: context.air.textSecondary),
        ),
      );
    } else {
      body = ListView.separated(
        key: const ValueKey('list'),
        padding: const EdgeInsets.only(top: AppSpacing.xs, bottom: 96),
        itemCount: conversations.length,
        separatorBuilder: (_, _) => const Divider(indent: AppSpacing.gutter + 52 + AppSpacing.md + 2),
        itemBuilder: (context, index) {
          final conv = conversations[index];
          return ConversationTile(
            key: ValueKey(conv.address),
            conversation: conv,
            connection: resolvePeerConnection(state, conv.address),
            onTap: () => AppNavigator.openChat(context, name: conv.name, address: conv.address),
          );
        },
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AirChatHeader(
              profileName: state.localAdapterName ?? AppStrings.thisDevice,
              isScanning: state.isScanning,
              onDevices: () => AppNavigator.openDevices(context),
              onSettings: () => AppNavigator.openSettings(context),
            ),
            if (all.isNotEmpty)
              ChatSearchField(controller: _searchController, onChanged: _onQueryChanged)
            else
              const SizedBox(height: AppSpacing.sm),
            BluetoothStatusCard(
              isBluetoothEnabled: state.isBluetoothEnabled,
              isConnected: state.isConnected,
              isConnecting: state.isConnecting,
              connectedName: state.connectedDevice?.name.isNotEmpty == true
                  ? state.connectedDevice!.name
                  : state.connectedDevice?.address,
              onTurnOn: notifier.enableBluetooth,
              onConnect: () => AppNavigator.openDevices(context),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: AnimatedSwitcher(duration: AppDurations.normal, child: body),
            ),
          ],
        ),
      ),
      floatingActionButton: all.isEmpty
          ? null
          : FloatingActionButton(
              tooltip: AppStrings.newChat,
              onPressed: () => AppNavigator.openDevices(context),
              child: const Icon(Icons.edit_square),
            ),
    );
  }
}
