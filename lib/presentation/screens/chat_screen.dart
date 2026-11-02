import 'package:bluetooth_chat_app/core/app_colors.dart';
import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/presentation/providers/bluetooth_provider.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/chat_app_bar_title.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/chat_connection_action.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/connection_status_banner.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/empty_chat_view.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/message_bubble.dart';
import 'package:bluetooth_chat_app/presentation/widgets/chat/message_input_bar.dart';
import 'package:bluetooth_chat_app/presentation/widgets/common/error_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String deviceName;
  final String? deviceAddress;

  const ChatScreen({
    super.key,
    required this.deviceName,
    this.deviceAddress,
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendMessage() {
    final text = _messageController.text;
    if (text.trim().isNotEmpty) {
      ref.read(bluetoothProvider.notifier).sendMessage(text, targetAddress: widget.deviceAddress);
      _messageController.clear();
      _scrollToBottom();
    }
  }

  void _connect() {
    final entity = BluetoothDeviceEntity(
      name: widget.deviceName,
      address: widget.deviceAddress!,
      isPaired: true,
    );
    ref.read(bluetoothProvider.notifier).connect(entity);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bluetoothProvider);
    final notifier = ref.read(bluetoothProvider.notifier);
    final deviceMessages = state.getMessagesFor(widget.deviceAddress);
    final isDeviceConnected = state.isConnected && state.connectedDevice?.address == widget.deviceAddress;
    final isConnectingToThis = state.isConnecting && state.connectingDeviceAddress == widget.deviceAddress;

    // Auto scroll when new message arrives for this device
    ref.listen(bluetoothProvider, (previous, next) {
      final prevLen = previous?.getMessagesFor(widget.deviceAddress).length ?? 0;
      final nextLen = next.getMessagesFor(widget.deviceAddress).length;
      if (nextLen > prevLen) {
        _scrollToBottom();
      }
    });

    // Notify user on disconnect without kicking them out of chat
    ref.listen(bluetoothProvider.select((s) => s.isConnected), (previous, isConnected) {
      if (previous == true && !isConnected && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(AppStrings.deviceDisconnectedSnack),
            duration: Duration(seconds: 2),
          ),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: ChatAppBarTitle(
          deviceName: widget.deviceName,
          isConnected: isDeviceConnected,
          isConnecting: isConnectingToThis,
        ),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: AppColors.white,
        actions: [
          ChatConnectionAction(
            isConnected: isDeviceConnected,
            isConnecting: isConnectingToThis,
            onDisconnect: notifier.disconnect,
            onConnect: (widget.deviceAddress != null && !state.isConnecting) ? _connect : null,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            ConnectionStatusBanner(isConnected: isDeviceConnected),

            if (state.error != null)
              ErrorBanner(
                message: state.error!,
                onClose: notifier.clearError,
                backgroundColor: AppColors.errorSurface,
                showIcon: false,
              ),

            Expanded(
              child: deviceMessages.isEmpty
                  ? EmptyChatView(
                      deviceName: widget.deviceName,
                      isConnected: isDeviceConnected,
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                      itemCount: deviceMessages.length,
                      itemBuilder: (context, index) => MessageBubble(message: deviceMessages[index]),
                    ),
            ),

            MessageInputBar(
              controller: _messageController,
              isConnected: isDeviceConnected,
              onSend: _sendMessage,
            ),
          ],
        ),
      ),
    );
  }
}