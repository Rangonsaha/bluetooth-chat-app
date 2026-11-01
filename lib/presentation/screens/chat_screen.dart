import 'package:bluetooth_chat_app/domain/entities/bluetooth_device.dart';
import 'package:bluetooth_chat_app/presentation/providers/bluetooth_provider.dart';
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
      ref.read(bluetoothProvider.notifier).sendMessage(
            text,
            targetAddress: widget.deviceAddress,
          );
      _messageController.clear();
      _scrollToBottom();
    }
  }

  String _formatTimestamp(DateTime time) {
    final hour = time.hour > 12 ? time.hour - 12 : (time.hour == 0 ? 12 : time.hour);
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bluetoothProvider);
    final deviceMessages = state.getMessagesFor(widget.deviceAddress);
    final isDeviceConnected =
        state.isConnected && state.connectedDevice?.address == widget.deviceAddress;
    final isConnectingToThis =
        state.isConnecting && state.connectingDeviceAddress == widget.deviceAddress;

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
            content: Text('Device disconnected. Outbox active: messages will auto-send on reconnect.'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.deviceName.isNotEmpty ? widget.deviceName : 'Unknown Device',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Row(
              children: [
                Icon(
                  Icons.circle,
                  size: 9,
                  color: isDeviceConnected
                      ? Colors.greenAccent
                      : (isConnectingToThis ? Colors.amberAccent : Colors.orangeAccent),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    isDeviceConnected
                        ? 'Connected • Encrypted'
                        : (isConnectingToThis
                            ? 'Connecting...'
                            : 'Waiting for Bluetooth...'),
                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        actions: [
          if (isDeviceConnected)
            IconButton(
              icon: const Icon(Icons.bluetooth_disabled),
              tooltip: 'Disconnect',
              onPressed: () async {
                await ref.read(bluetoothProvider.notifier).disconnect();
              },
            )
          else
            IconButton(
              icon: isConnectingToThis
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.bluetooth_searching),
              tooltip: 'Connect Now',
              onPressed: (widget.deviceAddress != null && !state.isConnecting)
                  ? () {
                      final entity = BluetoothDeviceEntity(
                        name: widget.deviceName,
                        address: widget.deviceAddress!,
                        isPaired: true,
                      );
                      ref.read(bluetoothProvider.notifier).connect(entity);
                    }
                  : null,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Connection Status Banner
            if (!isDeviceConnected)
              Container(
                color: Colors.amber.shade50,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  children: [
                    const Icon(Icons.outbox, size: 18, color: Colors.amber),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Device is currently offline. You can compose messages now — they will auto-send when Bluetooth turns on.',
                        style: TextStyle(fontSize: 12, color: Colors.amber.shade900),
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                color: Colors.green.shade50,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: const Row(
                  children: [
                    Icon(Icons.security, size: 16, color: Colors.green),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Messages in this chat are End-to-End Encrypted (AES-256)',
                        style: TextStyle(fontSize: 11, color: Colors.green),
                      ),
                    ),
                  ],
                ),
              ),

            if (state.error != null)
              Container(
                color: Colors.red.shade100,
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        state.error!,
                        style: const TextStyle(color: Colors.red),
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

            Expanded(
              child: deviceMessages.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isDeviceConnected ? Icons.chat : Icons.outbox,
                            size: 64,
                            color: isDeviceConnected
                                ? Colors.blue.shade300
                                : Colors.amber.shade300,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isDeviceConnected
                                ? 'Connected to ${widget.deviceName}!'
                                : 'Chat with ${widget.deviceName}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isDeviceConnected
                                ? 'All messages are end-to-end encrypted.'
                                : 'Type messages in advance to deliver automatically.',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 16,
                      ),
                      itemCount: deviceMessages.length,
                      itemBuilder: (context, index) {
                        final message = deviceMessages[index];
                        return Align(
                          alignment: message.isMe ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            constraints: BoxConstraints(
                              maxWidth: MediaQuery.of(context).size.width * 0.75,
                            ),
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: message.isMe
                                  ? (message.isPending
                                      ? Theme.of(context).colorScheme.primary.withAlpha(180)
                                      : Theme.of(context).colorScheme.primary)
                                  : Colors.grey.shade200,
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(16),
                                topRight: const Radius.circular(16),
                                bottomLeft: message.isMe ? const Radius.circular(16) : const Radius.circular(2),
                                bottomRight: message.isMe ? const Radius.circular(2) : const Radius.circular(16),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: message.isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                              children: [
                                Text(
                                  message.text,
                                  style: TextStyle(
                                    color: message.isMe ? Colors.white : Colors.black87,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (message.isPending) ...[
                                      const Icon(
                                        Icons.access_time_rounded,
                                        size: 11,
                                        color: Colors.white70,
                                      ),
                                      const SizedBox(width: 3),
                                      const Text(
                                        'Queued',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ] else ...[
                                      Icon(
                                        Icons.lock,
                                        size: 10,
                                        color: message.isMe ? Colors.white70 : Colors.green.shade700,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        _formatTimestamp(message.timestamp),
                                        style: TextStyle(
                                          color: message.isMe ? Colors.white70 : Colors.grey.shade600,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    offset: Offset(0, -2),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: isDeviceConnected
                            ? 'Type an encrypted message...'
                            : 'Compose advance message...',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade100,
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    child: IconButton(
                      icon: Icon(
                        isDeviceConnected ? Icons.send : Icons.outbox,
                        color: Colors.white,
                        size: 20,
                      ),
                      onPressed: _sendMessage,
                      tooltip: isDeviceConnected ? 'Send Now' : 'Queue Message',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
